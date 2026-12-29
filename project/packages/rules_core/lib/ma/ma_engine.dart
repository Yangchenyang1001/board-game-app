/// Magical Athlete 规则引擎（spec §5 M4；data-model §2）。
/// 纯函数式：applyAction(src, ...) → 新状态 + 事件流；src 不被修改。
/// 一切随机经 Rng；一切能力数值经 AthleteDef.params（零硬编码）。
library;

import '../common/errors.dart';
import '../common/events.dart';
import '../common/rng.dart';
import '../common/schema.dart';
import 'ma_state.dart';

/// 把 'E_CODE: 原因' 拆成 IllegalAction（与 SD 引擎一致，spec §7）。
IllegalAction _illegal(String s) {
  final i = s.indexOf(':');
  if (i < 0) return IllegalAction('E_ILLEGAL', s);
  return IllegalAction(s.substring(0, i).trim(), s.substring(i + 1).trim());
}

class MaEngine {
  final MaDefs defs;
  final int chainLimit;
  MaEngine(this.defs, {this.chainLimit = 64});

  // ---------- 开局 ----------

  MaSessionState setup({required int seed, required int seatCount}) {
    if (seatCount < 2 || seatCount > 6) {
      throw _illegal('E_SEATS: seatCount 须 2..6');
    }
    final rng = Rng(seed);
    final variant = seatCount == 2 ? 'two_player' : 'standard';
    final deck = defs.athletes.keys.toList();
    rng.shuffle(deck);
    final first = _rollFirst(rng, seatCount);
    final picksPerRound = variant == 'two_player' ? 4 : 2;
    final poolSize = picksPerRound * seatCount;
    final pool = deck.take(poolSize).toList();
    deck.removeRange(0, poolSize);
    final order = _snake(first.seat, seatCount, picksPerRound);
    final teams = {for (var s = 0; s < seatCount; s++) s: <String>[]};
    final draft = MaDraft(
      round: 1,
      pool: pool,
      pickOrder: order,
      pickCursor: 0,
      teams: teams,
      firstPickSeat: first.seat,
      firstRolls: first.rolls,
    );
    return MaSessionState(
      variant: variant,
      phase: 'draft',
      raceIndex: 0,
      turnSeat: 0,
      rng: rng,
      draft: draft,
      races: List<MaRace?>.filled(4, null),
      entries: [],
      scores: MaScores(),
      usedAthleteIds: [],
      deck: deck,
    );
  }

  // ---------- 行动入口 ----------

  ({MaSessionState state, List<GameEvent> events}) applyAction(
    MaSessionState src, {
    required int seat,
    required String type,
    Map<String, Object?> payload = const {},
  }) {
    final s = MaSessionState.fromJson(src.toJson());
    final ev = <GameEvent>[];
    // The guard applies to the resolution of one action, not the whole race.
    if (s.phase == 'race') s.race.chainCount = 0;
    _dispatch(s, seat, type, payload, ev);
    return (state: s, events: ev);
  }

  void _dispatch(MaSessionState s, int seat, String type,
      Map<String, Object?> p, List<GameEvent> ev) {
    switch (s.phase) {
      case 'draft':
        _draftPick(s, seat, type, p, ev);
      case 'select':
        _select(s, seat, type, p, ev);
      case 'pre_race':
        _answerPending(s, seat, type, p, ev);
      case 'race':
        _raceAction(s, seat, type, p, ev);
      case 'race_result':
        if (type != 'continue') throw _illegal('E_ACTION: 仅 continue');
        _advanceRaceResult(s, ev);
      case 'final':
        throw _illegal('E_PHASE: 终局无行动');
      default:
        throw _illegal('E_PHASE: ${s.phase}');
    }
  }

  // ---------- 轮抽 ----------

  void _draftPick(MaSessionState s, int seat, String type,
      Map<String, Object?> p, List<GameEvent> ev) {
    if (type != 'draft_pick') throw _illegal('E_ACTION: 需 draft_pick');
    final d = s.draft;
    if (seat != d.currentPicker) throw _illegal('E_TURN: 非当前选取者');
    final id = p['athlete_id'] as String?;
    if (id == null || !d.pool.contains(id)) {
      throw _illegal('E_PICK: 不在明牌池');
    }
    d.pool.remove(id);
    d.teams[seat]!.add(id);
    d.pickCursor++;
    _emit(ev, 'draft_pick', {'seat': seat, 'athlete_id': id, 'round': d.round});
    if (d.pickCursor >= d.pickOrder.length) {
      if (d.round == 1) {
        _draftRound2(s, ev);
      } else {
        s.phase = 'select';
        s.flow = '';
        _emit(ev, 'phase', {'phase': 'select'});
      }
    }
  }

  void _draftRound2(MaSessionState s, List<GameEvent> ev) {
    final d = s.draft;
    final n = s.seatCount;
    final picksPerRound = s.isTwo ? 4 : 2;
    final poolSize = picksPerRound * n;
    final pool = s.deck.take(poolSize).toList();
    s.deck.removeRange(0, poolSize);
    List<int> order;
    int firstSeat;
    if (s.isTwo) {
      order = d.pickOrder.reversed.toList();
      firstSeat = order.first;
    } else {
      firstSeat = (d.firstPickSeat + 1) % n;
      order = _snake(firstSeat, n, picksPerRound);
    }
    d.round = 2;
    d.pool = pool;
    d.pickOrder = order;
    d.pickCursor = 0;
    d.firstPickSeat = firstSeat;
    _emit(ev, 'draft_round', {'round': 2, 'first_pick_seat': firstSeat});
  }

  // ---------- 暗选 ----------

  void _select(MaSessionState s, int seat, String type,
      Map<String, Object?> p, List<GameEvent> ev) {
    if (type != 'select') throw _illegal('E_ACTION: 需 select');
    if (s.selections.containsKey(seat)) throw _illegal('E_DUP: 已确认');
    final ids = (p['athlete_ids'] as List?)?.cast<String>();
    final need = s.isTwo ? 2 : 1;
    if (ids == null || ids.length != need || ids.toSet().length != need) {
      throw _illegal('E_SELECT: 需 $need 名不同运动员');
    }
    for (final id in ids) {
      if (!s.draft.teams[seat]!.contains(id)) {
        throw _illegal('E_SELECT: $id 不在本队');
      }
      if (s.usedAthleteIds.contains(id)) {
        throw _illegal('E_SELECT: $id 已用过');
      }
    }
    s.selections[seat] = ids;
    _emit(ev, 'select_confirmed', {'seat': seat});
    if (s.selections.length == s.seatCount) _reveal(s, ev);
  }

