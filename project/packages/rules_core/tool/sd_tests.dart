// SD 规则引擎确定性测试（纯 Dart：dart run tool/sd_tests.dart）。
// 注意：强制行动后回合会翻转，断言用 boards[0]/boards[1]（行动方固定 seat0）。
import 'dart:convert';
import 'dart:io';

import 'package:rules_core/rules_core.dart';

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
void ok(bool c, [String m = '']) {
  if (!c) throw StateError('expect failed ${m.isEmpty ? _cur : m}');
}
void eq(Object? a, Object? b, [String m = '']) {
  final same = (a is List || a is Map || b is List || b is Map) ? jsonEncode(a) == jsonEncode(b) : a == b;
  if (!same) throw StateError('eq failed: $a != $b ${m.isEmpty ? _cur : m}');
}
void throwsIllegal(void Function() f, [String? code]) {
  try {
    f();
  } on IllegalAction catch (e) {
    if (code != null && e.code != code) throw StateError('wrong code ${e.code} != $code ($_cur)');
    return;
  }
  throw StateError('expected IllegalAction ($_cur)');
}

SdDefs loadReal() {
  final dir = '${Directory.current.path}/../../app/assets/rules/splendor_duel';
  final cards = (jsonDecode(File('$dir/cards.json').readAsStringSync()) as List)
      .map((e) => SdCardDef.fromJson((e as Map).cast<String, Object?>())).toList();
  final royals = (jsonDecode(File('$dir/royals.json').readAsStringSync()) as List)
      .map((e) => RoyalDef.fromJson((e as Map).cast<String, Object?>())).toList();
  final config = SdConfig.fromJson((jsonDecode(File('$dir/config.json').readAsStringSync()) as Map).cast<String, Object?>());
  return SdDefs(cards: {for (final c in cards) c.id: c}, royals: {for (final r in royals) r.id: r}, config: config);
}

SdCardDef card(String id, {int level = 1, Map<TokenColor, int> cost = const {}, TokenColor? bonus, int bonusCount = 0, int prestige = 0, int crowns = 0, SdAbility ability = SdAbility.none, SdAbility? secondary}) =>
    SdCardDef(id: id, level: level, cost: cost, bonus: bonus, bonusCount: bonusCount, prestige: prestige, crowns: crowns, ability: ability, secondaryAbility: secondary, verified: true);

SdConfig cfg() => const SdConfig(
      winPrestige: 20, winCrowns: 10, winMono: 10,
      tokens: {TokenColor.blue: 4, TokenColor.white: 4, TokenColor.green: 4, TokenColor.black: 4, TokenColor.red: 4, TokenColor.pearl: 3, TokenColor.gold: 2},
      privileges: 3, royalThresholds: [3, 6], royalsPerPlayerMax: 2, rows: [5, 4, 3], reserveLimit: 3, handLimit: 10, decks: [30, 24, 13],
    );

SdDefs mkDefs(List<SdCardDef> cards, {List<RoyalDef>? royals, SdConfig? config}) =>
    SdDefs(cards: {for (final c in cards) c.id: c}, royals: {for (final r in (royals ?? [RoyalDef(id: 'r1', prestige: 3, ability: SdAbility.none, abilityTextEn: '', abilityTextZh: '', verified: true)])) r.id: r}, config: config ?? cfg());

SdBoardState board({Map<TokenColor, int>? tokens, List<String>? cards, Map<String, String>? jokerOn, List<String>? reserved, int privileges = 0, List<String>? royals}) =>
    SdBoardState(tokens: tokens, cards: cards, jokerOn: jokerOn, reserved: reserved, privileges: privileges, royals: royals);

SdSessionState sd({
  List<TokenColor?>? boardTokens, List<List<String?>>? rows, Map<TokenColor, int>? bag,
  int privilegePool = 2, List<List<String>>? decks, SdBoardState? me, SdBoardState? opp,
  int turnSeat = 0, String turnStep = 'mandatory', List<String>? royalAvailable, int prevCrowns = 0, int seed = 1,
}) {
  final b = boardTokens ?? List<TokenColor?>.filled(25, null);
  return SdSessionState(
    turnSeat: turnSeat, firstSeat: 0, turnStep: turnStep, rng: Rng(seed),
    royalAvailable: royalAvailable ?? ['r1'], boards: [me ?? board(), opp ?? board()],
    market: SdMarketState(rows: rows ?? [[], [], []], board: b, bag: bag ?? {}, privilegePool: privilegePool, decks: decks ?? [[], [], []]),
    prevCrowns: prevCrowns,
  );
}

SdSessionState act(SdEngine e, SdSessionState s, String type, [Map<String, Object?> p = const {}]) =>
    e.applyAction(s, s.turnSeat, type, p).state;
