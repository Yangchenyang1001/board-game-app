/// Splendor Duel 状态对象（纯数据 + JSON 往返 + 视图掩码）。
/// 字段口径：docs/03-model/data-model.md §2.7（冻结 v0.3.1）。
library;

import '../common/colors.dart';
import '../common/rng.dart';
import '../common/schema.dart';

/// 静态定义集合（加载校验后注入引擎）。
class SdDefs {
  final Map<String, SdCardDef> cards;
  final Map<String, RoyalDef> royals;
  final SdConfig config;
  const SdDefs({required this.cards, required this.royals, required this.config});

  SdCardDef card(String id) {
    final c = cards[id];
    if (c == null) throw StateError('unknown card id: $id');
    return c;
  }

  RoyalDef royal(String id) {
    final r = royals[id];
    if (r == null) throw StateError('unknown royal id: $id');
    return r;
  }
}

class SdBoardState {
  Map<TokenColor, int> tokens;
  List<String> cards; // 已购珠宝卡（不含皇室）
  Map<String, String> jokerOn; // joker 卡 id -> 所叠 host 卡 id
  List<String> reserved; // 保密，仅持有者可见
  int privileges;
  List<String> royals;

  SdBoardState({
    Map<TokenColor, int>? tokens,
    List<String>? cards,
    Map<String, String>? jokerOn,
    List<String>? reserved,
    this.privileges = 0,
    List<String>? royals,
  })  : tokens = tokens ?? {},
        cards = cards ?? [],
        jokerOn = jokerOn ?? {},
        reserved = reserved ?? [],
        royals = royals ?? [];

  int tokenCount(TokenColor c) => tokens[c] ?? 0;
  int get totalTokens => tokens.values.fold(0, (a, b) => a + b);

  void addToken(TokenColor c, [int n = 1]) {
    tokens[c] = tokenCount(c) + n;
    if (tokens[c] == 0) tokens.remove(c);
  }

  /// 有效 bonus 色（joker 视为所叠卡色；host 必为非 joker 带 bonus 卡）。
  TokenColor? effectiveColor(SdCardDef def, SdDefs defs) {
    if (def.isJoker) {
      final hostId = jokerOn[def.id];
      if (hostId == null) return null;
      return defs.card(hostId).bonus;
    }
    return def.bonus;
  }

  Map<TokenColor, int> bonuses(SdDefs defs) {
    final out = <TokenColor, int>{};
    for (final id in cards) {
      final def = defs.card(id);
      final color = effectiveColor(def, defs);
      if (color == null) continue;
      final n = def.isJoker ? 1 : def.bonusCount;
      out[color] = (out[color] ?? 0) + n;
    }
    return out;
  }

  int prestige(SdDefs defs) {
    var p = 0;
    for (final id in cards) {
      p += defs.card(id).prestige;
    }
    for (final id in royals) {
      p += defs.royal(id).prestige;
    }
    return p;
  }

  int crowns(SdDefs defs) {
    var c = 0;
    for (final id in cards) {
      c += defs.card(id).crowns;
    }
    return c;
  }

  /// 单色声望（joker 按所叠卡色；无 bonus 纯声望卡无色不计）。
  Map<TokenColor, int> monoPrestige(SdDefs defs) {
    final out = <TokenColor, int>{};
    for (final id in cards) {
      final def = defs.card(id);
      final color = effectiveColor(def, defs);
      if (color == null) continue;
      out[color] = (out[color] ?? 0) + def.prestige;
    }
    return out;
  }

  Map<String, Object?> toJson() => {
        'tokens': {for (final e in tokens.entries) e.key.name: e.value},
        'cards': cards,
        'joker_on': jokerOn,
        'reserved': reserved,
        'privileges': privileges,
        'royals': royals,
      };

  static SdBoardState fromJson(Map<String, Object?> j) => SdBoardState(
        tokens: {
          for (final e in (j['tokens'] as Map).entries)
            TokenColor.parse(e.key as String): (e.value as num).toInt(),
        },
        cards: (j['cards'] as List).cast<String>(),
        jokerOn: (j['joker_on'] as Map).cast<String, String>(),
        reserved: (j['reserved'] as List).cast<String>(),
        privileges: (j['privileges'] as num).toInt(),
        royals: (j['royals'] as List).cast<String>(),
      );

  SdBoardState copy() => SdBoardState.fromJson(toJson());
}

class SdMarketState {
  /// 金字塔 3 行（L1=5/L2=4/L3=3）；null=空位（牌堆已空不补）。
  List<List<String?>> rows;

  /// 5×5 螺旋筹码盘；null=空位。
  List<TokenColor?> board;

  /// 布袋（内容不下发客户端）。
  Map<TokenColor, int> bag;

  int privilegePool;

  /// 各级剩余牌堆（顺序保密；客户端只见长度）。
  List<List<String>> decks;

  SdMarketState({
    required this.rows,
    required this.board,
    Map<TokenColor, int>? bag,
    this.privilegePool = 3,
    required this.decks,
  }) : bag = bag ?? {};

  int get bagTotal => bag.values.fold(0, (a, b) => a + b);

  List<int> get deckRemaining => [for (final d in decks) d.length];

  Map<String, Object?> toJson() => {
        'rows': rows,
        'board': [for (final c in board) c?.name],
        'bag': {for (final e in bag.entries) e.key.name: e.value},
        'privilege_pool': privilegePool,
        'decks': decks,
      };

