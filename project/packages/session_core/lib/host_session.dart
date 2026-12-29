/// M3 主机权威会话：房间状态机 + 引擎编排 + seq 幂等 + server_seq/epoch + 暂停/恢复 + 快照。
/// 纯 Dart（无 Flutter/IO）；真实传输/持久化经 HostIO 注入。
library;

import 'package:rules_core/rules_core.dart';

import 'models.dart';
import 'protocol.dart';
import 'transport.dart';

/// 游戏静态资产（app 启动加载校验后注入）。
class GameAssets {
  final MaDefs ma;
  final SdDefs sd;
  GameAssets({required this.ma, required this.sd});
}

class HostSession {
  final HostIO io;
  final GameAssets assets;
  final int heartbeatTimeoutMs;
  final int snapshotSchemaVersion;

  Room? room;
  Object? session; // MaSessionState | SdSessionState
  MaEngine? _ma;
  SdEngine? _sd;
  final Map<String, String> _connToPlayer = {};
  final Map<String, String> _playerToConn = {};
  int _seedCounter = 0;
  int? seedOverride;
  final List<String> log = [];

  HostSession(this.io, this.assets,
      {this.heartbeatTimeoutMs = 5000, this.snapshotSchemaVersion = 1});

  MaEngine get ma => _ma ??= MaEngine(assets.ma);
  SdEngine get sd => _sd ??= SdEngine(assets.sd);

  // ---------- 建房 ----------
  String _newMatchId() => 'm${io.nowMs()}_${io.newId()}';

  Room createRoom({required String hostNick, required String gameId, required int wsPort, String? roomName, required String connId, String hostUid = '', String hostAvatarId = kDefaultAvatarId, String hostColorId = kDefaultColorId}) {
    final hostId = io.newId();
    final r = Room(
      roomId: io.newId(),
      roomName: roomName ?? '${hostNick.isEmpty ? "玩家" : hostNick}的房间',
      gameId: gameId,
      hostPlayerId: hostId,
      wsPort: wsPort,
      createdAt: io.nowMs(),
    );
    final host = Player(
      playerId: hostId,
      nickname: r.uniqueNick(hostNick),
      joinToken: io.newId(),
      seat: 0,
      isHost: true,
      uid: hostUid,
      avatarId: hostAvatarId.trim().isEmpty ? kDefaultAvatarId : hostAvatarId.trim(),
      colorId: hostColorId.trim().isEmpty ? kDefaultColorId : hostColorId.trim(),
      lastHeartbeatMs: io.nowMs(),
    );
    r.players.add(host);
    room = r;
    _bind(connId, hostId);
    return r;
  }

  void _bind(String connId, String playerId) {
    final old = _playerToConn[playerId];
    if (old != null) _connToPlayer.remove(old);
    _connToPlayer[connId] = playerId;
    _playerToConn[playerId] = connId;
  }

  void _send(String playerId, Envelope env) {
    final c = _playerToConn[playerId];
    if (c != null) io.sendTo(c, env);
  }

  void _broadcast(Envelope env, {bool offlineToo = false}) {
    final r = room;
    if (r == null) return;
    for (final p in r.players) {
      if (p.conn == Conn.offline && !offlineToo) continue;
      _send(p.playerId, env);
    }
  }

  void _err(String playerId, String code, [String? detail]) =>
      _send(playerId, Envelope(type: SMsg.error, payload: {'code': code, 'msg': ErrCode.msg(code, detail)}));

  void _lobbyBroadcast() {
    final r = room;
    if (r == null) return;
    _broadcast(Envelope(type: SMsg.lobby, payload: r.lobbyJson()));
  }

  /// 大厅实时补充信息（可恢复对局摘要）；AppStore 只在摘要变化时调用。
  void setResumeHint(Map<String, Object?>? hint) {
    final r = room;
    if (r == null) return;
    r.resumeHint = hint;
    _lobbyBroadcast();
  }