  void _reveal(MaSessionState s, List<GameEvent> ev) {
    final ri = s.raceIndex;
    final track = defs.track(ri);
    final positions = <String, int>{};
    for (var seat = 0; seat < s.seatCount; seat++) {
      final ids = s.selections[seat]!;
      for (var slot = 0; slot < ids.length; slot++) {
        final id = ids[slot];
        s.entries.add(MaEntry(seat, id, ri, slot));
        s.usedAthleteIds.add(id);
        positions[id] = 0;
      }
    }
    _emit(ev, 'reveal', {
      'race_index': ri,
      'entries': [for (final e in s.entriesOf(ri, 0)) e.toJson()],
    });
    s.selections.clear();
    final firstSeat = _raceFirstSeat(s, ri);
    final race = MaRace(
      face: track.face,
      positions: positions,
      tripped: [],
      eliminated: [],
      finishedOrder: [],
      starsTaken: {},
      firstSeat: firstSeat,
      racerOrder: null,
      turnStep: s.isTwo ? 'order_select' : 'single',
    );
    s.races[ri] = race;
    // Sisyphus 赛前积分片
    for (final e in _raceEntries(s, ri)) {
      if (_baseId(s, e.athleteId) == 'sisyphus') {
        final v = defs.athlete('sisyphus').pInt('start_chips');
        s.scores.addBronze(e.seat, v);
        _emit(ev, 'chip', {'seat': e.seat, 'kind': 'bronze', 'delta': v, 'why': 'sisyphus'});
      }
    }
    // Egg / Twin 赛前选取（按座序、slot 序）
    for (final e in _raceEntries(s, ri)) {
      final base = _baseId(s, e.athleteId);
      if (base == 'egg') {
        final cnt = defs.athlete('egg').pInt('draw_count');
        final drawn = s.deck.take(cnt).toList();
        s.deck.removeRange(0, drawn.length);
        if (drawn.isEmpty) {
          _emit(ev, 'log', {'text': 'Egg 无牌可抽，能力失效'});
        } else {
          s.pending.add(MaPending('egg_pick', e.seat,
              athlete: e.athleteId, data: {'options': drawn, 'drawn': drawn}));
        }
      } else if (base == 'twin') {
        final opts = _pastWinners(s);
        if (opts.isEmpty) {
          _emit(ev, 'log', {'text': 'Twin 无既往胜者可选，跳过'});
        } else {
          s.pending.add(MaPending('twin_pick', e.seat,
              athlete: e.athleteId, data: {'options': opts, 'skippable': true}));
        }
      }
    }
    s.phase = 'pre_race';
    s.flow = 'pre_race';
    _emit(ev, 'phase', {'phase': 'pre_race'});
    if (s.pending.isEmpty) _startRace(s, ev);
  }

  List<MaEntry> _raceEntries(MaSessionState s, int ri) =>
      s.entries.where((e) => e.raceIndex == ri).toList()
        ..sort((a, b) => a.seat != b.seat ? a.seat.compareTo(b.seat) : a.slot.compareTo(b.slot));

  List<String> _pastWinners(MaSessionState s) {
    final out = <String>[];
    for (final w in s.pastWinnerAthletes) {
      if (w.isNotEmpty && !out.contains(w[0])) out.add(w[0]);
    }
    return out;
  }

  int _raceFirstSeat(MaSessionState s, int ri) {
    if (ri == 0) return _rollFirst(s.rng, s.seatCount).seat;
    final prev = s.races[ri - 1]!;
    if (s.isTwo) {
      final gain = _prevRaceGain(s, ri - 1);
      final seats = [for (var x = 0; x < s.seatCount; x++) x];
      seats.sort((a, b) => (gain[a] ?? 0).compareTo(gain[b] ?? 0));
      final lo = gain[seats[0]] ?? 0;
      final tied = seats.where((x) => (gain[x] ?? 0) == lo).toList();
      if (tied.length == 1) return tied[0];
      return _rollAmong(s.rng, tied);
    }
    if (prev.eliminated.isNotEmpty) return s.seatOf(prev.eliminated[0]);
    // 最终位置最落后座
    final entries = _raceEntries(s, ri - 1);
    var minPos = 1 << 30;
    for (final e in entries) {
      final p = prev.positions[e.athleteId] ?? 0;
      if (p < minPos) minPos = p;
    }
    final tied = <int>[];
    for (final e in entries) {
      if ((prev.positions[e.athleteId] ?? 0) == minPos && !tied.contains(e.seat)) {
        tied.add(e.seat);
      }
    }
    if (tied.length == 1) return tied[0];
    return _rollAmong(s.rng, tied);
  }

  Map<int, int> _prevRaceGain(MaSessionState s, int ri) {
    final prev = s.races[ri]!;
    final gain = <int, int>{};
    if (prev.finishedOrder.isNotEmpty) {
      final g = defs.chips.goldStack[ri];
      final seat = s.seatOf(prev.finishedOrder[0]);
      gain[seat] = (gain[seat] ?? 0) + g;
      if (prev.finishedOrder.length >= 2) {
        final sv = defs.chips.silverStack[ri];
        final seat2 = s.seatOf(prev.finishedOrder[1]);
        gain[seat2] = (gain[seat2] ?? 0) + sv;
      }
    }
    return gain;
  }

  // ---------- 赛前应答 / 开局 ----------

  void _startRace(MaSessionState s, List<GameEvent> ev) {
    s.phase = 'race';
    s.turnSeat = s.race.firstSeat;
    _emit(ev, 'turn', {'seat': s.turnSeat, 'race_index': s.raceIndex});
    if (s.isTwo) {
      s.race.turnStep = 'order_select';
      s.flow = '';
    } else {
      final e = _raceEntries(s, s.raceIndex).firstWhere((x) => x.seat == s.turnSeat);
      s.currentAthlete = e.athleteId;
      _startRacerTurn(s, ev, e.athleteId);
    }
  }

  // ---------- 竞速行动 ----------

  void _raceAction(MaSessionState s, int seat, String type,
      Map<String, Object?> p, List<GameEvent> ev) {
    if (s.pending.isNotEmpty) {
      _answerPending(s, seat, type, p, ev);
      return;
    }
    final r = s.race;
    switch (type) {
      case 'set_order':
        if (!s.isTwo || r.turnStep != 'order_select' || seat != s.turnSeat) {
          throw _illegal('E_ACTION: 非设序时机');
        }
        _setOrder(s, seat, p, ev);
      case 'roll':
        if (s.flow != 'roll_wait' || seat != s.turnSeat) {
          throw _illegal('E_ACTION: 非掷骰时机');
        }
        _roll(s, ev);
      case 'legs':
        if (s.flow != 'roll_wait' || seat != s.turnSeat) {
          throw _illegal('E_ACTION: 非主移动时机');
        }
        if (resolverOf(s, s.currentAthlete!) != 'legs') {
          throw _illegal('E_ACTION: 无 Legs 能力');
        }
        _doMainMove(s, ev, s.currentAthlete!, defs.athlete('legs').pInt('spaces'), false);
      case 'flip_flop':
        if (s.flow != 'roll_wait' || seat != s.turnSeat) {
          throw _illegal('E_ACTION: 非主移动时机');
        }
        if (resolverOf(s, s.currentAthlete!) != 'flip_flop') {
          throw _illegal('E_ACTION: 无 Flip Flop 能力');
        }
        _flipFlop(s, p, ev);
      default:
        throw _illegal('E_ACTION: 未知 $type');
    }
  }

