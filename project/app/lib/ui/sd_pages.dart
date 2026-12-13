/// P9–P10 璀璨宝石对决：对局 / 结算。
library;

import 'package:flutter/material.dart';
import 'package:rules_core/rules_core.dart';

import '../state/app_store.dart';
import '../sfx/sfx.dart';
import '../theme/cuphead_theme.dart';
import 'game_shell.dart';
import 'widgets.dart';

Map<String, Object?> _m(Object? v) =>
    v is Map ? v.cast<String, Object?>() : <String, Object?>{};
List<Object?> _l(Object? v) => v is List ? v : const [];
List<String> _ls(Object? v) => _l(v).map((e) => '$e').toList();
int _i(Object? v) => v is bool ? (v ? 1 : 0) : (v as num?)?.toInt() ?? 0;

class SdGamePage extends StatefulWidget {
  const SdGamePage({super.key});
  @override
  State<SdGamePage> createState() => _SdGamePageState();
}

class _SdGamePageState extends State<SdGamePage> {
  final Set<int> _selPos = {};
  final Map<String, int> _discard = {};

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final v = store.view ?? {};
    final boards = _l(v['boards']).map(_m).toList();
    if (boards.length < 2) {
      return const GameScaffold(title: '璀璨宝石对决', body: EmptyHint('等待开局…'));
    }
    final mySeat = store.mySeat;
    final me = boards[mySeat];
    final opp = boards[1 - mySeat];
    final turnSeat = _i(v['turn_seat']);
    final myTurn = turnSeat == mySeat;
    final step = v['turn_step'] as String? ?? '';
    final pending = _m(v['pending']);
    final market = _m(v['market']);
    final defs = store.assets?.sd;

    return GameScaffold(
      title: '璀璨宝石对决',
      body: ListView(padding: const EdgeInsets.all(12), children: [
        _TurnBanner(store: store, v: v, myTurn: myTurn, step: step),
        const SizedBox(height: 10),
        _VictoryProgress(store: store, me: me, opp: opp),
        const SizedBox(height: 10),
        if (pending.isNotEmpty)
          _PendingPanel(
            store: store,
            pending: pending,
            me: me,
            opp: opp,
            v: v,
            discard: _discard,
            onDiscardChange: () => setState(() {}),
          )
        else if (myTurn && step == 'optional_privilege')
          _PrivilegeStep(store: store, me: me)
        else if (myTurn && step == 'optional_refill')
          _RefillStep(store: store)
        else if (myTurn && step == 'mandatory')
          _MandatoryHint(selPos: _selPos, onTake: () {
            store.act('take_tokens', {'positions': _selPos.toList()});
            setState(_selPos.clear);
          }, onClear: () => setState(_selPos.clear)),
        const SizedBox(height: 10),
        const SectionTitle('市场金字塔', icon: Icons.diamond),
        const SizedBox(height: 6),
        _MarketPyramid(
          store: store,
          market: market,
          enabled: myTurn && step == 'mandatory' && pending.isEmpty,
        ),
        const SizedBox(height: 10),
        const SectionTitle('筹码盘', icon: Icons.grid_on),
        const SizedBox(height: 6),
        _TokenBoard(
          market: market,
          selPos: _selPos,
          enabled: myTurn && step == 'mandatory' && pending.isEmpty,
          onTap: (i) => setState(() {
            if (_selPos.contains(i)) {
              _selPos.remove(i);
            } else {
              _selPos.add(i);
            }
          }),
        ),
        const SizedBox(height: 10),
        _PlayerPanel(store: store, board: me, title: '我', mine: true),
        const SizedBox(height: 8),
        _PlayerPanel(store: store, board: opp, title: '对手', mine: false),
        const SizedBox(height: 10),
        const SectionTitle('日志', icon: Icons.receipt_long),
        InkPanel(
          color: Cup.cream,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final line in _ls(v['log']).reversed.take(6))
              Text('· $line', style: CupText.tiny),
          ]),
        ),
        if (defs == null) const EmptyHint('数据未加载'),
      ]),
    );
  }
}

