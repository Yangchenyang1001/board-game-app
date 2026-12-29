/// M2 协议：信封 {v,type,seq,payload}、消息类型、错误码表（spec §5 M2 为准）。
library;

const int kProtocolVersion = 1;

/// 客户端→服务器
class CMsg {
  static const join = 'join';
  static const rejoin = 'rejoin';
  static const action = 'action';
  static const leave = 'leave';
  static const heartbeat = 'heartbeat';
  // 大厅意图（走 action 通道，kind 区分）
  static const ready = 'ready';
  static const setNick = 'set_nick';
  static const setProfile = 'set_profile';
  static const start = 'start';
  static const resume = 'resume';
  static const rematch = 'rematch';
  static const backToLobby = 'back_to_lobby';
  static const dissolve = 'dissolve';
  static const setRoomName = 'set_room_name';
  static const setGame = 'set_game';
}

/// 服务器→客户端
class SMsg {
  static const joinOk = 'join_ok';
  static const lobby = 'lobby';
  static const gameStart = 'game_start';
  static const event = 'event';
  static const error = 'error';
  static const pause = 'pause';
  static const resume = 'resume';
  static const gameOver = 'game_over';
  static const dissolve = 'dissolve';
  static const heartbeatAck = 'heartbeat_ack';
}

/// event.kind
class EventKind {
  static const full = 'full'; // 全量快照（rejoin/resume/game_start）
  static const delta = 'delta'; // 增量（引擎事件流）
  static const lobby = 'lobby'; // 大厅变更
}

/// 错误码 + 中文文案（spec §5 M2 表，≤20 字含原因+下一步）。
class ErrCode {
  static const version = 'E_VERSION';
  static const roomFull = 'E_ROOM_FULL';
  static const gameStarted = 'E_GAME_STARTED';
  static const gameCount = 'E_GAME_COUNT';
  static const notHost = 'E_NOT_HOST';
  static const notYourTurn = 'E_NOT_YOUR_TURN';
  static const illegal = 'E_ILLEGAL';
  static const badToken = 'E_BAD_TOKEN';
  static const roomClosed = 'E_ROOM_CLOSED';
  static const portBusy = 'E_PORT_BUSY';
  static const dataInvalid = 'E_DATA_INVALID';

  static const Map<String, String> text = {
    version: '版本不一致，请更新App',
    roomFull: '房间已满，无法加入',
    gameStarted: '已开局，无法加入',
    gameCount: '人数不符合该游戏要求',
    notHost: '只有房主可以这样做',
    notYourTurn: '还没轮到你',
    illegal: '操作不合法',
    badToken: '凭证失效，请重新加入',
    roomClosed: '房间已关闭，请重新加入',
    portBusy: '端口被占用，请重启App',
    dataInvalid: '规则数据错误',
  };

  static String msg(String code, [String? detail]) {
    final base = text[code] ?? '未知错误';
    if (code == version && detail != null) return detail;
    if (code == illegal && detail != null && detail.isNotEmpty) return '操作不合法：$detail';
    if (code == dataInvalid && detail != null && detail.isNotEmpty) return '规则数据错误：$detail';
    return base;
  }
}

/// 信封。客户端 action 用 seq（从 1 单调）；服务器事件用 server_seq（全局单调）。
class Envelope {
  final int v;
  final String type;
  final int seq;
  final Map<String, Object?> payload;
  const Envelope({this.v = kProtocolVersion, required this.type, this.seq = 0, this.payload = const {}});

  Map<String, Object?> toJson() => {'v': v, 'type': type, 'seq': seq, 'payload': payload};

  static Envelope fromJson(Map<String, Object?> j) => Envelope(
        v: (j['v'] as num?)?.toInt() ?? kProtocolVersion,
        type: j['type'] as String,
        seq: (j['seq'] as num?)?.toInt() ?? 0,
        payload: (j['payload'] as Map?)?.cast<String, Object?>() ?? {},
      );
}