  void _setOrder(MaSessionState s, int seat, Map<String, Object?> p,
      List<GameEvent> ev) {
    final order = (p['order'] as List?)?.cast<String>();
    final mine = _raceEntries(s, s.raceIndex)
        .where((e) => e.seat == seat && _isActive(s, e.athleteId))
        .map((e) => e.athleteId)
        .toList();
    if (order == null || order.length != mine.length ||
        !order.every(mine.contains) || order.toSet().length != order.length) {
      throw _illegal('E_ORDER: 须为本座活跃运动员的排列');
    }
    s.race.racerOrder = order;
    s.race.turnStep = 'racer_1';
    _emit(ev, 'order_select', {'seat': seat, 'order': order});
    s.currentAthlete = order[0];
    _startRacerTurn(s, ev, order[0]);
  }

  void _roll(MaSessionState s, List<GameEvent> ev) {
    final a = s.currentAthlete!;
    s.rollValue = s.rng.die();
    _emit(ev, 'dice', {'seat': s.turnSeat, 'athlete': a, 'value': s.rollValue});
    s.flow = 'post_roll';
    _seedPostRoll(s, ev, a);
    if (s.pending.isEmpty) _finalizeRoll(s, ev);
  }

  void _flipFlop(MaSessionState s, Map<String, Object?> p,
      List<GameEvent> ev) {
    final a = s.currentAthlete!;
    final target = p['target'] as String?;
    if (target == null || target == a || !_isActive(s, target)) {
      throw _illegal('E_TARGET: 须为另一活跃选手');
    }
    final r = s.race;
    final pa = r.positions[a]!;
    final pb = r.positions[target]!;
    r.positions[a] = pb;
    r.positions[target] = pa;
    _emit(ev, 'warp', {'athlete': a, 'from': pa, 'to': pb, 'why': 'flip_flop'});
    _emit(ev, 'warp', {'athlete': target, 'from': pb, 'to': pa, 'why': 'flip_flop'});
    powerHappened(s, ev, a);
    _onStop(s, ev, a, null);
    if (s.phase == 'race') _onStop(s, ev, target, null);
    if (s.phase != 'race') return;
    _endRacerTurn(s, ev);
  }

  // ---------- racer 回合 ----------

  void _startRacerTurn(MaSessionState s, List<GameEvent> ev, String a) {
    if (_onlyHareRemains(s)) {
      _endRace(s, ev);
      return;
    }
    final r = s.race;
    r.turnStartPos[a] = r.positions[a]!;
    r.rerollUsed.remove(a);
    r.rerollUsed.remove('dm:$a');
    r.geniusPredict.remove(a);
    r.skipMain = false;
    r.alchemistAccepted = false;
    r.rocketAccepted = false;
    s.currentAthlete = a;
    final wasTripped = r.tripped.remove(a);
    if (wasTripped) {
      r.skipMain = true;
      _emit(ev, 'log', {'text': '$a 从绊倒恢复，整回合跳过'});
    }
    if (!wasTripped) {
      if (resolverOf(s, a) == 'hare') {
        final lead = leaders(s);
        if (lead.length == 1 && lead[0] == a) r.skipMain = true;
      }
      if (resolverOf(s, a) == 'mastermind' && !r.mastermindDone) {
        s.pending.add(MaPending('mastermind_predict', s.seatOf(a),
            athlete: a, data: {'options': activeRacers(s)}));
      }
      _preMoveAutos(s, ev, a);
      if (s.phase != 'race') return;
      _seedPreMoveAsks(s, ev, a);
    }
    s.flow = 'pre_move';
    if (s.pending.isEmpty) _afterPreMove(s, ev);
  }

  void _preMoveAutos(MaSessionState s, List<GameEvent> ev, String a) {
    final ro = resolverOf(s, a);
    if (ro == 'lovable_loser') {
      final last = lastPlace(s);
      if (last.length == 1 && last[0] == a) {
        final v = defs.athlete('lovable_loser').pInt('chip_value');
        s.scores.addBronze(s.seatOf(a), v);
        _emit(ev, 'chip', {'seat': s.seatOf(a), 'kind': 'bronze', 'delta': v, 'why': 'lovable_loser'});
        powerHappened(s, ev, a);
      }
    }
    if (s.phase != 'race') return;
    if (ro == 'party_animal') {
      final attract = defs.athlete('party_animal').pInt('attract_spaces');
      final pa = s.race.positions[a]!;
      for (final o in activeRacers(s)) {
        if (o == a) continue;
        final po = s.race.positions[o]!;
        final dir = pa > po ? 1 : (pa < po ? -1 : 0);
        if (dir != 0) moveRacer(s, ev, o, dir * attract);
        if (s.phase != 'race') return;
      }
      powerHappened(s, ev, a);
    }
  }

  void _seedPreMoveAsks(MaSessionState s, List<GameEvent> ev, String a) {
    final r = s.race;
    if (_baseId(s, a) == 'copycat') {
      final lead = leaders(s);
      final choice = r.copycatChoice;
      final needPick = lead.length > 1 &&
          (choice == null || !lead.contains(choice) || choice == a);
      if (needPick) {
        s.pending.add(MaPending('copycat_pick', s.seatOf(a),
            athlete: a, data: {'options': lead.where((x) => x != a).toList()}));
      }
    }
    final ro = resolverOf(s, a);
    if (ro == 'genius') {
      s.pending.add(MaPending('genius_predict', s.seatOf(a),
          athlete: a, data: {'values': [1, 2, 3, 4, 5, 6], 'skippable': true}));
    }
    if (ro == 'cheerleader') {
      s.pending.add(MaPending('cheerleader', s.seatOf(a),
          athlete: a, data: {'skippable': true}));
    }
    if (ro == 'hypnotist') {
      s.pending.add(MaPending('hypnotist', s.seatOf(a),
          athlete: a,
          data: {'options': activeRacers(s).where((x) => x != a).toList(), 'skippable': true}));
    }
    if (ro == 'third_wheel') {
      final opts = _spacesWithCount(s, defs.athlete('third_wheel').pInt('exact_racers'));
      s.pending.add(MaPending('third_wheel', s.seatOf(a),
          athlete: a, data: {'options': opts, 'skippable': true}));
    }
  }

  void _afterPreMove(MaSessionState s, List<GameEvent> ev) {
    if (s.phase != 'race') return;
    if (s.race.skipMain) {
      _emit(ev, 'log', {'text': '${s.currentAthlete} 跳过主移动'});
      _endRacerTurn(s, ev);
    } else {
      s.flow = 'roll_wait';
    }
  }