class _TurnBanner extends StatelessWidget {
  const _TurnBanner({required this.store, required this.v, required this.myTurn, required this.step});
  final AppStore store;
  final Map<String, Object?> v;
  final bool myTurn;
  final String step;
  @override
  Widget build(BuildContext context) {
    final stepZh = switch (step) {
      'optional_privilege' => '可选：使用特权',
      'optional_refill' => '可选：补充市场',
      'mandatory' => '强制行动',
      _ => step,
    };
    return InkPanel(
      color: (myTurn ? Cup.cherry : Cup.sky).withValues(alpha: 0.25),
      child: Row(children: [
        Expanded(
          child: Text(myTurn ? '你的回合 · $stepZh' : '对手回合', style: CupText.head),
        ),
        if (v['extra_turn'] == true) const StatusPill('额外回合', color: Cup.gold),
      ]),
    );
  }
}

class _VictoryProgress extends StatelessWidget {
  const _VictoryProgress({required this.store, required this.me, required this.opp});
  final AppStore store;
  final Map<String, Object?> me, opp;
  @override
  Widget build(BuildContext context) {
    final cfg = store.assets?.sd.config;
    final wp = cfg?.winPrestige ?? 20;
    final wc = cfg?.winCrowns ?? 10;
    final wm = cfg?.winMono ?? 10;
    Widget row(String name, Map<String, Object?> b) {
      final st = _stats(store, b);
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          SizedBox(width: 56, child: Text(name, style: CupText.tiny)),
          Expanded(child: Text('声望 ${st.$1}/$wp', style: CupText.tiny)),
          Expanded(child: Text('王冠 ${st.$2}/$wc', style: CupText.tiny)),
          Expanded(child: Text('单色 ${st.$3}/$wm', style: CupText.tiny)),
        ]),
      );
    }

    return InkPanel(
      color: Cup.gold.withValues(alpha: 0.18),
      child: Column(children: [
        row('我', me),
        row('对手', opp),
      ]),
    );
  }
}

(int, int, int) _stats(AppStore store, Map<String, Object?> board) {
  final defs = store.assets?.sd;
  if (defs == null) return (0, 0, 0);
  var prestige = 0, crowns = 0;
  final mono = <String, int>{};
  for (final id in _ls(board['cards'])) {
    final c = defs.cards[id];
    if (c == null) continue;
    prestige += c.prestige;
    crowns += c.crowns;
    final col = _effectiveBonus(store, board, id);
    if (col != null) mono[col] = (mono[col] ?? 0) + c.prestige;
  }
  for (final id in _ls(board['royals'])) {
    prestige += defs.royals[id]?.prestige ?? 0;
  }
  final maxMono = mono.values.fold<int>(0, (a, b) => a > b ? a : b);
  return (prestige, crowns, maxMono);
}

String? _effectiveBonus(AppStore store, Map<String, Object?> board, String cardId) {
  final defs = store.assets?.sd;
  final c = defs?.cards[cardId];
  if (c == null) return null;
  if (c.isJoker) {
    final host = _m(board['joker_on'])[cardId] as String?;
    final hc = host == null ? null : defs?.cards[host];
    return hc?.bonus?.name;
  }
  return c.bonus?.name;
}

Map<String, int> _bonuses(AppStore store, Map<String, Object?> board) {
  final defs = store.assets?.sd;
  final out = <String, int>{};
  if (defs == null) return out;
  for (final id in _ls(board['cards'])) {
    final c = defs.cards[id];
    if (c == null) continue;
    final col = _effectiveBonus(store, board, id);
    if (col != null) out[col] = (out[col] ?? 0) + c.bonusCount;
  }
  return out;
}

class _MarketPyramid extends StatelessWidget {
  const _MarketPyramid({required this.store, required this.market, required this.enabled});
  final AppStore store;
  final Map<String, Object?> market;
  final bool enabled;
  @override
  Widget build(BuildContext context) {
    final rows = _l(market['rows']).map(_l).toList();
    return Column(children: [
      for (var lv = 0; lv < rows.length; lv++)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            SizedBox(width: 28, child: Text('L${lv + 1}', style: CupText.tiny)),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (var idx = 0; idx < rows[lv].length; idx++)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: rows[lv][idx] == null
                          ? _emptySlot()
                          : _CardTile(
                              store: store,
                              cardId: '${rows[lv][idx]}',
                              enabled: enabled,
                              onTap: enabled
                                  ? () => _showCard(context, store, '${rows[lv][idx]}', 'row', lv + 1, idx)
                                  : null,
                            ),
                    ),
                ]),
              ),
            ),
          ]),
        ),
    ]);
  }

  Widget _emptySlot() => Container(
        width: 72,
        height: 96,
        decoration: BoxDecoration(
          color: Cup.paperDark,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Cup.ink, width: 2),
        ),
        child: const Icon(Icons.hourglass_empty, color: Cup.inkSoft),
      );
}