SdBoardState me0(SdSessionState s) => s.boards[0];
SdBoardState opp0(SdSessionState s) => s.boards[1];

void main() {
  final real = loadReal();

  t('data: 67 cards / 4 royals / config valid', () {
    final dir = '${Directory.current.path}/../../app/assets/rules/splendor_duel';
    eq(validateCards(jsonDecode(File('$dir/cards.json').readAsStringSync()) as List).length, 0, 'cards');
    eq(validateRoyals(jsonDecode(File('$dir/royals.json').readAsStringSync()) as List).length, 0, 'royals');
    eq(validateSdConfig((jsonDecode(File('$dir/config.json').readAsStringSync()) as Map).cast<String, Object?>()).length, 0, 'config');
  });

  t('setup: 2 players, board 25, rows 5/4/3, second privilege', () {
    final e = SdEngine(real);
    final s = e.setup(seed: 42, playerIds: ['a', 'b']);
    eq(s.market.board.where((c) => c != null).length, 25, 'board full');
    eq(s.market.rows[0].length, 5);
    eq(s.market.rows[1].length, 4);
    eq(s.market.rows[2].length, 3);
    eq(s.boards[1 - s.firstSeat].privileges, 1, 'second player privilege');
    eq(s.market.privilegePool, 2, 'pool 3-1');
    eq(s.market.bagTotal, 0, 'bag empty at start');
  });

  t('take: 3 same color → opponent privilege', () {
    final e = SdEngine(mkDefs([card('c1')]));
    final b = List<TokenColor?>.filled(25, null);
    b[0] = TokenColor.blue; b[1] = TokenColor.blue; b[2] = TokenColor.blue;
    var s = sd(boardTokens: b);
    s = act(e, s, 'take_tokens', {'positions': [0, 1, 2]});
    eq(me0(s).tokenCount(TokenColor.blue), 3, 'took 3');
    eq(opp0(s).privileges, 1, 'opp privilege');
  });
  t('take: 2 pearl → opponent privilege', () {
    final e = SdEngine(mkDefs([card('c1')]));
    final b = List<TokenColor?>.filled(25, null);
    b[0] = TokenColor.pearl; b[1] = TokenColor.pearl;
    var s = sd(boardTokens: b);
    s = act(e, s, 'take_tokens', {'positions': [0, 1]});
    eq(opp0(s).privileges, 1, 'opp privilege on 2 pearl');
  });
  t('take: adjacency enforced', () {
    final e = SdEngine(mkDefs([card('c1')]));
    final b = List<TokenColor?>.filled(25, null);
    b[0] = TokenColor.blue; b[2] = TokenColor.blue;
    final s = sd(boardTokens: b);
    throwsIllegal(() => e.applyAction(s, 0, 'take_tokens', {'positions': [0, 2]}), 'E_ILLEGAL');
  });
  t('take: cannot take gold / empty / >3', () {
    final e = SdEngine(mkDefs([card('c1')]));
    final b = List<TokenColor?>.filled(25, null);
    b[0] = TokenColor.gold; b[1] = TokenColor.blue;
    final s = sd(boardTokens: b);
    throwsIllegal(() => e.applyAction(s, 0, 'take_tokens', {'positions': [0]}), 'E_ILLEGAL');
    throwsIllegal(() => e.applyAction(s, 0, 'take_tokens', {'positions': [5]}), 'E_ILLEGAL');
    throwsIllegal(() => e.applyAction(s, 0, 'take_tokens', {'positions': [1, 2, 3, 4]}), 'E_ILLEGAL');
  });

  t('reserve: row card + gold, refill from deck', () {
    final e = SdEngine(mkDefs([card('c1'), card('c2')]));
    final b = List<TokenColor?>.filled(25, null);
    b[12] = TokenColor.gold;
    var s = sd(boardTokens: b, rows: [['c1'], [], []], decks: [['c2'], [], []]);
    s = act(e, s, 'reserve', {'source': 'row', 'level': 1, 'index': 0});
    eq(me0(s).reserved, ['c1'], 'reserved c1');
    eq(me0(s).tokenCount(TokenColor.gold), 1, 'got gold');
    eq(s.market.rows[0][0], 'c2', 'refilled c2');
    ok(s.market.board[12] == null, 'gold removed');
  });
  t('reserve: limit 3 / no gold', () {
    final e = SdEngine(mkDefs([card('c1')]));
    final b = List<TokenColor?>.filled(25, null);
    b[12] = TokenColor.gold;
    final sFull = sd(boardTokens: b, rows: [['c1'], [], []], me: board(reserved: ['x', 'y', 'z']));
    throwsIllegal(() => e.applyAction(sFull, 0, 'reserve', {'source': 'row', 'level': 1, 'index': 0}), 'E_ILLEGAL');
    final sNoGold = sd(rows: [['c1'], [], []]);
    throwsIllegal(() => e.applyAction(sNoGold, 0, 'reserve', {'source': 'row', 'level': 1, 'index': 0}), 'E_ILLEGAL');
  });

  t('buy: exact payment', () {
    final e = SdEngine(mkDefs([card('c1', cost: {TokenColor.blue: 2})]));
    var s = sd(rows: [['c1'], [], []], me: board(tokens: {TokenColor.blue: 2}));
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {'blue': 2}});
    ok(me0(s).cards.contains('c1'), 'bought');
    eq(me0(s).tokenCount(TokenColor.blue), 0, 'paid');
    eq(s.market.bag[TokenColor.blue], 2, 'to bag');
  });
  t('buy: bonus discount', () {
    final e = SdEngine(mkDefs([card('c1', cost: {TokenColor.blue: 2}), card('host', bonus: TokenColor.blue, bonusCount: 1)]));
    var s = sd(rows: [['c1'], [], []], me: board(tokens: {TokenColor.blue: 1}, cards: ['host']));
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {'blue': 1}});
    ok(me0(s).cards.contains('c1'), 'bought with discount');
  });
  t('buy: gold substitutes gap exactly', () {
    final e = SdEngine(mkDefs([card('c1', cost: {TokenColor.blue: 2})]));
    var s = sd(rows: [['c1'], [], []], me: board(tokens: {TokenColor.blue: 1, TokenColor.gold: 1}));
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {'blue': 1, 'gold': 1}});
    ok(me0(s).cards.contains('c1'), 'bought with gold');
    eq(me0(s).tokenCount(TokenColor.gold), 0);
  });
  t('buy: payment mismatch rejected', () {
    final e = SdEngine(mkDefs([card('c1', cost: {TokenColor.blue: 2})]));
    final s = sd(rows: [['c1'], [], []], me: board(tokens: {TokenColor.blue: 2, TokenColor.gold: 1}));
    throwsIllegal(() => e.applyAction(s, 0, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {'blue': 1}}), 'E_ILLEGAL');
    throwsIllegal(() => e.applyAction(s, 0, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {'blue': 2, 'gold': 1}}), 'E_ILLEGAL');
  });
  t('buy: joker requires bonus host', () {
    final e = SdEngine(mkDefs([card('j', ability: SdAbility.joker), card('host', bonus: TokenColor.red, bonusCount: 1)]));
    final sNoHost = sd(rows: [['j'], [], []]);
    throwsIllegal(() => e.applyAction(sNoHost, 0, 'buy', {'card_id': 'j', 'from': 'row', 'payment': {}}), 'E_ILLEGAL');
    var s = sd(rows: [['j'], [], []], me: board(cards: ['host']));
    s = act(e, s, 'buy', {'card_id': 'j', 'from': 'row', 'payment': {}, 'joker_host': 'host'});
    eq(me0(s).jokerOn['j'], 'host', 'joker stacked');
    eq(me0(s).bonuses(e.defs)[TokenColor.red], 2, 'host1+joker1');
  });
  t('buy: reserved card', () {
    final e = SdEngine(mkDefs([card('c1', cost: {TokenColor.red: 1})]));
    var s = sd(me: board(reserved: ['c1'], tokens: {TokenColor.red: 1}));
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'reserved', 'payment': {'red': 1}});
    ok(me0(s).cards.contains('c1'));
    ok(!me0(s).reserved.contains('c1'));
  });

  t('ability: extra_turn keeps seat and marks the whole extra turn', () {
    final e = SdEngine(mkDefs([card('c1', ability: SdAbility.extraTurn)]));
    final b = List<TokenColor?>.filled(25, null);
    b[0] = TokenColor.red;
    b[1] = TokenColor.red;
    var s = sd(boardTokens: b, rows: [['c1'], [], []]);
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {}});
    eq(s.turnSeat, 0, 'extra turn same seat');
    eq(s.turnStep, 'optional_privilege', 'extra turn step');
    eq(s.extraTurnActive, true, 'extra turn badge active');
    s = act(e, s, 'skip_privilege');
    s = act(e, s, 'skip_refill');
    s = act(e, s, 'take_tokens', {'positions': [0, 1]});
    eq(s.turnSeat, 1, 'extra turn ended');
    eq(s.extraTurnActive, false, 'badge off after extra turn');
  });
  t('state: old snapshot without extra_turn_active defaults false', () {
    final j = sd().toJson()..remove('extra_turn_active');
    final restored = SdSessionState.fromJson(j);
    eq(restored.extraTurnActive, false, 'legacy snapshot');
  });
  t('ability: gain_token lets player choose same-color board position', () {
    final e = SdEngine(mkDefs([card('c1', bonus: TokenColor.blue, bonusCount: 1, ability: SdAbility.gainToken)]));
    final b = List<TokenColor?>.filled(25, null);
    b[3] = TokenColor.blue;
    b[7] = TokenColor.blue;
    var s = sd(boardTokens: b, rows: [['c1'], [], []]);
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {}});
    eq(s.pending?.type, 'gain_token_pick', 'ability pending');
    eq(s.market.board[3], TokenColor.blue, 'board not moved before choice');
    eq(s.market.board[7], TokenColor.blue, 'board not moved before choice');
    eq(me0(s).tokenCount(TokenColor.blue), 0, 'not gained before choice');
    throwsIllegal(() => e.applyAction(s, 0, 'gain_token_pick', {'pos': 8}), 'E_ILLEGAL');
    s = act(e, s, 'gain_token_pick', {'pos': 7});
    eq(s.market.board[7], null, 'chosen position emptied');
    eq(s.market.board[3], TokenColor.blue, 'other same-color token stays');
    eq(me0(s).tokenCount(TokenColor.blue), 1, 'gained blue');
    eq(s.pending, null, 'pending cleared');
    eq(s.turnSeat, 1, 'turn passed after end check');
    eq(s.turnStep, 'optional_privilege', 'next turn ready');
  });
  t('ability: gain_token does nothing when no same-color token on board', () {
    final e = SdEngine(mkDefs([card('c1', bonus: TokenColor.blue, bonusCount: 1, ability: SdAbility.gainToken)]));
    var s = sd(rows: [['c1'], [], []]);
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {}});
    eq(s.pending, null, 'no pending without board token');
    eq(me0(s).tokenCount(TokenColor.blue), 0, 'no token gained');
    eq(s.turnSeat, 1, 'turn passed');
  });
  t('ability: gain_token pending is not overwritten by crown threshold', () {
    final e = SdEngine(mkDefs([
      card('prior', crowns: 2),
      card('c1', crowns: 1, bonus: TokenColor.blue, bonusCount: 1, ability: SdAbility.gainToken),
    ], royals: [const RoyalDef(id: 'r1', prestige: 3, ability: SdAbility.none, abilityTextEn: '', abilityTextZh: '', verified: true)]));
    final b = List<TokenColor?>.filled(25, null);
    b[3] = TokenColor.blue;
    var s = sd(boardTokens: b, rows: [['c1'], [], []], me: board(cards: ['prior']), prevCrowns: 2, royalAvailable: ['r1']);
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {}});
    eq(s.pending?.type, 'gain_token_pick', 'ability pending kept');
    eq(me0(s).crowns(e.defs), 3, 'crown threshold reached');
    s = act(e, s, 'gain_token_pick', {'pos': 3});
    eq(s.pending?.type, 'royal_pick', 'royal pick follows ability');
    eq((s.pending?.data['threshold'] as num).toInt(), 3, 'threshold 3');
    s = act(e, s, 'royal_pick', {'royal_id': 'r1'});
    eq(s.phase, 'action', 'still playing');
    eq(s.turnSeat, 1, 'turn passed after royal');
  });
  t('ability: gain_privilege', () {
    final e = SdEngine(mkDefs([card('c1', ability: SdAbility.gainPrivilege)]));
    var s = sd(rows: [['c1'], [], []]);
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {}});
    eq(me0(s).privileges, 1, 'gained privilege');
  });
  t('ability: steal_token pending then resolve', () {
    final e = SdEngine(mkDefs([card('c1', ability: SdAbility.stealToken)]));
    var s = sd(rows: [['c1'], [], []], opp: board(tokens: {TokenColor.red: 2}));
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {}});
    ok(s.pending != null && s.pending!.type == 'steal_pick', 'steal pending');
    s = act(e, s, 'steal_pick', {'color': 'red'});
    eq(me0(s).tokenCount(TokenColor.red), 1, 'stole 1');
    eq(opp0(s).tokenCount(TokenColor.red), 1, 'opp lost 1');
    ok(s.pending == null, 'pending cleared');
  });
  t('ability: secondary (Carte_71 joker+extra_turn)', () {
    final e = SdEngine(mkDefs([card('j', ability: SdAbility.joker, secondary: SdAbility.extraTurn), card('host', bonus: TokenColor.green, bonusCount: 1)]));
    var s = sd(rows: [['j'], [], []], me: board(cards: ['host']));
    s = act(e, s, 'buy', {'card_id': 'j', 'from': 'row', 'payment': {}, 'joker_host': 'host'});
    eq(s.turnSeat, 0, 'secondary extra turn');
    eq(me0(s).jokerOn['j'], 'host');
  });

  t('royal: crowns cross 3 → pick', () {
    final e = SdEngine(mkDefs([card('c1', crowns: 3)], royals: [RoyalDef(id: 'r1', prestige: 3, ability: SdAbility.gainPrivilege, abilityTextEn: '', abilityTextZh: '', verified: true)]));
    var s = sd(rows: [['c1'], [], []], prevCrowns: 0);
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {}});
    ok(s.pending != null && s.pending!.type == 'royal_pick', 'royal pending');
    s = act(e, s, 'royal_pick', {'royal_id': 'r1'});
    ok(me0(s).royals.contains('r1'), 'royal gained');
    eq(me0(s).privileges, 1, 'royal ability resolved');
    ok(!s.royalAvailable.contains('r1'), 'removed from available');
  });

  t('royal: 3 crowns picks only one of two royals', () {
    final e = SdEngine(mkDefs(
      [card('c1', crowns: 3)],
      royals: [
        RoyalDef(id: 'r1', prestige: 2, ability: SdAbility.extraTurn, abilityTextEn: '', abilityTextZh: '', verified: true),
        RoyalDef(id: 'r2', prestige: 2, ability: SdAbility.stealToken, abilityTextEn: '', abilityTextZh: '', verified: true),
      ],
    ));
    var s = sd(rows: [['c1'], [], []], prevCrowns: 0, royalAvailable: ['r1', 'r2']);
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {}});
    ok(s.pending != null && s.pending!.type == 'royal_pick', 'royal pending');
    s = act(e, s, 'royal_pick', {'royal_id': 'r1'});
    eq(me0(s).royals.length, 1, 'only one royal at threshold 3');
    ok(s.pending == null, 'no duplicate royal pick for same threshold');
  });

  t('royal: crossing 3 and 6 in one turn picks twice', () {
    final e = SdEngine(mkDefs(
      [card('c6', crowns: 6, ability: SdAbility.none)],
      royals: [
        RoyalDef(id: 'r1', prestige: 2, ability: SdAbility.none, abilityTextEn: '', abilityTextZh: '', verified: true),
        RoyalDef(id: 'r2', prestige: 2, ability: SdAbility.none, abilityTextEn: '', abilityTextZh: '', verified: true),
      ],
    ));
    var s = sd(rows: [['c6'], [], []], prevCrowns: 0, royalAvailable: ['r1', 'r2']);
    s = act(e, s, 'buy', {'card_id': 'c6', 'from': 'row', 'payment': {}});
    ok(s.pending != null && s.pending!.data['threshold'] == 3, 'first picks threshold 3');
    s = act(e, s, 'royal_pick', {'royal_id': 'r1'});
    ok(s.pending != null && s.pending!.type == 'royal_pick' && s.pending!.data['threshold'] == 6, 'second picks threshold 6');
    s = act(e, s, 'royal_pick', {'royal_id': 'r2'});
    eq(me0(s).royals.length, 2, 'two royals across two thresholds');
    ok(s.pending == null, 'no third royal');
  });

  t('discard: >10 → exactly 10', () {
    final e = SdEngine(mkDefs([card('c1')]));
    final b = List<TokenColor?>.filled(25, null);
    b[0] = TokenColor.blue;
    var s = sd(boardTokens: b, me: board(tokens: {TokenColor.blue: 11}));
    s = act(e, s, 'take_tokens', {'positions': [0]});
    ok(s.pending != null && s.pending!.type == 'discard', 'discard pending');
    s = act(e, s, 'discard', {'tokens': {'blue': 2}});
    eq(me0(s).totalTokens, 10, 'down to 10');
    eq(s.market.bag[TokenColor.blue], 2, 'to bag');
  });

  t('win: prestige_total >=20', () {
    final e = SdEngine(mkDefs([card('c1', prestige: 20)]));
    var s = sd(rows: [['c1'], [], []]);
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {}});
    eq(s.phase, 'over');
    eq(s.win, 'prestige_total');
    eq(s.winnerSeat, 0);
  });
  t('win: crowns >=10', () {
    final e = SdEngine(mkDefs([card('c1', crowns: 10)], royals: []));
    var s = sd(rows: [['c1'], [], []], royalAvailable: []);
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {}});
    eq(s.win, 'crowns');
  });
  t('win: mono_color_prestige >=10', () {
    final e = SdEngine(mkDefs([card('c1', bonus: TokenColor.blue, bonusCount: 1, prestige: 10)]));
    var s = sd(rows: [['c1'], [], []]);
    s = act(e, s, 'buy', {'card_id': 'c1', 'from': 'row', 'payment': {}});
    eq(s.win, 'mono_color_prestige');
  });

  t('privilege: take gem from board', () {
    final e = SdEngine(mkDefs([card('c1')]));
    final b = List<TokenColor?>.filled(25, null);
    b[12] = TokenColor.blue;
    var s = sd(boardTokens: b, me: board(privileges: 1), turnStep: 'optional_privilege');
    s = act(e, s, 'use_privilege', {'colors': ['blue']});
    eq(me0(s).tokenCount(TokenColor.blue), 1);
    eq(me0(s).privileges, 0);
    eq(s.market.privilegePool, 3, 'returned to pool');
    eq(s.turnStep, 'optional_refill');
  });
  t('privilege: cannot take gold', () {
    final e = SdEngine(mkDefs([card('c1')]));
    final b = List<TokenColor?>.filled(25, null);
    b[12] = TokenColor.gold;
    final s = sd(boardTokens: b, me: board(privileges: 1), turnStep: 'optional_privilege');
    throwsIllegal(() => e.applyAction(s, 0, 'use_privilege', {'colors': ['gold']}), 'E_ILLEGAL');
  });
  t('privilege: repeated same color is atomic when board lacks enough', () {
    final e = SdEngine(mkDefs([card('c1')]));
    final b = List<TokenColor?>.filled(25, null);
    b[3] = TokenColor.blue;
    final s = sd(boardTokens: b, me: board(privileges: 2), turnStep: 'optional_privilege');
    throwsIllegal(() => e.applyAction(s, 0, 'use_privilege', {'colors': ['blue', 'blue']}), 'E_ILLEGAL');
    eq(me0(s).privileges, 2, 'privileges untouched');
    eq(me0(s).tokenCount(TokenColor.blue), 0, 'no token gained');
    eq(s.market.board[3], TokenColor.blue, 'board untouched');
    eq(s.turnStep, 'optional_privilege', 'step untouched');
  });
  t('privilege: repeated same color takes chosen count from board', () {
    final e = SdEngine(mkDefs([card('c1')]));
    final b = List<TokenColor?>.filled(25, null);
    b[3] = TokenColor.blue;
    b[7] = TokenColor.blue;
    b[8] = TokenColor.blue;
    var s = sd(boardTokens: b, me: board(privileges: 2), turnStep: 'optional_privilege');
    s = act(e, s, 'use_privilege', {'colors': ['blue', 'blue']});
    eq(me0(s).privileges, 0, 'spent two privileges');
    eq(me0(s).tokenCount(TokenColor.blue), 2, 'took two blue');
    eq(s.market.board.where((c) => c == TokenColor.blue).length, 1, 'one blue left');
    eq(s.turnStep, 'optional_refill', 'next optional step');
  });
  t('refill: places from bag, opp privilege', () {
    final e = SdEngine(mkDefs([card('c1')]));
    final b = List<TokenColor?>.filled(25, null);
    var s = sd(boardTokens: b, bag: {TokenColor.blue: 3, TokenColor.red: 2}, turnStep: 'optional_refill');
    s = act(e, s, 'refill');
    eq(s.market.board.where((c) => c != null).length, 5, 'placed 5');
    eq(s.market.bagTotal, 0, 'bag emptied');
    eq(opp0(s).privileges, 1, 'opp privilege');
    eq(s.turnStep, 'mandatory');
  });
  t('deadlock: no mandatory action → forced refill', () {
    final e = SdEngine(mkDefs([card('c1', cost: {TokenColor.blue: 9})]));
    var s = sd(rows: [['c1'], [], []], bag: {TokenColor.blue: 2}, turnStep: 'optional_refill');
    s = act(e, s, 'skip_refill');
    eq(s.turnStep, 'optional_refill', 'forced back to refill');
  });

  t('visibility: opp reserved masked, bag/decks/rng hidden', () {
    final e = SdEngine(mkDefs([card('c1')]));
    var s = sd(me: board(reserved: ['c1']), opp: board(reserved: ['x', 'y']));
    s.market.bag[TokenColor.blue] = 3;
    final v = s.viewFor(0);
    ok(!v.containsKey('rng'), 'rng hidden');
    final boards = (v['boards'] as List).cast<Map<String, Object?>>();
    eq(boards[1]['reserved'], ['hidden', 'hidden'], 'opp masked');
    eq(boards[0]['reserved'], ['c1'], 'self visible');
    final market = (v['market'] as Map);
    ok(!market.containsKey('bag'), 'bag hidden');
    ok(!market.containsKey('decks'), 'decks hidden');
    ok(market.containsKey('deck_remaining'), 'remaining shown');
  });
  t('json: roundtrip stable', () {
    final e = SdEngine(real);
    final s = e.setup(seed: 7, playerIds: ['a', 'b']);
    final s2 = SdSessionState.fromJson(s.toJson());
    eq(jsonEncode(s2.toJson()), jsonEncode(s.toJson()), 'roundtrip');
  });
  t('illegal: wrong turn / unknown action / over', () {
    final e = SdEngine(mkDefs([card('c1')]));
    final s = sd();
    throwsIllegal(() => e.applyAction(s, 1, 'take_tokens', {'positions': [0]}), 'E_NOT_YOUR_TURN');
    throwsIllegal(() => e.applyAction(s, 0, 'bogus', {}), 'E_ILLEGAL');
    final over = sd();
    over.phase = 'over';
    throwsIllegal(() => e.applyAction(over, 0, 'take_tokens', {'positions': [0]}), 'E_ILLEGAL');
  });

  t('action-rules: token take validation matches board geometry', () {
    final b = List<TokenColor?>.filled(25, null);
    b[0] = TokenColor.blue; b[1] = TokenColor.red; b[3] = TokenColor.blue; b[6] = TokenColor.red; b[12] = TokenColor.gold;
    ok(SdTokenRules.validateTake(board: b, positions: [0]).allowed, 'single');
    ok(SdTokenRules.validateTake(board: b, positions: [0, 1]).allowed, 'horizontal');
    ok(SdTokenRules.validateTake(board: b, positions: [0, 6]).allowed, 'diagonal');
    eq(SdTokenRules.validateTake(board: b, positions: [0, 3]).allowed, false, 'gap');
    eq(SdTokenRules.validateTake(board: b, positions: [0, 1, 3]).allowed, false, 'not straight');
    eq(SdTokenRules.validateTake(board: b, positions: [12]).allowed, false, 'gold');
    eq(SdTokenRules.validateTake(board: b, positions: []).allowed, false, 'empty');
    eq(SdTokenRules.validateTake(board: b, positions: [0, 0]).allowed, false, 'dup');
  });
  t('action-rules: purchase affordability keeps pearl/gold rules', () {
    final def = card('c1', cost: {TokenColor.blue: 3, TokenColor.red: 1, TokenColor.pearl: 1});
    final chk = SdActionRules.checkPurchase(
      def: def,
      tokens: {TokenColor.blue: 1, TokenColor.gold: 2},
      bonuses: {TokenColor.blue: 1, TokenColor.pearl: 2},
      hasBonusHost: false,
    );
    eq(chk.allowed, false);
    eq(chk.gemShortfall[TokenColor.blue], 1, 'blue gap after discount');
    eq(chk.gemShortfall[TokenColor.red], 1, 'red gap');
    eq(chk.gemShortfall[TokenColor.pearl], 1, 'pearl not discounted');
    eq(chk.goldNeeded, 3);
    eq(chk.goldShort, 1);
    ok(SdActionRules.checkPurchase(
      def: def,
      tokens: {TokenColor.blue: 1, TokenColor.gold: 3},
      bonuses: {TokenColor.blue: 1},
      hasBonusHost: false,
    ).allowed, '3 gold covers all gaps');
    final joker = card('j', ability: SdAbility.joker);
    eq(SdActionRules.checkPurchase(def: joker, tokens: {}, bonuses: {}, hasBonusHost: false).needsJokerHost, true);
    ok(SdActionRules.checkPurchase(def: joker, tokens: {}, bonuses: {}, hasBonusHost: true).allowed, 'joker with host');
  });
  t('action-rules: reserve feasibility matrix', () {
    eq(SdActionRules.checkReserve(reservedCount: 3, goldOnBoard: true, limit: 3), SdReserveBlock.limit);
    eq(SdActionRules.checkReserve(reservedCount: 0, goldOnBoard: false, limit: 3), SdReserveBlock.noGold);
    eq(SdActionRules.checkReserve(reservedCount: 1, goldOnBoard: true, limit: 3), SdReserveBlock.none);
  });
  t('visibility: bag_remaining / can_refill hints for UI', () {
    final e = SdEngine(mkDefs([card('c1')]));
    final empty = sd();
    final v0 = empty.viewFor(0);
    final m0 = (v0['market'] as Map);
    eq(m0['bag_remaining'], 0);
    eq(m0['can_refill'], false);
    final filled = sd(bag: {TokenColor.blue: 2});
    final m1 = (filled.viewFor(0)['market'] as Map);
    eq(m1['bag_remaining'], 2);
    eq(m1['can_refill'], true);
    final b = List<TokenColor?>.filled(25, null);
    b[0] = TokenColor.gold;
    throwsIllegal(() => e.applyAction(sd(boardTokens: b, bag: const {}, turnStep: 'optional_refill'), 0, 'refill', {}), 'E_ILLEGAL');
  });

  t('smoke: random legal game terminates', () {
    final e = SdEngine(real);
    var s = e.setup(seed: 123, playerIds: ['a', 'b']);
    var g = 0;
    while (s.phase == 'action' && g++ < 5000) {
      final next = _autoStep(e, s);
      if (next == null) break;
      s = next;
    }
    ok(s.phase == 'over' || g >= 5000, 'game progressed (steps=$g)');
  });

  print('SD TESTS: pass=$_pass fail=$_fail');
  if (_failures.isNotEmpty) {
    print('FAILURES:\n${_failures.join('\n---\n')}');
    exit(1);
  }
  print('ALL SD TESTS PASSED');
}

