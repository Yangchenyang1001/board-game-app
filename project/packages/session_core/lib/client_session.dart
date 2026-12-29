/// M2/M3 客户端会话：action seq 单调、事件按 server_seq 缓冲、rejoin 重置、心跳。
/// 纯 Dart；真实 WS 经 ClientIO 注入。UI store 包装本类。
library;

import 'models.dart';
import 'protocol.dart';
import 'transport.dart';

class ClientSession {
  final ClientIO io;
  String? joinToken;
  String? playerId;
  String connId;
  Map<String, Object?>? lobby;
  Map<String, Object?>? state; // 当前掩码快照
  String? gameId;
  int epoch = 0;
  int lastServerSeq = 0;
  String uid = ''; // 本机稳定身份；join 时上报，仅主机快照保存
  int _actionSeq = 0;
  final List<Map<String, Object?>> eventQueue = []; // 待播放动画事件
  void Function(String code, String msg)? onError;
  void Function()? onLobby;
  void Function()? onState;
  void Function(Map<String, Object?> result)? onGameOver;
  void Function()? onDissolve;
  void Function(String reason)? onPause;
  void Function()? onResume;
  bool hostLost = false;

  ClientSession(this.io, {this.connId = 'local'});

  int get nextSeq => _actionSeq + 1;

  /// 按入队顺序取出并移除当前缓冲事件；供 UI 消费，避免重复播放。
  List<Map<String, Object?>> takeEvents() {
    if (eventQueue.isEmpty) return const <Map<String, Object?>>[];
    final out = List<Map<String, Object?>>.from(eventQueue);
    eventQueue.clear();
    return out;
  }

  void join(String nick, {String avatarId = kDefaultAvatarId, String colorId = kDefaultColorId}) =>
      io.send(Envelope(type: CMsg.join, payload: {
        'nick': nick,
        'supported_content': supportedContent.toList(),
        'uid': uid,
        'avatar_id': avatarId,
        'color_id': colorId,
      }));
  void rejoin() {
    if (joinToken == null) return;
    // 与房主 _rejoin 的 player.lastSeq = 0 配对：新连接从 seq 1 重新计数。
    _actionSeq = 0;
    io.send(Envelope(type: CMsg.rejoin, payload: {
      'join_token': joinToken, 'supported_content': supportedContent.toList(),
    }));
  }
  void heartbeat() => io.send(Envelope(type: CMsg.heartbeat));
  void leave() => io.send(Envelope(type: CMsg.leave));

  /// 发送意图（大厅或游戏行动）。seq 自动递增。
  void sendAction(String kind, [Map<String, Object?> payload = const {}]) {
    _actionSeq++;
    io.send(Envelope(type: CMsg.action, seq: _actionSeq, payload: {'kind': kind, ...payload}));
  }

  void ready(bool r) => sendAction(CMsg.ready, {'ready': r});
  void start() => sendAction(CMsg.start);
  void resume() => sendAction(CMsg.resume);
  void rematch() => sendAction(CMsg.rematch);
  void backToLobby() => sendAction(CMsg.backToLobby);
  void dissolve() => sendAction(CMsg.dissolve);
  void setNick(String n) => sendAction(CMsg.setNick, {'nick': n});
  void setProfile({required String nick, required String avatarId, required String colorId}) =>
      sendAction(CMsg.setProfile, {'nick': nick, 'avatar_id': avatarId, 'color_id': colorId});
  void setRoomName(String n) => sendAction(CMsg.setRoomName, {'name': n});
  void setGame(String g) => sendAction(CMsg.setGame, {'game_id': g});

  /// 接收服务器消息。
  void onMessage(Envelope env) {
    final info = switch (env.type) {
      SMsg.joinOk => env.payload['lobby'],
      SMsg.lobby => env.payload,
      SMsg.gameStart || SMsg.resume || SMsg.event => env.payload['room'],
      _ => null,
    };
    if (info is Map && info['game_id'] is String) {
      final game = info['game_id'], mode = info['mode'];
      if (!supportedContent.contains(mode == null ? game : '$game@$mode')) {
        onError?.call(ErrCode.version, contentMismatch);
        return;
      }
    }
    switch (env.type) {
      case SMsg.joinOk:
        joinToken = env.payload['join_token'] as String?;
        playerId = env.payload['player_id'] as String?;
        lobby = (env.payload['lobby'] as Map?)?.cast<String, Object?>();
        hostLost = false;
        onLobby?.call();
      case SMsg.lobby:
        lobby = env.payload;
        onLobby?.call();
      case SMsg.gameStart:
        gameId = env.payload['game_id'] as String?;
        lobby = (env.payload['room'] as Map?)?.cast<String, Object?>();
        state = (env.payload['state'] as Map?)?.cast<String, Object?>();
        lastServerSeq = env.seq;
        eventQueue.clear();
        onState?.call();
      case SMsg.event:
        _onEvent(env);
      case SMsg.resume:
        gameId = env.payload['game_id'] as String?;
        lobby = (env.payload['room'] as Map?)?.cast<String, Object?>();
        state = (env.payload['state'] as Map?)?.cast<String, Object?>();
        lastServerSeq = env.seq;
        eventQueue.clear();
        onResume?.call();
        onState?.call();
      case SMsg.pause:
        onPause?.call(env.payload['reason'] as String? ?? '');
      case SMsg.gameOver:
        onGameOver?.call((env.payload['result'] as Map?)?.cast<String, Object?>() ?? {});
      case SMsg.dissolve:
        onDissolve?.call();
      case SMsg.error:
        onError?.call(env.payload['code'] as String? ?? '', env.payload['msg'] as String? ?? '');
      case SMsg.heartbeatAck:
        hostLost = false;
    }
  }

  void _onEvent(Envelope env) {
    final kind = env.payload['kind'] as String?;
    if (kind == EventKind.full) {
      // rejoin 全量：重置 seq、丢弃 ≤ 快照 seq 的缓冲事件
      gameId = env.payload['game_id'] as String?;
      lobby = (env.payload['room'] as Map?)?.cast<String, Object?>();
      state = (env.payload['state'] as Map?)?.cast<String, Object?>();
      epoch = (env.payload['epoch'] as num?)?.toInt() ?? epoch;
      // 恢复本人身份（进程重启后重连时 playerId 为空）。
      playerId = (env.payload['player_id'] as String?) ?? playerId;
      lastServerSeq = env.seq;
      eventQueue.removeWhere((e) => (e['server_seq'] as num?)?.toInt() != null && (e['server_seq'] as num).toInt() <= env.seq);
      onState?.call();
      return;
    }
    // delta：server_seq 必须 > lastServerSeq 才接受（乱序/旧事件丢弃）
    if (env.seq <= lastServerSeq) return;
    lastServerSeq = env.seq;
    state = (env.payload['state'] as Map?)?.cast<String, Object?>() ?? state;
    final events = (env.payload['events'] as List?) ?? [];
    for (final e in events) {
      eventQueue.add({'server_seq': env.seq, ...(e as Map).cast<String, Object?>()});
    }
    onState?.call();
  }

  /// 心跳失败（适配器检测）→ 标记房主失联。
  void markHostLost() {
    hostLost = true;
  }
}