class _CardTile extends StatelessWidget {
  const _CardTile({required this.store, required this.cardId, this.enabled = false, this.onTap, this.compact = false});
  final AppStore store;
  final String cardId;
  final bool enabled, compact;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = store.assets?.sd.cards[cardId];
    if (c == null) return const SizedBox(width: 72, height: 96);
    final bonusColor = c.bonus == null ? Cup.paperDark : (Cup.gemColor[c.bonus!.name] ?? Cup.paperDark);
    return InkWell(
      onTap: onTap,
      child: Container(
        width: compact ? 60 : 72,
        height: compact ? 84 : 96,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Cup.cream,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: enabled ? Cup.cherry : Cup.ink, width: enabled ? 3 : 2),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 12, height: 12, decoration: BoxDecoration(color: bonusColor, shape: BoxShape.circle, border: Border.all(color: Cup.ink))),
            const Spacer(),
            if (c.prestige > 0) Text('${c.prestige}', style: CupText.tiny),
            if (c.crowns > 0) Text('♛${c.crowns}', style: CupText.tiny),
          ]),
          const Spacer(),
          Wrap(spacing: 2, runSpacing: 2, children: [
            for (final e in c.cost.entries)
              if (e.value > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(color: Cup.gemColor[e.key.name] ?? Cup.paperDark, borderRadius: BorderRadius.circular(4), border: Border.all(color: Cup.ink, width: 0.5)),
                  child: Text('${e.value}', style: CupText.tiny.copyWith(fontSize: 9)),
                ),
          ]),
          if (c.ability != SdAbility.none)
            Icon(_abilityIcon(c.ability), size: 12, color: Cup.grape),
        ]),
      ),
    );
  }
}

IconData _abilityIcon(SdAbility a) => switch (a) {
      SdAbility.extraTurn => Icons.refresh,
      SdAbility.joker => Icons.auto_awesome,
      SdAbility.gainToken => Icons.add_circle,
      SdAbility.gainPrivilege => Icons.workspace_premium,
      SdAbility.stealToken => Icons.front_hand,
      SdAbility.none => Icons.circle,
    };

void _showCard(BuildContext context, AppStore store, String cardId, String from, int level, int index) {
  final c = store.assets?.sd.cards[cardId];
  if (c == null) return;
  final v = store.view ?? {};
  final boards = _l(v['boards']).map(_m).toList();
  final me = boards[store.mySeat];
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Cup.cream,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.all(16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(c.nameZh.isEmpty ? cardId : c.nameZh, style: CupText.title),
        Text('L${c.level} · 声望 ${c.prestige} · 王冠 ${c.crowns}', style: CupText.body),
        if (c.bonus != null)
          Text('折扣：${Cup.gemName[c.bonus!.name]}×${c.bonusCount}', style: CupText.body),
        Text('费用：${c.cost.entries.map((e) => '${Cup.gemName[e.key.name]}×${e.value}').join('，')}', style: CupText.body),
        if (c.ability != SdAbility.none)
          Text('能力：${_abilityIconLabel(c.ability)}', style: CupText.body),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: CartoonButton(
              label: '购买',
              color: Cup.cherry,
              onPressed: () {
                Navigator.pop(ctx);
                _doBuy(context, store, me, c, from);
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: CartoonButton(
              label: '预留',
              color: Cup.teal,
              onPressed: () {
                Navigator.pop(ctx);
                if (from == 'row') {
                  store.act('reserve', {'source': 'row', 'level': level, 'index': index});
                } else {
                  store.act('reserve', {'source': 'deck', 'level': level});
                }
              },
            ),
          ),
        ]),
      ]),
    ),
  );
}

String _abilityIconLabel(SdAbility a) => switch (a) {
      SdAbility.extraTurn => '额外回合',
      SdAbility.joker => '百搭',
      SdAbility.gainToken => '获得筹码',
      SdAbility.gainPrivilege => '获得特权',
      SdAbility.stealToken => '偷取筹码',
      SdAbility.none => '无',
    };

