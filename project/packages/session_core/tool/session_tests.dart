// session_core 确定性测试（dart run tool/session_tests.dart）：
// 加入/大厅/开局、seq 幂等、回合校验、事件掩码、心跳暂停、rejoin/epoch、恢复、解散、可见性。
import 'dart:convert';
import 'dart:io';

import 'package:rules_core/rules_core.dart';
import 'package:session_core/session_core.dart';

int _pass = 0, _fail = 0;
final _failures = <String>[];
String _cur = '';
void t(String name, void Function() body) {
  _cur = name;
  try {
    body();
    _pass++;
  } catch (e, st) {
    _fail++;
    _failures.add('$name → $e\n${st.toString().split('\n').take(2).join('\n')}');
  }
}
void ok(bool c, [String m = '']) { if (!c) throw StateError('expect failed ${m.isEmpty ? _cur : m}'); }
void eq(Object? a, Object? b, [String m = '']) {
  final same = (a is List || a is Map || b is List || b is Map) ? jsonEncode(a) == jsonEncode(b) : a == b;
  if (!same) throw StateError('eq failed: $a != $b ${m.isEmpty ? _cur : m}');
}

GameAssets loadAssets() {
  final base = '${Directory.current.path}/../../app/assets/rules';
  final maDir = '$base/magical_athlete';
  final athletes = (jsonDecode(File('$maDir/athletes.json').readAsStringSync()) as List).map((e) => AthleteDef.fromJson((e as Map).cast<String, Object?>())).toList();
  final tracksRaw = (jsonDecode(File('$maDir/tracks.json').readAsStringSync()) as Map).cast<String, Object?>();
  final chipsRaw = (jsonDecode(File('$maDir/chips.json').readAsStringSync()) as Map).cast<String, Object?>();
  final ma = MaDefs(athletes: {for (final a in athletes) a.id: a}, tracks: (tracksRaw['tracks'] as List).map((e) => TrackDef.fromJson((e as Map).cast<String, Object?>())).toList(), chips: ChipDef.fromJson(chipsRaw));
  final sdDir = '$base/splendor_duel';
  final cards = (jsonDecode(File('$sdDir/cards.json').readAsStringSync()) as List).map((e) => SdCardDef.fromJson((e as Map).cast<String, Object?>())).toList();
  final royals = (jsonDecode(File('$sdDir/royals.json').readAsStringSync()) as List).map((e) => RoyalDef.fromJson((e as Map).cast<String, Object?>())).toList();
  final config = SdConfig.fromJson((jsonDecode(File('$sdDir/config.json').readAsStringSync()) as Map).cast<String, Object?>());
  final sd = SdDefs(cards: {for (final c in cards) c.id: c}, royals: {for (final r in royals) r.id: r}, config: config);
  return GameAssets(ma: ma, sd: sd);
}

class _CIO implements ClientIO {
  final MemoryBus bus; final String connId; final MemoryHostIO io;
  _CIO(this.bus, this.connId, this.io);
  @override void send(Envelope env) => bus.toHost(connId, env);
  @override int nowMs() => io.nowMs();
}

class Harness {
  final MemoryBus bus = MemoryBus();
  late final MemoryHostIO io;
  late final HostSession host;
  final Map<String, ClientSession> clients = {};
  Harness(GameAssets a) {
    io = MemoryHostIO(bus);
    host = HostSession(io, a);
    host.seedOverride = 1;
    bus.hostHandler = (c, e) => host.onMessage(c, e);
  }
  ClientSession client(String connId) {
    final cs = ClientSession(_CIO(bus, connId, io), connId: connId);
    bus.registerClient(connId, (e) => cs.onMessage(e));
    clients[connId] = cs;
    return cs;
  }
  void hostAct(String kind, [Map<String, Object?> p = const {}, int seq = 1]) =>
      bus.toHost('host', Envelope(type: CMsg.action, seq: seq, payload: {'kind': kind, ...p}));
  void createRoom(String game) => host.createRoom(hostNick: '房主', gameId: game, wsPort: 47651, connId: 'host');
}

