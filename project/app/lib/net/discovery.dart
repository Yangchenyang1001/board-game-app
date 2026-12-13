/// M1 局域网发现：UDP 广播信标（房主）+ 扫描（客户端）。
/// 信标 ≤512B，间隔 2s，客户端 6s 未刷新视为过期。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Android WiFi 驱动默认过滤广播/多播包；须持有 MulticastLock 才能收到发现信标。
const MethodChannel _mcChannel = MethodChannel('boardgame/multicast');
Future<void> _acquireMulticast() async {
  try {
    await _mcChannel.invokeMethod<void>('acquire');
  } catch (_) {}
}

Future<void> _releaseMulticast() async {
  try {
    await _mcChannel.invokeMethod<void>('release');
  } catch (_) {}
}

/// 广播目标：受限广播 255.255.255.255 + 各 IPv4 网卡的子网定向广播（按 /24 估算）。
/// 部分路由/驱动只转发子网定向广播，单发受限广播会「搜不到」。
Future<List<InternetAddress>> _broadcastTargets() async {
  final targets = <InternetAddress>[InternetAddress('255.255.255.255')];
  try {
    final ifaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4, includeLoopback: false);
    for (final ni in ifaces) {
      for (final addr in ni.addresses) {
        final parts = addr.address.split('.');
        if (parts.length == 4) {
          targets.add(InternetAddress('${parts[0]}.${parts[1]}.${parts[2]}.255'));
        }
      }
    }
  } catch (_) {}
  return targets;
}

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
    await _acquireMulticast();
    final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    s.broadcastEnabled = true;
    _sock = s;
    final targets = await _broadcastTargets();
    void emit() {
      try {
        final data = utf8.encode(jsonEncode(snapshot().toJson()));
        if (data.length > 512) return;
        for (final t in targets) {
          s.send(data, t, port);
        }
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
    await _releaseMulticast();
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
    await _acquireMulticast();
    final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, port,
        reuseAddress: true, reusePort: false);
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
    await _releaseMulticast();
  }
}