  void _seedPostRoll(MaSessionState s, List<GameEvent> ev, String a) {
    final r = s.race;
    final v = s.rollValue!;
    final ro = resolverOf(s, a);
    if (ro == 'alchemist') {
      final triggers = (defs.athlete('alchemist').params['trigger_rolls'] as List).cast<int>();
      if (triggers.contains(v)) {
        s.pending.add(MaPending('alchemist', s.seatOf(a), athlete: a, data: {'skippable': true}));
      }
    }
    if (ro == 'rocket_scientist') {
      s.pending.add(MaPending('rocket_scientist', s.seatOf(a), athlete: a, data: {'skippable': true}));
    }
    if (ro == 'magician') {
      final max = defs.athlete('magician').pInt('max_rerolls');
      if ((r.rerollUsed[a] ?? 0) < max) {
        s.pending.add(MaPending('reroll_magician', s.seatOf(a), athlete: a, data: {'skippable': true}));
      }
    }
    final dm = activeRacers(s).where((x) => resolverOf(s, x) == 'dicemonger').toList();
    if (dm.isNotEmpty) {
      final per = defs.athlete('dicemonger').pInt('rerolls_per_turn');
      if ((r.rerollUsed['dm:$a'] ?? 0) < per) {
        s.pending.add(MaPending('reroll_dicemonger', s.seatOf(a), athlete: a, data: {'skippable': true}));
      }
    }
  }

  void _finalizeRoll(MaSessionState s, List<GameEvent> ev) {
    if (s.phase != 'race') return;
    final a = s.currentAthlete!;
    final r = s.race;
    final v = s.rollValue!;
    if (r.geniusPredict[a] == v) {
      s.extraTurnSeat = s.seatOf(a);
      _emit(ev, 'genius', {'athlete': a, 'value': v});
    }
    // Sisyphus 掷 6：warp 回起点 + 扣分，仍保留主移动（Q20）
    if (resolverOf(s, a) == 'sisyphus' && v == defs.athlete('sisyphus').pInt('trigger_roll')) {
      warpRacer(s, ev, a, 0);
      final seat = s.seatOf(a);
      final lose = defs.athlete('sisyphus').pInt('lose_chips');
      final cur = s.scores.bronze[seat] ?? 0;
      if (cur > 0) {
        final d = lose > cur ? cur : lose;
        s.scores.bronze[seat] = cur - d;
        _emit(ev, 'chip', {'seat': seat, 'kind': 'bronze', 'delta': -d, 'why': 'sisyphus'});
      }
      powerHappened(s, ev, a);
      if (s.phase != 'race') return;
    }
    // Inchworm：他人掷 1 → 取消主移动，蠕虫移 1
    var cancelMain = false;
    for (final o in activeRacers(s)) {
      if (o == a) continue;
      if (resolverOf(s, o) == 'inchworm' && v == defs.athlete('inchworm').pInt('trigger_roll')) {
        moveRacer(s, ev, o, defs.athlete('inchworm').pInt('spaces'));
        powerHappened(s, ev, o);
        cancelMain = true;
        if (s.phase != 'race') return;
      }
    }
    // Lackey：他人掷 6 → 先移 2
    for (final o in activeRacers(s)) {
      if (o == a) continue;
      if (resolverOf(s, o) == 'lackey' && v == defs.athlete('lackey').pInt('trigger_roll')) {
        moveRacer(s, ev, o, defs.athlete('lackey').pInt('spaces'));
        powerHappened(s, ev, o);
        if (s.phase != 'race') return;
      }
    }
    // Skipper：任何人掷 1 → 插队
    for (final o in activeRacers(s)) {
      if (resolverOf(s, o) == 'skipper' && v == defs.athlete('skipper').pInt('trigger_roll')) {
        s.skipperQueued = true;
      }
    }
    if (cancelMain) {
      _emit(ev, 'log', {'text': '$a 主移动被 Inchworm 取消'});
      _endRacerTurn(s, ev);
      return;
    }
    var base = v;
    var tripAfter = false;
    if (r.alchemistAccepted) base = defs.athlete('alchemist').pInt('spaces');
    if (r.rocketAccepted) {
      base = v * defs.athlete('rocket_scientist').pInt('multiplier');
      tripAfter = true;
    }
    _doMainMove(s, ev, a, base, tripAfter);
  }

  void _doMainMove(MaSessionState s, List<GameEvent> ev, String a,
      int base, bool tripAfter) {
    if (s.phase != 'race') return;
    final gunkEvents = <String>[];
    final spaces = base + _modifiers(s, a, gunkEvents);
    if (spaces <= 0) {
      _emit(ev, 'log', {'text': '$a 主移动格数≤0，不动'});
      for (final g in gunkEvents) powerHappened(s, ev, g);
      if (tripAfter) trip(s, ev, a);
      if (s.phase != 'race') return;
      _endRacerTurn(s, ev);
      return;
    }
    moveRacer(s, ev, a, spaces, main: true);
    for (final g in gunkEvents) powerHappened(s, ev, g);
    if (s.phase != 'race') return;
    if (tripAfter) trip(s, ev, a);
    s.flow = 'move_done';
    if (s.pending.isEmpty) _endRacerTurn(s, ev);
  }

  int _modifiers(MaSessionState s, String a, List<String> gunkEvents) {
    final r = s.race;
    final pa = r.positions[a]!;
    var m = 0;
    for (final o in activeRacers(s)) {
      final ro = resolverOf(s, o);
      if (ro == 'coach' && r.positions[o] == pa) {
        m += defs.athlete('coach').pInt('bonus');
      }
      if (ro == 'gunk' && o != a) {
        m += defs.athlete('gunk').pInt('penalty');
        gunkEvents.add(o);
      }
    }
    final ra = resolverOf(s, a);
    if (ra == 'hare') m += defs.athlete('hare').pInt('bonus');
    if (ra == 'blimp') {
      final corner = defs.track(s.raceIndex).corner2Index;
      final start = r.turnStartPos[a] ?? pa;
      if (corner == null) {
        m += defs.athlete('blimp').pInt('bonus_before'); // D-03 占位默认
      } else {
        m += start < corner
            ? defs.athlete('blimp').pInt('bonus_before')
            : defs.athlete('blimp').pInt('bonus_after');
      }
    }
    if (ra == 'party_animal') {
      final others = activeOnSpace(s, pa).where((x) => x != a).length;
      m += others * defs.athlete('party_animal').pInt('bonus_per_racer');
    }
    return m;
  }

  // ---------- 移动 / 越线 / 停止 ----------

  bool _blocksOvershoot(MaSessionState s, String athlete, int to) =>
      to > defs.track(s.raceIndex).length &&
      activeRacers(s).any((other) =>
          other != athlete && resolverOf(s, other) == 'stickler');