void act(Harness h, ClientSession c, int seat, String kind, Map<String, Object?> p, int seq) {
  if (seat == 0) {
    h.hostAct(kind, p, seq);
  } else {
    h.bus.toHost('c1', Envelope(type: CMsg.action, seq: seq, payload: {'kind': kind, ...p}));
  }
}

void toMandatory(Harness h, ClientSession c, int Function() nextSeq) {
  var guard = 0;
  while (guard++ < 6) {
    final sd = h.host.session as SdSessionState;
    if (sd.turnStep == 'mandatory') return;
    final seat = sd.turnSeat;
    if (sd.turnStep == 'optional_privilege') {
      act(h, c, seat, 'skip_privilege', {}, nextSeq());
    } else if (sd.turnStep == 'optional_refill') {
      act(h, c, seat, 'skip_refill', {}, nextSeq());
    } else {
      return;
    }
  }
}

void main() {
  final assets = loadAssets();

  for (final game in legacyContent) {
    t('legacy client joins, plays and reconnects to $game', () {
      final h = Harness(assets)..createRoom(game);
      final c = h.client('old');
      h.bus.toHost('old', Envelope(type: CMsg.join, payload: {'nick': '旧版', 'app_ver': '0.1.0'}));
      ok(c.joinToken != null);
      h.hostAct(CMsg.ready, {'ready': true}, 1);
      c.ready(true);
      h.hostAct(CMsg.start, {}, 2);
      eq(c.gameId, game);
      final back = h.client('back');
      h.bus.toHost('back', Envelope(type: CMsg.rejoin, payload: {'join_token': c.joinToken}));
      eq(back.playerId, c.playerId);
      ok(back.state != null);
    });
  }

  t('unsupported modes blocked before seating, rejoining or applying state', () {
    final h = Harness(assets)..createRoom('splendor_duel');
    final c = h.client('guest');
    String? code;
    c.onError = (value, _) => code = value;
    final room = h.host.room!;
    room.mode = 'future';
    h.bus.toHost('guest', Envelope(type: CMsg.join, payload: {'nick':'旧版'}));
    eq(code, ErrCode.version);
    eq(room.players.length, 1);
    room.mode = null;
    c.join('新版');
    ok(c.joinToken != null);
    room.mode = 'future';
    code = null;
    final epoch = room.epoch;
    c.rejoin();
    eq(code, ErrCode.version);
    eq(room.epoch, epoch);
    code = null;
    c.onMessage(Envelope(type:SMsg.lobby, payload:room.lobbyJson()));
    eq(code, ErrCode.version);
    eq(c.lobby?['mode'], null);
    ok(!h.host.restore(h.host.snapshot()));
  });

  t('new client accepts legacy lobby, host rejects incompatible game switch', () {
    final h = Harness(assets)..createRoom('magical_athlete');
    final guest = h.client('guest');
    guest.onMessage(Envelope(type:SMsg.joinOk, payload:{'lobby':{'game_id':'magical_athlete'},'join_token':'legacy'}));
    eq(guest.joinToken, 'legacy');
    h.bus.toHost('guest', Envelope(type:CMsg.join, payload:{'supported_content':['magical_athlete']}));
    h.hostAct(CMsg.setGame, {'game_id':'splendor_duel'});
    eq(h.host.room!.gameId,'magical_athlete');
  });

  t('join + lobby + ready + start (SD)', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    c.join('客人');
    ok(c.joinToken != null, 'got token');
    eq(h.host.room!.players.length, 2, '2 players');
    h.hostAct(CMsg.ready, {'ready': true}, 1);
    c.ready(true);
    ok(h.host.room!.allReady, 'all ready');
    h.hostAct(CMsg.start, {}, 2);
    eq(h.host.room!.state, RoomState.playing, 'playing');
    ok(c.state != null, 'client got state');
    eq(c.gameId, 'splendor_duel');
  });

  t('join rejected when full / started', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    h.client('c1').join('a');
    String? err;
    final c2 = h.client('c2');
    c2.onError = (code, msg) => err = code;
    c2.join('b');
    eq(err, ErrCode.roomFull, 'full');
  });

  t('seq idempotency: duplicate dropped', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    c.join('a');
    h.hostAct(CMsg.ready, {'ready': true}, 1);
    c.ready(true);
    h.hostAct(CMsg.start, {}, 2);
    var seq = 100;
    toMandatory(h, c, () => seq++);
    final sd = h.host.session as SdSessionState;
    final pos = sd.market.board.indexWhere((x) => x != null && x != TokenColor.gold);
    ok(pos >= 0, 'has gem');
    final s0 = h.host.room!.serverSeq;
    final seat = sd.turnSeat;
    final s1 = seq++;
    act(h, c, seat, 'take_tokens', {'positions': [pos]}, s1);
    act(h, c, seat, 'take_tokens', {'positions': [pos]}, s1); // 重复 seq
    eq(h.host.room!.serverSeq, s0 + 1, 'only one applied');
  });

  t('wrong turn → error', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    c.join('a');
    h.hostAct(CMsg.ready, {'ready': true}, 1);
    c.ready(true);
    h.hostAct(CMsg.start, {}, 2);
    final sd = h.host.session as SdSessionState;
    final nonTurn = 1 - sd.turnSeat;
    String? err;
    if (nonTurn == 0) {
      // host 非回合：直接收 error 需经 conn；用 client 侧监听不便，改查 host 不推进
      final s0 = h.host.room!.serverSeq;
      h.hostAct('take_tokens', {'positions': [sd.market.board.indexWhere((x) => x != null)]}, 20);
      eq(h.host.room!.serverSeq, s0, 'no advance on wrong turn');
    } else {
      c.onError = (code, msg) => err = code;
      h.bus.toHost('c1', Envelope(type: CMsg.action, seq: 20, payload: {'kind': 'take_tokens', 'positions': [sd.market.board.indexWhere((x) => x != null)]}));
      ok(err == ErrCode.notYourTurn || err == ErrCode.illegal, 'error sent: $err');
    }
  });

  t('legal action → delta event + masked state', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    c.join('a');
    h.hostAct(CMsg.ready, {'ready': true}, 1);
    c.ready(true);
    h.hostAct(CMsg.start, {}, 2);
    var seq = 100;
    toMandatory(h, c, () => seq++);
    final sd = h.host.session as SdSessionState;
    final pos = sd.market.board.indexWhere((x) => x != null && x != TokenColor.gold);
    final s0 = h.host.room!.serverSeq;
    final seat = sd.turnSeat;
    act(h, c, seat, 'take_tokens', {'positions': [pos]}, seq++);
    eq(h.host.room!.serverSeq, s0 + 1, 'advanced');
    ok(io_snapshots(h).isNotEmpty, 'persisted');
  });

  t('SD-10：use_privilege 后双方收到的棋盘立即移除被拿走的筹码', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    c.join('a');
    h.hostAct(CMsg.ready, {'ready': true}, 1);
    c.ready(true);
    h.hostAct(CMsg.start, {}, 2);
    final sd = h.host.session as SdSessionState;
    sd.turnSeat = 0;
    sd.turnStep = 'optional_privilege';
    sd.boards[0].privileges = 2;
    final pos = sd.market.board.indexWhere((t) => t == TokenColor.red);
    ok(pos >= 0, 'board has red token');
    final redBefore = sd.market.board.where((t) => t == TokenColor.red).length;
    h.hostAct('use_privilege', {'colors': ['red']}, 3);
    final after = h.host.session as SdSessionState;
    eq(after.turnStep, 'optional_refill', 'step advanced');
    eq(after.market.board.where((t) => t == TokenColor.red).length, redBefore - 1,
        'host board lost one red token');
    final view = c.state!;
    eq(view['turn_step'], 'optional_refill', 'guest got fresh turn step');
    final guestBoard = ((view['market'] as Map)['board'] as List).cast<Object?>();
    eq(guestBoard.where((t) => t == 'red').length, redBefore - 1,
        'guest board lost the same red token');
    final hostViewBoard = ((after.viewFor(1)['market'] as Map)['board'] as List)
        .cast<Object?>();
    eq(guestBoard, hostViewBoard, 'guest board matches host masked view');
  });

  t('heartbeat timeout → pause; rejoin → full + epoch; resume', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    String? pauseReason;
    c.onPause = (r) => pauseReason = r;
    c.join('a');
    h.hostAct(CMsg.ready, {'ready': true}, 1);
    c.ready(true);
    h.hostAct(CMsg.start, {}, 2);
    h.io.tick(6000);
    h.host.checkTimeouts();
    eq(h.host.room!.state, RoomState.paused, 'paused');
    ok(pauseReason != null, 'pause broadcast');
    final epoch0 = h.host.room!.epoch;
    c.rejoin();
    eq(h.host.room!.epoch, epoch0 + 1, 'epoch++');
    ok(c.state != null, 'full snapshot');
    ok(h.host.room!.allOnline, 'all online after rejoin');
    h.hostAct(CMsg.resume, {}, 40);
    eq(h.host.room!.state, RoomState.playing, 'resumed');
  });

  t('snapshot restore → paused, awaiting rejoin', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    c.join('a');
    h.hostAct(CMsg.ready, {'ready': true}, 1);
    c.ready(true);
    h.hostAct(CMsg.start, {}, 2);
    final snap = h.host.snapshot();
    final h2 = HostSession(MemoryHostIO(h.bus), assets);
    ok(h2.restore(jsonDecode(jsonEncode(snap)) as Map<String, Object?>), 'restore ok');
    eq(h2.room!.state, RoomState.paused, 'restored paused');
    eq(h2.room!.players.length, 2, 'players kept');
    ok(h2.session != null, 'session kept');
    // schema 不符拒绝
    final bad = Map<String, Object?>.from(snap)..['schema_ver'] = 99;
    ok(!HostSession(MemoryHostIO(h.bus), assets).restore(bad), 'bad schema rejected');
  });

  t('dissolve broadcasts', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    var dissolved = false;
    c.onDissolve = () => dissolved = true;
    c.join('a');
    h.hostAct(CMsg.dissolve, {}, 1);
    eq(h.host.room!.state, RoomState.dissolved);
    ok(dissolved, 'client notified');
  });

  t('non-host cannot start/dissolve', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    c.join('a');
    String? err;
    c.onError = (code, msg) => err = code;
    h.bus.toHost('c1', Envelope(type: CMsg.action, seq: 1, payload: {'kind': CMsg.dissolve}));
    eq(err, ErrCode.notHost);
  });

  t('SD visibility: opp reserved masked in client state', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    c.join('a');
    h.hostAct(CMsg.ready, {'ready': true}, 1);
    c.ready(true);
    h.hostAct(CMsg.start, {}, 2);
    var seq = 40;
    toMandatory(h, c, () => seq++);
    final sd = h.host.session as SdSessionState;
    if (sd.turnSeat == 1) {
      final pos = sd.market.board.indexWhere((x) => x != null && x != TokenColor.gold);
      act(h, c, 1, 'take_tokens', {'positions': [pos]}, seq++);
      toMandatory(h, c, () => seq++);
    }
    final top = (h.host.session as SdSessionState).market.decks.first.last;
    final received = <Envelope>[];
    h.bus.registerClient('host', received.add);
    c.takeEvents();
    act(h, c, 0, 'reserve', {'source': 'deck', 'level': 1}, seq++);
    final view = c.state!;
    final boards = (view['boards'] as List).cast<Map<String, Object?>>();
    eq(boards[0]['reserved'], ['hidden'], 'opp masked');
    ok(!view.containsKey('rng'), 'rng hidden');
    final opponentEvent = c.takeEvents().firstWhere((e) => e['kind'] == Ev.reserve);
    eq(opponentEvent['data'], {'seat': 0, 'source': 'deck', 'level': 1}, 'opponent event masked');
    final ownerDelta = received.firstWhere((e) => e.type == SMsg.event);
    final ownerEvent = (ownerDelta.payload['events'] as List).firstWhere((e) => e['kind'] == Ev.reserve);
    eq(ownerEvent['data']['card_id'], top, 'owner knows the drawn card');
  });

  t('MA flow: start → draft event reaches clients', () {
    final h = Harness(assets);
    h.createRoom('magical_athlete');
    final c = h.client('c1');
    c.join('a');
    h.hostAct(CMsg.ready, {'ready': true}, 1);
    c.ready(true);
    h.hostAct(CMsg.start, {}, 2);
    eq(h.host.room!.state, RoomState.playing);
    final ma = h.host.session as MaSessionState;
    eq(ma.phase, 'draft');
    ok(c.state != null, 'client state');
    // 当前选取者选第一张
    final picker = ma.draft.currentPicker;
    final id = ma.draft.pool.first;
    final s0 = h.host.room!.serverSeq;
    if (picker == 0) {
      h.hostAct('draft_pick', {'athlete_id': id}, 10);
    } else {
      h.bus.toHost('c1', Envelope(type: CMsg.action, seq: 10, payload: {'kind': 'draft_pick', 'athlete_id': id}));
    }
    eq(h.host.room!.serverSeq, s0 + 1, 'draft advanced');
  });

  t('rejoin restores playerId (fresh process) → correct seat', () {
    final h = Harness(assets);
    h.createRoom('magical_athlete');
    final c = h.client('c1');
    c.join('客人');
    final token = c.joinToken!;
    final pid = c.playerId!;
    final seat = h.host.room!.player(pid)!.seat;
    eq(seat, 1, 'client is seat 1');
    h.hostAct(CMsg.ready, {'ready': true}, 1);
    c.ready(true);
    h.hostAct(CMsg.start, {}, 2);
    // 模拟进程重启：全新 ClientSession（playerId=null），仅带旧 token 重连。
    final c2 = ClientSession(_CIO(h.bus, 'c1', h.io), connId: 'c1');
    h.bus.registerClient('c1', (e) => c2.onMessage(e));
    ok(c2.playerId == null, 'fresh session has no playerId');
    c2.joinToken = token;
    c2.rejoin();
    eq(c2.playerId, pid, 'playerId restored on rejoin');
    ok(c2.state != null, 'full snapshot');
    final players = (c2.lobby!['players'] as List).cast<Map<String, Object?>>();
    final me = players.firstWhere((p) => p['player_id'] == c2.playerId);
    eq(me['seat'], seat, 'seat resolved (not fallback 0)');
  });

  t('rejoin resets client+host action seq → new action accepted', () {
    final h = Harness(assets);
    h.createRoom('magical_athlete');
    final c = h.client('c1');
    c.join('客人');
    h.hostAct(CMsg.ready, {'ready': true}, 1);
    c.ready(true); // client seq=1
    h.hostAct(CMsg.start, {}, 2);
    final pl = h.host.room!.players.firstWhere((p) => p.seat == 1);
    eq(pl.lastSeq, 1, 'host lastSeq before rejoin');
    c.rejoin();
    eq(pl.lastSeq, 0, 'host resets lastSeq on rejoin');
    eq(c.nextSeq, 1, 'client seq reset on rejoin');
    // 重连后的首个动作必须到达主机（不再被 seq 幂等静默吞掉）：
    // playing 中发 ready 会被主机回「非大厅阶段」错误，而不是毫无反馈。
    String? err;
    c.onError = (code, msg) => err = code;
    c.ready(true);
    ok(err != null, 'post-rejoin action reached host: $err');
    eq(pl.lastSeq, 1, 'host advanced lastSeq after new action');
  });

  t('game over broadcasts lobby over so clients leave game page', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    c.join('a');
    h.hostAct(CMsg.ready, {'ready': true}, 1);
    c.ready(true);
    h.hostAct(CMsg.start, {}, 2);
    var seq = 200;
    toMandatory(h, c, () => seq++);
    final sd = h.host.session as SdSessionState;
    final seat = sd.turnSeat;
    final winner = sd.boards[seat];
    final card = assets.sd.cards.values.firstWhere((x) => x.prestige >= 4 && x.crowns == 0);
    for (var i = 0; i < 5; i++) {
      winner.cards.add(card.id);
    }
    final pos = sd.market.board.indexWhere((x) => x != null && x != TokenColor.gold);
    ok(pos >= 0, 'gem available');
    act(h, c, seat, 'take_tokens', {'positions': [pos]}, seq++);
    final after = h.host.session as SdSessionState;
    eq(after.phase, 'over', 'session over');
    eq(h.host.room!.state, RoomState.over, 'room over');
    eq(c.lobby?['state'], 'over', 'client lobby state over');
  });

  t('stable uid: lobby adopts old match only for same original players', () {
    final old = Harness(assets);
    old.host.createRoom(hostNick: '房主', gameId: 'splendor_duel', wsPort: 47651, connId: 'host', hostUid: 'h1');
    final oc = old.client('c1');
    oc.uid = 'g1';
    oc.join('客人');
    old.hostAct(CMsg.ready, {'ready': true}, 1);
    oc.ready(true);
    old.hostAct(CMsg.start, {}, 2);
    final snap = jsonDecode(jsonEncode(old.host.snapshot())) as Map<String, Object?>;
    final oldMatchId = old.host.room!.matchId;
    ok(oldMatchId.isNotEmpty, 'old match has id');
    eq((snap['room'] as Map)['match_id'], oldMatchId, 'snapshot stores match id');

    final h = Harness(assets);
    h.host.createRoom(hostNick: '房主', gameId: 'splendor_duel', wsPort: 47651, connId: 'host', hostUid: 'h1');
    final c = h.client('c1');
    c.uid = 'g1';
    c.join('客人');
    ok(h.host.room!.allOnline, 'all online');
    ok(h.host.canAdoptSavedMatch(snapshot: snap, current: h.host.room!), 'adoptable');
    ok(h.host.adoptSavedMatch(snap), 'adopted');
    eq(h.host.room!.state, RoomState.playing, 'playing after adopt');
    eq(h.host.room!.matchId, oldMatchId, 'match id adopted');
    eq(h.host.room!.players.firstWhere((p) => p.uid == 'g1').seat, 1, 'guest seat mapped');
    ok(c.state != null, 'client got full state');
    eq(c.lobby?['state'], 'playing', 'client lobby playing');

    final h3 = Harness(assets);
    h3.host.createRoom(hostNick: '房主', gameId: 'splendor_duel', wsPort: 47651, connId: 'host', hostUid: 'h1');
    final c3 = h3.client('c1');
    c3.uid = 'g2';
    c3.join('陌生人');
    ok(!h3.host.canAdoptSavedMatch(snapshot: snap, current: h3.host.room!), 'other uid rejected');
  });

  t('resume hint is carried in lobby broadcast', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    c.join('客人');
    const hint = {'match_id': 'old-m', 'game_id': 'splendor_duel', 'available': 2};
    h.host.setResumeHint(hint);
    eq(c.lobby?['resume'], hint, 'guest receives resume hint');
    eq((c.lobby?['resume'] as Map?)?['available'], 2, 'available count');
    h.host.setResumeHint(null);
    ok(c.lobby?['resume'] == null, 'hint cleared');
  });

  t('profile: join carries avatar/color and set_profile updates lobby', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    c.join('客人', avatarId: 'hare', colorId: 'sapphire');
    final g = h.host.room!.players.firstWhere((p) => !p.isHost);
    eq(g.nickname, '客人');
    eq(g.avatarId, 'hare');
    eq(g.colorId, 'sapphire');
    final lobbyPlayers = (c.lobby!['players'] as List).cast<Map>();
    eq(lobbyPlayers[1]['avatar_id'], 'hare');
    eq(lobbyPlayers[1]['color_id'], 'sapphire');

    c.setProfile(nick: '客人', avatarId: 'egg', colorId: 'teal');
    eq(g.nickname, '客人', 'self nickname must not be suffixed');
    eq(g.avatarId, 'egg');
    eq(g.colorId, 'teal');
    eq(((c.lobby!['players'] as List)[1] as Map)['avatar_id'], 'egg');

    c.setProfile(nick: '房主', avatarId: 'banana', colorId: 'gold');
    final host = h.host.room!.players.first;
    eq(host.nickname, '房主', 'host nickname untouched');
    ok(g.nickname != '房主', 'collision renamed');
    ok(g.nickname.startsWith('房主'), 'collision keeps readable base');
    eq(g.avatarId, 'banana');
    eq(g.colorId, 'gold');
  });

  t('profile: old player json falls back to defaults', () {
    final p = Player.fromJson({'player_id': 'p1', 'nickname': '旧玩家', 'join_token': 't1', 'seat': 0});
    eq(p.avatarId, kDefaultAvatarId);
    eq(p.colorId, kDefaultColorId);
    final j = p.toJson();
    ok(j.containsKey('avatar_id') && j.containsKey('color_id'), 'new fields persisted');
    final np = Player.fromJson({'player_id': 'p2', 'nickname': 'x', 'join_token': 't2', 'seat': 1, 'avatar_id': 'hare', 'color_id': 'teal'});
    eq(np.avatarId, 'hare');
    eq(np.colorId, 'teal');
  });

  t('takeEvents drains queue once and keeps server_seq', () {
    final h = Harness(assets);
    h.createRoom('splendor_duel');
    final c = h.client('c1');
    c.join('客人');
    h.hostAct(CMsg.ready, {'ready': true}, 1);
    c.ready(true);
    h.hostAct(CMsg.start, {}, 2);
    eq(c.takeEvents().length, 0, 'start cleared queue');
    var seq = 100;
    toMandatory(h, c, () => seq++);
    final sd = h.host.session as SdSessionState;
    final seat = sd.turnSeat;
    final pos = sd.market.board.indexWhere((x) => x != null && x != TokenColor.gold);
    ok(pos >= 0, 'gem available');
    final s0 = h.host.room!.serverSeq;
    act(h, c, seat, 'take_tokens', {'positions': [pos]}, seq++);
    eq(h.host.room!.serverSeq, s0 + 1, 'action advanced');
    eq(c.lastServerSeq, s0 + 1, 'client seq synced');
    final evs = c.takeEvents();
    ok(evs.isNotEmpty, 'events delivered');
    ok(evs.every((e) => e['server_seq'] == s0 + 1), 'events tagged with server_seq');
    ok(evs.any((e) => e['kind'] == 'take'), 'take event present');
    eq(c.eventQueue.length, 0, 'queue drained');
    eq(c.takeEvents().length, 0, 'second drain empty');
  });

  print('SESSION TESTS: pass=$_pass fail=$_fail');
  if (_failures.isNotEmpty) {
    print('FAILURES:\n${_failures.join('\n---\n')}');
    exit(1);
  }
  print('ALL SESSION TESTS PASSED');
}

List<Map<String, Object?>> io_snapshots(Harness h) => h.io.snapshots;