void _doBuy(BuildContext context, AppStore store, Map<String, Object?> me, SdCardDef c, String from) {
  final tokens = _m(me['tokens']);
  final bonuses = _bonuses(store, me);
  final payment = <String, int>{};
  var goldNeed = 0;
  for (final e in c.cost.entries) {
    final disc = e.key.isDiscountable ? (bonuses[e.key.name] ?? 0) : 0;
    final need = (e.value - disc).clamp(0, e.value);
    final have = _i(tokens[e.key.name]);
    final paid = need < have ? need : have;
    if (paid > 0) payment[e.key.name] = paid;
    goldNeed += need - paid;
  }
  final goldHave = _i(tokens['gold']);
  if (goldNeed > goldHave) {
    store.toast('筹码不足，无法购买');
    return;
  }
  if (goldNeed > 0) payment['gold'] = goldNeed;
  if (c.isJoker) {
    final hosts = _ls(me['cards']).where((id) {
      final hc = store.assets?.sd.cards[id];
      return hc != null && !hc.isJoker && hc.bonus != null;
    }).toList();
    if (hosts.isEmpty) {
      store.toast('没有带折扣的卡，不能购买百搭');
      return;
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Cup.cream,
        title: const Text('选择百搭叠放卡', style: CupText.head),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(children: [
            for (final h in hosts)
              ListTile(
                title: Text(store.assets?.sd.cards[h]?.nameZh ?? h, style: CupText.body),
                onTap: () {
                  Navigator.pop(ctx);
                  store.act('buy', {'card_id': c.id, 'from': from, 'payment': payment, 'joker_host': h});
                },
              ),
          ]),
        ),
      ),
    );
  } else {
    store.sfx.play(SfxKind.card);
    store.act('buy', {'card_id': c.id, 'from': from, 'payment': payment});
  }
}

class _TokenBoard extends StatelessWidget {
  const _TokenBoard({required this.market, required this.selPos, required this.enabled, required this.onTap});
  final Map<String, Object?> market;
  final Set<int> selPos;
  final bool enabled;
  final void Function(int) onTap;
  @override
  Widget build(BuildContext context) {
    final board = _l(market['board']);
    return InkPanel(
      color: Cup.cream,
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, mainAxisSpacing: 4, crossAxisSpacing: 4),
        itemCount: board.length,
        itemBuilder: (_, i) {
          final color = board[i] as String?;
          final sel = selPos.contains(i);
          return GestureDetector(
            onTap: enabled && color != null ? () => onTap(i) : null,
            child: Container(
              decoration: BoxDecoration(
                color: color == null ? Cup.paperDark : (Cup.gemColor[color] ?? Cup.paperDark),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: sel ? Cup.cherry : Cup.ink, width: sel ? 3 : 1.5),
              ),
              child: color == null
                  ? null
                  : Center(child: Text(Cup.gemName[color]?.substring(0, 1) ?? '', style: CupText.tiny)),
            ),
          );
        },
      ),
    );
  }
}

class _MandatoryHint extends StatelessWidget {
  const _MandatoryHint({required this.selPos, required this.onTake, required this.onClear});
  final Set<int> selPos;
  final VoidCallback onTake, onClear;
  @override
  Widget build(BuildContext context) => InkPanel(
        color: Cup.teal.withValues(alpha: 0.2),
        child: Column(children: [
          const Text('拿筹码（点选盘面）/ 点卡购买或预留', style: CupText.body),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: CartoonButton(
                label: '拿取 ${selPos.length} 颗',
                color: selPos.isEmpty ? Cup.cream : Cup.cherry,
                onPressed: selPos.isEmpty ? null : onTake,
              ),
            ),
            const SizedBox(width: 8),
            CartoonButton(label: '清空', small: true, color: Cup.cream, onPressed: onClear),
          ]),
        ]),
      );
}

class _PrivilegeStep extends StatelessWidget {
  const _PrivilegeStep({required this.store, required this.me});
  final AppStore store;
  final Map<String, Object?> me;
  @override
  Widget build(BuildContext context) {
    final priv = _i(me['privileges']);
    return InkPanel(
      color: Cup.grape.withValues(alpha: 0.2),
      child: Column(children: [
        Text('特权卷：$priv（可拿 1 颗非黄金筹码）', style: CupText.body),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final col in [...gemColors, TokenColor.pearl])
            CartoonButton(
              label: Cup.gemName[col.name] ?? col.name,
              small: true,
              color: Cup.gemColor[col.name] ?? Cup.cream,
              onPressed: priv > 0 ? () => store.act('use_privilege', {'colors': [col.name]}) : null,
            ),
        ]),
        const SizedBox(height: 8),
        CartoonButton(label: '跳过', small: true, color: Cup.cream, onPressed: () => store.act('skip_privilege')),
      ]),
    );
  }
}

