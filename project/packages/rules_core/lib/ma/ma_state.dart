/// Magical Athlete 整局状态（data-model §2.3–2.6）。
/// 纯 Dart、可 JSON 往返；viewFor 做可见性掩码（§5.4）。
library;

import '../common/rng.dart';
import '../common/schema.dart';

class MaDefs {
  final Map<String, AthleteDef> athletes;
  final List<TrackDef> tracks; // race_index 0..3
  final ChipDef chips;
  MaDefs({required this.athletes, required this.tracks, required this.chips});

  AthleteDef athlete(String id) {
    final a = athletes[id];
    if (a == null) throw ArgumentError('unknown athlete: $id');
    return a;
  }

  TrackDef track(int raceIndex) => tracks[raceIndex];
}

class MaEntry {
  final int seat;
  final String athleteId;
  final int raceIndex;
  final int slot; // standard=0；two_player=0/1
  const MaEntry(this.seat, this.athleteId, this.raceIndex, this.slot);

  Map<String, Object?> toJson() =>
      {'seat': seat, 'athlete_id': athleteId, 'race_index': raceIndex, 'slot': slot};
  static MaEntry fromJson(Map<String, Object?> j) => MaEntry(
      j['seat'] as int, j['athlete_id'] as String,
      j['race_index'] as int, j['slot'] as int);
}

class MaDraft {
  int round; // 1..2
  List<String> pool;
  List<int> pickOrder; // 本轮蛇形座位序列
  int pickCursor;
  Map<int, List<String>> teams;
  int firstPickSeat;
  List<int> firstRolls; // 定先选掷骰记录（公开）

  MaDraft({
    required this.round,
    required this.pool,
    required this.pickOrder,
    required this.pickCursor,
    required this.teams,
    required this.firstPickSeat,
    required this.firstRolls,
  });

  int get currentPicker =>
      pickCursor < pickOrder.length ? pickOrder[pickCursor] : -1;

  Map<String, Object?> toJson() => {
        'round': round,
        'pool': pool,
        'pick_order': pickOrder,
        'pick_cursor': pickCursor,
        'current_picker': currentPicker,
        'teams': {for (final e in teams.entries) '${e.key}': e.value},
        'first_pick_seat': firstPickSeat,
        'first_rolls': firstRolls,
      };
  static MaDraft fromJson(Map<String, Object?> j) => MaDraft(
        round: j['round'] as int,
        pool: (j['pool'] as List).cast<String>(),
        pickOrder: (j['pick_order'] as List).cast<int>(),
        pickCursor: j['pick_cursor'] as int,
        teams: {
          for (final e in (j['teams'] as Map).entries)
            int.parse(e.key as String): (e.value as List).cast<String>(),
        },
        firstPickSeat: j['first_pick_seat'] as int,
        firstRolls: (j['first_rolls'] as List).cast<int>(),
      );
}

class MaRace {
  String face; // mild / wild
  Map<String, int> positions; // athlete_id -> 格索引（越线钳制=length）
  List<String> tripped;
  List<String> eliminated;
  List<String> finishedOrder;
  Map<String, int> starsTaken;
  int firstSeat;
  // two_player：本回合 turn_seat 自选的出手顺序（R-06 旧版，公开）
  List<String>? racerOrder;
  String turnStep; // two_player: order_select/racer_1/racer_2；standard: single
  // 运行时派生/暂存
  Map<String, String> powers; // athlete -> 实际能力源（Egg/Twin/Copycat 解析后）
  String? copycatChoice; // 领跑并列时 Copycat 拥有者已选目标
  Map<String, String> predictions; // mastermind: athlete -> 预测胜者
  Map<String, int> geniusPredict; // genius: athlete -> 预测骰点
  Map<String, int> rerollUsed; // 本 racer 回合已用重掷次数（dicemonger/magician）
  Map<String, int> turnStartPos; // 各 athlete 本回合开始位置（Heckler 用）
  bool mastermindDone; // 本场 mastermind 是否已预测
  bool skipMain; // 本 racer 回合跳过主移动（绊倒/Hare 独自领跑）
  bool alchemistAccepted; // 本回合采纳 Alchemist 替代移动
  bool rocketAccepted; // 本回合采纳 Rocket 双倍移动
  int chainCount; // 能力链计数（循环保护）
  bool endedByLoop;