  void moveRacer(MaSessionState s, List<GameEvent> ev, String a,
      int spaces, {bool main = false,
      Set<(String, String, int)>? pushbacks}) {
    if (spaces == 0 || s.phase != 'race') return;
    final r = s.race;
    final track = defs.track(s.raceIndex);
    final from = r.positions[a]!;
    var to = from + spaces;
    if (spaces > 0 && _blocksOvershoot(s, a, to)) {
      _emit(ev, 'log', {'text': '$a 超过终点，Stickler 取消移动'});
      return;
    }
    if (resolverOf(s, a) == 'leaptoad' && spaces > 0) {
      var cursor = from;
      var remaining = spaces;
      while (remaining > 0) {
        cursor++;
        if (cursor >= track.length) break;
        if (_occupiedByOther(s, cursor, a)) {
          powerHappened(s, ev, a, pushbacks: pushbacks);
          if (s.phase != 'race') return;
          continue;
        }
        remaining--;
      }
      to = cursor > track.length ? track.length : cursor;
      if (_blocksOvershoot(s, a, to)) {
        _emit(ev, 'log', {'text': '$a Leaptoad 超过终点，Stickler 取消'});
        return;
      }
    }
    if (spaces > 0) {
      for (final o in activeRacers(s)) {
        if (o == a) continue;
        final po = r.positions[o]!;
        if (from < po && to > po) {
          if (resolverOf(s, o) == 'banana') {
            trip(s, ev, a);
            powerHappened(s, ev, o, pushbacks: pushbacks);
          }
          if (resolverOf(s, a) == 'centaur') {
            moveRacer(s, ev, o, defs.athlete('centaur').pInt('spaces'),
                pushbacks: pushbacks);
            powerHappened(s, ev, a, pushbacks: pushbacks);
            if (s.phase != 'race') return;
          }
        }
      }
    }
    r.positions[a] = to.clamp(0, track.length);
    _emit(ev, 'move', {'athlete': a, 'from': from, 'to': r.positions[a], 'main': main});
    if (r.positions[a]! >= track.length) {
      _crossFinish(s, ev, a);
      return;
    }
    _onStop(s, ev, a, from, pushbacks);
  }

  void warpRacer(MaSessionState s, List<GameEvent> ev, String a, int to) {
    if (s.phase != 'race') return;
    final r = s.race;
    final track = defs.track(s.raceIndex);
    final from = r.positions[a]!;
    r.positions[a] = to.clamp(0, track.length);
    _emit(ev, 'warp', {'athlete': a, 'from': from, 'to': r.positions[a]});
    if (r.positions[a]! >= track.length) {
      _crossFinish(s, ev, a);
      return;
    }
    _onStop(s, ev, a, null);
  }

  void _crossFinish(MaSessionState s, List<GameEvent> ev, String a) {
    final r = s.race;
    if (r.finishedOrder.contains(a)) return;
    r.finishedOrder.add(a);
    _emit(ev, 'finish', {'athlete': a, 'place': r.finishedOrder.length});
    // Mastermind 预测命中（仅当 a 为首位冲线者）
    if (r.finishedOrder.length == 1) {
      for (final entry in r.predictions.entries) {
        final p = entry.key;
        if (entry.value == a && (p == a || _isActive(s, p))) {
          _endRace(s, ev, forcedOrder: [a, p]);
          return;
        }
      }
    }
    if (r.finishedOrder.length >= 2) {
      _endRace(s, ev);
      return;
    }
    if (activeRacers(s).isEmpty) _endRace(s, ev);
  }

  void _onStop(MaSessionState s, List<GameEvent> ev, String a, int? fromPos,
      [Set<(String, String, int)>? pushbacks]) {
    if (s.phase != 'race') return;
    final r = s.race;
    final track = defs.track(s.raceIndex);
    final p = r.positions[a]!;
    if (p >= track.length) return;
    final sq = track.squareAt(p);
    switch (sq.type) {
      case SquareType.arrow:
        moveRacer(s, ev, a, sq.param ?? 0, pushbacks: pushbacks);
        return;
      case SquareType.trip:
        trip(s, ev, a);
      case SquareType.star:
        r.starsTaken[a] = (r.starsTaken[a] ?? 0) + 1;
        s.scores.addBronze(s.seatOf(a), 1);
        _emit(ev, 'star', {'athlete': a, 'seat': s.seatOf(a)});
      case SquareType.mud:
        if (p == 0) return;
        moveRacer(s, ev, a, sq.param ?? -1, pushbacks: pushbacks);
        return;
      default:
        break;
    }
    if (s.phase != 'race') return;
    // Huge Baby 推后（不算移动，视为停在新格 → Q17）
    for (final baby in activeRacers(s)) {
      if (baby == a) continue;
      if (resolverOf(s, baby) == 'huge_baby' && r.positions[baby] == p && p > 0) {
        final behind = defs.athlete('huge_baby').pInt('behind_spaces');
        final np = (p - behind).clamp(0, track.length);
        r.positions[a] = np;
        _emit(ev, 'pushback', {'athlete': a, 'from': p, 'to': np, 'by': baby});
        final chain = pushbacks ?? <(String, String, int)>{};
        final trigger = (baby, a, p);
        // The pushback still stands when a Scoocher re-enters this same square.
        if (!chain.add(trigger)) return;
        powerHappened(s, ev, baby, pushbacks: chain);
        if (_isActive(s, a) && r.positions[a] == np) {
          _onStop(s, ev, a, null, chain);
        }
        chain.remove(trigger);
        return;
      }
    }
    // Mouth 淘汰
    if (resolverOf(s, a) == 'mouth') {
      final others = activeSharing(s, p, a);
      if (others.length == defs.athlete('mouth').pInt('exact_other_racers')) {
        final victim = others[0];
        r.eliminated.add(victim);
        _emit(ev, 'eliminated', {'athlete': victim, 'by': a});
        powerHappened(s, ev, a, pushbacks: pushbacks);
        if (s.phase != 'race') return;
      }
    }
    // Romantic：任何停格恰有 1 名其他选手 → 移 2
    if (activeOnSpace(s, p).length == 2) {
      for (final rom in activeRacers(s)) {
        if (resolverOf(s, rom) == 'romantic') {
          moveRacer(s, ev, rom, defs.athlete('romantic').pInt('spaces'),
              pushbacks: pushbacks);
          powerHappened(s, ev, rom, pushbacks: pushbacks);
          if (s.phase != 'race') return;
        }
      }
    }
    // Baba Yaga 互绊
    for (final baba in activeRacers(s)) {
      if (resolverOf(s, baba) != 'baba_yaga') continue;
      if (baba == a) {
        for (final o in activeSharing(s, p, a)) {
          trip(s, ev, o);
        }
        if (activeSharing(s, p, a).isNotEmpty) {
          powerHappened(s, ev, a, pushbacks: pushbacks);
        }
      } else if (r.positions[baba] == p) {
        trip(s, ev, a);
        powerHappened(s, ev, baba, pushbacks: pushbacks);
      }
      if (s.phase != 'race') return;
    }
    // Suckerfish 跟随询问（仅移动触发，warp 不触发）
    if (fromPos != null) {
      for (final sf in activeRacers(s)) {
        if (sf == a) continue;
        if (resolverOf(s, sf) == 'suckerfish' && r.positions[sf] == fromPos) {
          s.pending.add(MaPending('suckerfish', s.seatOf(sf),
              athlete: sf, data: {'mover': a, 'dest': p, 'skippable': true}));
        }
      }
    }
    // Duelist 询问（稳定点）
    for (final dl in activeRacers(s)) {
      if (resolverOf(s, dl) != 'duelist') continue;
      if (r.positions[dl] != p) continue;
      final targets = activeSharing(s, p, dl)
          .where((target) => _canDuelMove(s, dl, target))
          .toList();
      if (targets.isNotEmpty) {
        s.pending.add(MaPending('duel', s.seatOf(dl),
            athlete: dl, data: {'targets': targets, 'skippable': true}));
      }
    }
  }

