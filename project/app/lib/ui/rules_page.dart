/// P11 规则查阅：游戏切换、规则正文、卡/运动员查询。
library;

import 'package:flutter/material.dart';
import 'package:rules_core/rules_core.dart';

import '../state/app_store.dart';
import '../theme/poster_theme.dart';
import 'game_shell.dart';
import 'history_page.dart';
import 'poster_icons.dart';
import 'poster_ui.dart';
import 'settings_page.dart';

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

  void _goTab(BuildContext context, PosterTab tab) {
    final nav = Navigator.of(context);
    switch (tab) {
      case PosterTab.home:
        nav.popUntil((r) => r.isFirst);
      case PosterTab.history:
        if (nav.canPop()) {
          nav.pushReplacement(MaterialPageRoute(builder: (_) => const HistoryPage()));
        } else {
          nav.push(MaterialPageRoute(builder: (_) => const HistoryPage()));
        }
      case PosterTab.settings:
        if (nav.canPop()) {
          nav.pushReplacement(MaterialPageRoute(builder: (_) => const SettingsPage()));
        } else {
          nav.push(MaterialPageRoute(builder: (_) => const SettingsPage()));
        }
      case PosterTab.rules:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return PosterPageScaffold(
      title: '规则库',
      backgroundAsset: 'rules',
      showBack: store.inRoom && Navigator.of(context).canPop(),
      dockPanel: store.inRoom
          ? null
          : PosterDock(active: PosterTab.rules, onSelect: (tab) => _goTab(context, tab)),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // 游戏切换
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: PosterToggleChip(
                    label: '胡闹运动会',
                    selected: _game == 'magical_athlete',
                    onTap: () => setState(() => _game = 'magical_athlete'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: PosterToggleChip(
                    label: '璀璨宝石对决',
                    selected: _game == 'splendor_duel',
                    onTap: () => setState(() => _game = 'splendor_duel'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          PosterInput(
            controller: _search,
            hint: '搜索运动员 / 卡牌',
            prefixIcon: Icons.search,
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
          const SizedBox(height: 16),
          const PosterSection(label: '规则正文', en: 'RULES', icon: Icons.menu_book_outlined),
          const SizedBox(height: 10),
          PosterCard(
            child: Text(
              _game == 'magical_athlete' ? _maRules : _sdRules,
              style: PosterText.body.copyWith(height: 1.7),
            ),
          ),
          const SizedBox(height: 18),
          PosterSection(
            label: '图鉴',
            en: 'CODEX',
            icon: Icons.style_outlined,
            count: _game == 'magical_athlete'
                ? '${_maEntries(store).length}'
                : '${_sdEntries(store).length}',
            countSuffix: '条',
          ),
          const SizedBox(height: 10),
          if (_game == 'magical_athlete') ..._maEntries(store) else ..._sdEntries(store),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  List<Widget> _maEntries(AppStore store) {
    final defs = store.assets?.ma;
    if (defs == null) return [const _EmptyCard('数据未加载')];
    final list = defs.athletes.values.where((a) =>
        _query.isEmpty ||
        a.nameZh.toLowerCase().contains(_query) ||
        a.nameEn.toLowerCase().contains(_query) ||
        a.id.toLowerCase().contains(_query)).toList();
    if (list.isEmpty) return [const _EmptyCard('没有匹配的运动员')];
    return [
      for (final a in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PosterCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ArtSlot(
                  assetId: 'athletes/${a.id}',
                  size: 44,
                  circle: true,
                  label: a.nameZh,
                  icon: Icons.emoji_events_outlined,
                  fit: BoxFit.cover,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.nameZh,
                          style: PosterText.body.copyWith(fontSize: 15, fontWeight: FontWeight.w900)),
                      Text(a.nameEn, style: PosterText.cardEn),
                      const SizedBox(height: 6),
                      Text(a.abilityTextZh, style: PosterText.body),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _sdEntries(AppStore store) {
    final defs = store.assets?.sd;
    if (defs == null) return [const _EmptyCard('数据未加载')];
    final cards = defs.cards.values.where((c) =>
        _query.isEmpty ||
        c.nameZh.toLowerCase().contains(_query) ||
        c.id.toLowerCase().contains(_query)).toList();
    final royals = defs.royals.values.where((r) =>
        _query.isEmpty ||
        r.id.toLowerCase().contains(_query) ||
        r.abilityTextZh.toLowerCase().contains(_query)).toList();
    if (cards.isEmpty && royals.isEmpty) return [const _EmptyCard('没有匹配的卡牌')];
    return [
      for (final r in royals)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PosterCard(
            color: Poster.yellow,
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ArtSlot(
                  assetId: 'sd/cards/${r.id}',
                  width: 40,
                  height: 56,
                  label: '皇室',
                  icon: Icons.workspace_premium_outlined,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('皇室 · ${r.id}',
                          style: PosterText.body.copyWith(fontSize: 15, fontWeight: FontWeight.w900)),
                      Text('声望 ${r.prestige}', style: PosterText.caption),
                      const SizedBox(height: 6),
                      Text(r.abilityTextZh, style: PosterText.body),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      for (final c in cards)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PosterCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ArtSlot(
                  assetId: 'sd/cards/${c.id}',
                  width: 48,
                  height: 64,
                  label: c.nameZh.isEmpty ? c.id : c.nameZh,
                  icon: Icons.style_outlined,
                  fit: BoxFit.cover,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(c.nameZh.isEmpty ? c.id : c.nameZh,
                                style: PosterText.body.copyWith(fontSize: 15, fontWeight: FontWeight.w900)),
                          ),
                          PosterPill(text: 'L${c.level}', dotColor: Poster.blue),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '声望 ${c.prestige} · 王冠 ${c.crowns}'
                        '${c.bonus != null ? ' · 折扣 ${_gemName(c.bonus!)}×${c.bonusCount}' : ''}',
                        style: PosterText.caption,
                      ),
                      const SizedBox(height: 4),
                      Text('费用：${_costText(c)}', style: PosterText.body),
                      if (c.ability != SdAbility.none)
                        Text('能力：${_abilityZh(c.ability)}', style: PosterText.body),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  String _costText(SdCardDef c) {
    if (c.cost.isEmpty) return '无';
    return c.cost.entries.map((e) => '${_gemName(e.key)}×${e.value}').join('，');
  }
}

String _gemName(TokenColor c) => switch (c) {
      TokenColor.white => '钻石',
      TokenColor.blue => '蓝宝石',
      TokenColor.green => '祖母绿',
      TokenColor.red => '红宝石',
      TokenColor.black => '黑宝石',
      TokenColor.pearl => '珍珠',
      TokenColor.gold => '黄金',
    };

class _EmptyCard extends StatelessWidget {
  const _EmptyCard(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => PosterCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        child: Row(
          children: [
            const PosterIcon(icon: Icons.search_off, size: 20, color: Poster.cap),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: PosterText.body.copyWith(color: Poster.cap))),
          ],
        ),
      );
}

String _abilityZh(SdAbility a) => switch (a) {
      SdAbility.none => '无',
      SdAbility.extraTurn => '额外回合',
      SdAbility.joker => '百搭奖励（叠放在带奖励的卡上，获得该色奖励）',
      SdAbility.gainToken => '拿同色筹码',
      SdAbility.gainPrivilege => '获得特权',
      SdAbility.stealToken => '偷取对手筹码',
    };

const String _maRules = '''
【胡闹运动会 · Magical Athlete】

目标：四场竞速后，累计筹码积分最高者获胜（可并列）。

流程：
1. 轮抽：掷骰定先选。双人局明牌池 8 名（每人每轮抽 4 名，共 2 轮，最终每人 8 名）；标准局（3–6 人）明牌池为玩家数×2（每人每轮抽 2 名，共 2 轮，最终每人 4 名）。按蛇形顺序轮流选取，第 2 轮重新翻牌。
2. 赛前派员：每场开始前，每人从剩余队伍中暗选 1 名（双人局选 2 名）派出，全员确认后同时揭示；每名运动员整局只能上场 1 次。
3. 竞速：所有选手共用一条蛇形赛道（30 格 + 终点），在同一赛道上轮流掷骰前进。停在特殊格触发箭头位移、绊倒、星星（+1 铜分）等效果，并与运动员能力按结算链依次处理。
4. 单场结算：第 2 名越线瞬间本场结束；第 1 名得金筹码，第 2 名得银筹码，其余不得筹码（铜筹码来自星星格与运动员能力）；筹码堆顶预览决定本场分值。
5. 四场结束后按金/银/铜筹码总分排名，最高者夺冠（可并列）。

赛道：单一共享蛇形赛道（30 格 + 终点），赛道牌决定温和(mild)/狂野(wild)赛道面；温和面无特殊格，狂野面含箭头、绊倒、星星格，所有选手在同一赛道上竞速。
平局：轮抽先手以掷骰决定；最高点数并列时次高者先选，全体同点重掷。
''';

const String _sdRules = '''
【璀璨宝石对决 · Splendor Duel】

目标：率先达成任一胜利条件即获胜——
· 总声望 ≥ 20；或 · 王冠 ≥ 10；或 · 单色声望 ≥ 10。

回合步骤：
1. 特权（可跳过，可一次用多张）：归还任意数量特权卷；每归还 1 个，从 5×5 筹码盘拿 1 颗宝石或珍珠（不能拿黄金），卷轴放回牌盘上方。
2. 补牌（可跳过）：布袋非空时，把布袋筹码随机补入筹码盘空位；执行后对手获得 1 个特权。
3. 行动（三选一，须执行一项）：
   · 拿筹码：从 5×5 筹码盘拿 1–3 颗相邻的宝石或珍珠，必须构成连续的横、竖或斜直线；可混色；不能拿黄金（黄金或空格会打断直线）；拿 3 颗同色或 2 颗珍珠 → 对手获得 1 个特权（牌盘无特权时从你处拿）。
   · 预留：盘上有黄金时，预留 1 张市场卡或牌堆顶卡，同时拿 1 枚黄金（唯一获得黄金的方式），上限 3 张。
   · 购买：用筹码+已购卡折扣支付费用购买市场卡或预留卡；黄金可代付任意 1 枚，珍珠成本不可折扣；花费的筹码进布袋。

配件：筹码盘 25 格、布袋、3 级牌堆（30/24/13）、特权卷 3、皇室卡 4。
皇室：获得第 3、第 6 枚王冠时各选 1 张皇室卡（每人最多 2 张）。
手牌上限：回合末筹码总数超过 10 须弃至 10，弃牌进布袋。
能力：额外回合、百搭奖励、拿同色筹码、拿特权、偷取对手筹码。
''';
