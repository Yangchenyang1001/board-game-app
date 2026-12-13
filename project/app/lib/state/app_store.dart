/// 应用编排：房主/客户端会话、发现、传输、心跳/超时、快照、重连、错误文案。
/// UI 只读 store 派生状态并调用方法；全部网络/会话逻辑集中于此（architecture §6）。
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../net/assets_loader.dart';
import '../net/discovery.dart';
import '../net/snapshot_store.dart';
import '../net/ws_client.dart';
import '../net/ws_host.dart';
import '../sfx/sfx.dart';
import 'package:session_core/session_core.dart';

enum AppRole { none, host, client }

class AppStore extends ChangeNotifier {
  AppStore(this._prefs);

  final SharedPreferences _prefs;
  final Sfx sfx = Sfx();

  // ---- 资源 / 设置 ----
  GameAssets? assets;
  bool loading = true;
  String? loadError;
  late String nick = _prefs.getString('nick') ?? '玩家${DateTime.now().millisecondsSinceEpoch % 1000}';
  late bool muted = _prefs.getBool('muted') ?? false;

  // ---- 角色 / 会话 ----
  AppRole role = AppRole.none;
  WsHostIO? hostIO;
  HostSession? host;
  ClientSession? hostClient; // 房主本地客户端视图
  WsClientIO? clientIO;
  ClientSession? client;
  ClientSession? get active => role == AppRole.host ? hostClient : client;

  // ---- 发现 ----
  UdpBeacon? _beacon;
  UdpScanner? _scanner;
  final Map<String, Beacon> discovered = {};
  Timer? _pruneTimer;

  // ---- 计时器 ----
  Timer? _heartbeat;
  Timer? _watchdog;
  Timer? _timeout;
  Timer? _reconnect;
  int _reconnectTries = 0;
  int _lastAckMs = 0;
  // 吐司去抖：相同文案 2.5s 内只提示一次，避免错误循环刷屏。
  String? _lastToastMsg;
  int _lastToastMs = 0;
  // badToken 自动重加入的再入保护。
  bool _badTokenRecovering = false;

  // ---- 提示 / 状态 ----
  String? lastError;
  int errorTick = 0;
  String? pauseReason;
  Map<String, Object?>? gameOverResult;
  bool connecting = false;
  String? connectError;
  String manualHost = '';
  int manualPort = AppConfig.wsBasePort;
  String? _joinHost;
  int _joinPort = 0;

  final SnapshotStore _snapshots = SnapshotStore();

  // ---- 派生 ----
  Map<String, Object?>? get lobby => active?.lobby;
  Map<String, Object?>? get view => active?.state;
  String get roomState => (lobby?['state'] as String?) ?? 'lobby';
  String get gameId => (lobby?['game_id'] as String?) ?? '';
  String? get myPlayerId => active?.playerId;
  List<Map<String, Object?>> get players =>
      ((lobby?['players'] as List?) ?? const [])
          .map((e) => Map<String, Object?>.from(e as Map))
          .toList();
  Map<String, Object?>? get me =>
      players.cast<Map<String, Object?>?>().firstWhere(
          (p) => p?['player_id'] == myPlayerId,
          orElse: () => null);
  int get mySeat => (me?['seat'] as num?)?.toInt() ?? 0;
  bool get isHost => role == AppRole.host;
  bool get inRoom => role != AppRole.none && lobby != null && roomState != 'dissolved';
  bool get hostOnline => (me?['conn'] as String?) != 'offline';

  static Future<AppStore> create() async {
    final prefs = await SharedPreferences.getInstance();
    final s = AppStore(prefs);
    s.sfx.muted = s.muted;
    await s._loadAssets();
    return s;
  }

  Future<void> _loadAssets() async {
    try {
      assets = await loadGameAssets();
    } catch (e) {
      loadError = '$e';
    }
    loading = false;
    notifyListeners();
  }