  MaRace({
    required this.face,
    required this.positions,
    required this.tripped,
    required this.eliminated,
    required this.finishedOrder,
    required this.starsTaken,
    required this.firstSeat,
    required this.racerOrder,
    required this.turnStep,
    Map<String, String>? powers,
    this.copycatChoice,
    Map<String, String>? predictions,
    Map<String, int>? geniusPredict,
    Map<String, int>? rerollUsed,
    Map<String, int>? turnStartPos,
    this.mastermindDone = false,
    this.skipMain = false,
    this.alchemistAccepted = false,
    this.rocketAccepted = false,
    this.chainCount = 0,
    this.endedByLoop = false,
  })  : powers = powers ?? {},
        predictions = predictions ?? {},
        geniusPredict = geniusPredict ?? {},
        rerollUsed = rerollUsed ?? {},
        turnStartPos = turnStartPos ?? {};

  Map<String, Object?> toJson() => {
        'face': face,
        'positions': positions,
        'tripped': tripped,
        'eliminated': eliminated,
        'finished_order': finishedOrder,
        'stars_taken': starsTaken,
        'first_seat': firstSeat,
        'racer_order': racerOrder,
        'turn_step': turnStep,
        'powers': powers,
        'copycat_choice': copycatChoice,
        'predictions': predictions,
        'genius_predict': geniusPredict,
        'reroll_used': rerollUsed,
        'turn_start_pos': turnStartPos,
        'mastermind_done': mastermindDone,
        'skip_main': skipMain,
        'alchemist_accepted': alchemistAccepted,
        'rocket_accepted': rocketAccepted,
        'chain_count': chainCount,
        'ended_by_loop': endedByLoop,
      };
  static MaRace fromJson(Map<String, Object?> j) => MaRace(
        face: j['face'] as String,
        positions: (j['positions'] as Map).cast<String, int>(),
        tripped: (j['tripped'] as List).cast<String>(),
        eliminated: (j['eliminated'] as List).cast<String>(),
        finishedOrder: (j['finished_order'] as List).cast<String>(),
        starsTaken: (j['stars_taken'] as Map).cast<String, int>(),
        firstSeat: j['first_seat'] as int,
        racerOrder: (j['racer_order'] as List?)?.cast<String>(),
        turnStep: j['turn_step'] as String,
        powers: (j['powers'] as Map?)?.cast<String, String>(),
        copycatChoice: j['copycat_choice'] as String?,
        predictions: (j['predictions'] as Map?)?.cast<String, String>(),
        geniusPredict: (j['genius_predict'] as Map?)?.cast<String, int>(),
        rerollUsed: (j['reroll_used'] as Map?)?.cast<String, int>(),
        turnStartPos: (j['turn_start_pos'] as Map?)?.cast<String, int>(),
        mastermindDone: j['mastermind_done'] as bool? ?? false,
        skipMain: j['skip_main'] as bool? ?? false,
        alchemistAccepted: j['alchemist_accepted'] as bool? ?? false,
        rocketAccepted: j['rocket_accepted'] as bool? ?? false,
        chainCount: j['chain_count'] as int? ?? 0,
        endedByLoop: j['ended_by_loop'] as bool? ?? false,
      );
}

class MaScores {
  final Map<int, int> gold;
  final Map<int, int> silver;
  final Map<int, int> bronze;
  MaScores({Map<int, int>? gold, Map<int, int>? silver, Map<int, int>? bronze})
      : gold = gold ?? {},
        silver = silver ?? {},
        bronze = bronze ?? {};

  int total(int seat) =>
      (gold[seat] ?? 0) + (silver[seat] ?? 0) + (bronze[seat] ?? 0);
  void addBronze(int seat, int v) => bronze[seat] = (bronze[seat] ?? 0) + v;