  void trip(MaSessionState s, List<GameEvent> ev, String a) {
    final r = s.race;
    if (!r.tripped.contains(a)) {
      r.tripped.add(a);
      _emit(ev, 'trip', {'athlete': a});
    }
  }

  void powerHappened(MaSessionState s, List<GameEvent> ev, String a,
      {Set<(String, String, int)>? pushbacks}) {
    if (s.phase != 'race') return;
    final r = s.race;
    r.chainCount++;
    if (r.chainCount > chainLimit) {
      _endRace(s, ev, loop: true);
      return;
    }
    for (final sc in activeRacers(s)) {
      if (sc == a) continue;
      if (resolverOf(s, sc) == 'scoocher') {
        moveRacer(s, ev, sc, defs.athlete('scoocher').pInt('spaces'),
            pushbacks: pushbacks);
        if (s.phase != 'race') return;
      }
    }
  }

  // ---------- 回合结束 / 顺位 ----------

  void _endRacerTurn(MaSessionState s, List<GameEvent> ev) {
    if (s.phase != 'race') return;
    final a = s.currentAthlete!;
    final r = s.race;
    final start = r.turnStartPos[a] ?? r.positions[a]!;
    for (final h in activeRacers(s)) {
      if (resolverOf(s, h) == 'heckler') {
        if ((r.positions[a]! - start).abs() <= defs.athlete('heckler').pInt('distance_threshold')) {
          moveRacer(s, ev, h, defs.athlete('heckler').pInt('spaces'));
          powerHappened(s, ev, h);
          if (s.phase != 'race') return;
        }
      }
    }
    s.flow = 'turn_end';
    if (s.pending.isEmpty) _advanceTurn(s, ev);
  }

  void _advanceTurn(MaSessionState s, List<GameEvent> ev) {
    if (s.phase != 'race') return;
    final r = s.race;
    if (s.isTwo && r.turnStep == 'racer_1') {
      if (r.racerOrder != null && r.racerOrder!.length > 1) {
        r.turnStep = 'racer_2';
        final a = r.racerOrder![1];
        if (_isActive(s, a)) {
          _startRacerTurn(s, ev, a);
        } else {
          _advanceSeat(s, ev);
        }
      } else {
        _advanceSeat(s, ev);
      }
      return;
    }
    _advanceSeat(s, ev);
  }

  void _advanceSeat(MaSessionState s, List<GameEvent> ev) {
    if (s.phase != 'race') return;
    if (_onlyHareRemains(s)) {
      _endRace(s, ev);
      return;
    }
    final n = s.seatCount;
    int next;
    if (s.extraTurnSeat != null) {
      next = s.extraTurnSeat!;
      s.extraTurnSeat = null;
    } else if (s.skipperQueued) {
      final sk = activeRacers(s).where((x) => resolverOf(s, x) == 'skipper').toList();
      if (sk.isNotEmpty) {
        next = s.seatOf(sk[0]);
        s.skipperReturn = (next + 1) % n;
      } else {
        next = (s.turnSeat + 1) % n;
      }
      s.skipperQueued = false;
    } else if (s.skipperReturn != null) {
      next = s.skipperReturn!;
      s.skipperReturn = null;
    } else {
      next = (s.turnSeat + 1) % n;
    }
    var found = false;
    for (var i = 0; i < n; i++) {
      if (_seatHasActive(s, next)) {
        found = true;
        break;
      }
      next = (next + 1) % n;
    }
    if (!found) {
      _endRace(s, ev);
      return;
    }
    s.turnSeat = next;
    _emit(ev, 'turn', {'seat': next, 'race_index': s.raceIndex});
    if (s.isTwo) {
      s.race.turnStep = 'order_select';
      s.race.racerOrder = null;
      s.flow = '';
    } else {
      final e = _raceEntries(s, s.raceIndex).firstWhere((x) => x.seat == next);
      _startRacerTurn(s, ev, e.athleteId);
    }
  }

  bool _seatHasActive(MaSessionState s, int seat) =>
      _raceEntries(s, s.raceIndex).any((e) => e.seat == seat && _isActive(s, e.athleteId));

  bool _onlyHareRemains(MaSessionState s) {
    final racers = activeRacers(s);
    return racers.length == 1 && resolverOf(s, racers.single) == 'hare';
  }

  // ---------- 结算 ----------

  void _endRace(MaSessionState s, List<GameEvent> ev,
      {List<String>? forcedOrder, bool loop = false}) {
    final r = s.race;
    if (forcedOrder != null) r.finishedOrder = forcedOrder;
    r.endedByLoop = loop;
    final ri = s.raceIndex;
    if (r.finishedOrder.isNotEmpty) {
      final g = defs.chips.goldStack[ri];
      final seat = s.seatOf(r.finishedOrder[0]);
      s.scores.gold[seat] = (s.scores.gold[seat] ?? 0) + g;
      _emit(ev, 'chip', {'seat': seat, 'kind': 'gold', 'delta': g, 'race': ri});
      if (r.finishedOrder.length >= 2) {
        final sv = defs.chips.silverStack[ri];
        final seat2 = s.seatOf(r.finishedOrder[1]);
        s.scores.silver[seat2] = (s.scores.silver[seat2] ?? 0) + sv;
        _emit(ev, 'chip', {'seat': seat2, 'kind': 'silver', 'delta': sv, 'race': ri});
      }
    }
    s.pastWinnerAthletes.add(List<String>.from(r.finishedOrder));
    if (r.finishedOrder.isNotEmpty) s.pastWinners.add(s.seatOf(r.finishedOrder[0]));
    s.phase = 'race_result';
    s.flow = '';
    s.pending.clear();
    _emit(ev, 'race_end', {
      'race_index': ri,
      'order': r.finishedOrder,
      'loop': loop,
    });
  }

