/// M2 主机侧 WS 适配：HttpServer + WebSocketTransformer，connId↔socket。
/// 房主本地玩家走 connId='host' 的 localHandler（无真实 socket）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:session_core/session_core.dart';

import 'snapshot_store.dart';

class WsHostIO implements HostIO {
  final SnapshotStore store;
  final Map<String, WebSocket> _sockets = {};
  HttpServer? _server;
  int _idc = 0;
  int? boundPort;

  /// 房主本地客户端接收回调。
  void Function(Envelope)? localHandler;

  /// 远程客户端消息 → HostSession.onMessage。
  void Function(String connId, Envelope)? onMessage;

  /// socket 断开 → 视同 leave。
  void Function(String connId)? onDisconnect;

  /// 每次对局持久化后的旁路回调（历史档案按对局号落盘；不影响主快照）。
  void Function(Map<String, Object?> snapshot)? onPersist;

  WsHostIO(this.store);

  /// 从 basePort 起尝试 retries 个端口，返回实际绑定端口；全失败抛 E_PORT_BUSY。
  Future<int> start(int basePort, {int retries = 5}) async {
    Object? lastErr;
    for (var i = 0; i < retries; i++) {
      final port = basePort + i;
      try {
        final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
        _server = server;
        boundPort = port;
        server.transform(WebSocketTransformer()).listen(_onSocket, onError: (_) {});
        return port;
      } catch (e) {
        lastErr = e;
      }
    }
    throw StateError('E_PORT_BUSY:$lastErr');
  }

  void _onSocket(WebSocket ws) {
    final connId = 'c${_idc++}';
    _sockets[connId] = ws;
    ws.listen(
      (data) {
        try {
          if (data is String) {
            final j = jsonDecode(data);
            if (j is Map) onMessage?.call(connId, Envelope.fromJson(j.cast<String, Object?>()));
          }
        } catch (_) {}
      },
      onDone: () {
        _sockets.remove(connId);
        onDisconnect?.call(connId);
      },
      onError: (_) {
        _sockets.remove(connId);
        onDisconnect?.call(connId);
      },
      cancelOnError: true,
    );
  }

  @override
  void sendTo(String connId, Envelope env) {
    if (connId == 'host') {
      localHandler?.call(env);
      return;
    }
    final ws = _sockets[connId];
    if (ws == null) return;
    try {
      ws.add(jsonEncode(env.toJson()));
    } catch (_) {}
  }

  @override
  void persist(Map<String, Object?> snapshot) {
    // 异步落盘，不阻塞对局
    unawaited(store.save(snapshot));
    onPersist?.call(snapshot);
  }

  @override
  int nowMs() => DateTime.now().millisecondsSinceEpoch;

  @override
  String newId() => 'id${_idc++}_${nowMs()}';

  Future<void> stop() async {
    for (final ws in _sockets.values) {
      try {
        await ws.close();
      } catch (_) {}
    }
    _sockets.clear();
    await _server?.close(force: true);
    _server = null;
    boundPort = null;
  }
}
