/// 应用编排：房主/客户端会话、发现、传输、心跳/超时、快照、重连、错误文案。
/// UI 只读 store 派生状态并调用方法；全部网络/会话逻辑集中于此（architecture §6）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../debug/debug_api.dart';
import '../net/assets_loader.dart';
import '../net/discovery.dart';
import '../net/snapshot_store.dart';
import '../net/ws_client.dart';
import '../net/ws_host.dart';
import '../sfx/sfx.dart';
import 'event_feed.dart';
import 'scene_deck.dart';
import 'match_history.dart';
import 'snapshot_patch.dart';
import 'package:rules_core/rules_core.dart';
import 'package:session_core/session_core.dart';

enum AppRole { none, host, client }

/// 恢复流程阶段（UI 据此显示等待页/探测页/失败页）。
enum ResumePhase { idle, probing, restoring, waitingPlayers, failed, timedOut }

/// 恢复失败原因（对应设计稿的区分文案）。
enum ResumeFailure { notFound, hostNotLoaded, invalidArchive, versionIncompatible, portUnavailable, hostLost, unknown }

extension ResumeFailureText on ResumeFailure {
  String get message => switch (this) {
        ResumeFailure.notFound => '未检测到主机玩家',
        ResumeFailure.hostNotLoaded => '主机尚未载入该对局',
        ResumeFailure.invalidArchive => '对局档案已失效',
        ResumeFailure.versionIncompatible => '版本不兼容，无法恢复该对局',
        ResumeFailure.portUnavailable => '无法启动对局服务（端口被占用）',
        ResumeFailure.hostLost => '与主机的连接中断',
        ResumeFailure.unknown => '无法恢复上局',
      };
}

class AppStore extends ChangeNotifier {
  AppStore(this._prefs) {
    sfx.muted = muted;
    sfx.volume = (_prefs.getDouble('soundLevel') ?? .45).clamp(0.0,1.0);
    sfx.musicVolume = (_prefs.getDouble('musicLevel') ?? .2).clamp(0.0,1.0);
    sfx.haptics = _prefs.getBool('haptics') ?? true;
  }

  final SharedPreferences _prefs;
  final Sfx sfx = Sfx();
  final homePictures = SceneDeck(5);
  final _gamePictures = {'M': SceneDeck(3), 'S': SceneDeck(3)};
  final _pictures = <String, int>{};

  String gamePicture(String group) {
    final match = lobby?['match_id'] ?? lobby?['room_id'] ?? 'preview';
    final key = '$group/$match';
    final current = _pictures.putIfAbsent(key, () {
      final saved = _prefs.getStringList('matchPictures') ?? [];
      final marker = '$key=';
      for (final entry in saved) {
        if (entry.startsWith(marker)) {
          final id = int.tryParse(entry.substring(marker.length));
          if (id != null && id >= 1 && id <= 3) return id;
        }
      }
      final next = _gamePictures[group]!.draw();
      if (match != 'preview') {
        unawaited(_prefs.setStringList('matchPictures',
            ['$marker$next', ...saved.take(63)]));
      }
      return next;
    });
    return 'assets/compact/$group$current.webp';
  }

  // ---- 资源 / 设置 ----
  GameAssets? assets;
  bool loading = true;
  String? loadError;
  late String nick = _prefs.getString('nick') ?? '玩家${DateTime.now().millisecondsSinceEpoch % 1000}';
  late bool muted = _prefs.getBool('muted') ?? false;
  late String avatarId = _prefs.getString('avatar_id') ?? kDefaultAvatarId;
  late String colorId = _prefs.getString('color_id') ?? kDefaultColorId;

  // ---- 对局反馈（由引擎事件翻译，供日志条/提示/音效使用） ----
  final List<EventFeedEntry> eventFeed = [];
  List<Map<String, Object?>> latestGameEvents = const [];
  int feedTick = 0;
  String? _feedMatchKey;

  // ---- 稳定身份 / 历史档案 ----
  String uid = '';
  MatchHistoryStore? history;
  MatchRecord? homeResumeRecord; // 首页“继续上局”最新一条可继续记录

  // ---- 恢复流程 ----
  ResumePhase resumePhase = ResumePhase.idle;
  MatchRecord? activeResume;
  ResumeFailure? resumeFailure;
  int resumeSecondsLeft = 0;
  String? resumeNotice;
  int resumeSuccessTick = 0;
  @visibleForTesting
  int resumeWaitSeconds = AppConfig.resumeWaitSeconds;
  Timer? _resumeTimer;
  Timer? _overlayTimer;
  Timer? _probeTimer;
  Timer? _noticeTimer;
  int _resumeOp = 0;
  int _historySeq = 0;
  bool _resumeAutoSent = false;
  String? _resumeSawLobbyHintId;
  bool _disposed = false;