  Map<String, Object?> toJson() => {
        'gold': {for (final e in gold.entries) '${e.key}': e.value},
        'silver': {for (final e in silver.entries) '${e.key}': e.value},
        'bronze': {for (final e in bronze.entries) '${e.key}': e.value},
      };
  static Map<int, int> _m(Map<String, Object?> j, String k) => {
        for (final e in (j[k] as Map).entries)
          int.parse(e.key as String): (e.value as num).toInt(),
      };
  static MaScores fromJson(Map<String, Object?> j) => MaScores(
      gold: _m(j, 'gold'), silver: _m(j, 'silver'), bronze: _m(j, 'bronze'));
}

/// 引擎待决询问（可选能力/暗选/赛前选取等）。kind 稳定字符串。
class MaPending {
  final String kind;
  final int seat; // 应答者座位
  final String? athlete; // 相关运动员
  final Map<String, Object?> data;
  const MaPending(this.kind, this.seat, {this.athlete, this.data = const {}});

  Map<String, Object?> toJson() =>
      {'kind': kind, 'seat': seat, 'athlete': athlete, 'data': data};
  static MaPending fromJson(Map<String, Object?> j) => MaPending(
      j['kind'] as String, j['seat'] as int,
      athlete: j['athlete'] as String?,
      data: (j['data'] as Map?)?.cast<String, Object?>() ?? const {});
}

class MaSessionState {
  String variant; // standard / two_player
  String phase; // draft/select/pre_race/race/race_result/final
  int raceIndex; // 0..3
  int turnSeat;
  Rng rng;
  MaDraft draft;
  List<MaRace?> races; // 长度 4，未开始的场为 null
  List<MaEntry> entries;
  MaScores scores;
  List<String> usedAthleteIds;
  List<String> deck; // 未进队伍的牌堆（Egg 抽牌来源），房主私有
  // select 阶段暗选（未揭示前仅房主内存；viewFor 掩码）
  Map<int, List<String>> selections;
  List<MaPending> pending; // 待决队列（顺序应答）
  List<int> pastWinners; // 既往场次获胜 athlete（Twin 来源）按场序
  List<List<String>> pastWinnerAthletes; // 每场 finishedOrder 存档
  List<String> log;
  // ---- 引擎流程暂存（房主权威；viewFor 不下发 rollValue 以外的私有量）----
  String flow; // 空=draft/select 等待；pre_race/pre_move/post_roll/move_done/turn_end
  String? currentAthlete; // 当前 racer 回合的运动员
  int? rollValue; // 最近掷骰（未采纳前可被重掷作废）
  int? extraTurnSeat; // Genius 再动
  bool skipperQueued; // Skipper 插队待执行
  int? skipperReturn; // Skipper 行动后顺位回到其左边

  MaSessionState({
    required this.variant,
    required this.phase,
    required this.raceIndex,
    required this.turnSeat,
    required this.rng,
    required this.draft,
    required this.races,
    required this.entries,
    required this.scores,
    required this.usedAthleteIds,
    required this.deck,
    Map<int, List<String>>? selections,
    List<MaPending>? pending,
    List<int>? pastWinners,
    List<List<String>>? pastWinnerAthletes,
    List<String>? log,
    this.flow = '',
    this.currentAthlete,
    this.rollValue,
    this.extraTurnSeat,
    this.skipperQueued = false,
    this.skipperReturn,
  })  : selections = selections ?? {},
        pending = pending ?? [],
        pastWinners = pastWinners ?? [],
        pastWinnerAthletes = pastWinnerAthletes ?? [],
        log = log ?? [];

  MaRace get race => races[raceIndex]!;
  bool get isTwo => variant == 'two_player';
  int get seatCount => draft.teams.length;

  /// 某场某座位的 entries（按 slot 序）。
  List<MaEntry> entriesOf(int raceIdx, int seat) => entries
      .where((e) => e.raceIndex == raceIdx && e.seat == seat)
      .toList()
    ..sort((a, b) => a.slot.compareTo(b.slot));

