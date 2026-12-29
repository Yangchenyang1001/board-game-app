/// Splendor Duel 规则引擎：setup + applyAction（纯函数，copy-on-write）。
/// 规则口径：docs/03-model/research/splendor-duel-data.md（Dized+RuleRunner 交叉）；
/// 状态机：docs/03-model/data-model.md §5.3；行动枚举 §3 sd.action。
/// 实现期决策见 project/REVIEW-IMPL.md。
library;

import '../common/colors.dart';
import '../common/errors.dart';
import '../common/events.dart';
import '../common/rng.dart';
import '../common/schema.dart';
import 'sd_action_rules.dart';
import 'sd_state.dart';

/// 5×5 螺旋路径（中心 12 起，右→上→左→下 顺时针外扩）。
/// 官方盘面印刷螺旋方向待卡面校验（REVIEW-IMPL D-05）；补盘/开局按此路径放置。
final List<int> kSpiral = _buildSpiral();

List<int> _buildSpiral() {
  const n = 5;
  var r = 2, c = 2;
  final out = <int>[r * n + c];
  // 方向：右、上、左、下；步长 1,1,2,2,3,3,4,4,...
  const dirs = [
    [0, 1],
    [-1, 0],
    [0, -1],
    [1, 0],
  ];
  var step = 1, di = 0;
  while (out.length < n * n) {
    for (var rep = 0; rep < 2 && out.length < n * n; rep++) {
      final d = dirs[di % 4];
      for (var k = 0; k < step && out.length < n * n; k++) {
        r += d[0];
        c += d[1];
        if (r < 0 || r >= n || c < 0 || c >= n) continue;
        final idx = r * n + c;
        if (!out.contains(idx)) out.add(idx);
      }
      di++;
    }
    step++;
  }
  return out;
}

class SdEngine {
  final SdDefs defs;
  SdEngine(this.defs);

  // ---------- 开局 ----------

  SdSessionState setup({required int seed, required List<String> playerIds}) {
    assert(playerIds.length == 2);
    final rng = Rng(seed);
    final cfg = defs.config;
    // 牌堆洗牌
    final byLevel = <int, List<String>>{1: [], 2: [], 3: []};
    for (final c in defs.cards.values) {
      byLevel[c.level]!.add(c.id);
    }
    final decks = <List<String>>[];
    for (final lv in [1, 2, 3]) {
      final pile = byLevel[lv]!;
      rng.shuffle(pile);
      decks.add(pile);
    }
    // 金字塔翻牌 5/4/3
    final rows = <List<String?>>[];
    for (var lv = 0; lv < 3; lv++) {
      final row = <String?>[];
      for (var i = 0; i < cfg.rows[lv]; i++) {
        row.add(decks[lv].removeLast());
      }
      rows.add(row);
    }
    // 筹码盘：25 枚随机沿螺旋放置（开局盘满、布袋空）
    final pool = <TokenColor>[];
    for (final e in cfg.tokens.entries) {
      for (var i = 0; i < e.value; i++) {
        pool.add(e.key);
      }
    }
    rng.shuffle(pool);
    final board = List<TokenColor?>.filled(25, null);
    for (var i = 0; i < 25; i++) {
      board[kSpiral[i]] = pool[i];
    }
    final first = rng.nextInt(2);
    final boards = [SdBoardState(), SdBoardState()];
    // 后手开局先拿 1 特权
    boards[1 - first].privileges = 1;
    return SdSessionState(
      turnSeat: first,
      firstSeat: first,
      rng: rng,
      royalAvailable: defs.royals.keys.toList(),
      boards: boards,
      market: SdMarketState(
        rows: rows,
        board: board,
        bag: {},
        privilegePool: cfg.privileges - 1,
        decks: decks,
      ),
    );
  }

  // ---------- 行动入口 ----------