class _RefillStep extends StatelessWidget {
  const _RefillStep({required this.store});
  final AppStore store;
  @override
  Widget build(BuildContext context) => InkPanel(
        color: Cup.sky.withValues(alpha: 0.2),
        child: Row(children: [
          Expanded(child: CartoonButton(label: '补充市场', color: Cup.teal, onPressed: () => store.act('refill'))),
          const SizedBox(width: 8),
          Expanded(child: CartoonButton(label: '跳过', color: Cup.cream, onPressed: () => store.act('skip_refill'))),
        ]),
      );
}

class _PendingPanel extends StatelessWidget {
  const _PendingPanel({required this.store, required this.pending, required this.me, required this.opp, required this.v, required this.discard, required this.onDiscardChange});
  final AppStore store;
  final Map<String, Object?> pending, me, opp, v;
  final Map<String, int> discard;
  final VoidCallback onDiscardChange;
  @override
  Widget build(BuildContext context) {
    final type = pending['type'] as String? ?? '';
    switch (type) {
      case 'steal_pick':
        final oppTokens = _m(opp['tokens']);
        final cols = TokenColor.values.where((c) => c != TokenColor.gold && _i(oppTokens[c.name]) > 0).toList();
        return InkPanel(
          color: Cup.cherry.withValues(alpha: 0.15),
          child: Column(children: [
            const Text('偷取对手 1 颗筹码', style: CupText.head),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final c in cols)
                CartoonButton(label: Cup.gemName[c.name] ?? c.name, small: true, color: Cup.gemColor[c.name] ?? Cup.cream, onPressed: () => store.act('steal_pick', {'color': c.name})),
            ]),
          ]),
        );
      case 'royal_pick':
        final avail = _ls(v['royal_available']);
        return InkPanel(
          color: Cup.gold.withValues(alpha: 0.25),
          child: Column(children: [
            const Text('选择皇室卡', style: CupText.head),
            const SizedBox(height: 8),
            for (final id in avail)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: CartoonButton(
                  label: store.assets?.sd.royals[id]?.abilityTextZh ?? id,
                  small: true,
                  color: Cup.gold,
                  expand: true,
                  onPressed: () => store.act('royal_pick', {'royal_id': id}),
                ),
              ),
          ]),
        );
      case 'discard':
        final tokens = _m(me['tokens']);
        final total = TokenColor.values.fold<int>(0, (a, c) => a + _i(tokens[c.name]));
        final excess = total - (store.assets?.sd.config.handLimit ?? 10);
        final chosen = discard.values.fold<int>(0, (a, b) => a + b);
        return InkPanel(
          color: Cup.mustard.withValues(alpha: 0.25),
          child: Column(children: [
            Text('弃筹码至 10 颗（需弃 $excess，已选 $chosen）', style: CupText.head),
            const SizedBox(height: 8),
            for (final c in TokenColor.values)
              if (_i(tokens[c.name]) > 0)
                Row(children: [
                  Expanded(child: Text('${Cup.gemName[c.name]}（有 ${_i(tokens[c.name])}）', style: CupText.body)),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () {
                      final cur = discard[c.name] ?? 0;
                      if (cur > 0) discard[c.name] = cur - 1;
                      onDiscardChange();
                    },
                  ),
                  Text('${discard[c.name] ?? 0}', style: CupText.body),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () {
                      final cur = discard[c.name] ?? 0;
                      if (cur < _i(tokens[c.name])) discard[c.name] = cur + 1;
                      onDiscardChange();
                    },
                  ),
                ]),
            const SizedBox(height: 8),
            CartoonButton(
              label: '确认弃牌',
              color: chosen == excess ? Cup.cherry : Cup.cream,
              expand: true,
              onPressed: chosen == excess
                  ? () {
                      store.act('discard', {'tokens': {for (final e in discard.entries) if (e.value > 0) e.key: e.value}});
                      discard.clear();
                    }
                  : null,
            ),
          ]),
        );
      default:
        return EmptyHint('待决：$type', icon: Icons.help);
    }
  }
}

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel({required this.store, required this.board, required this.title, required this.mine});
  final AppStore store;
  final Map<String, Object?> board;
  final String title;
  final bool mine;
  @override
  Widget build(BuildContext context) {
    final tokens = _m(board['tokens']);
    final bonuses = _bonuses(store, board);
    final cards = _ls(board['cards']);
    final reserved = _ls(board['reserved']);
    final hidden = reserved.contains('hidden');
    final priv = _i(board['privileges']);
    final royals = _ls(board['royals']);
    return InkPanel(
      color: (mine ? Cup.teal : Cup.sky).withValues(alpha: 0.15),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, style: CupText.head)),
          StatusPill('特权 $priv', color: Cup.grape),
          const SizedBox(width: 6),
          StatusPill('皇室 ${royals.length}', color: Cup.gold),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 4, runSpacing: 4, children: [
          for (final c in TokenColor.values)
            if (_i(tokens[c.name]) > 0)
              TokenChip(color: c.name, count: _i(tokens[c.name]), size: 26),
        ]),
        const SizedBox(height: 6),
        Text('折扣：${bonuses.entries.map((e) => '${Cup.gemName[e.key]}×${e.value}').join(' ')}', style: CupText.tiny),
        Text('已购 ${cards.length} 张', style: CupText.tiny),
        const SizedBox(height: 6),
        if (mine && reserved.isNotEmpty)
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final id in reserved)
              _CardTile(
                store: store,
                cardId: id,
                compact: true,
                enabled: true,
                onTap: () => _showCard(context, store, id, 'reserved', store.assets?.sd.cards[id]?.level ?? 1, 0),
              ),
          ])
        else if (!mine)
          Text('预留：${hidden ? '隐藏' : reserved.length} 张', style: CupText.tiny),
      ]),
    );
  }
}

