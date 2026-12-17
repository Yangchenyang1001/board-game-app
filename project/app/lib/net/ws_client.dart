/// M2 客户端侧 WS 适配：dart:io WebSocket。重连由 store 编排。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:session_core/session_core.dart';

class WsClientIO implements ClientIO {
  WebSocket? _ws;
  StreamSubscription? _sub;
  void Function(Envelope)? onMessage;
  void Function()? onDisconnect;
  String? host;
  int? port;
  bool get connected => _ws != null && _ws!.readyState == WebSocket.open;

  Future<void> connect(String host, int port, {Duration timeout = const Duration(seconds: 6)}) async {
    this.host = host;
    this.port = port;
    await close();
    final ws = await WebSocket.connect('ws://$host:$port').timeout(timeout);
    _ws = ws;
    _sub = ws.listen(
      (data) {
        try {
          if (data is String) {
            final j = jsonDecode(data);
            if (j is Map) onMessage?.call(Envelope.fromJson(j.cast<String, Object?>()));
          }
        } catch (_) {}
      },
      onDone: () {
        _ws = null;
        onDisconnect?.call();
      },
      onError: (_) {
        _ws = null;
        onDisconnect?.call();
      },
      cancelOnError: true,
    );
  }

  @override
  void send(Envelope env) {
    final ws = _ws;
    if (ws == null) return;
    try {
      ws.add(jsonEncode(env.toJson()));
    } catch (_) {}
  }

  @override
  int nowMs() => DateTime.now().millisecondsSinceEpoch;

  Future<void> close() async {
    await _sub?.cancel();
    _sub = null;
    try {
      await _ws?.close();
    } catch (_) {}
    _ws = null;
  }
}

/// 房主本地客户端 IO：直接投递给 HostSession.onMessage('host', env)。
class LocalClientIO implements ClientIO {
  final void Function(Envelope) toHost;
  final int Function() clock;
  LocalClientIO(this.toHost, this.clock);
  @override
  void send(Envelope env) => toHost(env);
  @override
  int nowMs() => clock();
}