  void _advanceRaceResult(MaSessionState s, List<GameEvent> ev) {
    if (s.raceIndex < 3) {
      s.raceIndex++;
      s.phase = 'select';
      s.selections.clear();
      s.flow = '';
      _emit(ev, 'phase', {'phase': 'select', 'race_index': s.raceIndex});
    } else {
      s.phase = 'final';
      final ranking = [for (var x = 0; x < s.seatCount; x++) x]
        ..sort((a, b) => s.scores.total(b).compareTo(s.scores.total(a)));
      _emit(ev, 'final_result', {
        'ranking': ranking,
        'totals': {for (var x = 0; x < s.seatCount; x++) '$x': s.scores.total(x)},
      });
    }
  }

  // ---------- 待决应答 ----------

  void _answerPending(MaSessionState s, int seat, String type,
      Map<String, Object?> p, List<GameEvent> ev) {
    if (s.pending.isEmpty) throw _illegal('E_ACTION: 无待决');
    final head = s.pending[0];
    if (head.seat != seat) throw _illegal('E_TURN: 非应答者');
    final skip = p['skip'] == true;
    if (type != head.kind && !skip) {
      throw _illegal('E_ACTION: 需 ${head.kind}');
    }
    final skippable = head.data['skippable'] == true;
    if (skip && !skippable && head.kind != 'genius_predict') {
      throw _illegal('E_ACTION: 不可跳过');
    }
    s.pending.removeAt(0);
    _resolvePending(s, head, type, p, skip, ev);
    if (s.phase == 'final' || s.phase == 'race_result') return;
    _resume(s, ev);
  }

  void _resolvePending(MaSessionState s, MaPending h, String type,
      Map<String, Object?> p, bool skip, List<GameEvent> ev) {
    final a = h.athlete;
    switch (h.kind) {
      case 'egg_pick':
        final drawn = (h.data['drawn'] as List).cast<String>();
        final choice = p['athlete_id'] as String?;
        if (choice == null || !drawn.contains(choice)) {
          throw _illegal('E_PICK: 须选抽到的牌');
        }
        s.race.powers[a!] = choice;
        for (final d in drawn) {
          if (d != choice) s.deck.add(d);
        }
        _emit(ev, 'pre_race', {'athlete': a, 'kind': 'egg', 'choice': choice});
      case 'twin_pick':
        if (!skip) {
          final opts = (h.data['options'] as List).cast<String>();
          final choice = p['athlete_id'] as String?;
          if (choice == null || !opts.contains(choice)) {
            throw _illegal('E_PICK: 须选既往胜者');
          }
          s.race.powers[a!] = choice;
          _emit(ev, 'pre_race', {'athlete': a, 'kind': 'twin', 'choice': choice});
        } else {
          _emit(ev, 'pre_race', {'athlete': a, 'kind': 'twin', 'choice': null});
        }
      case 'mastermind_predict':
        final opts = (h.data['options'] as List).cast<String>();
        final target = p['target'] as String?;
        if (target == null || !opts.contains(target)) {
          throw _illegal('E_TARGET: 须选活跃选手');
        }
        s.race.predictions[a!] = target;
        s.race.mastermindDone = true;
        _emit(ev, 'predict', {'athlete': a, 'kind': 'mastermind', 'target': target});
      case 'copycat_pick':
        final opts = (h.data['options'] as List).cast<String>();
        final target = p['target'] as String?;
        if (target == null || !opts.contains(target)) {
          throw _illegal('E_TARGET: 须选领跑者');
        }
        s.race.copycatChoice = target;
        _emit(ev, 'copycat', {'athlete': a, 'target': target});
      case 'genius_predict':
        if (!skip) {
          final v = (p['value'] as num?)?.toInt();
          if (v == null || v < 1 || v > 6) throw _illegal('E_VALUE: 1..6');
          s.race.geniusPredict[a!] = v;
          _emit(ev, 'predict', {'athlete': a, 'kind': 'genius', 'value': v});
        }
      case 'cheerleader':
        if (!skip) {
          final last = lastPlace(s);
          for (final o in last) {
            moveRacer(s, ev, o, defs.athlete('cheerleader').pInt('last_place_spaces'));
            if (s.phase != 'race') return;
          }
          moveRacer(s, ev, a!, defs.athlete('cheerleader').pInt('self_spaces'));
          powerHappened(s, ev, a);
        }
      case 'hypnotist':
        if (!skip) {
          final target = p['target'] as String?;
          if (target == null || !_isActive(s, target) || target == a) {
            throw _illegal('E_TARGET: 须为另一活跃选手');
          }
          warpRacer(s, ev, target, s.race.positions[a!]!);
          powerHappened(s, ev, a);
        }
      case 'third_wheel':
        if (!skip) {
          final pos = (p['target_pos'] as num?)?.toInt();
          final opts = (h.data['options'] as List).cast<int>();
          if (pos == null || !opts.contains(pos)) {
            throw _illegal('E_TARGET: 须选恰 2 人格');
          }
          warpRacer(s, ev, a!, pos);
          powerHappened(s, ev, a);
        }
      case 'alchemist':
        if (!skip) s.race.alchemistAccepted = true;
      case 'rocket_scientist':
        if (!skip) s.race.rocketAccepted = true;
      case 'reroll_magician':
        if (!skip) {
          s.race.rerollUsed[a!] = (s.race.rerollUsed[a] ?? 0) + 1;
          powerHappened(s, ev, a);
          _reroll(s, ev, a);
        }
      case 'reroll_dicemonger':
        if (!skip) {
          s.race.rerollUsed['dm:$a'] = (s.race.rerollUsed['dm:$a'] ?? 0) + 1;
          for (final dm in activeRacers(s)) {
            if (resolverOf(s, dm) == 'dicemonger') {
              if (dm != a) {
                moveRacer(s, ev, dm, defs.athlete('dicemonger').pInt('self_spaces'));
              }
              powerHappened(s, ev, dm);
              if (s.phase != 'race') return;
            }
          }
          _reroll(s, ev, a!);
        }
      case 'suckerfish':
        if (!skip) {
          final dest = (h.data['dest'] as num).toInt();
          warpRacer(s, ev, a!, dest);
          powerHappened(s, ev, a);
        }
      case 'duel':
        if (!skip) {
          final target = p['target'] as String?;
          final targets = (h.data['targets'] as List).cast<String>();
          if (target == null || !targets.contains(target)) {
            throw _illegal('E_TARGET: 须选同格选手');
          }
          _duel(s, ev, a!, target);
        }
      default:
        throw _illegal('E_ACTION: 未知待决 ${h.kind}');
    }
  }