  // ---------- 入口 ----------
  void onMessage(String connId, Envelope env) {
    if (env.v != kProtocolVersion) {
      io.sendTo(connId, Envelope(type: SMsg.error, payload: {'code': ErrCode.version, 'msg': ErrCode.msg(ErrCode.version)}));
      return;
    }
    switch (env.type) {
      case CMsg.join:
        _join(connId, env.payload);
      case CMsg.rejoin:
        _rejoin(connId, env.payload);
      case CMsg.heartbeat:
        _heartbeat(connId);
      case CMsg.leave:
        _leave(connId);
      case CMsg.action:
        _action(connId, env.seq, env.payload);
      default:
        io.sendTo(connId, Envelope(type: SMsg.error, payload: {'code': ErrCode.illegal, 'msg': '未知消息类型'}));
    }
  }

  void _join(String connId, Map<String, Object?> p) {
    final r = room;
    if (r == null || r.state == RoomState.dissolved) {
      return io.sendTo(connId, Envelope(type: SMsg.error, payload: {'code': ErrCode.roomClosed, 'msg': ErrCode.msg(ErrCode.roomClosed)}));
    }
    final content = peerContent(p);
    if (!content.contains(r.contentId)) return _errConn(connId, ErrCode.version, contentMismatch);
    if (r.state != RoomState.lobby) return _errConn(connId, ErrCode.gameStarted);
    if (r.players.length >= r.maxPlayers) return _errConn(connId, ErrCode.roomFull);
    final nick = (p['nick'] as String?) ?? '玩家';
    final pid = io.newId();
    final avatarId = (p['avatar_id'] as String?)?.trim() ?? '';
    final colorId = (p['color_id'] as String?)?.trim() ?? '';
    final player = Player(
      playerId: pid,
      nickname: r.uniqueNick(nick),
      joinToken: io.newId(),
      seat: r.nextSeat(),
      uid: (p['uid'] as String?) ?? '',
      avatarId: avatarId.isEmpty ? kDefaultAvatarId : avatarId,
      colorId: colorId.isEmpty ? kDefaultColorId : colorId,
      lastHeartbeatMs: io.nowMs(),
    );
    player.content = content;
    r.players.add(player);
    _bind(connId, pid);
    io.sendTo(connId, Envelope(type: SMsg.joinOk, payload: {'join_token': player.joinToken, 'player_id': pid, 'lobby': r.lobbyJson()}));
    _lobbyBroadcast();
  }

  void _errConn(String connId, String code, [String? detail]) =>
      io.sendTo(connId, Envelope(type: SMsg.error, payload: {'code': code, 'msg': ErrCode.msg(code, detail)}));

  void _rejoin(String connId, Map<String, Object?> p) {
    final r = room;
    final token = p['join_token'] as String?;
    final player = r?.byToken(token ?? '');
    if (r == null || player == null || r.state == RoomState.dissolved) {
      return _errConn(connId, ErrCode.badToken);
    }
    final content = peerContent(p);
    if (!content.contains(r.contentId)) return _errConn(connId, ErrCode.version, contentMismatch);
    player.content = content;
    _bind(connId, player.playerId);
    // 重连后客户端 action seq 从 1 重新计数（见 ClientSession.rejoin），
    // 若保留旧 lastSeq，新动作会被 seq 幂等判断静默丢弃。
    player.lastSeq = 0;
    player.conn = Conn.online;
    player.lastHeartbeatMs = io.nowMs();
    r.epoch++;
    // 全量快照（带当前 server_seq），客户端据此重置 seq/丢弃旧事件
    _send(player.playerId, Envelope(type: SMsg.event, seq: r.serverSeq, payload: {
      'kind': EventKind.full,
      'game_id': r.gameId,
      'room': r.lobbyJson(),
      'state': _maskedFor(player.seat),
      'epoch': r.epoch,
      // 重连全量须带回本人身份：客户端进程重启后 playerId 为空，
      // 不恢复则 mySeat 回退 0，导致看到/操作别人的队伍。
      'player_id': player.playerId,
      'seat': player.seat,
    }));
    _lobbyBroadcast();
    if (r.state == RoomState.paused && r.allOnline) {
      _broadcast(Envelope(type: SMsg.pause, payload: {'reason': 'wait_host_resume', 'offline_players': []}));
    }
  }