  /// 纯函数：返回新状态 + 事件列表；非法行动抛 IllegalAction。
  ({SdSessionState state, List<GameEvent> events}) applyAction(
    SdSessionState src,
    int seat,
    String type,
    Map<String, Object?> payload,
  ) {
    if (src.phase != 'action') {
      throw const IllegalAction('E_ILLEGAL', '对局已结束');
    }
    if (seat != src.turnSeat) {
      throw const IllegalAction('E_NOT_YOUR_TURN', '不是你的回合');
    }
    final s = src.copy();
    final ev = <GameEvent>[];
    // 待决子行动优先
    if (s.pending != null) {
      _applyPending(s, seat, type, payload, ev);
      return (state: s, events: ev);
    }
    switch (type) {
      case 'use_privilege':
        _usePrivilege(s, payload, ev);
      case 'skip_privilege':
        _requireStep(s, 'optional_privilege');
        s.turnStep = 'optional_refill';
      case 'refill':
        _refill(s, ev);
      case 'skip_refill':
        _requireStep(s, 'optional_refill');
        s.turnStep = 'mandatory';
        _checkMandatoryDeadlock(s, ev);
      case 'take_tokens':
        _requireStep(s, 'mandatory');
        _takeTokens(s, payload, ev);
        _endCheck(s, ev);
      case 'reserve':
        _requireStep(s, 'mandatory');
        _reserve(s, payload, ev);
        _endCheck(s, ev);
      case 'buy':
        _requireStep(s, 'mandatory');
        _buy(s, payload, ev);
        _endCheck(s, ev);
      default:
        throw IllegalAction('E_ILLEGAL', '未知行动: $type');
    }
    return (state: s, events: ev);
  }

  void _requireStep(SdSessionState s, String step) {
    if (s.turnStep != step) {
      throw IllegalAction('E_ILLEGAL', '当前步骤 ${s.turnStep} 不能做 $step 行动');
    }
  }

  // ---------- 可选行动 ----------

  void _usePrivilege(
      SdSessionState s, Map<String, Object?> p, List<GameEvent> ev) {
    _requireStep(s, 'optional_privilege');
    final colors = (p['colors'] as List?)?.cast<String>() ?? [];
    if (colors.isEmpty) {
      throw const IllegalAction('E_ILLEGAL', '使用特权须指定拿取的筹码颜色');
    }
    if (colors.length > s.me.privileges) {
      throw const IllegalAction('E_ILLEGAL', '特权数量不足');
    }
    final want = <TokenColor>[];
    for (final c in colors) {
      final tc = TokenColor.parse(c);
      if (!tc.isGem && tc != TokenColor.pearl) {
        throw const IllegalAction('E_ILLEGAL', '特权不能换黄金');
      }
      want.add(tc);
    }
    // 整批先核对盘面同色数量，避免扣了部分筹码后再失败留下半完成状态。
    final need = <TokenColor, int>{};
    for (final tc in want) {
      need[tc] = (need[tc] ?? 0) + 1;
    }
    for (final e in need.entries) {
      final onBoard = s.market.board.where((t) => t == e.key).length;
      if (onBoard < e.value) {
        throw IllegalAction('E_ILLEGAL', '盘上没有足够的 ${e.key.name}');
      }
    }
    for (final tc in want) {
      final idx = _findOnBoard(s, tc);
      s.market.board[idx] = null;
      s.me.addToken(tc);
    }
    s.me.privileges -= colors.length;
    s.market.privilegePool += colors.length;
    ev.add(GameEvent(Ev.privilege,
        {'seat': s.turnSeat, 'used': colors.length, 'gained': colors}));
    s.turnStep = 'optional_refill';
  }

  void _refill(SdSessionState s, List<GameEvent> ev) {
    _requireStep(s, 'optional_refill');
    if (s.market.bagTotal == 0) {
      throw const IllegalAction('E_ILLEGAL', '布袋为空，不能补盘');
    }
    final bagTokens = <TokenColor>[];
    for (final e in s.market.bag.entries) {
      for (var i = 0; i < e.value; i++) {
        bagTokens.add(e.key);
      }
    }
    s.rng.shuffle(bagTokens);
    s.market.bag.clear();
    var placed = 0;
    for (final idx in kSpiral) {
      if (bagTokens.isEmpty) break;
      if (s.market.board[idx] == null) {
        s.market.board[idx] = bagTokens.removeLast();
        placed++;
      }
    }
    // 袋有剩（空位不足）→ 放回袋
    for (final t in bagTokens) {
      s.market.bag[t] = (s.market.bag[t] ?? 0) + 1;
    }
    s.refilledThisTurn = true;
    _grantPrivilege(s, 1 - s.turnSeat, ev);
    ev.add(GameEvent(Ev.refill, {'seat': s.turnSeat, 'placed': placed}));
    s.turnStep = 'mandatory';
    _checkMandatoryDeadlock(s, ev);
  }