// ================= P10 结算 =================
class SdResultPage extends StatelessWidget {
  const SdResultPage({super.key});
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final result = store.gameOverResult ?? {};
    final win = result['win'] as String? ?? '';
    final winnerSeat = _i(result['winner_seat']);
    final winZh = switch (win) {
      'prestige_total' => '总声望 ≥ 20',
      'crowns' => '王冠 ≥ 10',
      'mono_color_prestige' => '单色声望 ≥ 10',
      _ => win,
    };
    String nick(int seat) {
      for (final p in store.players) {
        if (_i(p['seat']) == seat) return p['nickname'] as String? ?? '?';
      }
      return '座位$seat';
    }

    final state = _m(result['state']);
    final boards = _l(state['boards']).map(_m).toList();
    return GameScaffold(
      title: '终局 · 璀璨宝石对决',
      body: ListView(padding: const EdgeInsets.all(16), children: [
        InkPanel(
          color: Cup.gold.withValues(alpha: 0.35),
          child: Column(children: [
            const Icon(Icons.emoji_events, size: 48, color: Cup.cherry),
            const SizedBox(height: 8),
            Text(nick(winnerSeat), style: CupText.title),
            const Text('获胜！', style: CupText.head),
            const SizedBox(height: 4),
            StatusPill(winZh, color: Cup.teal),
          ]),
        ),
        const SizedBox(height: 16),
        const SectionTitle('终局统计', icon: Icons.leaderboard),
        const SizedBox(height: 8),
        for (var s = 0; s < boards.length; s++)
          Builder(builder: (_) {
            final st = _stats(store, boards[s]);
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkPanel(
                color: s == winnerSeat ? Cup.gold.withValues(alpha: 0.25) : Cup.cream,
                child: Row(children: [
                  Expanded(child: Text(nick(s), style: CupText.head)),
                  Text('声望 ${st.$1}', style: CupText.tiny),
                  const SizedBox(width: 8),
                  Text('王冠 ${st.$2}', style: CupText.tiny),
                  const SizedBox(width: 8),
                  Text('卡 ${_ls(boards[s]['cards']).length}', style: CupText.tiny),
                ]),
              ),
            );
          }),
        const SizedBox(height: 16),
        if (store.isHost) ...[
          CartoonButton(label: '再来一局', icon: Icons.replay, color: Cup.cherry, expand: true, onPressed: () => store.rematch()),
          const SizedBox(height: 8),
          CartoonButton(label: '回大厅', icon: Icons.home, color: Cup.cream, small: true, expand: true, onPressed: () => store.backToLobby()),
        ] else
          const EmptyHint('等待房主操作…', icon: Icons.hourglass_top),
      ]),
    );
  }
}