  void _heartbeat(String connId) {
    final pid = _connToPlayer[connId];
    final r = room;
    if (pid == null || r == null) return;
    final p = r.player(pid);
    if (p == null) return;
    p.lastHeartbeatMs = io.nowMs();
    if (p.conn == Conn.offline) {
      p.conn = Conn.online;
      _lobbyBroadcast();
    }
    io.sendTo(connId, Envelope(type: SMsg.heartbeatAck, seq: r.serverSeq));
  }

  void _leave(String connId) {
    final pid = _connToPlayer[connId];
    final r = room;
    if (pid == null || r == null) return;
    final p = r.player(pid);
    if (p == null) return;
    p.conn = Conn.offline; // 主动 leave 视同掉线（D6/A S3）
    _connToPlayer.remove(connId);
    _playerToConn.remove(pid);
    _maybePause();
    _lobbyBroadcast();
  }

  /// 心跳超时检测（适配器定时调用）。房主本地恒 online。
  void checkTimeouts() {
    final r = room;
    if (r == null) return;
    final now = io.nowMs();
    var changed = false;
    for (final p in r.players) {
      if (p.isHost) continue;
      if (p.conn == Conn.online && now - p.lastHeartbeatMs > heartbeatTimeoutMs) {
        p.conn = Conn.offline;
        changed = true;
      }
    }
    if (changed) {
      _maybePause();
      _lobbyBroadcast();
    }
  }

  void _maybePause() {
    final r = room;
    if (r == null) return;
    if (r.state == RoomState.playing && !r.allOnline) {
      r.state = RoomState.paused;
      final offline = [for (final p in r.players) if (p.conn == Conn.offline) p.playerId];
      _broadcast(Envelope(type: SMsg.pause, payload: {'reason': 'player_offline', 'offline_players': offline}), offlineToo: true);
      _persist();
    }
  }

  // ---------- action ----------
  void _action(String connId, int seq, Map<String, Object?> p) {
    final pid = _connToPlayer[connId];
    final r = room;
    if (pid == null || r == null) return _errConn(connId, ErrCode.badToken);
    final player = r.player(pid);
    if (player == null) return _errConn(connId, ErrCode.badToken);
    // seq 幂等：重复/乱序静默丢弃
    if (seq <= player.lastSeq) return;
    player.lastSeq = seq;
    final kind = p['kind'] as String? ?? '';
    switch (kind) {
      case CMsg.ready:
        return _ready(player, p);
      case CMsg.setNick:
        return _setNick(player, p);
      case CMsg.setProfile:
        return _setProfile(player, p);
      case CMsg.start:
        return _start(player);
      case CMsg.resume:
        return _resume(player);
      case CMsg.rematch:
        return _rematch(player);
      case CMsg.backToLobby:
        return _backToLobby(player);
      case CMsg.dissolve:
        return _dissolve(player);
      case CMsg.setRoomName:
        return _setRoomName(player, p);
      case CMsg.setGame:
        return _setGame(player, p);
      default:
        return _gameAction(player, kind, p);
    }
  }

  void _ready(Player pl, Map<String, Object?> p) {
    if (room!.state != RoomState.lobby) return _err(pl.playerId, ErrCode.illegal, '非大厅阶段');
    pl.ready = p['ready'] != false;
    _lobbyBroadcast();
  }

  void _setNick(Player pl, Map<String, Object?> p) {
    final nick = (p['nick'] as String?) ?? '';
    if (nick.trim().isEmpty) return _err(pl.playerId, ErrCode.illegal, '昵称不能为空');
    pl.nickname = room!.uniqueNick(nick, exceptPlayerId: pl.playerId);
    _lobbyBroadcast();
  }

