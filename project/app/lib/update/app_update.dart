import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

const _repo = 'Yangchenyang1001/board-game-app';
const _timeout = Duration(seconds: 20);
const _maxSize = 128 * 1024 * 1024;

class UpdateError implements Exception {
  const UpdateError(this.message);
  final String message;
}

class UpdateAsset {
  const UpdateAsset(this.version, this.name, this.size, this.digest, this.id);
  final String version, name, digest;
  final int size, id;
  Uri get apiUrl =>
      Uri.https('api.github.com', '/repos/$_repo/releases/assets/$id');
  Uri get url =>
      Uri.https('github.com', '/$_repo/releases/download/v$version/$name');
}

int _compare(String a, String b) {
  final left = a.split('.'), right = b.split('.');
  for (var i = 0; i < 3; i++) {
    final delta = int.parse(left[i]).compareTo(int.parse(right[i]));
    if (delta != 0) return delta;
  }
  return 0;
}

// Our public test channel also uses GitHub prereleases with plain vX.Y.Z tags.
UpdateAsset? selectUpdate(List releases, String installed, String abi) {
  final pattern = RegExp(r'^v\d{1,8}\.\d{1,8}\.\d{1,8}$');
  if (!pattern.hasMatch('v$installed')) throw const UpdateError('无法识别当前版本');
  var best = installed;
  Map? latest;
  for (final item in releases.whereType<Map>()) {
    final tag = item['tag_name'];
    if (item['draft'] != false || tag is! String || !pattern.hasMatch(tag)) {
      continue;
    }
    final version = tag.substring(1);
    if (_compare(version, best) > 0) {
      latest = item;
      best = version;
    }
  }
  if (latest == null) return null;
  final name = 'TableUp-$best-$abi.apk';
  final assets = latest['assets'];
  if (assets is List) {
    for (final asset in assets.whereType<Map>()) {
      if (asset['name'] != name || asset['state'] != 'uploaded') continue;
      final size = asset['size'], digest = asset['digest'];
      final id = asset['id'];
      if (id is int &&
          id > 0 &&
          size is int &&
          size > 0 &&
          size <= _maxSize &&
          digest is String &&
          RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(digest)) {
        return UpdateAsset(best, name, size, digest.substring(7), id);
      }
    }
  }
  throw UpdateError('v$best 暂无可验证的适配安装包，请稍后重试');
}

bool trustedUpdateUri(Uri url) =>
    url.scheme == 'https' &&
    url.port == 443 &&
    url.userInfo.isEmpty &&
    const {
      'api.github.com',
      'github.com',
      'release-assets.githubusercontent.com',
      'objects.githubusercontent.com'
    }.contains(url.host);

class AppUpdate {
  static const _channel = MethodChannel('boardgame/updates');
  final _client = HttpClient()
    ..connectionTimeout = _timeout
    ..userAgent = 'TableUp-Android';
  bool _closed = false;

  void close() {
    _closed = true;
    _client.close(force: true);
  }

  Future<HttpClientResponse> _get(Uri url, {bool apk = false}) async {
    for (var i = 0; i < 5 && trustedUpdateUri(url); i++) {
      final request = await _client.getUrl(url).timeout(_timeout);
      request.followRedirects = false;
      if (apk)
        request.headers
            .set(HttpHeaders.acceptHeader, 'application/octet-stream');
      final response = await request.close().timeout(_timeout);
      if (response.statusCode == 200) return response;
      final next = response.headers.value(HttpHeaders.locationHeader);
      if (!response.isRedirect || next == null) {
        if ([403, 429].contains(response.statusCode)) {
          throw const UpdateError('更新服务暂时限制访问，请稍后重试');
        }
        throw const UpdateError('无法获取更新，请稍后重试');
      }
      await response.drain<void>().timeout(_timeout);
      url = url.resolve(next);
    }
    throw const UpdateError('下载地址异常，已停止更新');
  }

  Future<bool> run(void Function(String, double?) report) async {
    final info = (await _channel.invokeMapMethod<String, String>('info'))!;
    final abi = switch (Abi.current()) {
      Abi.androidArm64 => 'arm64-v8a',
      Abi.androidArm => 'armeabi-v7a',
      Abi.androidX64 => 'x86_64',
      _ => throw const UpdateError('暂不支持此设备'),
    };
    final response = await _get(Uri.https(
        'api.github.com', '/repos/$_repo/releases', {'per_page': '20'}));
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(_timeout)) {
      bytes.add(chunk);
      if (bytes.length > 2 * 1024 * 1024) throw const FormatException();
    }
    final releases = jsonDecode(utf8.decode(bytes.takeBytes()));
    if (releases is! List) throw const FormatException();
    final asset = selectUpdate(releases, info['version']!, abi);
    final dir = Directory(info['cache']!);
    await dir.create(recursive: true);
    final hash = asset?.digest;
    final apk = File('${dir.path}/$hash.apk');
    await for (final entry in dir.list(followLinks: false)) {
      if (entry is File && entry.path != apk.path) await entry.delete();
    }
    if (asset == null) return false;
    if (!await apk.exists() || await apk.length() != asset.size) {
      final version = asset.version;
      final label = '正在下载 v$version';
      report(label, 0);
      HttpClientResponse stream;
      try {
        stream = await _get(asset.apiUrl, apk: true);
      } catch (_) {
        if (_closed) rethrow;
        report('正在尝试备用下载地址', 0);
        stream = await _get(asset.url, apk: true);
      }
      final part = File('${apk.path}.part');
      var received = 0, percent = -1;
      try {
        await stream.timeout(const Duration(seconds: 45)).map((chunk) {
          received += chunk.length;
          if (received > asset.size) throw const UpdateError('安装包大小异常');
          final progress = received * 100 ~/ asset.size;
          if (progress != percent) {
            percent = progress;
            report(label, percent / 100);
          }
          return chunk;
        }).pipe(part.openWrite());
        if (received != asset.size) throw const UpdateError('下载中断，请重试');
        await part.rename(apk.path);
      } finally {
        if (await part.exists()) await part.delete();
      }
    }
    if (_closed) return false;
    report('正在验证安装包，请按系统提示操作', null);
    await _channel.invokeMethod<void>(
        'install', {'version': asset.version, 'digest': hash});
    return true;
  }
}