  /// 三强制皆不可 → 必须先补盘（data-model §3）。
  void _checkMandatoryDeadlock(SdSessionState s, List<GameEvent> ev) {
    if (s.turnStep != 'mandatory') return;
    if (_canTake(s) || _canReserve(s) || _canBuy(s)) return;
    if (!s.refilledThisTurn && s.market.bagTotal > 0) {
      // 回退到补盘步（强制）
      s.turnStep = 'optional_refill';
      ev.add(GameEvent(Ev.log, {'text': '三个强制行动皆不可执行，必须先补充牌盘'}));
      return;
    }
    // 补盘后仍无行动可做（极端残局）：记录并跳过回合（REVIEW-IMPL D-06）
    ev.add(GameEvent(Ev.log, {'text': '无可行强制行动且布袋已空，跳过本回合'}));
    s.turnStep = 'end_check';
    _finishTurn(s, ev);
  }

  bool _canTake(SdSessionState s) {
    for (final c in s.market.board) {
      if (c != null && c != TokenColor.gold) return true;
    }
    return false;
  }

  bool _canReserve(SdSessionState s) {
    return SdActionRules.checkReserve(
          reservedCount: s.me.reserved.length,
          goldOnBoard: _findOnBoard(s, TokenColor.gold) >= 0,
          limit: defs.config.reserveLimit,
        ) ==
        SdReserveBlock.none;
  }

  bool _canBuy(SdSessionState s) {
    final candidates = <String>[
      for (final row in s.market.rows)
        for (final id in row)
          if (id != null) id,
      ...s.me.reserved,
    ];
    for (final id in candidates) {
      if (_affordable(s, s.me, defs.card(id))) return true;
    }
    return false;
  }

  bool _affordable(SdSessionState s, SdBoardState b, SdCardDef def) {
    return SdActionRules.checkPurchase(
      def: def,
      tokens: b.tokens,
      bonuses: b.bonuses(defs),
      hasBonusHost: _hasBonusHost(b),
    ).allowed;
  }

  bool _hasBonusHost(SdBoardState b) {
    for (final id in b.cards) {
      final d = defs.card(id);
      if (!d.isJoker && d.bonus != null) return true;
    }
    return false;
  }

  // ---------- 强制行动 ----------

  void _takeTokens(
      SdSessionState s, Map<String, Object?> p, List<GameEvent> ev) {
    final pos = (p['positions'] as List?)?.cast<int>() ?? [];
    final check = SdTokenRules.validateTake(
      board: s.market.board,
      positions: pos,
    );
    if (!check.allowed) {
      throw IllegalAction('E_ILLEGAL', check.reason ?? '拿取不合法');
    }
    final taken = <TokenColor>[];
    for (final i in pos) {
      final c = s.market.board[i]!;
      s.market.board[i] = null;
      s.me.addToken(c);
      taken.add(c);
    }
    // 3 同色或 2 珍珠 → 对手 +1 特权
    final sameColor = taken.length == 3 &&
        taken.every((c) => c == taken[0]);
    final twoPearl =
        taken.where((c) => c == TokenColor.pearl).length == 2;
    if (sameColor || twoPearl) {
      _grantPrivilege(s, 1 - s.turnSeat, ev);
    }
    ev.add(GameEvent(Ev.take, {
      'seat': s.turnSeat,
      'positions': pos,
      'colors': [for (final c in taken) c.name],
    }));
  }

