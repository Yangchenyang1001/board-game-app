// 调试接口（127.0.0.1）路由与错误码测试。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:boardgame_app/debug/debug_api.dart';

Future<Map<String, Object?>> _req(
  int port,
  String method,
  String path, {
  Object? body,
  String? rawBody,
}) async {
  final client = HttpClient();
  try {
    final req = await client.openUrl(method, Uri.parse('http://127.0.0.1:$port$path'));
    req.headers.contentType = ContentType.json;
    if (rawBody != null) {
      req.write(rawBody);
    } else if (body != null) {
      req.write(jsonEncode(body));
    }
    final res = await req.close();
    final text = await utf8.decoder.bind(res).join();
    return {
      'status': res.statusCode,
      'body': text.isEmpty ? null : jsonDecode(text),
    };
  } finally {
    client.close(force: true);
  }
}

void main() {
  test('调试接口支持列表、读取、Merge Patch 与错误响应', () async {
    String? gotId;
    String? patchedId;
    Map<String, Object?>? patched;
    final server = await DebugApiServer.start(
      basePort: 0,
      retries: 1,
      onList: () async => [
        {'match_id': 'm1', 'game_id': 'splendor_duel', 'progress_label': '行动阶段'},
      ],
      onGetSnapshot: (id) async {
        gotId = id;
        if (id == 'missing') throw const DebugApiException(404, '没有这条记录');
        return {'match_id': id, 'room': {'server_seq': 1}};
      },
      onPatchSnapshot: (id, patch) async {
        patchedId = id;
        patched = patch;
        if (id == 'bad') throw const DebugApiException(400, '补丁不可用');
        return {'patched': true};
      },
    );
    addTearDown(server.close);

    final root = await _req(server.port, 'GET', '/api');
    expect(root['status'], 200);
    expect((root['body'] as Map)['name'], 'board-game-host-debug');

    final list = await _req(server.port, 'GET', '/api/matches');
    expect(list['status'], 200);
    expect(((list['body'] as Map)['matches'] as List).length, 1);

    final snap = await _req(server.port, 'GET', '/api/snapshot?match_id=m1');
    expect(snap['status'], 200);
    expect(gotId, 'm1');
    expect((snap['body'] as Map)['match_id'], 'm1');

    final missing = await _req(server.port, 'GET', '/api/snapshot?match_id=missing');
    expect(missing['status'], 404);
    expect((missing['body'] as Map)['error'], '没有这条记录');

    final patch = await _req(
      server.port,
      'PATCH',
      '/api/snapshot',
      body: {'match_id': 'm1', 'patch': {'room': {'server_seq': 9}}},
    );
    expect(patch['status'], 200);
    expect(patchedId, 'm1');
    expect(patched, {'room': {'server_seq': 9}});
    expect((patch['body'] as Map)['match_id'], 'm1');
    expect((patch['body'] as Map)['patched'], true);

    final bad = await _req(
      server.port,
      'PATCH',
      '/api/snapshot',
      body: {'match_id': 'bad', 'patch': {'room': {}}},
    );
    expect(bad['status'], 400);
    expect((bad['body'] as Map)['error'], '补丁不可用');

    final invalid = await _req(server.port, 'PATCH', '/api/snapshot', rawBody: '{oops');
    expect(invalid['status'], 400);
    expect((invalid['body'] as Map)['error'], '请求体不是合法 JSON');

    final unknown = await _req(server.port, 'DELETE', '/api/matches');
    expect(unknown['status'], 404);
  });
}
