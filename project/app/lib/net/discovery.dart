/// M1 局域网发现：UDP 广播信标（房主）+ 扫描（客户端）。
/// 信标 ≤512B，间隔 2s，客户端 6s 未刷新视为过期。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

class Beacon {
  final String roomId;
  final String roomName;
  final String hostNick;
  final String gameId;
  final int playerCount;
  final int maxPlayers;
  final int wsPort;
  final int protocolV;
  String hostIp;
  int lastSeenMs;

  Beacon({
    required this.roomId,
    required this.roomName,
    required this.hostNick,
    required this.gameId,
    required this.playerCount,
    required this.maxPlayers,
    required this.wsPort,
    required this.protocolV,
    required this.hostIp,
    required this.lastSeenMs,
  });

  Map<String, Object?> toJson() => {
        'room_id': roomId,
        'room_name': roomName,
        'host_nick': hostNick,
        'game_id': gameId,
        'player_count': playerCount,
        'max_players': maxPlayers,
        'ws_port': wsPort,
        'protocol_v': protocolV,
      };

  static Beacon? fromJson(Map<String, Object?> j, String ip, int now) {
    try {
      return Beacon(
        roomId: j['room_id'] as String,
        roomName: j['room_name'] as String? ?? '房间',
        hostNick: j['host_nick'] as String? ?? '房主',
        gameId: j['game_id'] as String? ?? '',
        playerCount: (j['player_count'] as num?)?.toInt() ?? 0,
        maxPlayers: (j['max_players'] as num?)?.toInt() ?? 0,
        wsPort: (j['ws_port'] as num).toInt(),
        protocolV: (j['protocol_v'] as num?)?.toInt() ?? 1,
        hostIp: ip,
        lastSeenMs: now,
      );
    } catch (_) {
      return null;
    }
  }
}

class UdpBeacon {
  RawDatagramSocket? _sock;
  Timer? _timer;
  final int port;
  final Duration interval;
  UdpBeacon({this.port = 47650, this.interval = const Duration(seconds: 2)});

  Future<void> start(Beacon Function() snapshot) async {
    await stop();
    final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    s.broadcastEnabled = true;
    _sock = s;
    void emit() {
      try {
        final data = utf8.encode(jsonEncode(snapshot().toJson()));
        if (data.length > 512) return;
        s.send(data, InternetAddress('255.255.255.255'), port);
      } catch (_) {}
    }

    emit();
    _timer = Timer.periodic(interval, (_) => emit());
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _sock?.close();
    _sock = null;
  }
}

class UdpScanner {
  RawDatagramSocket? _sock;
  StreamSubscription? _sub;
  final int port;
  void Function(Beacon)? onBeacon;
  UdpScanner({this.port = 47650});

  Future<void> start() async {
    await stop();
    final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, port, reuseAddress: true, reusePort: true);
    s.broadcastEnabled = true;
    _sock = s;
    _sub = s.listen((event) {
      if (event != RawSocketEvent.read) return;
      final dg = s.receive();
      if (dg == null) return;
      try {
        final j = jsonDecode(utf8.decode(dg.data));
        if (j is Map) {
          final b = Beacon.fromJson(j.cast<String, Object?>(), dg.address.address, DateTime.now().millisecondsSinceEpoch);
          if (b != null) onBeacon?.call(b);
        }
      } catch (_) {}
    });
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _sock?.close();
    _sock = null;
  }
}