  void _reserve(
      SdSessionState s, Map<String, Object?> p, List<GameEvent> ev) {
    final goldIdx = _findOnBoard(s, TokenColor.gold);
    final block = SdActionRules.checkReserve(
      reservedCount: s.me.reserved.length,
      goldOnBoard: goldIdx >= 0,
      limit: defs.config.reserveLimit,
    );
    if (block == SdReserveBlock.limit) {
      throw const IllegalAction('E_ILLEGAL', '预留已达上限 3 张');
    }
    if (block == SdReserveBlock.noGold) {
      throw const IllegalAction('E_ILLEGAL', '盘上没有黄金，不能预留');
    }
    final source = p['source'] as String? ?? 'row';
    final level = (p['level'] as num?)?.toInt() ?? 0;
    String cardId;
    if (source == 'row') {
      final index = (p['index'] as num?)?.toInt() ?? -1;
      if (level < 1 || level > 3 ||
          index < 0 || index >= s.market.rows[level - 1].length) {
        throw const IllegalAction('E_ILLEGAL', '非法牌列位置');
      }
      final id = s.market.rows[level - 1][index];
      if (id == null) {
        throw const IllegalAction('E_ILLEGAL', '该位置已空');
      }
      cardId = id;
      s.market.rows[level - 1][index] =
          s.market.decks[level - 1].isEmpty
              ? null
              : s.market.decks[level - 1].removeLast();
    } else if (source == 'deck') {
      if (level < 1 || level > 3 || s.market.decks[level - 1].isEmpty) {
        throw const IllegalAction('E_ILLEGAL', '该牌堆已空');
      }
      cardId = s.market.decks[level - 1].removeLast();
    } else {
      throw const IllegalAction('E_ILLEGAL', 'source 须为 row/deck');
    }
    s.market.board[goldIdx] = null;
    s.me.addToken(TokenColor.gold);
    s.me.reserved.add(cardId);
    ev.add(GameEvent(Ev.reserve, {
      'seat': s.turnSeat,
      'source': source,
      if (source == 'deck') 'level': level,
      'card_id': cardId,
    }));
  }

  void _buy(SdSessionState s, Map<String, Object?> p, List<GameEvent> ev) {
    final cardId = p['card_id'] as String? ?? '';
    final def = defs.cards[cardId];
    if (def == null) {
      throw const IllegalAction('E_ILLEGAL', '未知卡牌');
    }
    final from = p['from'] as String? ?? 'row';
    // 定位卡来源
    var rowLv = -1, rowIdx = -1;
    if (from == 'row') {
      for (var lv = 0; lv < 3; lv++) {
        final i = s.market.rows[lv].indexOf(cardId);
        if (i >= 0) {
          rowLv = lv;
          rowIdx = i;
          break;
        }
      }
      if (rowLv < 0) {
        throw const IllegalAction('E_ILLEGAL', '金字塔中没有该卡');
      }
    } else if (from == 'reserved') {
      if (!s.me.reserved.contains(cardId)) {
        throw const IllegalAction('E_ILLEGAL', '预留区没有该卡');
      }
    } else {
      throw const IllegalAction('E_ILLEGAL', 'from 须为 row/reserved');
    }
    // joker 须已有带 bonus 卡，且指定叠放 host
    String? jokerHost;
    if (def.isJoker) {
      if (!_hasBonusHost(s.me)) {
        throw const IllegalAction('E_ILLEGAL', '没有带 bonus 的卡，不能购买万能卡');
      }
      jokerHost = p['joker_host'] as String?;
      if (jokerHost == null || !s.me.cards.contains(jokerHost)) {
        throw const IllegalAction('E_ILLEGAL', '须指定一张已购带 bonus 卡叠放');
      }
      final hostDef = defs.card(jokerHost);
      if (hostDef.isJoker || hostDef.bonus == null) {
        throw const IllegalAction('E_ILLEGAL', '叠放目标必须是带 bonus 的非万能卡');
      }
    }
    // 支付校验：payment 含各宝石/珍珠实付 + gold 代付
    final payment = <TokenColor, int>{};
    for (final e in ((p['payment'] as Map?) ?? {}).entries) {
      final tc = TokenColor.parse(e.key as String);
      final n = (e.value as num).toInt();
      if (n < 0) throw const IllegalAction('E_ILLEGAL', '支付不能为负');
      if (n > 0) payment[tc] = n;
    }
    final bonuses = s.me.bonuses(defs);
    var goldUsed = 0;
    for (final e in def.cost.entries) {
      final disc = e.key.isDiscountable ? (bonuses[e.key] ?? 0) : 0;
      final need = (e.value - disc).clamp(0, e.value);
      final paid = payment[e.key] ?? 0;
      if (paid > need) {
        throw IllegalAction('E_ILLEGAL', '${e.key.name} 支付超出所需');
      }
      if (paid > s.me.tokenCount(e.key)) {
        throw IllegalAction('E_ILLEGAL', '${e.key.name} 筹码不足');
      }
      goldUsed += need - paid;
    }
    // 不允许支付成本外颜色
    for (final tc in payment.keys) {
      if (tc == TokenColor.gold) continue;
      if (!def.cost.containsKey(tc)) {
        throw IllegalAction('E_ILLEGAL', '支付了不需要的颜色 ${tc.name}');
      }
    }
    final goldPaid = payment[TokenColor.gold] ?? 0;
    if (goldPaid != goldUsed) {
      throw const IllegalAction('E_ILLEGAL', '黄金代付数量须恰好补足缺口');
    }
    if (goldUsed > s.me.tokenCount(TokenColor.gold)) {
      throw const IllegalAction('E_ILLEGAL', '黄金不足');
    }
    // 扣款入袋
    for (final e in payment.entries) {
      s.me.addToken(e.key, -e.value);
      s.market.bag[e.key] = (s.market.bag[e.key] ?? 0) + e.value;
    }
    // 取卡
    if (from == 'row') {
      s.market.rows[rowLv][rowIdx] = s.market.decks[rowLv].isEmpty
          ? null
          : s.market.decks[rowLv].removeLast();
    } else {
      s.me.reserved.remove(cardId);
    }
    s.me.cards.add(cardId);
    if (def.isJoker) {
      s.me.jokerOn[cardId] = jokerHost!;
    }
    ev.add(GameEvent(Ev.buy, {
      'seat': s.turnSeat,
      'card_id': cardId,
      'from': from,
      'payment': {for (final e in payment.entries) e.key.name: e.value},
      if (jokerHost != null) 'joker_host': jokerHost,
    }));
    // 能力①：所购卡能力立即结算（end_check 第 1 步在此执行）
    _resolveCardAbility(s, def, ev);
    if (def.secondaryAbility != null) {
      _resolveAbilityEnum(s, def.secondaryAbility!, ev);
    }
  }