  void _reroll(MaSessionState s, List<GameEvent> ev, String a) {
    if (s.phase != 'race') return;
    s.rollValue = s.rng.die();
    _emit(ev, 'dice', {'seat': s.turnSeat, 'athlete': a, 'value': s.rollValue, 'reroll': true});
    s.pending.removeWhere((x) =>
        x.athlete == a &&
        const {'alchemist', 'rocket_scientist', 'reroll_magician', 'reroll_dicemonger'}
            .contains(x.kind));
    _seedPostRoll(s, ev, a);
  }

  bool _canDuelMove(MaSessionState s, String duelist, String target) {
    final spaces = defs.athlete('duelist').pInt('spaces');
    return !_blocksOvershoot(s, duelist, s.race.positions[duelist]! + spaces) ||
        !_blocksOvershoot(s, target, s.race.positions[target]! + spaces);
  }

  void _duel(MaSessionState s, List<GameEvent> ev, String dl, String target) {
    if (!_isActive(s, dl) || !_isActive(s, target) ||
        !_canDuelMove(s, dl, target)) return;
    final rd = s.rng.die();
    final rt = s.rng.die();
    _emit(ev, 'dice', {'seat': s.seatOf(dl), 'athlete': dl, 'value': rd, 'duel': true});
    _emit(ev, 'dice', {'seat': s.seatOf(target), 'athlete': target, 'value': rt, 'duel': true});
    final winner = rd >= rt ? dl : target; // 平局决斗者胜
    moveRacer(s, ev, winner, defs.athlete('duelist').pInt('spaces'));
    powerHappened(s, ev, dl);
    if (s.phase != 'race') return;
    // 仍同格 → 可再决斗
    if (s.race.positions[dl] == s.race.positions[target] &&
        _isActive(s, dl) && _isActive(s, target) &&
        _canDuelMove(s, dl, target)) {
      s.pending.add(MaPending('duel', s.seatOf(dl),
          athlete: dl, data: {'targets': [target], 'skippable': true}));
    }
  }

  void _resume(MaSessionState s, List<GameEvent> ev) {
    if (s.pending.isNotEmpty) return;
    if (s.phase == 'pre_race') {
      _startRace(s, ev);
      return;
    }
    if (s.phase != 'race') return;
    switch (s.flow) {
      case 'pre_move':
        _afterPreMove(s, ev);
      case 'post_roll':
        _finalizeRoll(s, ev);
      case 'move_done':
        _endRacerTurn(s, ev);
      case 'turn_end':
        _advanceTurn(s, ev);
      default:
        break;
    }
  }

  // ---------- 能力解析 / 查询 ----------

  String _baseId(MaSessionState s, String a) => s.race.powers[a] ?? a;

  String resolverOf(MaSessionState s, String a, {Set<String>? seen}) {
    return resolvePower(a, powers: s.race.powers, leaders: () => leaders(s),
        choice: s.race.copycatChoice, seen: seen);
  }

  /// 竞速界面与行动判定共用能力来源，只有模仿者需要查询领跑者。
  static String resolvePower(String a, {
    required Map<String, String> powers,
    required List<String> Function() leaders,
    required String? choice,
    Set<String>? seen,
  }) {
    seen ??= <String>{};
    if (seen.contains(a)) return a;
    seen.add(a);
    final b = powers[a] ?? a;
    if (b != 'copycat') return b;
    final lead = leaders();
    if (lead.isEmpty) return 'copycat';
    String target;
    if (choice != null && lead.contains(choice) && choice != a) {
      target = choice;
    } else if (lead.length == 1 && lead[0] != a) {
      target = lead[0];
    } else {
      final others = lead.where((x) => x != a).toList();
      if (others.isEmpty) return 'copycat';
      target = others[0];
    }
    if (target == a) return 'copycat';
    return resolvePower(target, powers: powers, leaders: leaders, choice: choice, seen: seen);
  }

  List<String> activeRacers(MaSessionState s) => s.activeRacers();

  bool _isActive(MaSessionState s, String a) {
    final r = s.race;
    return r.positions.containsKey(a) &&
        !r.eliminated.contains(a) &&
        !r.finishedOrder.contains(a);
  }

  List<String> leaders(MaSessionState s) {
    final active = activeRacers(s);
    if (active.isEmpty) return [];
    var max = -1;
    for (final a in active) {
      final p = s.race.positions[a]!;
      if (p > max) max = p;
    }
    return active.where((a) => s.race.positions[a] == max).toList();
  }

  List<String> lastPlace(MaSessionState s) {
    final active = activeRacers(s);
    if (active.isEmpty) return [];
    var min = 1 << 30;
    for (final a in active) {
      final p = s.race.positions[a]!;
      if (p < min) min = p;
    }
    return active.where((a) => s.race.positions[a] == min).toList();
  }

  List<String> activeOnSpace(MaSessionState s, int p) =>
      activeRacers(s).where((a) => s.race.positions[a] == p).toList();

  List<String> activeSharing(MaSessionState s, int p, String exclude) =>
      activeOnSpace(s, p).where((a) => a != exclude).toList();

  bool _occupiedByOther(MaSessionState s, int p, String a) =>
      activeOnSpace(s, p).any((x) => x != a);

  List<int> _spacesWithCount(MaSessionState s, int count) {
    final track = defs.track(s.raceIndex);
    final out = <int>[];
    for (var p = 0; p < track.length; p++) {
      if (activeOnSpace(s, p).length == count) out.add(p);
    }
    return out;
  }

  // ---------- 掷骰定序 ----------

  ({int seat, List<int> rolls}) _rollFirst(Rng rng, int n) {
    while (true) {
      final rolls = [for (var i = 0; i < n; i++) rng.die()];
      final max = rolls.reduce((a, b) => a > b ? a : b);
      final maxSeats = [for (var i = 0; i < n; i++) if (rolls[i] == max) i];
      if (maxSeats.length == 1) return (seat: maxSeats[0], rolls: rolls);
      final distinct = rolls.toSet().toList()..sort((a, b) => b.compareTo(a));
      if (distinct.length < 2) continue; // 全平重掷
      final second = distinct[1];
      for (var i = 0; i < n; i++) {
        if (rolls[i] == second) return (seat: i, rolls: rolls);
      }
    }
  }

  int _rollAmong(Rng rng, List<int> seats) {
    while (true) {
      final rolls = {for (final x in seats) x: rng.die()};
      final max = rolls.values.reduce((a, b) => a > b ? a : b);
      final winners = seats.where((x) => rolls[x] == max).toList();
      if (winners.length == 1) return winners[0];
      seats = winners;
    }
  }

  List<int> _snake(int start, int n, int passes) {
    final out = <int>[];
    for (var pass = 0; pass < passes; pass++) {
      if (pass.isEven) {
        for (var i = 0; i < n; i++) out.add((start + i) % n);
      } else {
        for (var i = n - 1; i >= 0; i--) out.add((start + i) % n);
      }
    }
    return out;
  }

  void _emit(List<GameEvent> ev, String type, Map<String, Object?> data) {
    ev.add(GameEvent(type, data));
  }
}
