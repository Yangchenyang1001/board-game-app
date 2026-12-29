/// 房间/玩家模型 + 大厅状态机（data-model §2.1/2.2/§5.1）。纯 Dart。
library;

const String kDefaultAvatarId = 'alchemist';
const String kDefaultColorId = 'ruby';

// Frozen baseline for peers predating content negotiation. Never extend this set.
const legacyContent = {'magical_athlete', 'splendor_duel'};
// New games get their own ID, incompatible modes use e.g. magical_athlete@2.
const supportedContent = {...legacyContent};
const contentMismatch = '此房间使用了新版游戏内容，请先更新摆局';

Set<String> peerContent(Map<String, Object?> payload) {
  if (!payload.containsKey('supported_content')) return legacyContent;
  final value = payload['supported_content'];
  return value is List ? value.whereType<String>().toSet() : <String>{};
}

enum RoomState { lobby, playing, paused, over, dissolved }

enum Conn { online, offline }

RoomState roomStateFrom(String s) => RoomState.values.firstWhere((e) => e.name == s, orElse: () => RoomState.lobby);

class Player {
  // Connection capabilities are renegotiated on rejoin, never restored from disk.
  Set<String> content = legacyContent;
  final String playerId;
  String nickname;
  final String joinToken;
  Conn conn;
  int seat;
  final bool isHost;
  final String uid; // 本机持久化的稳定身份，仅用于历史恢复匹配；旧快照为空串
  String avatarId;
  String colorId;
  bool ready;
  int lastSeq; // 客户端 action 幂等
  int lastHeartbeatMs;

  Player({
    required this.playerId,
    required this.nickname,
    required this.joinToken,
    required this.seat,
    this.isHost = false,
    this.uid = '',
    this.avatarId = kDefaultAvatarId,
    this.colorId = kDefaultColorId,
    this.conn = Conn.online,
    this.ready = false,
    this.lastSeq = 0,
    this.lastHeartbeatMs = 0,
  });

  Map<String, Object?> toJson() => {
        'player_id': playerId,
        'nickname': nickname,
        'join_token': joinToken,
        'conn': conn.name,
        'seat': seat,
        'is_host': isHost,
        'uid': uid,
        'avatar_id': avatarId,
        'color_id': colorId,
        'ready': ready,
      };

  /// 大厅视图（不含 join_token/lastSeq 等内部字段）。
  Map<String, Object?> toLobbyJson() => {
        'player_id': playerId,
        'nickname': nickname,
        'conn': conn.name,
        'seat': seat,
        'is_host': isHost,
        'avatar_id': avatarId,
        'color_id': colorId,
        'ready': ready,
      };

  static Player fromJson(Map<String, Object?> j) => Player(
        playerId: j['player_id'] as String,
        nickname: j['nickname'] as String,
        joinToken: j['join_token'] as String,
        seat: (j['seat'] as num?)?.toInt() ?? 0,
        isHost: j['is_host'] == true,
        uid: (j['uid'] as String?) ?? '',
        avatarId: ((j['avatar_id'] as String?)?.trim().isNotEmpty ?? false)
            ? j['avatar_id'] as String
            : kDefaultAvatarId,
        colorId: ((j['color_id'] as String?)?.trim().isNotEmpty ?? false)
            ? j['color_id'] as String
            : kDefaultColorId,
        conn: j['conn'] == 'offline' ? Conn.offline : Conn.online,
        ready: j['ready'] == true,
        lastSeq: (j['last_seq'] as num?)?.toInt() ?? 0,
        lastHeartbeatMs: (j['last_heartbeat_ms'] as num?)?.toInt() ?? 0,
      );
}

class Room {
  final String roomId;
  String roomName;
  String gameId; // magical_athlete / splendor_duel
  String? mode;
  String get contentId => mode == null ? gameId : '$gameId@$mode';
  final String hostPlayerId;
  RoomState state;
  int wsPort;
  final int protocolV;
  final int createdAt;
  final List<Player> players;
  int epoch; // 重连代数
  int serverSeq; // 全局事件序号
  String matchId; // 对局实例 id；每局开始/重开生成，历史档案按它索引
  Map<String, Object?>? resumeHint; // 仅大厅实时广播用，不写入房间快照