  void _resolveCardAbility(
      SdSessionState s, SdCardDef def, List<GameEvent> ev) {
    _resolveAbilityEnum(s, def.ability, ev);
  }

  void _resolveAbilityEnum(
      SdSessionState s, SdAbility ab, List<GameEvent> ev) {
    switch (ab) {
      case SdAbility.none:
      case SdAbility.joker:
        break; // joker 叠放已在购买时完成
      case SdAbility.extraTurn:
        s.extraTurn = true;
        ev.add(GameEvent(Ev.ability, {'seat': s.turnSeat, 'kind': 'extra_turn'}));
      case SdAbility.gainToken:
        // 拿 1 枚同色（joker 按所叠色）；盘上无则忽略，否则由玩家选择位置。
        final color = s.me.effectiveColor(defs.card(_lastBought(s)), defs);
        if (color != null && s.market.board.contains(color) && s.pending == null) {
          s.pending = SdPending('gain_token_pick', {'color': color.name});
          ev.add(GameEvent(Ev.abilityAsk, {
            'seat': s.turnSeat,
            'kind': 'gain_token_pick',
            'color': color.name,
          }));
        }
      case SdAbility.gainPrivilege:
        _grantPrivilege(s, s.turnSeat, ev);
      case SdAbility.stealToken:
        final opp = s.opp;
        final stealable = <TokenColor>[
          for (final c in TokenColor.values)
            if (c != TokenColor.gold && opp.tokenCount(c) > 0) c,
        ];
        if (stealable.isNotEmpty) {
          s.pending = SdPending('steal_pick',
              {'options': [for (final c in stealable) c.name]});
          ev.add(GameEvent(Ev.abilityAsk,
              {'seat': s.turnSeat, 'kind': 'steal_pick'}));
        }
    }
  }

  String _lastBought(SdSessionState s) => s.me.cards.last;