  MaEntry? entryOf(String athleteId) {
    for (final e in entries) {
      if (e.athleteId == athleteId) return e;
    }
    return null;
  }

  int seatOf(String athleteId) => entryOf(athleteId)!.seat;

  /// 本场活跃（未淘汰、未越线）运动员。
  List<String> activeRacers() {
    final r = race;
    return r.positions.keys
        .where((a) => !r.eliminated.contains(a) && !r.finishedOrder.contains(a))
        .toList();
  }

  Map<String, Object?> toJson() => {
        'variant': variant,
        'phase': phase,
        'race_index': raceIndex,
        'turn_seat': turnSeat,
        'rng': rng.toJson(),
        'draft': draft.toJson(),
        'races': [for (final r in races) r?.toJson()],
        'entries': [for (final e in entries) e.toJson()],
        'scores': scores.toJson(),
        'used_athlete_ids': usedAthleteIds,
        'deck': deck,
        'selections': {for (final e in selections.entries) '${e.key}': e.value},
        'pending': [for (final p in pending) p.toJson()],
        'past_winners': pastWinners,
        'past_winner_athletes': pastWinnerAthletes,
        'log': log,
        'flow': flow,
        'current_athlete': currentAthlete,
        'roll_value': rollValue,
        'extra_turn_seat': extraTurnSeat,
        'skipper_queued': skipperQueued,
        'skipper_return': skipperReturn,
      };

  static MaSessionState fromJson(Map<String, Object?> j) => MaSessionState(
        variant: j['variant'] as String,
        phase: j['phase'] as String,
        raceIndex: j['race_index'] as int,
        turnSeat: j['turn_seat'] as int,
        rng: Rng.fromJson((j['rng'] as Map).cast<String, Object?>()),
        draft: MaDraft.fromJson((j['draft'] as Map).cast<String, Object?>()),
        races: [
          for (final r in (j['races'] as List))
            r == null ? null : MaRace.fromJson((r as Map).cast<String, Object?>()),
        ],
        entries: [
          for (final e in (j['entries'] as List))
            MaEntry.fromJson((e as Map).cast<String, Object?>()),
        ],
        scores: MaScores.fromJson((j['scores'] as Map).cast<String, Object?>()),
        usedAthleteIds: (j['used_athlete_ids'] as List).cast<String>(),
        deck: (j['deck'] as List).cast<String>(),
        selections: {
          for (final e in (j['selections'] as Map).entries)
            int.parse(e.key as String): (e.value as List).cast<String>(),
        },
        pending: [
          for (final p in (j['pending'] as List))
            MaPending.fromJson((p as Map).cast<String, Object?>()),
        ],
        pastWinners: (j['past_winners'] as List).cast<int>(),
        pastWinnerAthletes: [
          for (final w in (j['past_winner_athletes'] as List))
            (w as List).cast<String>(),
        ],
        log: (j['log'] as List).cast<String>(),
        flow: j['flow'] as String? ?? '',
        currentAthlete: j['current_athlete'] as String?,
        rollValue: (j['roll_value'] as num?)?.toInt(),
        extraTurnSeat: (j['extra_turn_seat'] as num?)?.toInt(),
        skipperQueued: j['skipper_queued'] as bool? ?? false,
        skipperReturn: (j['skipper_return'] as num?)?.toInt(),
      );

  /// 客户端视图：掩码他人暗选、牌堆、rng（§5.4）。
  Map<String, Object?> viewFor(int seat) {
    final j = toJson();
    j.remove('rng');
    j.remove('deck');
    j['deck_remaining'] = deck.length;
    j['selections'] = {
      for (final e in selections.entries)
        '${e.key}': e.key == seat ? e.value : List.filled(e.value.length, 'hidden'),
    };
    // 未确认的座位显示空（只广播「已确认」布尔）
    j['confirmed'] = {
      for (var s = 0; s < seatCount; s++) '$s': selections.containsKey(s),
    };
    return j;
  }
}