  Room({
    required this.roomId,
    required this.roomName,
    required this.gameId,
    this.mode,
    required this.hostPlayerId,
    required this.wsPort,
    this.state = RoomState.lobby,
    this.protocolV = 1,
    required this.createdAt,
    List<Player>? players,
    this.epoch = 0,
    this.serverSeq = 0,
    this.matchId = '',
  }) : players = players ?? [];

  int get maxPlayers => gameId == 'splendor_duel' ? 2 : 6;
  int get minPlayers => 2;
  Player? player(String id) => players.where((p) => p.playerId == id).firstOrNull;
  Player? byToken(String token) => players.where((p) => p.joinToken == token).firstOrNull;
  Player get host => players.firstWhere((p) => p.isHost);
  bool get allReady => players.isNotEmpty && players.every((p) => p.ready);
  bool get allOnline => players.every((p) => p.conn == Conn.online);
  bool get countOk => players.length >= minPlayers && players.length <= maxPlayers;

  /// 昵称去重：重名自动加数字后缀（spec M2 边界）。
  String uniqueNick(String desired, {String? exceptPlayerId}) {
    var nick = desired.trim();
    if (nick.isEmpty) nick = '玩家';
    if (nick.length > 12) nick = nick.substring(0, 12);
    final taken = players
        .where((p) => p.playerId != exceptPlayerId)
        .map((p) => p.nickname)
        .toSet();
    if (!taken.contains(nick)) return nick;
    var i = 2;
    while (taken.contains('$nick$i')) {
      i++;
    }
    final suffix = '$i';
    final base = nick.length + suffix.length > 12 ? nick.substring(0, 12 - suffix.length) : nick;
    return '$base$suffix';
  }

  int nextSeat() {
    final used = players.map((p) => p.seat).toSet();
    var s = 0;
    while (used.contains(s)) {
      s++;
    }
    return s;
  }

  Map<String, Object?> lobbyJson() => {
        if (mode != null) 'mode': mode,
        'room_id': roomId,
        'room_name': roomName,
        'game_id': gameId,
        'host_player_id': hostPlayerId,
        'state': state.name,
        'ws_port': wsPort,
        'max_players': maxPlayers,
        'min_players': minPlayers,
        'match_id': matchId,
        if (resumeHint != null) 'resume': resumeHint,
        'players': [for (final p in players) p.toLobbyJson()],
      };

  Map<String, Object?> toJson() => {
        if (mode != null) 'mode': mode,
        'room_id': roomId,
        'room_name': roomName,
        'game_id': gameId,
        'host_player_id': hostPlayerId,
        'state': state.name,
        'ws_port': wsPort,
        'protocol_v': protocolV,
        'created_at': createdAt,
        'epoch': epoch,
        'server_seq': serverSeq,
        'match_id': matchId,
        'players': [for (final p in players) {...p.toJson(), 'last_seq': p.lastSeq, 'last_heartbeat_ms': p.lastHeartbeatMs}],
      };

  static Room fromJson(Map<String, Object?> j) => Room(
        roomId: j['room_id'] as String,
        roomName: j['room_name'] as String,
        gameId: j['game_id'] as String,
        mode: j['mode'] as String?,
        hostPlayerId: j['host_player_id'] as String,
        wsPort: (j['ws_port'] as num).toInt(),
        state: roomStateFrom(j['state'] as String),
        protocolV: (j['protocol_v'] as num?)?.toInt() ?? 1,
        createdAt: (j['created_at'] as num).toInt(),
        epoch: (j['epoch'] as num?)?.toInt() ?? 0,
        serverSeq: (j['server_seq'] as num?)?.toInt() ?? 0,
        matchId: (j['match_id'] as String?) ?? '',
        players: [for (final p in (j['players'] as List)) Player.fromJson((p as Map).cast<String, Object?>())],
      );
}

extension FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull => isEmpty ? null : first;
}