  // ---------- 回合末 ----------

  void _endCheck(SdSessionState s, List<GameEvent> ev) {
    s.turnStep = 'end_check';
    // 第 2 步：王冠 3/6 → 选皇室（能力结算第 1 步已在 buy 内完成）。
    // 若能力已产生待决（偷取/选位），不能在此覆盖它，待其解决后再继续。
    if (s.pending != null) return;
    _maybeRoyal(s, ev);
    if (s.pending != null) return;
    _afterRoyal(s, ev);
  }

  void _maybeRoyal(SdSessionState s, List<GameEvent> ev) {
    if (s.pending != null) return;
    final crowns = s.me.crowns(defs);
    for (final th in defs.config.royalThresholds) {
      if (s.prevCrowns < th && crowns >= th &&
          s.me.royals.length < defs.config.royalsPerPlayerMax &&
          s.royalAvailable.isNotEmpty) {
        s.pending = SdPending('royal_pick', {'threshold': th});
        ev.add(GameEvent(Ev.abilityAsk,
            {'seat': s.turnSeat, 'kind': 'royal_pick', 'threshold': th}));
        return;
      }
    }
  }

  void _afterRoyal(SdSessionState s, List<GameEvent> ev) {
    // 第 3 步：筹码 >10 弃到 10
    if (s.me.totalTokens > defs.config.handLimit) {
      s.pending = SdPending('discard',
          {'excess': s.me.totalTokens - defs.config.handLimit});
      ev.add(GameEvent(Ev.abilityAsk,
          {'seat': s.turnSeat, 'kind': 'discard'}));
      return;
    }
    _finishTurn(s, ev);
  }

  void _finishTurn(SdSessionState s, List<GameEvent> ev) {
    // 第 4 步：胜利判定（仅当前回合玩家）
    final cfg = defs.config;
    final me = s.me;
    String? win;
    if (me.prestige(defs) >= cfg.winPrestige) {
      win = 'prestige_total';
    } else if (me.crowns(defs) >= cfg.winCrowns) {
      win = 'crowns';
    } else {
      for (final e in me.monoPrestige(defs).entries) {
        if (e.value >= cfg.winMono) {
          win = 'mono_color_prestige';
          break;
        }
      }
    }
    if (win != null) {
      s.phase = 'over';
      s.win = win;
      s.winnerSeat = s.turnSeat;
      ev.add(GameEvent(Ev.win,
          {'seat': s.turnSeat, 'condition': win}));
      return;
    }
    // 换回合 / 再动：extra_turn_active 标记当前这整个回合是否为额外回合
    final again = s.extraTurn;
    s.extraTurn = false;
    s.extraTurnActive = again;
    s.refilledThisTurn = false;
    if (!again) {
      s.turnSeat = 1 - s.turnSeat;
    }
    s.turnStep = 'optional_privilege';
    s.prevCrowns = s.me.crowns(defs);
    ev.add(GameEvent(Ev.turn, {
      'seat': s.turnSeat,
      'extra_turn': again,
      'extra_turn_active': s.extraTurnActive,
      'step': s.turnStep,
    }));
  }

  // ---------- 待决子行动 ----------