  void _setProfile(Player pl, Map<String, Object?> p) {
    final nick = (p['nick'] as String?) ?? '';
    if (nick.trim().isEmpty) return _err(pl.playerId, ErrCode.illegal, '昵称不能为空');
    final avatarId = (p['avatar_id'] as String?)?.trim() ?? '';
    final colorId = (p['color_id'] as String?)?.trim() ?? '';
    pl.nickname = room!.uniqueNick(nick, exceptPlayerId: pl.playerId);
    if (avatarId.isNotEmpty) pl.avatarId = avatarId;
    if (colorId.isNotEmpty) pl.colorId = colorId;
    _lobbyBroadcast();
    if (room!.state != RoomState.lobby) _persist();
  }

  void _setRoomName(Player pl, Map<String, Object?> p) {
    if (!pl.isHost) return _err(pl.playerId, ErrCode.notHost);
    if (room!.state != RoomState.lobby) return _err(pl.playerId, ErrCode.illegal, '非大厅阶段');
    var name = (p['name'] as String?) ?? '';
    if (name.length > 20) name = name.substring(0, 20);
    if (name.trim().isEmpty) return _err(pl.playerId, ErrCode.illegal, '房间名不能为空');
    room!.roomName = name;
    _lobbyBroadcast();
  }

  void _setGame(Player pl, Map<String, Object?> p) {
    if (!pl.isHost) return _err(pl.playerId, ErrCode.notHost);
    if (room!.state != RoomState.lobby) return _err(pl.playerId, ErrCode.illegal, '非大厅阶段');
    final g = p['game_id'] as String?;
    final mode = p['mode'];
    final id = mode == null ? g : '$g@$mode';
    if (g == null || g.contains('@') || (mode != null && mode is! String) ||
        !supportedContent.contains(id)) return _err(pl.playerId, ErrCode.illegal, '未知游戏');
    if (!_compatible(id!)) return _err(pl.playerId, ErrCode.illegal, '有玩家未更新，无法切换到该内容');
    room!.gameId = g;
    room!.mode = mode as String?;
    room!.resumeHint = null;
    for (final pl in room!.players) {
      pl.ready = false;
    }
    _lobbyBroadcast();
  }

  bool _compatible(String id) =>
      room!.players.every((p) => p.isHost || p.content.contains(id));

  void _start(Player p) {
    final r = room!;
    if (!p.isHost) return _err(p.playerId, ErrCode.notHost);
    if (r.state != RoomState.lobby) return _err(p.playerId, ErrCode.illegal, '非大厅阶段');
    if (!_compatible(r.contentId)) return _err(p.playerId, ErrCode.illegal, '有玩家需要更新后才能开始');
    if (!r.allReady) return _err(p.playerId, ErrCode.illegal, '尚有玩家未准备');
    if (!r.countOk) return _err(p.playerId, ErrCode.gameCount);
    r.matchId = _newMatchId();
    r.resumeHint = null;
    _setupGame();
    r.state = RoomState.playing;
    _gameStartBroadcast();
    _persist();
  }

  void _setupGame() {
    final r = room!;
    final seed = seedOverride ?? (io.nowMs() + (++_seedCounter * 7919));
    if (r.gameId == 'magical_athlete') {
      session = ma.setup(seed: seed, seatCount: r.players.length);
    } else {
      final ids = [for (final pl in r.players) pl.playerId];
      session = sd.setup(seed: seed, playerIds: ids);
    }
  }

  void _gameStartBroadcast() {
    final r = room!;
    for (final p in r.players) {
      _send(p.playerId, Envelope(type: SMsg.gameStart, seq: r.serverSeq, payload: {
        'game_id': r.gameId,
        'room': r.lobbyJson(),
        'state': _maskedFor(p.seat),
      }));
    }
  }

