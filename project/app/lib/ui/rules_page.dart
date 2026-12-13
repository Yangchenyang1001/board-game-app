/// P11 规则查阅：游戏切换、规则正文、卡/运动员查询。
library;

import 'package:flutter/material.dart';
import 'package:rules_core/rules_core.dart';

import '../state/app_store.dart';
import '../theme/cuphead_theme.dart';
import 'game_shell.dart';
import 'widgets.dart';

class RulesPage extends StatefulWidget {
  const RulesPage({super.key, this.initialGame});
  final String? initialGame;
  @override
  State<RulesPage> createState() => _RulesPageState();
}

class _RulesPageState extends State<RulesPage> {
  late String _game = widget.initialGame ?? 'magical_athlete';
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return GameScaffold(
      title: '规则库',
      showBack: true,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: CartoonButton(
                label: '胡闹运动会',
                small: true,
                color: _game == 'magical_athlete' ? Cup.cherry : Cup.cream,
                onPressed: () => setState(() => _game = 'magical_athlete'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: CartoonButton(
                label: '璀璨宝石对决',
                small: true,
                color: _game == 'splendor_duel' ? Cup.cherry : Cup.cream,
                onPressed: () => setState(() => _game = 'splendor_duel'),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            controller: _search,
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search), labelText: '搜索运动员 / 卡牌'),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              InkPanel(
                color: Cup.cream,
                child: Text(
                  _game == 'magical_athlete' ? _maRules : _sdRules,
                  style: CupText.body.copyWith(height: 1.6),
                ),
              ),
              const SizedBox(height: 16),
              const SectionTitle('图鉴', icon: Icons.style),
              const SizedBox(height: 8),
              if (_game == 'magical_athlete')
                ..._maEntries(store)
              else
                ..._sdEntries(store),
            ],
          ),
        ),
      ]),
    );
  }

  List<Widget> _maEntries(AppStore store) {
    final defs = store.assets?.ma;
    if (defs == null) return [const EmptyHint('数据未加载')];
    final list = defs.athletes.values.where((a) =>
        _query.isEmpty ||
        a.nameZh.toLowerCase().contains(_query) ||
        a.nameEn.toLowerCase().contains(_query) ||
        a.id.toLowerCase().contains(_query)).toList();
    return [
      for (final a in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkPanel(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(a.nameZh, style: CupText.head)),
                StatusPill(a.isOptional ? '可选' : '强制', color: Cup.teal),
              ]),
              Text(a.nameEn, style: CupText.tiny),
              const SizedBox(height: 6),
              Text(a.abilityTextZh, style: CupText.body),
            ]),
          ),
        ),
    ];
  }

  List<Widget> _sdEntries(AppStore store) {
    final defs = store.assets?.sd;
    if (defs == null) return [const EmptyHint('数据未加载')];
    final cards = defs.cards.values.where((c) =>
        _query.isEmpty ||
        c.nameZh.toLowerCase().contains(_query) ||
        c.id.toLowerCase().contains(_query)).toList();
    final royals = defs.royals.values.where((r) =>
        _query.isEmpty ||
        r.id.toLowerCase().contains(_query) ||
        r.abilityTextZh.toLowerCase().contains(_query)).toList();
    return [
      for (final r in royals)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkPanel(
            color: Cup.gold.withValues(alpha: 0.25),
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('皇室 · ${r.id}', style: CupText.head),
              Text('声望 ${r.prestige}', style: CupText.tiny),
              const SizedBox(height: 6),
              Text(r.abilityTextZh, style: CupText.body),
            ]),
          ),
        ),
      for (final c in cards)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkPanel(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text(c.nameZh.isEmpty ? c.id : c.nameZh,
                        style: CupText.head)),
                StatusPill('L${c.level}', color: Cup.sky),
              ]),
              const SizedBox(height: 4),
              Text(
                '声望 ${c.prestige} · 王冠 ${c.crowns}'
                '${c.bonus != null ? ' · 折扣 ${Cup.gemName[c.bonus!.name] ?? c.bonus!.name}×${c.bonusCount}' : ''}',
                style: CupText.tiny,
              ),
              const SizedBox(height: 4),
              Text('费用：${_costText(c)}', style: CupText.body),
              if (c.ability != SdAbility.none)
                Text('能力：${_abilityZh(c.ability)}', style: CupText.body),
            ]),
          ),
        ),
    ];
  }

  String _costText(SdCardDef c) {
    if (c.cost.isEmpty) return '无';
    return c.cost.entries
        .map((e) => '${Cup.gemName[e.key.name] ?? e.key.name}×${e.value}')
        .join('，');
  }
}

String _abilityZh(SdAbility a) => switch (a) {
      SdAbility.none => '无',
      SdAbility.extraTurn => '额外回合',
      SdAbility.joker => '百搭（购买时充当任意宝石）',
      SdAbility.gainToken => '获得筹码',
      SdAbility.gainPrivilege => '获得特权',
      SdAbility.stealToken => '偷取对手筹码',
    };

const String _maRules = '''
【胡闹运动会 · Magical Athlete】

目标：四场竞速后，累计奖牌积分最高者获胜。

流程：
1. 轮抽：明牌池为「玩家数×2」张运动员卡，按蛇形顺序每人轮流选取，直到每人凑满 4 名运动员组成队伍。
2. 赛前派员：每场开始前，每人从剩余队伍中暗选 1 名（2 人局选 2 名）派出，全员确认后同时揭示。
3. 竞速：轮流掷骰前进，触发赛道特殊格（箭头位移、绊倒、星星、终点）与运动员能力。能力分强制/可选，按结算链依次处理。
4. 单场结算：第 1 名得金筹码、第 2 名得银筹码，其余得铜筹码；筹码堆顶预览决定分值。
5. 四场结束后按金/银/铜筹码总分排名，最高者夺冠（可并列）。

赛道：4 条赛道分温和(mild)/狂野(wild)两面，含特殊格。
平局：轮抽先手以掷骰决定，平局重掷。
''';

const String _sdRules = '''
【璀璨宝石对决 · Splendor Duel】

目标：率先达成任一胜利条件即获胜——
· 总声望 ≥ 20；或 · 王冠 ≥ 10；或 · 单色声望 ≥ 10。

回合步骤：
1. 可选特权：若有特权卷，可消耗 1 张从布袋拿 1 颗非黄金筹码（可跳过）。
2. 可选补牌：可消耗特权补充市场牌列（可跳过）。
3. 强制行动（三选一）：
   · 拿筹码：从 5×5 筹码盘取最多 3 颗同色（或 2 颗珍珠），须相邻；取珍珠会给予对手特权。
   · 预留：预留 1 张市场卡或牌堆顶卡（须盘上有黄金），上限 3 张，获得 1 黄金。
   · 购买：用筹码+已购卡折扣支付费用购买市场卡或预留卡；百搭卡可充当任意宝石。

配件：筹码盘 25 格、布袋、3 级牌堆（30/24/13）、特权卷 3、皇室卡 4。
皇室：声望达到阈值(3/6)自动获得皇室卡（每人最多 2 张）。
手牌上限：筹码总数超过 10 须弃至 10。
能力：额外回合、百搭、获得筹码、获得特权、偷取对手筹码。
''';