  void _applyPending(SdSessionState s, int seat, String type,
      Map<String, Object?> p, List<GameEvent> ev) {
    final pending = s.pending!;
    switch (pending.type) {
      case 'steal_pick':
        if (type != 'steal_pick') {
          throw const IllegalAction('E_ILLEGAL', '须先选择偷取的筹码');
        }
        final tc = TokenColor.parse(p['color'] as String? ?? '');
        if (tc == TokenColor.gold || s.opp.tokenCount(tc) <= 0) {
          throw const IllegalAction('E_ILLEGAL', '不能偷该筹码');
        }
        s.opp.addToken(tc, -1);
        s.me.addToken(tc);
        s.pending = null;
        ev.add(GameEvent(Ev.ability,
            {'seat': seat, 'kind': 'steal_token', 'color': tc.name}));
        _continueEndCheck(s, ev);
      case 'royal_pick':
        if (type != 'royal_pick') {
          throw const IllegalAction('E_ILLEGAL', '须先选择皇室卡');
        }
        final id = p['royal_id'] as String? ?? '';
        if (!s.royalAvailable.contains(id)) {
          throw const IllegalAction('E_ILLEGAL', '该皇室卡不可选');
        }
        s.royalAvailable.remove(id);
        s.me.royals.add(id);
        // 标记本阈值已结算，避免 _maybeRoyal 在本次待决收尾时重复触发同一阈值。
        final threshold = (pending.data['threshold'] as num?)?.toInt();
        if (threshold != null && s.prevCrowns < threshold) {
          s.prevCrowns = threshold;
        }
        s.pending = null;
        ev.add(GameEvent(Ev.royal, {'seat': seat, 'royal_id': id}));
        _resolveAbilityEnum(s, defs.royal(id).ability, ev);
        if (s.pending != null) return; // 皇室能力可能再产生待决（偷取）
        _maybeRoyal(s, ev); // 理论上单回合至多触发一次，保险再查
        if (s.pending != null) return;
        _afterRoyal(s, ev);
      case 'gain_token_pick':
        if (type != 'gain_token_pick') {
          throw const IllegalAction('E_ILLEGAL', '须先选择拿取的筹码位置');
        }
        final expect = TokenColor.parse(pending.data['color'] as String? ?? '');
        final idx = (p['pos'] as num?)?.toInt() ?? -1;
        if (idx < 0 ||
            idx >= s.market.board.length ||
            s.market.board[idx] != expect) {
          throw const IllegalAction('E_ILLEGAL', '须选择指定颜色的盘面筹码');
        }
        s.market.board[idx] = null;
        s.me.addToken(expect);
        s.pending = null;
        ev.add(GameEvent(Ev.ability, {
          'seat': seat,
          'kind': 'gain_token',
          'color': expect.name,
          'pos': idx,
        }));
        _continueEndCheck(s, ev);
      case 'discard':
        if (type != 'discard') {
          throw const IllegalAction('E_ILLEGAL', '须先弃筹码到 10 枚');
        }
        final give = <TokenColor, int>{};
        for (final e in ((p['tokens'] as Map?) ?? {}).entries) {
          final tc = TokenColor.parse(e.key as String);
          final n = (e.value as num).toInt();
          if (n <= 0) continue;
          if (n > s.me.tokenCount(tc)) {
            throw const IllegalAction('E_ILLEGAL', '弃牌数量超出持有');
          }
          give[tc] = n;
        }
        final total = give.values.fold(0, (a, b) => a + b);
        if (s.me.totalTokens - total != defs.config.handLimit) {
          throw const IllegalAction('E_ILLEGAL', '须恰好弃到 10 枚');
        }
        for (final e in give.entries) {
          s.me.addToken(e.key, -e.value);
          s.market.bag[e.key] = (s.market.bag[e.key] ?? 0) + e.value;
        }
        s.pending = null;
        ev.add(GameEvent(Ev.discard, {
          'seat': seat,
          'tokens': {for (final e in give.entries) e.key.name: e.value},
        }));
        _finishTurn(s, ev);
      default:
        throw IllegalAction('E_ILLEGAL', '未知待决类型 ${pending.type}');
    }
  }

  void _continueEndCheck(SdSessionState s, List<GameEvent> ev) {
    // 偷取待决解除后继续 end_check 剩余步骤
    _maybeRoyal(s, ev);
    if (s.pending != null) return;
    _afterRoyal(s, ev);
  }

  // ---------- 工具 ----------

  int _findOnBoard(SdSessionState s, TokenColor c) {
    for (final idx in kSpiral) {
      if (s.market.board[idx] == c) return idx;
    }
    return -1;
  }

  void _grantPrivilege(SdSessionState s, int seat, List<GameEvent> ev) {
    if (s.market.privilegePool > 0) {
      s.market.privilegePool--;
      s.boards[seat].privileges++;
    } else if (s.boards[1 - seat].privileges > 0) {
      s.boards[1 - seat].privileges--;
      s.boards[seat].privileges++;
    } else {
      return; // 已持有全部 3 个 → 无事发生
    }
    ev.add(GameEvent(Ev.privilege, {'seat': seat, 'gained': 1}));
  }
}