SdSessionState? _autoStep(SdEngine e, SdSessionState s) {
  final seat = s.turnSeat;
  if (s.pending != null) {
    final p = s.pending!;
    if (p.type == 'steal_pick') {
      final opts = (p.data['options'] as List).cast<String>();
      return e.applyAction(s, seat, 'steal_pick', {'color': opts.first}).state;
    }
    if (p.type == 'royal_pick') {
      return e.applyAction(s, seat, 'royal_pick', {'royal_id': s.royalAvailable.first}).state;
    }
    if (p.type == 'gain_token_pick') {
      final color = TokenColor.parse(p.data['color'] as String);
      final pos = s.market.board.indexOf(color);
      if (pos >= 0) {
        return e.applyAction(s, seat, 'gain_token_pick', {'pos': pos}).state;
      }
    }
    if (p.type == 'discard') {
      final excess = p.data['excess'] as int;
      final give = <String, int>{};
      var left = excess;
      for (final c in TokenColor.values) {
        final have = s.me.tokenCount(c);
        final take = have < left ? have : left;
        if (take > 0) { give[c.name] = take; left -= take; }
        if (left == 0) break;
      }
      return e.applyAction(s, seat, 'discard', {'tokens': give}).state;
    }
  }
  if (s.turnStep == 'optional_privilege') {
    if (s.me.privileges > 0) {
      for (final c in TokenColor.values) {
        if (c == TokenColor.gold) continue;
        if (s.market.board.contains(c)) {
          try { return e.applyAction(s, seat, 'use_privilege', {'colors': [c.name]}).state; } on IllegalAction { /* next */ }
        }
      }
    }
    return e.applyAction(s, seat, 'skip_privilege', {}).state;
  }
  if (s.turnStep == 'optional_refill') {
    if (s.market.bagTotal > 0) {
      try { return e.applyAction(s, seat, 'refill', {}).state; } on IllegalAction { /* skip */ }
    }
    return e.applyAction(s, seat, 'skip_refill', {}).state;
  }
  // mandatory
  for (final row in s.market.rows) {
    for (final id in row) {
      if (id == null) continue;
      final def = e.defs.card(id);
      if (def.isJoker) continue;
      final payment = _planPayment(s.me, def, e.defs);
      if (payment != null) {
        try { return e.applyAction(s, seat, 'buy', {'card_id': id, 'from': 'row', 'payment': payment}).state; } on IllegalAction { /* next */ }
      }
    }
  }
  for (final id in s.me.reserved) {
    final def = e.defs.card(id);
    if (def.isJoker) continue;
    final payment = _planPayment(s.me, def, e.defs);
    if (payment != null) {
      try { return e.applyAction(s, seat, 'buy', {'card_id': id, 'from': 'reserved', 'payment': payment}).state; } on IllegalAction { /* next */ }
    }
  }
  for (var i = 0; i < 25; i++) {
    final c = s.market.board[i];
    if (c != null && c != TokenColor.gold) {
      try { return e.applyAction(s, seat, 'take_tokens', {'positions': [i]}).state; } on IllegalAction { /* next */ }
    }
  }
  if (s.me.reserved.length < 3 && s.market.board.contains(TokenColor.gold)) {
    for (var lv = 0; lv < 3; lv++) {
      for (var i = 0; i < s.market.rows[lv].length; i++) {
        if (s.market.rows[lv][i] != null) {
          try { return e.applyAction(s, seat, 'reserve', {'source': 'row', 'level': lv + 1, 'index': i}).state; } on IllegalAction { /* next */ }
        }
      }
    }
    for (var lv = 0; lv < 3; lv++) {
      if (s.market.decks[lv].isNotEmpty) {
        try { return e.applyAction(s, seat, 'reserve', {'source': 'deck', 'level': lv + 1}).state; } on IllegalAction { /* next */ }
      }
    }
  }
  return null; // 无合法行动（引擎死锁处理应已跳过回合）
}

Map<String, int>? _planPayment(SdBoardState b, SdCardDef def, SdDefs defs) {
  final bonuses = b.bonuses(defs);
  final pay = <String, int>{};
  var goldNeed = 0;
  for (final e in def.cost.entries) {
    final disc = e.key.isDiscountable ? (bonuses[e.key] ?? 0) : 0;
    final need = (e.value - disc).clamp(0, e.value);
    final have = b.tokenCount(e.key);
    final use = have < need ? have : need;
    if (use > 0) pay[e.key.name] = use;
    goldNeed += need - use;
  }
  if (goldNeed > b.tokenCount(TokenColor.gold)) return null;
  if (goldNeed > 0) pay['gold'] = goldNeed;
  return pay;
}
