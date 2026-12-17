/// 仅 debug 构建、仅房主本机回环使用的对局档案调试接口。
///
/// 用途：修改本机历史档案里“上一局（中断）”的完整快照，随后在战绩页点击
/// “继续上局”即可载入被改过的状态，直接复现缺陷。
/// 默认监听 `127.0.0.1:47777`（被占用时依次顺延 4 个端口）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

/// 调试接口的业务错误（带 HTTP 状态码）。
class DebugApiException implements Exception {
  final int status;
  final String message;
  const DebugApiException(this.status, this.message);
  @override
  String toString() => 'DebugApiException($status): $message';
}

typedef DebugListCallback = Future<List<Map<String, Object?>>> Function();
typedef DebugGetSnapshotCallback = Future<Map<String, Object?>> Function(String? matchId);
typedef DebugPatchCallback = Future<Map<String, Object?>> Function(
    String? matchId, Map<String, Object?> patch);

class DebugApiServer {
  DebugApiServer._(this._server, this._onList, this._onGet, this._onPatch);

  final HttpServer _server;
  final DebugListCallback _onList;
  final DebugGetSnapshotCallback _onGet;
  final DebugPatchCallback _onPatch;
  bool _closed = false;

  int get port => _server.port;
  String get address => '127.0.0.1';

  static Future<DebugApiServer> start({
    int basePort = 47777,
    int retries = 5,
    required DebugListCallback onList,
    required DebugGetSnapshotCallback onGetSnapshot,
    required DebugPatchCallback onPatchSnapshot,
  }) async {
    Object? lastError;
    final attempts = math.max(1, retries);
    for (var i = 0; i < attempts; i++) {
      final port = basePort + i;
      try {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port, shared: false);
        final api = DebugApiServer._(server, onList, onGetSnapshot, onPatchSnapshot);
        api._listen();
        return api;
      } catch (e) {
        lastError = e;
      }
    }
    throw DebugApiException(1, '无法绑定调试端口 $basePort..${basePort + attempts - 1}: $lastError');
  }

  void _listen() {
    _server.listen((req) {
      unawaited(_handle(req));
    });
  }

  Future<void> _handle(HttpRequest req) async {
    try {
      _cors(req.response);
      if (req.method == 'OPTIONS') {
        req.response.statusCode = HttpStatus.noContent;
        await req.response.close();
        return;
      }
      final path = req.uri.path.replaceAll(RegExp(r'/+$'), '');
      if (req.method == 'GET' && (path.isEmpty || path == '/api' || path == '/api/')) {
        await _json(req.response, 200, {
          'name': 'board-game-host-debug',
          'port': port,
          'debug_only': true,
          'endpoints': {
            'GET /api/matches': '列出本机作为房主的历史对局',
            'GET /api/snapshot?match_id=<id>': '读取中断对局的完整快照（省略 id 取最新一条）',
            'PATCH /api/snapshot?match_id=<id>': 'JSON Merge Patch 修改快照；请求体可直接是 patch，或 {"match_id":"...","patch":{...}}',
          },
          'patch_example': {
            'match_id': '(optional)',
            'patch': {
              'session': {'state': {'<要改的字段>': '<新值>'}},
            },
          },
        });
        return;
      }
      if (req.method == 'GET' && path == '/api/matches') {
        final list = await _onList();
        await _json(req.response, 200, {'ok': true, 'port': port, 'matches': list});
        return;
      }
      if (req.method == 'GET' && path == '/api/snapshot') {
        final matchId = _trim(req.uri.queryParameters['match_id']);
        final snap = await _onGet(matchId);
        await _json(req.response, 200, snap);
        return;
      }
      if ((req.method == 'PATCH' || req.method == 'POST') && path == '/api/snapshot') {
        final matchId = _trim(req.uri.queryParameters['match_id']);
        final body = await _readBody(req);
        var patch = body;
        String? id = matchId;
        if (body.containsKey('patch')) {
          final p = body['patch'];
          if (p is! Map) throw const DebugApiException(400, 'patch 必须是 JSON 对象');
          patch = p.cast<String, Object?>();
          if (id == null && body['match_id'] is String) id = _trim(body['match_id'] as String);
        } else if (id == null &&
            body.containsKey('match_id') &&
            body['match_id'] is String &&
            !body.containsKey('room')) {
          id = _trim(body['match_id'] as String);
          patch = Map<String, Object?>.from(body)..remove('match_id');
        }
        final result = await _onPatch(id, patch);
        await _json(req.response, 200, {'ok': true, 'match_id': id, ...result});
        return;
      }
      await _json(req.response, 404, {'ok': false, 'error': '未知接口：${req.method} $path'});
    } on DebugApiException catch (e) {
      await _json(req.response, e.status, {'ok': false, 'error': e.message});
    } catch (e) {
      await _json(req.response, 500, {'ok': false, 'error': '$e'});
    }
  }

  Future<Map<String, Object?>> _readBody(HttpRequest req) async {
    final text = await utf8.decoder.bind(req).join();
    if (text.trim().isEmpty) throw const DebugApiException(400, '请求体不能为空');
    Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      throw const DebugApiException(400, '请求体不是合法 JSON');
    }
    if (decoded is! Map) throw const DebugApiException(400, '请求体必须是 JSON 对象');
    return decoded.cast<String, Object?>();
  }

  String? _trim(String? s) {
    final v = s?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  void _cors(HttpResponse res) {
    res.headers.set('Access-Control-Allow-Origin', '*');
    res.headers.set('Access-Control-Allow-Methods', 'GET, POST, PATCH, OPTIONS');
    res.headers.set('Access-Control-Allow-Headers', 'Content-Type');
  }

  Future<void> _json(HttpResponse res, int status, Object? body) async {
    try {
      res.statusCode = status;
      res.headers.contentType = ContentType.json;
      res.write(const JsonEncoder.withIndent('  ').convert(body));
      await res.close();
    } catch (_) {
      // 连接已被客户端关闭时忽略响应失败。
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _server.close(force: true);
  }
}