  // ---- 调试接口（仅 debug 构建；只读写主机历史快照） ----
  DebugApiServer? _debugApi;
  int? debugApiPort;
  bool _debugApiStarting = false;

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
    var u = prefs.getString('uid');
    if (u == null || u.isEmpty) {
      u = 'u_${DateTime.now().microsecondsSinceEpoch}_${_randomHex(8)}';
      await prefs.setString('uid', u);
    }
    s.uid = u;
    try {
      final h = await MatchHistoryStore.open();
      h.onChanged = s._onHistoryChanged;
      s.history = h;
    } catch (e) {
      debugPrint('历史档案加载失败：$e');
    }
    await s._loadAssets();
    unawaited(s._refreshHistoryState());
    // 调试接口跟随 App 启动，首页即可修改上局历史快照，无需先进入房间。
    s._startDebugApi();
    return s;
  }

  static String _randomHex(int bytes) {
    final r = Random.secure();
    return List.generate(bytes, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  void _onHistoryChanged() {
    if (_disposed) return;
    unawaited(_refreshHistoryState());
    notifyListeners();
  }

  /// 重新计算首页“继续上局”入口与大厅“上局未完成”摘要。
  /// 主机摘要只基于本机权威快照计算，并随 lobby 广播给客机。
  Future<void> _refreshHistoryState() async {
    final h = history;
    final seq = ++_historySeq;
    if (h == null) return;
    final currentRoom = role == AppRole.host ? host?.room : null;
    final inLobby = currentRoom != null && currentRoom.state == RoomState.lobby;
    final interrupted = h.records.where((r) => r.isInterrupted).toList()
      ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    MatchRecord? latestHome;
    final List<MatchRecord> adoptable = [];
    for (final rec in interrupted) {
      if (seq != _historySeq || _disposed) return;
      Map<String, Object?>? snap;
      bool valid = false;
      if (rec.isHost) {
        snap = await h.readHostSnapshot(rec.id);
        valid = snap != null &&
            (snap['schema_ver'] as num?)?.toInt() == AppConfig.snapshotSchemaVersion &&
            snap['room'] is Map &&
            snap['session'] is Map;
      } else {
        valid = (rec.hostAddress ?? '').isNotEmpty && rec.port != null && (rec.joinToken ?? '').isNotEmpty;
      }
      if (!valid) continue;
      latestHome ??= rec;
      if (inLobby && rec.isHost && rec.gameId == currentRoom.gameId && snap != null) {
        if (host?.canAdoptSavedMatch(snapshot: snap, current: currentRoom) ?? false) {
          adoptable.add(rec);
        }
      }
    }
    if (seq != _historySeq || _disposed) return;
    if (homeResumeRecord?.id != latestHome?.id) {
      homeResumeRecord = latestHome;
    }
    if (inLobby) {
      Map<String, Object?>? hint;
      if (adoptable.isNotEmpty) {
        final rec = adoptable.first;
        hint = {
          'match_id': rec.id,
          'game_id': rec.gameId,
          'player_count': rec.players.length,
          'updated_at_ms': rec.updatedAtMs,
          'available': adoptable.length,
        };
      }
      final currentHint = host?.room?.resumeHint;
      if (jsonEncode(currentHint) != jsonEncode(hint)) {
        host?.setResumeHint(hint);
      }
    }
    notifyListeners();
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

  /// 规则数据加载失败后重试。
  Future<void> retryLoad() async {
    loading = true;
    loadError = null;
    notifyListeners();
    await _loadAssets();
  }

  // ---- 设置 ----
  Future<void> setNick(String n) async {
    await setProfile(nick: n);
  }

  /// 保存玩家档案：昵称、头像、配色。身份 uid 不变，仅展示信息变化。
  Future<void> setProfile({String? nick, String? avatarId, String? colorId}) async {
    if (nick != null) {
      final v = nick.trim().isEmpty ? this.nick : nick.trim();
      this.nick = v.length > AppConfig.nicknameMaxChars ? v.substring(0, AppConfig.nicknameMaxChars) : v;
    }
    if (avatarId != null && avatarId.trim().isNotEmpty) this.avatarId = avatarId.trim();
    if (colorId != null && colorId.trim().isNotEmpty) this.colorId = colorId.trim();
    await _prefs.setString('nick', this.nick);
    await _prefs.setString('avatar_id', this.avatarId);
    await _prefs.setString('color_id', this.colorId);
    if (inRoom) {
      active?.sendAction('set_profile', {
        'nick': this.nick,
        'avatar_id': this.avatarId,
        'color_id': this.colorId,
      });
    }
    notifyListeners();
  }

  late bool reduceMotion = _prefs.getBool('reduceMotion') ?? false;

  void setAudio({double? music, double? sound, bool? haptic, bool? reduce}) {
    if (music != null) {
      sfx.musicVolume = music.clamp(0.0, 1.0);
      unawaited(_prefs.setDouble('musicLevel', sfx.musicVolume));
    }
    if (sound != null) {
      sfx.volume = sound.clamp(0.0, 1.0);
      unawaited(_prefs.setDouble('soundLevel', sfx.volume));
    }
    if (haptic != null) {
      sfx.haptics = haptic;
      unawaited(_prefs.setBool('haptics', haptic));
    }
    if (reduce != null) {
      reduceMotion = reduce;
      unawaited(_prefs.setBool('reduceMotion', reduce));
    }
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
      io.onPersist = (snap) {
        unawaited(history?.applyHostSnapshot(snap));
      };
      hostClient = ClientSession(
          LocalClientIO((env) => h.onMessage('host', env), io.nowMs),
          connId: 'host');
      _wireClient(hostClient!, local: true);
      final port = await io.start(AppConfig.wsBasePort);
      h.createRoom(
          hostNick: nick,
          gameId: gameId,
          wsPort: port,
          connId: 'host',
          hostUid: uid,
          hostAvatarId: avatarId,
          hostColorId: colorId);
      hostClient!.playerId = h.room!.host.playerId;
      hostClient!.joinToken = h.room!.host.joinToken;
      hostClient!.gameId = gameId;
      hostClient!.lobby = h.room!.lobbyJson();
      _startBeacon();
      _startHeartbeatHost();
      _startDebugApi();
      unawaited(_refreshHistoryState());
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
        gameId: r.contentId,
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
    final c = ClientSession(io)..uid = uid;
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
        c.join(nick, avatarId: avatarId, colorId: colorId);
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
          c.join(nick, avatarId: avatarId, colorId: colorId);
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
      // 恢复探测/载入期间的主机应答：区分“未载入该对局/版本不符”，不要走普通重新加入。
      if (!local &&
          activeResume != null &&
          resumePhase != ResumePhase.idle &&
          resumePhase != ResumePhase.failed &&
          resumePhase != ResumePhase.timedOut) {
        if (code == ErrCode.badToken || code == ErrCode.roomClosed) {
          unawaited(_failResume(_resumeOp, activeResume!, ResumeFailure.hostNotLoaded));
          return;
        }
        if (code == ErrCode.version) {
          unawaited(_failResume(_resumeOp, activeResume!, ResumeFailure.versionIncompatible));
          return;
        }
      }
      if (local) {
        // 主机等待页自动“继续”失败（例如最后一人刚好又掉线）：回到等待态继续等。
        if (resumePhase == ResumePhase.restoring && host?.room?.state == RoomState.paused) {
          resumePhase = ResumePhase.waitingPlayers;
          _resumeAutoSent = false;
          notifyListeners();
        }
        toast(msg);
        return;
      }
      // 旧凭证失效（房主重建了房间）：清掉失效 token 并重新加入一次（再入保护）。
      if (code == ErrCode.badToken) {
        if (c.joinToken != null && !_badTokenRecovering) {
          _badTokenRecovering = true;
          c.joinToken = null;
          _clearJoinToken();
          c.join(nick, avatarId: avatarId, colorId: colorId);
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
        unawaited(_recordGuestLobby(c));
      }
      if (!local) {
        final lb = c.lobby;
        final stNow = (lb?['state'] as String?) ?? '';
        // 主机取消等待并回到大厅：客机结束等待/超时浮层，历史记录保留。
        if (activeResume != null &&
            stNow == 'lobby' &&
            (resumePhase == ResumePhase.waitingPlayers || resumePhase == ResumePhase.timedOut)) {
          _finishResume(showBanner: false);
        }
        if (lb != null) {
          final st = (lb['state'] as String?) ?? '';
          final mid = (lb['match_id'] as String?) ?? '';
          final hint = lb['resume'];
          if (st == 'lobby') {
            if (hint is Map && mid.isNotEmpty) {
              _resumeSawLobbyHintId = mid;
            } else {
              _resumeSawLobbyHintId = null;
            }
          } else if (st == 'dissolved') {
            _resumeSawLobbyHintId = null;
          }
        }
        // 客机探测/等待期间收到 paused 大厅：主机已载入，进入等待页。
        if (activeResume != null && resumePhase == ResumePhase.probing) {
          final st = (c.lobby?['state'] as String?) ?? '';
          if (st == 'paused') {
            _probeTimer?.cancel();
            _probeTimer = null;
            resumePhase = ResumePhase.waitingPlayers;
            resumeSecondsLeft = 0;
          }
        }
      } else {
        final r = host?.room;
        if (activeResume != null && resumePhase == ResumePhase.timedOut && r?.state == RoomState.lobby) {
          _finishResume(showBanner: false);
        }
        if (r != null) {
          if (r.state == RoomState.lobby) unawaited(_refreshHistoryState());
          // 客机重新加入后大厅可能直接进入 paused + allOnline，此时也要自动继续。
          _maybeAutoResumeHost();
        }
      }
      notifyListeners();
    };
    c.onState = () {
      _consumeEvents(c);
      if (!local) {
        final lb = c.lobby;
        final st = (lb?['state'] as String?) ?? '';
        final mid = (lb?['match_id'] as String?) ?? '';
        unawaited(_recordGuestLobby(c));
        if (activeResume != null &&
            resumePhase == ResumePhase.probing &&
            st == 'playing' &&
            c.state != null) {
          // 主机没有暂停（玩家掉线瞬间重连）：全量快照就是最新状态，短暂提示后进入对局。
          _finishAfterOverlay();
        } else if (activeResume == null &&
            resumePhase == ResumePhase.idle &&
            st == 'playing' &&
            mid.isNotEmpty &&
            _resumeSawLobbyHintId == mid) {
          _resumeSawLobbyHintId = null;
          _beginLobbyAdoptOverlay(mid);
        } else if (st != 'lobby' && st != 'paused' && _resumeSawLobbyHintId != null) {
          if (mid != _resumeSawLobbyHintId) _resumeSawLobbyHintId = null;
        }
      }
      notifyListeners();
    };
    c.onPause = (reason) {
      pauseReason = reason;
      notifyListeners();
    };
    c.onResume = () {
      pauseReason = null;
      if (activeResume != null ||
          resumePhase == ResumePhase.restoring ||
          resumePhase == ResumePhase.waitingPlayers) {
        _finishAfterOverlay();
      } else {
        notifyListeners();
      }
    };
    c.onGameOver = (r) {
      gameOverResult = Map<String, Object?>.from(r);
      _consumeEvents(c);
      final mid = (c.lobby?['match_id'] as String?) ?? '';
      final h = history;
      if (mid.isNotEmpty && h != null) {
        unawaited(h.completeFromGameOver(
          matchId: mid,
          lobby: c.lobby ?? const {},
          role: local ? 'host' : 'guest',
          result: r,
          hostAddress: local ? null : _joinHost,
          port: local ? null : _joinPort,
          joinToken: local ? null : c.joinToken,
        ));
      }
      notifyListeners();
    };
    c.onDissolve = () async {
      if (activeResume != null &&
          resumePhase != ResumePhase.idle &&
          resumePhase != ResumePhase.failed &&
          resumePhase != ResumePhase.timedOut) {
        await _failResume(_resumeOp, activeResume!, ResumeFailure.hostLost);
        return;
      }
      toast('房间已解散');
      await leaveRoom();
    };
  }

  /// 消费客户端事件队列：翻译成玩家可读日志并触发音效。
  /// 事件在 ClientSession 的 state 更新时入队，所以每场比赛的事件只在这里取走一次。
  void _consumeEvents(ClientSession c) {
    final mid = (c.lobby?['match_id'] as String?) ?? '';
    if (_feedMatchKey != mid) {
      _feedMatchKey = mid;
      eventFeed.clear();
      latestGameEvents = const [];
      feedTick++;
    }
    final events = c.takeEvents();
    if (events.isEmpty) return;
    latestGameEvents = events;
    final entries = translateGameEvents(events: events, players: players, assets: assets);
    feedTick++;
    if (entries.isEmpty) return;
    eventFeed.addAll(entries);
    if (eventFeed.length > 80) eventFeed.removeRange(0, eventFeed.length - 80);
    // A resolved action can emit many events. Play just its strongest cue.
    final sounds = entries.map((e) => e.sound).whereType<SfxKind>().toSet();
    for (final cue in const [SfxKind.win, SfxKind.dice, SfxKind.error,
        SfxKind.card, SfxKind.join, SfxKind.tap]) {
      if (sounds.contains(cue)) {
        unawaited(sfx.play(cue));
        break;
      }
    }
  }

  String? _guestRecordedKey;

  Future<void> _recordGuestLobby(ClientSession c) async {
    final h = history;
    final lb = c.lobby;
    if (h == null || lb == null || c.joinToken == null || _joinHost == null || _joinPort <= 0) return;
    final mid = (lb['match_id'] as String?) ?? '';
    if (mid.isEmpty) return;
    final st = (lb['state'] as String?) ?? '';
    if (st != 'playing' && st != 'paused' && st != 'over') return;
    final key = '$mid|$st|${c.joinToken}';
    if (key == _guestRecordedKey) return;
    _guestRecordedKey = key;
    try {
      await h.upsertGuest(
        matchId: mid,
        lobby: lb,
        hostAddress: _joinHost!,
        port: _joinPort,
        joinToken: c.joinToken!,
        progress: st == 'paused'
            ? '对局暂停中'
            : (st == 'playing' ? '对局进行中' : null),
      );
    } catch (e) {
      debugPrint('记录客机恢复指针失败：$e');
    }
  }

  // ================= 历史 / 恢复 / 大厅续局 =================

  /// 大厅续局卡对应的历史记录（仅 lobby 且主机广播了可用摘要时）。
  MatchRecord? get lobbyResumeRecord {
    if (!inRoom || roomState != 'lobby') return null;
    final hint = lobby?['resume'];
    if (hint is! Map) return null;
    final id = hint['match_id'] as String? ?? '';
    if (id.isEmpty) return null;
    return history?.byId(id);
  }

  /// 同一大厅里除当前展示卡外，还有多少条中断记录符合原班续局条件。
  int get lobbyResumeMoreCount {
    if (!inRoom || roomState != 'lobby') return 0;
    final hint = lobby?['resume'];
    if (hint is! Map) return 0;
    final n = (hint['available'] as num?)?.toInt() ?? 0;
    return n > 1 ? n - 1 : 0;
  }

  /// 从历史记录发起恢复（首页“继续上局”/战绩页“继续上局”）。
  Future<void> resumeFromRecord(MatchRecord rec) async {
    if (!rec.isInterrupted) {
      toast('该对局已结束，无法继续');
      return;
    }
    if (resumePhase != ResumePhase.idle &&
        resumePhase != ResumePhase.failed &&
        resumePhase != ResumePhase.timedOut) {
      return;
    }
    // 房主正与客机在大厅：按设计“大厅原班续局”直接采纳，不重启/不重连。
    if (role == AppRole.host && inRoom) {
      if (roomState == 'lobby') {
        await adoptLobbyMatch(rec.id);
        return;
      }
      toast('请先离开当前房间');
      return;
    }
    if (role != AppRole.none) {
      toast('请先离开当前房间');
      return;
    }
    await leaveRoom(silent: true);
    if (_disposed) return;
    final op = ++_resumeOp;
    resumeFailure = null;
    resumeNotice = null;
    activeResume = rec;
    if (rec.isHost) {
      await _startHostResume(rec, op);
    } else {
      await _startGuestResume(rec, op);
    }
  }

  Future<void> _startHostResume(MatchRecord rec, int op) async {
    role = AppRole.host;
    activeResume = rec;
    resumePhase = ResumePhase.restoring;
    resumeFailure = null;
    resumeSecondsLeft = 0;
    connecting = true;
    notifyListeners();

    Map<String, Object?>? snap;
    try {
      snap = await history?.readHostSnapshot(rec.id);
    } catch (_) {
      snap = null;
    }
    if (_disposed || op != _resumeOp) return;
    if (snap == null) {
      await _failResume(op, rec, ResumeFailure.invalidArchive);
      return;
    }
    final ver = (snap['schema_ver'] as num?)?.toInt();
    if (ver == null) {
      await _failResume(op, rec, ResumeFailure.invalidArchive);
      return;
    }
    if (ver != AppConfig.snapshotSchemaVersion) {
      await _failResume(op, rec, ResumeFailure.versionIncompatible);
      return;
    }
    final assets0 = assets;
    if (assets0 == null) {
      await _failResume(op, rec, ResumeFailure.invalidArchive);
      return;
    }
    final io = WsHostIO(_snapshots);
    hostIO = io;
    final h = HostSession(io, assets0);
    host = h;
    bool restored = false;
    try {
      restored = h.restore(snap);
    } catch (_) {
      restored = false;
    }
    if (_disposed || op != _resumeOp) return;
    if (!restored || h.room == null) {
      await _failResume(op, rec, ResumeFailure.invalidArchive);
      return;
    }
    final r = h.room!;
    if (r.matchId != rec.id || r.gameId != rec.gameId) {
      await _failResume(op, rec, ResumeFailure.invalidArchive);
      return;
    }
    io.onMessage = (connId, env) => h.onMessage(connId, env);
    io.onDisconnect = (connId) =>
        h.onMessage(connId, const Envelope(type: 'leave'));
    io.localHandler = (env) => hostClient?.onMessage(env);
    io.onPersist = (s) {
      unawaited(history?.applyHostSnapshot(s));
    };
    hostClient = ClientSession(
        LocalClientIO((env) => h.onMessage('host', env), io.nowMs),
        connId: 'host');
    hostClient!.playerId = r.hostPlayerId;
    hostClient!.joinToken = r.host.joinToken;
    hostClient!.gameId = r.gameId;
    _wireClient(hostClient!, local: true);

    try {
      await io.start(AppConfig.wsBasePort, retries: 1);
    } catch (_) {
      if (_disposed || op != _resumeOp) return;
      await _failResume(op, rec, ResumeFailure.portUnavailable);
      return;
    }
    if (_disposed || op != _resumeOp) return;
    h.reattachHost(connId: 'host');
    if (hostClient!.lobby == null) hostClient!.lobby = r.lobbyJson();
    hostClient!.gameId = r.gameId;
    _startBeacon();
    _startHeartbeatHost();
    _startDebugApi();
    connecting = false;
    _resumeAutoSent = false;
    _startWaitCountdown(op);
    notifyListeners();
    _maybeAutoResumeHost();
  }

  Future<void> _startGuestResume(MatchRecord rec, int op) async {
    final hostAddr = rec.hostAddress ?? '';
    final port = rec.port;
    final token = rec.joinToken ?? '';
    if (hostAddr.isEmpty || port == null || port <= 0 || token.isEmpty) {
      await _failResume(op, rec, ResumeFailure.invalidArchive);
      return;
    }
    role = AppRole.client;
    activeResume = rec;
    resumePhase = ResumePhase.probing;
    resumeFailure = null;
    resumeSecondsLeft = 0;
    connecting = true;
    _joinHost = hostAddr;
    _joinPort = port;
    notifyListeners();

    final io = WsClientIO();
    clientIO = io;
    final c = ClientSession(io)..uid = uid;
    client = c;
    io.onMessage = (env) {
      if (env.type == SMsg.heartbeatAck) {
        _lastAckMs = DateTime.now().millisecondsSinceEpoch;
      }
      c.onMessage(env);
    };
    io.onDisconnect = () {
      if (role != AppRole.client) return;
      if (activeResume != null &&
          resumePhase != ResumePhase.idle &&
          resumePhase != ResumePhase.failed &&
          resumePhase != ResumePhase.timedOut) {
        unawaited(_failResume(op, rec, ResumeFailure.hostLost));
        return;
      }
      _onClientDisconnect();
    };
    _wireClient(c, local: false);
    try {
      await io.connect(hostAddr, port, timeout: AppConfig.resumeProbeTimeout);
    } catch (e) {
      if (_disposed || op != _resumeOp) return;
      final msg = e.toString();
      final versionIssue = msg.contains('version') || msg.contains('版本');
      await _failResume(
          op, rec, versionIssue ? ResumeFailure.versionIncompatible : ResumeFailure.notFound);
      return;
    }
    if (_disposed || op != _resumeOp) return;
    c.joinToken = token;
    _lastAckMs = DateTime.now().millisecondsSinceEpoch;
    startClientHeartbeat();
    c.rejoin();
    connecting = false;
    notifyListeners();
    _probeTimer?.cancel();
    _probeTimer = Timer(AppConfig.resumeProbeTimeout, () {
      if (_disposed || op != _resumeOp) return;
      if (resumePhase == ResumePhase.probing) {
        unawaited(_failResume(op, rec, ResumeFailure.hostNotLoaded));
      }
    });
  }

  void _startWaitCountdown(int op) {
    _resumeTimer?.cancel();
    resumePhase = ResumePhase.waitingPlayers;
    resumeSecondsLeft = resumeWaitSeconds;
    _resumeTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_disposed || op != _resumeOp || resumePhase != ResumePhase.waitingPlayers) {
        t.cancel();
        return;
      }
      resumeSecondsLeft--;
      if (resumeSecondsLeft <= 0) {
        resumeSecondsLeft = 0;
        t.cancel();
        _resumeTimer = null;
        resumePhase = ResumePhase.timedOut;
      }
      notifyListeners();
    });
  }

  void _maybeAutoResumeHost() {
    if (_disposed || resumePhase != ResumePhase.waitingPlayers || _resumeAutoSent) return;
    final r = host?.room;
    if (r == null || r.state != RoomState.paused || !r.allOnline) return;
    _resumeAutoSent = true;
    final op = _resumeOp;
    Timer(const Duration(milliseconds: 250), () {
      if (_disposed || op != _resumeOp || resumePhase != ResumePhase.waitingPlayers) {
        return;
      }
      final rr = host?.room;
      if (rr == null || rr.state != RoomState.paused || !rr.allOnline) {
        _resumeAutoSent = false;
        return;
      }
      _resumeAutoSent = true;
      resumePhase = ResumePhase.restoring;
      resumeFailure = null;
      notifyListeners();
      active?.sendAction('resume');
    });
  }

  void _finishAfterOverlay() {
    _resumeTimer?.cancel();
    _resumeTimer = null;
    _probeTimer?.cancel();
    _probeTimer = null;
    _overlayTimer?.cancel();
    if (resumePhase != ResumePhase.restoring) {
      resumePhase = ResumePhase.restoring;
      notifyListeners();
    }
    final op = _resumeOp;
    _overlayTimer = Timer(const Duration(milliseconds: 650), () {
      if (_disposed || op != _resumeOp) return;
      if (resumePhase == ResumePhase.restoring) _finishResume();
    });
  }

  void _finishResume({bool showBanner = true}) {
    _resumeTimer?.cancel();
    _resumeTimer = null;
    _overlayTimer?.cancel();
    _overlayTimer = null;
    _probeTimer?.cancel();
    _probeTimer = null;
    activeResume = null;
    resumeFailure = null;
    resumeSecondsLeft = 0;
    resumePhase = ResumePhase.idle;
    _resumeAutoSent = false;
    _resumeSawLobbyHintId = null;
    if (showBanner) {
      resumeNotice = '已恢复上局';
      resumeSuccessTick++;
      _noticeTimer?.cancel();
      _noticeTimer = Timer(const Duration(seconds: 2), () {
        if (_disposed) return;
        resumeNotice = null;
        notifyListeners();
      });
    }
    unawaited(_refreshHistoryState());
    notifyListeners();
  }

  void _beginLobbyAdoptOverlay(String mid) {
    if (activeResume != null || resumePhase != ResumePhase.idle) return;
    activeResume = history?.byId(mid);
    resumeFailure = null;
    _resumeAutoSent = false;
    _finishAfterOverlay();
  }

  Future<void> _failResume(int op, MatchRecord rec, ResumeFailure failure) async {
    if (_disposed || op != _resumeOp) return;
    _resumeTimer?.cancel();
    _resumeTimer = null;
    _overlayTimer?.cancel();
    _overlayTimer = null;
    _probeTimer?.cancel();
    _probeTimer = null;
    _stopSessionForResumeFailure();
    activeResume = rec;
    resumePhase = ResumePhase.failed;
    resumeFailure = failure;
    resumeSecondsLeft = 0;
    _resumeAutoSent = false;
    connecting = false;
    notifyListeners();
  }

  void _stopSessionForResumeFailure() {
    _heartbeat?.cancel();
    _heartbeat = null;
    _watchdog?.cancel();
    _watchdog = null;
    _timeout?.cancel();
    _timeout = null;
    _reconnect?.cancel();
    _reconnect = null;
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
    connecting = false;
    gameOverResult = null;
    _guestRecordedKey = null;
  }

  /// 失败页“重试”：沿用同一份历史记录（主机重读本机档案 / 客机重新探测）。
  Future<void> retryResume() async {
    final rec = activeResume;
    if (rec == null || resumePhase != ResumePhase.failed) return;
    resumePhase = ResumePhase.idle;
    activeResume = null;
    resumeFailure = null;
    await resumeFromRecord(rec);
  }

  /// 失败页“返回”：关闭失败提示，保留历史记录。
  void dismissResumeFailure() {
    if (resumePhase != ResumePhase.failed) return;
    resumePhase = ResumePhase.idle;
    activeResume = null;
    resumeFailure = null;
    notifyListeners();
  }

  /// 主机等待页：倒计时耗尽后“再等 60 秒”。
  void waitAgain() {
    if (role != AppRole.host || resumePhase != ResumePhase.timedOut) return;
    _resumeAutoSent = false;
    _resumeOp++;
    _startWaitCountdown(_resumeOp);
    notifyListeners();
    _maybeAutoResumeHost();
  }

  /// 等待页“返回大厅/返回”：结束这次等待（或客机等待），历史记录保留。
  Future<void> cancelWaiting() async {
    if (resumePhase != ResumePhase.waitingPlayers &&
        resumePhase != ResumePhase.timedOut &&
        resumePhase != ResumePhase.probing) {
      return;
    }
    _resumeOp++;
    final hostInRoom = role == AppRole.host && inRoom;
    _resumeTimer?.cancel();
    _resumeTimer = null;
    _overlayTimer?.cancel();
    _overlayTimer = null;
    _probeTimer?.cancel();
    _probeTimer = null;
    activeResume = null;
    resumeFailure = null;
    resumeSecondsLeft = 0;
    resumePhase = ResumePhase.idle;
    _resumeAutoSent = false;
    _resumeSawLobbyHintId = null;
    if (hostInRoom) {
      // 主机等待页返回/超时取消：按设计释放服务器与房间，返回首页；历史记录保留。
      await leaveRoom();
      return;
    }
    _stopSessionForResumeFailure();
    notifyListeners();
  }

  /// 大厅原班续局（房主）：从当前大厅直接采纳旧快照，不重连、不重启服务器。
  Future<void> adoptLobbyMatch(String matchId) async {
    if (role != AppRole.host || host == null || host?.room?.state != RoomState.lobby) {
      toast('只有房主可以在大厅继续上局');
      return;
    }
    if (resumePhase != ResumePhase.idle) return;
    final h = history;
    final rec = h?.byId(matchId);
    if (h == null || rec == null || !rec.isHost || !rec.isInterrupted) {
      toast('无法恢复上局');
      return;
    }
    final snap = await h.readHostSnapshot(rec.id);
    if (_disposed) return;
    if (snap == null || !host!.canAdoptSavedMatch(snapshot: snap, current: host!.room!)) {
      toast('无法恢复上局');
      return;
    }
    activeResume = rec;
    resumeFailure = null;
    resumePhase = ResumePhase.restoring;
    _resumeAutoSent = false;
    notifyListeners();
    final ok = host!.adoptSavedMatch(snap);
    if (!ok) {
      activeResume = null;
      resumePhase = ResumePhase.idle;
      toast('无法恢复上局');
      notifyListeners();
      return;
    }
    final op = _resumeOp;
    _overlayTimer?.cancel();
    _overlayTimer = Timer(const Duration(milliseconds: 650), () {
      if (_disposed || op != _resumeOp) return;
      if (resumePhase == ResumePhase.restoring) _finishResume();
    });
  }

  // ---- 调试接口（仅 debug、仅房主、127.0.0.1） ----
  bool get _debugApiAllowed => kDebugMode && !Platform.environment.containsKey('FLUTTER_TEST');

  void _startDebugApi() {
    if (!_debugApiAllowed || _debugApi != null || _debugApiStarting) return;
    _debugApiStarting = true;
    unawaited(DebugApiServer.start(
      basePort: AppConfig.debugApiPort,
      retries: AppConfig.debugApiPortRetries,
      onList: _debugListMatches,
      onGetSnapshot: _debugGetSnapshot,
      onPatchSnapshot: _debugPatchSnapshot,
    ).then((s) {
      _debugApiStarting = false;
      if (_disposed) {
        unawaited(s.close());
        return;
      }
      _debugApi = s;
      debugApiPort = s.port;
      notifyListeners();
    }).catchError((e) {
      _debugApiStarting = false;
      debugPrint('调试接口未启动：$e');
    }));
  }

  Future<void> _stopDebugApi() async {
    final s = _debugApi;
    _debugApi = null;
    debugApiPort = null;
    if (s != null) {
      try {
        await s.close();
      } catch (_) {}
    }
  }

  MatchRecord _debugResolveHostRecord(String? matchId) {
    final h = history;
    if (h == null) throw const DebugApiException(503, '历史档案不可用');
    if (matchId != null) {
      final rec = h.byId(matchId);
      if (rec == null || !rec.isHost) {
        throw const DebugApiException(404, '未找到该主机历史记录');
      }
      if (!rec.isInterrupted) {
        throw const DebugApiException(409, '该对局已结束，没有可修改的快照');
      }
      return rec;
    }
    final list = h.records.where((r) => r.isHost && r.isInterrupted).toList()
      ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    if (list.isEmpty) throw const DebugApiException(404, '没有可继续的主机中断对局');
    return list.first;
  }

  Future<List<Map<String, Object?>>> _debugListMatches() async {
    final h = history;
    if (h == null) return const [];
    final activeMid = host?.room?.matchId ?? '';
    return [
      for (final r in h.records.where((r) => r.isHost))
        {
          'match_id': r.id,
          'game_id': r.gameId,
          'status': r.status,
          'progress_label': r.progressLabel,
          'updated_at_ms': r.updatedAtMs,
          'player_count': r.players.length,
          'has_snapshot': r.isInterrupted,
          'is_active': activeMid.isNotEmpty && activeMid == r.id,
        }
    ];
  }

  Future<Map<String, Object?>> _debugGetSnapshot(String? matchId) async {
    final rec = _debugResolveHostRecord(matchId);
    final snap = await history!.readHostSnapshot(rec.id);
    if (snap == null) throw const DebugApiException(404, '该记录的快照文件不存在');
    return snap;
  }

  Future<Map<String, Object?>> _debugPatchSnapshot(
      String? matchId, Map<String, Object?> patch) async {
    final h = history;
    if (h == null) throw const DebugApiException(503, '历史档案不可用');
    final rec = _debugResolveHostRecord(matchId);
    final snap = await h.readHostSnapshot(rec.id);
    if (snap == null) throw const DebugApiException(404, '该记录的快照文件不存在');
    final patched = applySnapshotPatch(snap, patch);
    if ((patched['schema_ver'] as num?)?.toInt() != AppConfig.snapshotSchemaVersion) {
      throw const DebugApiException(400, 'schema_ver 与当前快照版本不一致');
    }
    final roomRaw = patched['room'];
    if (roomRaw is! Map) throw const DebugApiException(400, 'room 必须是对象');
    final sessRaw = patched['session'];
    if (sessRaw is! Map) throw const DebugApiException(400, 'session 必须是对象');
    if (sessRaw['game_id'] != rec.gameId) {
      throw const DebugApiException(400, 'session.game_id 与记录不一致');
    }
    final stRaw = sessRaw['state'];
    if (stRaw is! Map) throw const DebugApiException(400, 'session.state 必须是对象');
    final stateMap = stRaw.cast<String, Object?>();
    Room room;
    try {
      room = Room.fromJson(roomRaw.cast<String, Object?>());
      if (room.matchId != rec.id) {
        throw const DebugApiException(400, 'room.match_id 与记录不一致');
      }
      if (room.gameId != rec.gameId) {
        throw const DebugApiException(400, 'room.game_id 与记录不一致');
      }
      if (rec.gameId == 'magical_athlete') {
        MaSessionState.fromJson(stateMap);
      } else {
        SdSessionState.fromJson(stateMap);
      }
    } on DebugApiException {
      rethrow;
    } catch (e) {
      throw DebugApiException(400, '快照结构无法解析：$e');
    }
    final players = [
      for (final p in room.players)
        HistoryPlayer(name: p.nickname, uid: p.uid, seat: p.seat, isHost: p.isHost),
    ];
    final label = MatchHistoryStore.progressLabel(rec.gameId, stateMap);
    await h.replaceHostSnapshot(
      matchId: rec.id,
      snapshot: patched,
      players: players,
      progressLabel: label,
    );
    return {
      'game_id': rec.gameId,
      'status': 'interrupted',
      'progress_label': label,
      'snapshot': patched,
      'note': '已写入历史档案；在战绩页点击“继续上局”载入修改后的快照。',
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
    _resumeOp++;
    _resumeTimer?.cancel();
    _resumeTimer = null;
    _overlayTimer?.cancel();
    _overlayTimer = null;
    _probeTimer?.cancel();
    _probeTimer = null;
    _noticeTimer?.cancel();
    _noticeTimer = null;
    // 调试接口是 App 级、只操作历史档案；离开房间后继续保留，方便在首页直接改上局数据。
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
    activeResume = null;
    resumePhase = ResumePhase.idle;
    resumeFailure = null;
    resumeSecondsLeft = 0;
    _resumeAutoSent = false;
    _resumeSawLobbyHintId = null;
    resumeNotice = null;
    _guestRecordedKey = null;
    eventFeed.clear();
    latestGameEvents = const [];
    _feedMatchKey = null;
    feedTick++;
    _clearJoinToken();
    if (!silent) {
      unawaited(_refreshHistoryState());
      notifyListeners();
    }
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
    _disposed = true;
    _resumeOp++;
    _heartbeat?.cancel();
    _watchdog?.cancel();
    _timeout?.cancel();
    _reconnect?.cancel();
    _pruneTimer?.cancel();
    _resumeTimer?.cancel();
    _overlayTimer?.cancel();
    _probeTimer?.cancel();
    _noticeTimer?.cancel();
    _beacon?.stop();
    _scanner?.stop();
    unawaited(_stopDebugApi());
    hostIO?.stop();
    clientIO?.close();
    history?.dispose();
    sfx.dispose();
    super.dispose();
  }
}