  // ---- 设置 ----
  Future<void> setNick(String n) async {
    final v = n.trim().isEmpty ? nick : n.trim();
    nick = v.length > AppConfig.nicknameMaxChars
        ? v.substring(0, AppConfig.nicknameMaxChars)
        : v;
    await _prefs.setString('nick', nick);
    if (inRoom) active?.sendAction('set_nick', {'nick': nick});
    notifyListeners();
  }

  Future<void> setMuted(bool b) async {
    muted = b;
    sfx.muted = b;
    await _prefs.setBool('muted', b);
    notifyListeners();
  }

  void toast(String msg) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (msg == _lastToastMsg && now - _lastToastMs < 2500) return;
    _lastToastMsg = msg;
    _lastToastMs = now;
    lastError = msg;
    errorTick++;
    sfx.play(SfxKind.error);
    notifyListeners();
  }

  // ================= 房主 =================
  Future<void> hostRoom(String gameId) async {
    if (assets == null) {
      toast('规则数据未加载');
      return;
    }
    await leaveRoom(silent: true);
    role = AppRole.host;
    connecting = true;
    notifyListeners();
    try {
      final store = _snapshots;
      final io = WsHostIO(store);
      hostIO = io;
      final h = HostSession(io, assets!);
      host = h;
      io.onMessage = (connId, env) => h.onMessage(connId, env);
      io.onDisconnect = (connId) =>
          h.onMessage(connId, const Envelope(type: 'leave'));
      io.localHandler = (env) => hostClient?.onMessage(env);
      hostClient = ClientSession(
          LocalClientIO((env) => h.onMessage('host', env), io.nowMs),
          connId: 'host');
      _wireClient(hostClient!, local: true);
      final port = await io.start(AppConfig.wsBasePort);
      h.createRoom(
          hostNick: nick, gameId: gameId, wsPort: port, connId: 'host');
      hostClient!.playerId = h.room!.host.playerId;
      hostClient!.joinToken = h.room!.host.joinToken;
      hostClient!.gameId = gameId;
      hostClient!.lobby = h.room!.lobbyJson();
      _startBeacon();
      _startHeartbeatHost();
      connecting = false;
      sfx.play(SfxKind.join);
      notifyListeners();
    } catch (e) {
      connecting = false;
      await leaveRoom(silent: true);
      toast('创建房间失败：$e');
    }
  }

  void _startBeacon() {
    final io = hostIO;
    final h = host;
    if (io == null || h == null) return;
    _beacon = UdpBeacon(port: AppConfig.beaconPort, interval: AppConfig.beaconInterval);
    _beacon!.start(() {
      final r = h.room!;
      return Beacon(
        roomId: r.roomId,
        roomName: r.roomName,
        hostNick: r.host.nickname,
        gameId: r.gameId,
        playerCount: r.players.length,
        maxPlayers: r.maxPlayers,
        wsPort: io.boundPort ?? AppConfig.wsBasePort,
        protocolV: AppConfig.protocolVersion,
        hostIp: '',
        lastSeenMs: DateTime.now().millisecondsSinceEpoch,
      );
    });
  }

  void _startHeartbeatHost() {
    _timeout?.cancel();
    _timeout = Timer.periodic(const Duration(seconds: 1), (_) {
      host?.checkTimeouts();
    });
  }

  // ================= 客户端 =================
  Future<void> joinBeacon(Beacon b) => _join(b.hostIp, b.wsPort);
  Future<void> joinManual(String host, int port) => _join(host, port);

  Future<void> _join(String host, int port) async {
    await leaveRoom(silent: true);
    role = AppRole.client;
    connecting = true;
    connectError = null;
    _joinHost = host;
    _joinPort = port;
    notifyListeners();
    final io = WsClientIO();
    clientIO = io;
    final c = ClientSession(io);
    client = c;
    io.onMessage = (env) {
      if (env.type == SMsg.heartbeatAck) _lastAckMs = DateTime.now().millisecondsSinceEpoch;
      c.onMessage(env);
    };
    io.onDisconnect = _onClientDisconnect;
    _wireClient(c, local: false);
    try {
      await io.connect(host, port);
      final token = _prefs.getString('join_token_$host:$port');
      if (token != null) {
        c.joinToken = token;
        c.rejoin();
      } else {
        c.join(nick);
      }
      connecting = false;
      _lastAckMs = DateTime.now().millisecondsSinceEpoch;
      startClientHeartbeat();
      sfx.play(SfxKind.join);
      notifyListeners();
    } catch (e) {
      connecting = false;
      connectError = '连接失败：$e';
      notifyListeners();
      _scheduleReconnect();
    }
  }

  void _onClientDisconnect() {
    if (role != AppRole.client) return;
    pauseReason = 'host_lost';
    notifyListeners();
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _reconnect?.cancel();
    _reconnectTries = 0;
    _reconnect = Timer.periodic(const Duration(seconds: 2), (t) async {
      _reconnectTries++;
      if (_reconnectTries > 15) {
        t.cancel();
        toast('房主已离线，房间关闭');
        await leaveRoom();
        return;
      }
      final io = clientIO;
      final c = client;
      if (io == null || c == null) {
        t.cancel();
        return;
      }
      // 已恢复健康连接：停止重连，避免对正常会话反复断线重连。
      if (io.connected && inRoom) {
        t.cancel();
        return;
      }
      try {
        await io.connect(_joinHost!, _joinPort);
        final token = c.joinToken ?? _prefs.getString('join_token_$_joinHost:$_joinPort');
        if (token != null) {
          c.joinToken = token;
          c.rejoin();
        } else {
          c.join(nick);
        }
        t.cancel();
        connecting = false;
        connectError = null;
        pauseReason = null;
        _lastAckMs = DateTime.now().millisecondsSinceEpoch;
        startClientHeartbeat();
        notifyListeners();
      } catch (_) {
        // 继续重试
      }
    });
  }

  // ---- 客户端回调接线 ----
  void _wireClient(ClientSession c, {required bool local}) {
    c.onError = (code, msg) {
      if (local) {
        toast(msg);
        return;
      }
      // 旧凭证失效（房主重建了房间）：清掉失效 token 并重新加入一次（再入保护）。
      if (code == ErrCode.badToken) {
        if (c.joinToken != null && !_badTokenRecovering) {
          _badTokenRecovering = true;
          c.joinToken = null;
          _clearJoinToken();
          c.join(nick);
          return;
        }
        // 重加入后仍失效 → 房间已不可用，停止并提示一次，避免刷屏循环。
        _abortClient(msg);
        return;
      }
      // 终止性加入错误：房间关闭/已满/已开局/版本不符 → 停止重连，清晰提示。
      if (code == ErrCode.roomClosed ||
          code == ErrCode.roomFull ||
          code == ErrCode.gameStarted ||
          code == ErrCode.version) {
        _abortClient(msg);
        return;
      }
      toast(msg);
    };
    c.onLobby = () {
      if (!local && c.joinToken != null && _joinHost != null) {
        _prefs.setString('join_token_$_joinHost:$_joinPort', c.joinToken!);
        _badTokenRecovering = false;
      }
      notifyListeners();
    };
    c.onState = () => notifyListeners();
    c.onPause = (reason) {
      pauseReason = reason;
      notifyListeners();
    };
    c.onResume = () {
      pauseReason = null;
      notifyListeners();
    };
    c.onGameOver = (r) {
      gameOverResult = Map<String, Object?>.from(r);
      sfx.play(SfxKind.win);
      notifyListeners();
    };
    c.onDissolve = () async {
      toast('房间已解散');
      await leaveRoom();
    };
  }

  // ================= 离开 / 解散 =================
  void _clearJoinToken() {
    if (_joinHost != null) {
      _prefs.remove('join_token_$_joinHost:$_joinPort');
    }
  }

  /// 终止客户端会话：停止重连/心跳，清理失效凭证，回到可手动重试的状态（不循环刷屏）。
  void _abortClient(String msg) {
    _reconnect?.cancel();
    _reconnect = null;
    _heartbeat?.cancel();
    _watchdog?.cancel();
    _badTokenRecovering = false;
    _clearJoinToken();
    clientIO?.close();
    clientIO = null;
    client = null;
    role = AppRole.none;
    connecting = false;
    pauseReason = null;
    connectError = msg;
    toast(msg);
    notifyListeners();
  }

  Future<void> leaveRoom({bool silent = false}) async {
    if (role == AppRole.client) {
      client?.leave();
    } else if (role == AppRole.host) {
      hostClient?.leave();
    }
    _heartbeat?.cancel();
    _watchdog?.cancel();
    _timeout?.cancel();
    _reconnect?.cancel();
    _beacon?.stop();
    _beacon = null;
    hostIO?.stop();
    hostIO = null;
    host = null;
    hostClient = null;
    clientIO?.close();
    clientIO = null;
    client = null;
    role = AppRole.none;
    pauseReason = null;
    gameOverResult = null;
    connecting = false;
    _badTokenRecovering = false;
    _clearJoinToken();
    if (!silent) notifyListeners();
  }

  Future<void> dissolveRoom() async {
    active?.sendAction('dissolve');
  }

  // ================= 发现 =================
  void startDiscovery() {
    if (_scanner != null) return;
    discovered.clear();
    _scanner = UdpScanner(port: AppConfig.beaconPort);
    _scanner!.onBeacon = (b) {
      discovered[b.roomId] = b;
      notifyListeners();
    };
    _scanner!.start();
    _pruneTimer?.cancel();
    _pruneTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      final now = DateTime.now().millisecondsSinceEpoch;
      discovered.removeWhere(
          (_, b) => now - b.lastSeenMs > AppConfig.discoveryStale.inMilliseconds);
      notifyListeners();
    });
    notifyListeners();
  }

  void stopDiscovery() {
    _scanner?.stop();
    _scanner = null;
    _pruneTimer?.cancel();
    _pruneTimer = null;
    discovered.clear();
    notifyListeners();
  }

  // ================= 心跳（客户端） =================
  void startClientHeartbeat() {
    _heartbeat?.cancel();
    _watchdog?.cancel();
    _heartbeat = Timer.periodic(AppConfig.heartbeatInterval, (_) {
      if (inRoom) client?.heartbeat();
    });
    // 看门狗：超过 2 个心跳周期无 ack → 视为房主失联，触发重连。
    // 仅在已加入房间时生效；未加入（join 失败）时不自动重连，避免错误循环刷屏。
    _watchdog = Timer.periodic(const Duration(seconds: 2), (_) {
      final c = client;
      if (c == null || role != AppRole.client || !inRoom) return;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - _lastAckMs >
          AppConfig.heartbeatTimeout.inMilliseconds * 2 + 1000) {
        c.markHostLost();
        if (pauseReason != 'host_lost') {
          pauseReason = 'host_lost';
          notifyListeners();
          _scheduleReconnect();
        }
      }
    });
  }

  // ================= 游戏动作透传 =================
  void act(String kind, [Map<String, Object?> payload = const {}]) {
    active?.sendAction(kind, payload);
  }

  void ready(bool b) => act('ready', {'ready': b});
  void startGame() => act('start');
  void resumeGame() => act('resume');
  void rematch() => act('rematch');
  void backToLobby() => act('back_to_lobby');
  void setGame(String g) => act('set_game', {'game_id': g});
  void setRoomName(String n) => act('set_room_name', {'name': n});

  @override
  void dispose() {
    _heartbeat?.cancel();
    _watchdog?.cancel();
    _timeout?.cancel();
    _reconnect?.cancel();
    _pruneTimer?.cancel();
    _beacon?.stop();
    _scanner?.stop();
    hostIO?.stop();
    clientIO?.close();
    sfx.dispose();
    super.dispose();
  }
}