  void _resume(Player p) {
    final r = room!;
    if (!p.isHost) return _err(p.playerId, ErrCode.notHost);
    if (r.state != RoomState.paused) return _err(p.playerId, ErrCode.illegal, '房间未暂停');
    if (!r.allOnline) return _err(p.playerId, ErrCode.illegal, '仍有玩家离线');
    r.state = RoomState.playing;
    r.resumeHint = null;
    for (final pl in r.players) {
      _send(pl.playerId, Envelope(type: SMsg.resume, seq: r.serverSeq, payload: {
        'game_id': r.gameId, 'room': r.lobbyJson(), 'state': _maskedFor(pl.seat),
      }));
    }
    _persist();
  }

  void _rematch(Player p) {
    final r = room!;
    if (!p.isHost) return _err(p.playerId, ErrCode.notHost);
    if (r.state != RoomState.over) return _err(p.playerId, ErrCode.illegal, '未结束');
    r.matchId = _newMatchId();
    r.resumeHint = null;
    _setupGame();
    r.state = RoomState.playing;
    _gameStartBroadcast();
    _persist();
  }

  void _backToLobby(Player p) {
    final r = room!;
    if (!p.isHost) return _err(p.playerId, ErrCode.notHost);
    if (r.state != RoomState.over && r.state != RoomState.paused) {
      return _err(p.playerId, ErrCode.illegal, '未结束');
    }
    r.state = RoomState.lobby;
    r.matchId = '';
    r.resumeHint = null;
    session = null;
    for (final pl in r.players) {
      pl.ready = false;
    }
    _lobbyBroadcast();
    _persist();
  }

  void _dissolve(Player p) {
    final r = room!;
    if (!p.isHost) return _err(p.playerId, ErrCode.notHost);
    r.state = RoomState.dissolved;
    r.resumeHint = null;
    _broadcast(Envelope(type: SMsg.dissolve, payload: {'reason': 'host_dissolved'}), offlineToo: true);
    session = null;
  }

  void _gameAction(Player p, String kind, Map<String, Object?> payload) {
    final r = room!;
    if (r.state == RoomState.paused) return _err(p.playerId, ErrCode.illegal, '房间暂停中');
    if (r.state != RoomState.playing) return _err(p.playerId, ErrCode.illegal, '未在对局中');
    final args = Map<String, Object?>.from(payload)..remove('kind');
    try {
      List<GameEvent> events;
      if (r.gameId == 'magical_athlete') {
        final res = ma.applyAction(session as MaSessionState, seat: p.seat, type: kind, payload: args);
        session = res.state;
        events = res.events;
      } else {
        final res = sd.applyAction(session as SdSessionState, p.seat, kind, args);
        session = res.state;
        events = res.events;
      }
      r.serverSeq++;
      final evJson = [for (final e in events) e.toJson()];
      final opponentEvents = [
        for (final e in events)
          if (e.kind == Ev.reserve && e.data['source'] == 'deck')
            GameEvent(e.kind, {...e.data}..remove('card_id')).toJson()
          else
            e.toJson(),
      ];
      for (final pl in r.players) {
        if (pl.conn == Conn.offline) continue;
        _send(pl.playerId, Envelope(type: SMsg.event, seq: r.serverSeq, payload: {
          'kind': EventKind.delta,
          'events': pl.seat == p.seat ? evJson : opponentEvents,
          'state': _maskedFor(pl.seat),
        }));
      }
      _persist();
      _checkGameOver();
    } on IllegalAction catch (e) {
      _err(p.playerId, e.code == 'E_NOT_YOUR_TURN' ? ErrCode.notYourTurn : ErrCode.illegal, e.reason);
    }
  }