  static SdMarketState fromJson(Map<String, Object?> j) => SdMarketState(
        rows: [
          for (final r in (j['rows'] as List))
            [for (final c in (r as List)) c as String?],
        ],
        board: [
          for (final c in (j['board'] as List))
            c == null ? null : TokenColor.parse(c as String),
        ],
        bag: {
          for (final e in (j['bag'] as Map).entries)
            TokenColor.parse(e.key as String): (e.value as num).toInt(),
        },
        privilegePool: (j['privilege_pool'] as num).toInt(),
        decks: [
          for (final d in (j['decks'] as List)) (d as List).cast<String>(),
        ],
      );

  SdMarketState copy() => SdMarketState.fromJson(toJson());
}

/// 待决子行动（阻塞回合推进，直到对应行动提交）。
class SdPending {
  final String type; // joker_host / royal_pick / discard / steal_pick / gain_token_pick
  final Map<String, Object?> data;
  const SdPending(this.type, [this.data = const {}]);
  Map<String, Object?> toJson() => {'type': type, 'data': data};
  static SdPending fromJson(Map<String, Object?> j) =>
      SdPending(j['type'] as String,
          (j['data'] as Map?)?.cast<String, Object?>() ?? {});
}

class SdSessionState {
  int turnSeat;
  int firstSeat;
  String turnStep; // optional_privilege / optional_refill / mandatory / end_check
  String phase; // action / over
  Rng rng;
  String? win; // prestige_total / crowns / mono_color_prestige
  int? winnerSeat;
  List<String> royalAvailable;
  List<SdBoardState> boards; // [seat0, seat1]
  SdMarketState market;
  SdPending? pending;
  bool extraTurn; // 本回合购买到「再动」，下个回合由当前玩家继续
  bool extraTurnActive; // 当前整个回合是额外回合（界面常驻徽章）
  bool refilledThisTurn;
  int prevCrowns; // 本回合强制行动前王冠数（皇室触发判定）
  List<String> log; // 结算链文本（广播用）

  SdSessionState({
    required this.turnSeat,
    required this.firstSeat,
    this.turnStep = 'optional_privilege',
    this.phase = 'action',
    required this.rng,
    this.win,
    this.winnerSeat,
    required this.royalAvailable,
    required this.boards,
    required this.market,
    this.pending,
    this.extraTurn = false,
    this.extraTurnActive = false,
    this.refilledThisTurn = false,
    this.prevCrowns = 0,
    List<String>? log,
  }) : log = log ?? [];

  SdBoardState get me => boards[turnSeat];
  SdBoardState get opp => boards[1 - turnSeat];

  Map<String, Object?> toJson() => {
        'game_id': 'splendor_duel',
        'turn_seat': turnSeat,
        'first_seat': firstSeat,
        'turn_step': turnStep,
        'phase': phase,
        'rng': rng.toJson(),
        'win': win,
        'winner_seat': winnerSeat,
        'royal_available': royalAvailable,
        'boards': [for (final b in boards) b.toJson()],
        'market': market.toJson(),
        'pending': pending?.toJson(),
        'extra_turn': extraTurn,
        'extra_turn_active': extraTurnActive,
        'refilled_this_turn': refilledThisTurn,
        'prev_crowns': prevCrowns,
        'log': log,
      };

  static SdSessionState fromJson(Map<String, Object?> j) => SdSessionState(
        turnSeat: (j['turn_seat'] as num).toInt(),
        firstSeat: (j['first_seat'] as num).toInt(),
        turnStep: j['turn_step'] as String,
        phase: j['phase'] as String,
        rng: Rng.fromJson((j['rng'] as Map).cast<String, Object?>()),
        win: j['win'] as String?,
        winnerSeat: (j['winner_seat'] as num?)?.toInt(),
        royalAvailable: (j['royal_available'] as List).cast<String>(),
        boards: [
          for (final b in (j['boards'] as List))
            SdBoardState.fromJson((b as Map).cast<String, Object?>()),
        ],
        market:
            SdMarketState.fromJson((j['market'] as Map).cast<String, Object?>()),
        pending: j['pending'] == null
            ? null
            : SdPending.fromJson((j['pending'] as Map).cast<String, Object?>()),
        extraTurn: j['extra_turn'] as bool? ?? false,
        extraTurnActive: j['extra_turn_active'] as bool? ?? false,
        refilledThisTurn: j['refilled_this_turn'] as bool? ?? false,
        prevCrowns: (j['prev_crowns'] as num?)?.toInt() ?? 0,
        log: (j['log'] as List?)?.cast<String>() ?? [],
      );

  SdSessionState copy() => SdSessionState.fromJson(toJson());

  /// 玩家视图（data-model §5.4）：对手 reserved 只见张数；
  /// bag/decks 顺序不下发（decks 只给余量）。
  Map<String, Object?> viewFor(int seat) {
    final j = toJson();
    final boardsJson = (j['boards'] as List).cast<Map<String, Object?>>();
    final oppJson = boardsJson[1 - seat];
    oppJson['reserved'] = List.filled(
        (oppJson['reserved'] as List).length, 'hidden');
    final marketJson = (j['market'] as Map).cast<String, Object?>();
    marketJson.remove('bag');
    marketJson.remove('decks');
    marketJson['deck_remaining'] = market.deckRemaining;
    marketJson['bag_remaining'] = market.bagTotal;
    marketJson['can_refill'] = market.bagTotal > 0;
    j.remove('rng');
    return j;
  }
}