  void _checkGameOver() {
    final r = room!;
    bool over = false;
    Object? result;
    if (r.gameId == 'magical_athlete') {
      final s = session as MaSessionState;
      if (s.phase == 'final') {
        over = true;
        result = {'game_id': r.gameId, 'scores': s.scores.toJson(), 'state': s.toJson()};
      }
    } else {
      final s = session as SdSessionState;
      if (s.phase == 'over') {
        over = true;
        result = {'game_id': r.gameId, 'win': s.win, 'winner_seat': s.winnerSeat, 'state': s.toJson()};
      }
    }
    if (over) {
      r.state = RoomState.over;
      _broadcast(Envelope(type: SMsg.gameOver, seq: r.serverSeq, payload: {'result': result}), offlineToo: true);
      // 同步房间状态为 over，否则客户端仍停留在对局页，无法切到结算/结果页。
      _lobbyBroadcast();
      _persist();
    }
  }

  Object? _maskedFor(int seat) {
    final s = session;
    if (s == null) return null;
    if (s is MaSessionState) return s.viewFor(seat);
    if (s is SdSessionState) return s.viewFor(seat);
    return null;
  }

  /// 只校验不落盘：当前大厅是否可以采纳该旧快照。
  /// 供房主计算大厅续局摘要（避免给客机广播一个点击后才发现不可用的提示）。
  bool canAdoptSavedMatch({required Map<String, Object?> snapshot, required Room current}) {
    final r = current;
    if (r.state != RoomState.lobby) return false;
    if ((snapshot['schema_ver'] as num?)?.toInt() != snapshotSchemaVersion) return false;
    try {
      final old = Room.fromJson((snapshot['room'] as Map).cast<String, Object?>());
      if (old.matchId.isEmpty || old.contentId != r.contentId) return false;
      if (old.state != RoomState.playing && old.state != RoomState.paused) return false;
      final sess = snapshot['session'] as Map?;
      if (sess == null) return false;
      final gid = sess['game_id'] as String?;
      if (gid != r.gameId) return false;
      final st = (sess['state'] as Map).cast<String, Object?>();
      final parsed = gid == 'magical_athlete' ? MaSessionState.fromJson(st) : SdSessionState.fromJson(st);
      if (parsed is MaSessionState && parsed.phase == 'final') return false;
      if (parsed is SdSessionState && parsed.phase == 'over') return false;
      if (r.players.any((p) => p.uid.isEmpty) || old.players.any((p) => p.uid.isEmpty)) return false;
      final curUids = r.players.map((p) => p.uid).toSet();
      final oldUids = old.players.map((p) => p.uid).toSet();
      if (curUids.length != r.players.length || oldUids.length != old.players.length) return false;
      if (curUids.length != oldUids.length || !curUids.containsAll(oldUids)) return false;
      final oldByUid = {for (final p in old.players) p.uid: p};
      final curHost = r.players.firstWhere((p) => p.isHost);
      final oldHost = oldByUid[curHost.uid];
      if (oldHost == null || !oldHost.isHost) return false;
      if (!r.allOnline) return false;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 大厅原班续局：把旧对局快照采纳进当前大厅，不重连、不重新准备。
  /// 当前玩家保留自己的 playerId/连接/令牌，只按稳定 uid 映射回旧座位。
  bool adoptSavedMatch(Map<String, Object?> snap) {
    final r = room;
    if (r == null || r.state != RoomState.lobby) return false;
    if ((snap['schema_ver'] as num?)?.toInt() != snapshotSchemaVersion) return false;
    try {
      final old = Room.fromJson((snap['room'] as Map).cast<String, Object?>());
      if (old.matchId.isEmpty || old.contentId != r.contentId) return false;
      if (old.state != RoomState.playing && old.state != RoomState.paused) return false;
      final sess = snap['session'] as Map?;
      if (sess == null) return false;
      final gid = sess['game_id'] as String?;
      if (gid != r.gameId) return false;
      final st = (sess['state'] as Map).cast<String, Object?>();
      final parsed = gid == 'magical_athlete' ? MaSessionState.fromJson(st) : SdSessionState.fromJson(st);
      if (parsed is MaSessionState && parsed.phase == 'final') return false;
      if (parsed is SdSessionState && parsed.phase == 'over') return false;

      // 原班身份必须一一对应；没有稳定 uid 的旧快照/旧成员不允许续局。
      if (r.players.any((p) => p.uid.isEmpty) || old.players.any((p) => p.uid.isEmpty)) return false;
      final curUids = r.players.map((p) => p.uid).toSet();
      final oldUids = old.players.map((p) => p.uid).toSet();
      if (curUids.length != r.players.length || oldUids.length != old.players.length) return false;
      if (curUids.length != oldUids.length || !curUids.containsAll(oldUids)) return false;
      final oldByUid = {for (final p in old.players) p.uid: p};
      final curHost = r.players.firstWhere((p) => p.isHost);
      final oldHost = oldByUid[curHost.uid];
      if (oldHost == null || !oldHost.isHost) return false;
      final seats = old.players.map((p) => p.seat).toSet();
      if (seats.length != old.players.length) return false;

      for (final p in r.players) {
        p.seat = oldByUid[p.uid]!.seat;
        p.ready = false;
        p.lastSeq = 0;
      }
      session = parsed;
      r.matchId = old.matchId;
      r.serverSeq = old.serverSeq;
      r.epoch++;
      r.state = RoomState.playing;
      r.resumeHint = null;
      _gameStartBroadcast();
      _persist();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 主机从历史快照恢复后，重绑本地房主连接并下发全量（不重启 WS 服务器）。
  void reattachHost({String connId = 'host'}) {
    final r = room;
    if (r == null) return;
    _bind(connId, r.hostPlayerId);
    final p = r.host;
    p.lastSeq = 0;
    p.conn = Conn.online;
    p.lastHeartbeatMs = io.nowMs();
    r.epoch++;
    _send(p.playerId, Envelope(type: SMsg.event, seq: r.serverSeq, payload: {
      'kind': EventKind.full,
      'game_id': r.gameId,
      'room': r.lobbyJson(),
      'state': _maskedFor(p.seat),
      'epoch': r.epoch,
      'player_id': p.playerId,
      'seat': p.seat,
    }));
    _lobbyBroadcast();
  }

  // ---------- 快照 ----------
  Map<String, Object?> snapshot() {
    final r = room;
    if (r == null) return {};
    return {
      'schema_ver': snapshotSchemaVersion,
      'epoch': r.epoch,
      'room': r.toJson(),
      'session': session == null
          ? null
          : {'game_id': r.gameId, 'state': session is MaSessionState ? (session as MaSessionState).toJson() : (session as SdSessionState).toJson()},
    };
  }

  void _persist() => io.persist(snapshot());

  /// 从快照恢复（房主重启）。返回是否成功；schema 不符→false。
  bool restore(Map<String, Object?> snap) {
    if ((snap['schema_ver'] as num?)?.toInt() != snapshotSchemaVersion) return false;
    try {
      final r = Room.fromJson((snap['room'] as Map).cast<String, Object?>());
      if (!supportedContent.contains(r.contentId)) return false;
      room = r;
      final sess = snap['session'] as Map?;
      if (sess != null) {
        final gid = sess['game_id'] as String;
        final st = (sess['state'] as Map).cast<String, Object?>();
        session = gid == 'magical_athlete' ? MaSessionState.fromJson(st) : SdSessionState.fromJson(st);
      } else {
        session = null;
      }
      // 恢复后所有非房主置 offline，等待 rejoin
      for (final p in r.players) {
        if (!p.isHost) p.conn = Conn.offline;
      }
      if (r.state == RoomState.playing) r.state = RoomState.paused;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 房主本地连接绑定（createRoom 已绑；恢复后重绑）。
  void bindHostConn(String connId) {
    final r = room;
    if (r == null) return;
    _bind(connId, r.hostPlayerId);
    r.host.conn = Conn.online;
    r.host.lastHeartbeatMs = io.nowMs();
  }
}
