/// MA 竞速页覆盖层：半透明顶部提示、常驻底部互动 HUD、底部技能面板与舞台布局。
/// 页面以「全屏棋盘 + 顶部/底部 HUD」呈现；本文件不持有对局状态，
/// 只渲染由 store/view 派生的动作与提示，回调由页面注入。
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rules_core/rules_core.dart';

import '../state/app_store.dart';
import '../sfx/sfx.dart';
import '../theme/poster_theme.dart';
import 'athlete_icons.dart';
import 'character_avatar.dart';
import 'die_button.dart';
import 'ma_board_layout.dart';
import 'ma_seat_colors.dart';
import 'poster_icons.dart';
import 'poster_ui.dart';
import 'widgets.dart';

// ================= 视图辅助（原 ma_pages 私有版本提炼） =================

Map<String, Object?> maMap(Object? v) =>
    v is Map ? v.cast<String, Object?>() : <String, Object?>{};
List<Object?> maList(Object? v) => v is List ? v : const [];
List<String> maStringList(Object? v) => maList(v).map((e) => '$e').toList();

String maRacePower(Map<String, Object?> race, String id) {
  final positions = maMap(race['positions']).cast<String, int>();
  final out = {...maStringList(race['finished_order']), ...maStringList(race['eliminated'])};
  return MaEngine.resolvePower(
    id,
    powers: maMap(race['powers']).cast<String, String>(),
    choice: race['copycat_choice'] as String?,
    leaders: () {
      final live = positions.keys.where((key) => !out.contains(key)).toList();
      if (live.isEmpty) return [];
      final front = live.map((key) => positions[key]!).reduce(math.max);
      return live.where((key) => positions[key] == front).toList();
    },
  );
}

String maNick(AppStore store, int seat) {
  for (final p in store.players) {
    if ((p['seat'] as num?)?.toInt() == seat) {
      return p['nickname'] as String? ?? '座位$seat';
    }
  }
  return '座位$seat';
}

AthleteDef? maAthlete(AppStore store, String id) =>
    store.assets?.ma.athletes[id];

String maAthleteName(AppStore store, String id) =>
    maAthlete(store, id)?.nameZh ?? id;

/// 能力 kind → 对应运动员 id（用于取中文名；未知回退“技能”）。
const Map<String, String> maKindAthlete = {
  'egg_pick': 'egg',
  'twin_pick': 'twin',
  'mastermind_predict': 'mastermind',
  'copycat_pick': 'copycat',
  'hypnotist': 'hypnotist',
  'duel': 'duelist',
  'suckerfish': 'suckerfish',
  'third_wheel': 'third_wheel',
  'genius_predict': 'genius',
  'reroll_magician': 'magician',
  'reroll_dicemonger': 'dicemonger',
  'alchemist': 'alchemist',
  'rocket_scientist': 'rocket_scientist',
  'cheerleader': 'cheerleader',
  'legs': 'legs',
  'flip_flop': 'flip_flop',
};

/// kind 的中文名：优先 pending.head 的 athlete，其次 kind 映射；绝不展示英文 kind。
String maKindLabel(AppStore store, String kind, [String? athlete]) {
  if (athlete != null && athlete.isNotEmpty) {
    final n = maAthleteName(store, athlete);
    if (n != athlete) return n;
  }
  final id = maKindAthlete[kind];
  if (id != null) {
    final n = maAthleteName(store, id);
    if (n != id) return n;
  }
  return '技能';
}

/// 是否为赛前待决（蛋抽牌、双胞胎选既往胜者）：发生在开赛前、起点阶段，文案不能说成“发动技能”。
bool maIsPreRaceKind(String kind) => kind == 'egg_pick' || kind == 'twin_pick';

/// 场上动态事件。
class MaRaceEvent {
  const MaRaceEvent(this.text, this.icon,
      {this.dice = false, this.skill = false});
  final String text;
  final IconData icon;
  final bool dice;
  final bool skill;
}

/// 动作回调：key 用于防连点标记，kind 为引擎 action 类型。
typedef MaRaceAct = void Function(String key, String kind,
    [Map<String, Object?> payload]);

// ================= 顶部紧凑半透明提示 HUD =================

/// 顶部 HUD：只保留左上返回、右上规则/设置三个浮动按钮，
/// 下方一条半透明窄提示条，显示最近一条事件（无标题栏、无积分按钮、无技能说明）。
/// 技能说明改由底部 [AthleteSkillPanel] 展开。
class MaRaceTopHud extends StatelessWidget {
  const MaRaceTopHud({
    super.key,
    this.onBack,
    this.onRules,
    this.onSettings,
    required this.events,
    this.fallbackEvents = const <MaRaceEvent>[],
    this.statusText,
    this.raceTitle,
    this.faceTitle,
    this.scoreStrip,
  });

  final VoidCallback? onBack;
  final VoidCallback? onRules;
  final VoidCallback? onSettings;
  final List<MaRaceEvent> events;
  final List<MaRaceEvent> fallbackEvents;
  final String? statusText;
  final String? raceTitle, faceTitle;
  final Widget? scoreStrip;

  @override
  Widget build(BuildContext context) {
    final line = events.isNotEmpty
        ? events.first
        : (fallbackEvents.isNotEmpty ? fallbackEvents.first : null);
    final status = line?.text ?? statusText ?? '等待开局…';
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            _HeaderIconButton(
              key: const ValueKey('ma-race-back'),
              icon: Icons.arrow_back_rounded,
              label: '返回',
              onTap: onBack,
              size: 34,
            ),
            if (raceTitle == null)
              const Spacer()
            else
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(children: [
                    Text(raceTitle!, style: PosterText.cardTitle),
                    const SizedBox(width: 6),
                    if (faceTitle != null)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: faceTitle == '狂野赛道'
                              ? Poster.yellow.withValues(alpha: 0.65)
                              : Poster.cream,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: Poster.ink),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 3),
                          child: Text(faceTitle!, style: PosterText.caption),
                        ),
                      ),
                  ]),
                ),
              ),
            _HeaderIconButton(
              key: const ValueKey('ma-race-rules'),
              icon: Icons.menu_book_outlined,
              label: '规则',
              onTap: onRules,
              size: 34,
            ),
            const SizedBox(width: 6),
            _HeaderIconButton(
              key: const ValueKey('ma-race-settings'),
              icon: Icons.settings_outlined,
              label: '设置',
              onTap: onSettings,
              size: 34,
            ),
          ]),
          const SizedBox(height: 4),
          if (scoreStrip != null)
            scoreStrip!
          else
            Container(
              key: const ValueKey('ma-race-event-bar'),
              padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
              decoration: BoxDecoration(
                color: Poster.cream.withValues(alpha: 0.62),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Poster.ink, width: 1.2),
              ),
              child: Row(children: [
                PosterIcon(
                  icon: line?.icon ?? Icons.hourglass_top_rounded,
                  size: 13,
                  color: Poster.ink,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosterText.body.copyWith(
                      fontSize: 11.5,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: Poster.ink,
                    ),
                  ),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}

/// 顶部标题行小图标按钮：视觉默认 32、紧凑场景可传 28；带 Semantics label。
class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.size = 32,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      label: label,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Container(
            decoration: BoxDecoration(
              color: Poster.cream,
              borderRadius: BorderRadius.circular(size * 0.25),
              border: Border.all(color: Poster.ink, width: 1.5),
              boxShadow: enabled
                  ? const [BoxShadow(color: Poster.ink, offset: Offset(1, 1.5))]
                  : null,
            ),
            child: Center(
              child: PosterIcon(
                icon: icon,
                size: size * 0.54,
                color: enabled ? Poster.ink : Poster.ink.withValues(alpha: 0.4),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ================= 底部常驻积分板与互动 HUD =================

/// 多人积分板列数：≤2 人各自一行；3–4 人两列；5–6 人三列。
int maScoreColumns(int players) {
  if (players <= 2) return players < 1 ? 1 : players;
  if (players <= 4) return 2;
  return 3;
}

/// 紧凑计分板：每位玩家一行名字 + 金/银/铜筹码硬币 + 数字。
/// 直接从 players + scores 渲染，便于 UI 组件测试不依赖真实引擎会话。
class MaRaceScoreboard extends StatelessWidget {
  const MaRaceScoreboard({
    super.key,
    required this.players,
    required this.scores,
    this.mySeat,
  });

  final List<Map<String, Object?>> players;
  final Map<String, Object?> scores;

  /// 当前玩家座位；提供时在自己的昵称旁显示「我」标。
  final int? mySeat;

  @override
  Widget build(BuildContext context) {
    final gold = maMap(scores['gold']);
    final silver = maMap(scores['silver']);
    final bronze = maMap(scores['bronze']);
    return Semantics(
      label: '计分板',
      child: Container(
        key: const ValueKey('ma-race-scoreboard'),
        padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
        decoration: BoxDecoration(
          color: Poster.cream.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Poster.ink, width: 1.5),
          boxShadow: const [
            BoxShadow(color: Poster.ink, offset: Offset(1.5, 2))
          ],
        ),
        child: LayoutBuilder(builder: (ctx, cons) {
          final n = players.length;
          final cols = maScoreColumns(n);
          final w = (cons.maxWidth - (cols - 1) * 8) / cols;
          return Wrap(spacing: 8, runSpacing: 4, children: [
            for (final p in players)
              SizedBox(
                width: w,
                child: Builder(builder: (_) {
                  final seatNum = (p['seat'] as num?)?.toInt() ?? 0;
                  final seat = '$seatNum';
                  final prefix = 'ma-score-seat-$seat';
                  final mine = mySeat != null && mySeat == seatNum;
                  return Column(
                    key: ValueKey(prefix),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(children: [
                        Container(
                          key: ValueKey('ma-seat-color-$seat'),
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: maSeatColor(seatNum),
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: Poster.ink, width: 1.2),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            p['nickname'] as String? ?? '?',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PosterText.body.copyWith(
                              fontSize: 12,
                              height: 1.1,
                              fontWeight: FontWeight.w900,
                              color: Poster.ink,
                            ),
                          ),
                        ),
                        if (mine) ...[
                          const SizedBox(width: 3),
                          Container(
                            key: ValueKey('ma-seat-me-$seat'),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: Poster.yellow,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: Poster.ink, width: 1),
                            ),
                            child: const Text(
                              '我',
                              style: TextStyle(
                                fontFamily: PosterText.bodyFamily,
                                fontFamilyFallback: PosterText.bodyFallback,
                                fontSize: 9,
                                height: 1.0,
                                fontWeight: FontWeight.w900,
                                color: Poster.ink,
                              ),
                            ),
                          ),
                        ],
                      ]),
                      const SizedBox(height: 2),
                      Row(children: [
                        _ChipCount(
                          key: ValueKey('$prefix-gold'),
                          icon: Icons.star_rounded,
                          color: Poster.yellowDeep,
                          label: '金',
                          value: (gold[seat] as num?)?.toInt() ?? 0,
                          dense: cols >= 3,
                        ),
                        const SizedBox(width: 4),
                        _ChipCount(
                          key: ValueKey('$prefix-silver'),
                          icon: Icons.star_rounded,
                          color: Poster.silver,
                          label: '银',
                          value: (silver[seat] as num?)?.toInt() ?? 0,
                          dense: cols >= 3,
                        ),
                        const SizedBox(width: 4),
                        _ChipCount(
                          key: ValueKey('$prefix-bronze'),
                          icon: Icons.star_rounded,
                          color: Poster.accent,
                          label: '铜',
                          value: (bronze[seat] as num?)?.toInt() ?? 0,
                          dense: cols >= 3,
                        ),
                      ]),
                    ],
                  );
                }),
              ),
          ]);
        }),
      ),
    );
  }
}

class _ChipCount extends StatelessWidget {
  const _ChipCount({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.dense = false,
  });

  final IconData icon;
  final Color color;
  final String label;
  final int value;

  /// 3 列紧凑显示（5–6 人积分板）。
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final fg = color.computeLuminance() > 0.5 ? Poster.ink : Poster.cream;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Semantics(
        label: '$label筹码 $value',
        child: Container(
          width: dense ? 14 : 16,
          height: dense ? 14 : 16,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Poster.ink, width: 1.1),
            boxShadow: const [
              BoxShadow(color: Poster.ink, offset: Offset(1.1, 1.4))
            ],
          ),
          child: PosterIcon(icon: icon, size: dense ? 8 : 9, color: fg),
        ),
      ),
      const SizedBox(width: 2),
      Text(
        '$value',
        style: PosterText.data.copyWith(
          fontSize: dense ? 11 : 12,
          letterSpacing: 0,
          color: Poster.ink,
        ),
      ),
    ]);
  }
}

/// 底部常驻 HUD：积分板永远显示；显示骰子结果/对方骰面；行动槽按
/// inspect > pending > 己方 roll > 等待 的优先级展示，非己方回合不渲染 rollAction。
class MaRaceScoreStrip extends StatelessWidget {
  const MaRaceScoreStrip({
    super.key,
    required this.players,
    required this.scores,
    required this.mySeat,
    required this.turnSeat,
  });

  final List<Map<String, Object?>> players;
  final Map<String, Object?> scores;
  final int mySeat, turnSeat;

  @override
  Widget build(BuildContext context) {
    if (players.isEmpty) return const SizedBox.shrink();
    final columns = players.length > 3 ? 3 : players.length;
    return Material(
      color: Poster.cream,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Poster.ink),
        borderRadius: BorderRadius.circular(9),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          backgroundColor: Poster.paper,
          builder: (context) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: MaRaceScoreboard(
                players: players,
                scores: scores,
                mySeat: mySeat,
              ),
            ),
          ),
        ),
        child: LayoutBuilder(builder: (context, constraints) {
          return Wrap(children: [
            for (final player in players)
              SizedBox(
                width: constraints.maxWidth / columns,
                child: _score(player),
              ),
          ]);
        }),
      ),
    );
  }

  Widget _score(Map<String, Object?> player) {
    final seat = (player['seat'] as num?)?.toInt() ?? 0;
    final name = seat == mySeat ? '我' : player['nickname'] as String? ?? '对手';
    final total = ['gold', 'silver', 'bronze'].fold<int>(0, (sum, kind) {
      return sum + ((maMap(scores[kind])['$seat'] as num?)?.toInt() ?? 0);
    });
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      color: seat == turnSeat ? Poster.yellow.withValues(alpha: 0.26) : null,
      child: Row(children: [
        Container(
          key: ValueKey('ma-seat-color-$seat'),
          width: 9,
          height: 9,
          decoration:
              BoxDecoration(color: maSeatColor(seat), shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Expanded(
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PosterText.caption)),
        const SizedBox(width: 4),
        Text('$total',
            style: PosterText.caption.copyWith(fontWeight: FontWeight.w900)),
      ]),
    );
  }
}

class MaRaceBottomHud extends StatelessWidget {
  const MaRaceBottomHud({
    super.key,
    required this.players,
    required this.scores,
    this.diceValue,
    this.diceTick = 0,
    this.diceLabel,
    this.myTurn = false,
    this.pendingAction,
    this.rollAction,
    this.waitingText,
    this.inspectAction,
    this.mySeat,
    this.showScoreboard = true,
    this.activity,
  });

  final List<Map<String, Object?>> players;
  final Map<String, Object?> scores;
  final int? diceValue;
  final int diceTick;
  final String? diceLabel;
  final bool myTurn;
  final Widget? pendingAction;
  final Widget? rollAction;
  final String? waitingText;

  /// 底部技能面板（最高优先级）：查看某名运动员时覆盖行动槽但保留计分板。
  final Widget? inspectAction;

  /// 当前玩家座位，用于计分板上的「我」标。
  final int? mySeat;
  final bool showScoreboard;
  final String? activity;

  @override
  Widget build(BuildContext context) {
    Widget action;
    if (inspectAction != null) {
      action = inspectAction!;
    } else if (pendingAction != null) {
      action = pendingAction!;
    } else if (myTurn && rollAction != null) {
      action = rollAction!;
    } else {
      action = MaRaceWaitingCard(text: waitingText ?? '等待其他玩家…');
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showScoreboard) ...[
            MaRaceScoreboard(players: players, scores: scores, mySeat: mySeat),
            const SizedBox(height: 4),
          ],
          if (diceValue != null) ...[
            Container(
              key: const ValueKey('ma-race-dice'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Poster.cream.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Poster.ink, width: 1.5),
                boxShadow: const [
                  BoxShadow(color: Poster.ink, offset: Offset(1.5, 2))
                ],
              ),
              child: Row(children: [
                _MaDiceRoll(
                  key: ValueKey('dice-$diceTick'),
                  value: diceValue!,
                  trigger: diceTick,
                  size: showScoreboard ? 38 : 25,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    activity ?? diceLabel ?? '掷出 $diceValue 点',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosterText.body.copyWith(
                      fontSize: 13,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: Poster.ink,
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 4),
          ],
          if (diceValue == null && activity != null) ...[
            MaActionCard(
              child: Text(activity!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PosterText.caption),
            ),
            const SizedBox(height: 4),
          ],
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: players.length >= 3 ? 150 : 168,
            ),
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: action,
            ),
          ),
        ],
      ),
    );
  }
}

// ================= 页面舞台布局 =================

/// 竞速页舞台：棋盘铺满 + 顶部/底部 HUD。
/// 按 [MaRaceBoard] 的 375×812 舞台 BoxFit.contain 规则计算安全带：
/// 顶部 HUD 不压住第一行站点/棋子，底部 HUD 上沿不低于 505 且不压住最后一行棋子。
class MaRaceStage extends StatelessWidget {
  const MaRaceStage({
    super.key,
    required this.board,
    required this.topHud,
    required this.bottomHud,
    this.arena = false,
    this.lineup,
    this.raceProgress,
    this.raceActivity,
  });

  final Widget board;
  final Widget topHud;
  final Widget bottomHud;
  final bool arena;
  final Widget? lineup, raceProgress;
  final Widget? raceActivity;

  @override
  Widget build(BuildContext context) {
    if (arena) {
      return Stack(fit: StackFit.expand, children: [
        Image.asset(
          sceneAsset(context, 'ma_board'),
          key: const ValueKey('ma-arena-background'),
          fit: BoxFit.fill,
          excludeFromSemantics: true,
        ),
        SafeArea(child: LayoutBuilder(builder: (context, bounds) {
          return Column(children: [
            topHud,
            if (lineup != null)
              Padding(
                  padding: const EdgeInsets.fromLTRB(8, 7, 8, 0),
                  child: lineup),
            const SizedBox(height: 7),
            Expanded(
              child: LayoutBuilder(builder: (context, area) {
                final idealWidth = math.max(0.0, area.maxWidth - 16);
                final progressSpace = raceProgress == null ? 0.0 : 44.0;
                final showActivity = raceActivity != null &&
                    area.maxHeight - progressSpace - idealWidth * 450 / 375 >=
                        58;
                final width = math.min(idealWidth,
                    math.max(0.0, area.maxHeight - progressSpace) * 375 / 450);
                return Column(children: [
                  Container(
                    width: width,
                    height: width * 450 / 375,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      border:
                          Border.all(color: Poster.ink.withValues(alpha: 0.45)),
                      boxShadow: [
                        BoxShadow(
                          color: Poster.ink.withValues(alpha: 0.16),
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox.expand(child: board),
                    ),
                  ),
                  if (raceProgress != null)
                    Padding(
                        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.3,
                          child: raceProgress!,
                        )),
                  if (showActivity)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 5, 8, 4),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: raceActivity!,
                        ),
                      ),
                    ),
                ]);
              }),
            ),
            const SizedBox(height: 5),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: bounds.maxHeight * 0.31),
              child: SingleChildScrollView(
                reverse: true,
                physics: const ClampingScrollPhysics(),
                child: bottomHud,
              ),
            ),
          ]);
        })),
      ]);
    }
    final insets = MediaQuery.paddingOf(context);
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth;
      final h = constraints.maxHeight;
      final scale =
          math.min(w / MaBoardLayout.stageW, h / MaBoardLayout.stageH);
      final boardTop = (h - MaBoardLayout.stageH * scale) / 2;
      // 棋盘 token 命中盒为 84（半宽 42）；最后一行 rowY=450。
      final row3Bottom = boardTop + (MaBoardLayout.rowY.last + 42) * scale;
      final topLimit = math.max(505.0, row3Bottom + 8);
      final maxBottom = math.max(0.0, h - topLimit);
      final bottomInset = insets.bottom;
      final hudMax = math.max(0.0, maxBottom - bottomInset);
      return Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: board),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Padding(
              padding: EdgeInsets.only(top: insets.top),
              child: topHud,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomInset),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: hudMax),
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: bottomHud,
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
}

/// 统一的白色互动卡片（奶油白底 + 墨边 + 硬投影），底部动作区只套一层。
class MaActionCard extends StatelessWidget {
  const MaActionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(8, 6, 8, 6),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => PosterCard(
        color: Poster.cream,
        padding: padding,
        radius: 12,
        shadow: false,
        child: child,
      );
}

/// 紧凑等待提示条。
class MaRaceWaitingCard extends StatelessWidget {
  const MaRaceWaitingCard({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => MaActionCard(
        key: const ValueKey('ma-waiting-card'),
        child: Row(children: [
          const PosterIcon(
            icon: Icons.hourglass_top_rounded,
            size: 16,
            color: Poster.ink,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PosterText.body.copyWith(
                fontSize: 13,
                height: 1.2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ]),
      );
}

/// 行动按钮：紧凑 36 高、黄色反光款。
Widget _maActionButton({
  required String label,
  required IconData icon,
  required bool enabled,
  VoidCallback? onTap,
}) {
  return PosterGlossButton(
    label: label,
    icon: icon,
    background: Poster.yellow,
    foreground: Poster.ink,
    height: 36,
    fontSize: 14,
    letterSpacing: 0.3,
    radius: Poster.radiusMini,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    mini: true,
    enabled: enabled,
    onTap: enabled ? onTap : null,
  );
}

/// 待决能力对应的发动者头像 id：优先 head['athlete']，否则按 kind 反查。
String? maPendingAthlete(String kind, String? athlete) {
  if (athlete != null && athlete.isNotEmpty) return athlete;
  return maKindAthlete[kind];
}

/// 小号胶囊按钮（高 30，奶油款/墨款）。
Widget _maMiniChoice({
  Key? key,
  required String label,
  required bool enabled,
  VoidCallback? onTap,
  bool primary = false,
}) {
  return PosterGlossButton(
    key: key,
    label: label,
    enabled: enabled,
    onTap: enabled ? onTap : null,
    background: primary ? Poster.ink : Poster.cream,
    foreground: primary ? Poster.cream : Poster.ink,
    height: 30,
    radius: 8,
    expand: false,
    fontSize: 12,
    letterSpacing: 0.2,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    mini: true,
  );
}

// ================= 行动区：正常回合 =================

class MaRaceActions extends StatelessWidget {
  const MaRaceActions({
    super.key,
    required this.store,
    required this.v,
    required this.race,
    required this.busy,
    required this.onAct,
    this.flatPrimary = false,
    this.previewStart,
    this.previewEnd,
    this.previewHint,
    this.onPreview,
    this.onCancelPreview,
  });

  final AppStore store;
  final Map<String, Object?> v, race;
  final bool busy;
  final MaRaceAct onAct;
  final bool flatPrimary;
  final int? previewStart, previewEnd;
  final String? previewHint;
  final VoidCallback? onPreview, onCancelPreview;

  @override
  Widget build(BuildContext context) {
    final flow = v['flow'] as String? ?? '';
    final step = race['turn_step'] as String? ?? '';
    final current = v['current_athlete'] as String?;
    final resolver = current == null ? '' : maRacePower(race, current);
    if (v['variant'] == 'two_player' && step == 'order_select') {
      return MaRaceOrderPicker(
        store: store,
        v: v,
        race: race,
        busy: busy,
        onAct: onAct,
      );
    }
    if (flow != 'roll_wait') {
      return const MaRaceWaitingCard(text: '结算中…');
    }
    final roll = _rollButton();
    if (resolver == 'legs') {
      final spaces = store.assets?.ma.athletes['legs']?.pInt('spaces', fallback: 5) ?? 5;
      if (previewStart != null && previewEnd != null) {
        return MaActionCard(
          key: const ValueKey('ma-legs-preview'),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              CharacterAvatar(id: current!, size: 46),
              const SizedBox(width: 8),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('基础路线  $previewStart → $previewEnd 格',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: PosterText.cardTitle.copyWith(fontSize: 17)),
                Text(previewHint ?? '实际移动还会受场上技能与地形影响。',
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: PosterText.caption.copyWith(fontSize: 12)),
              ])),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: PosterButton(
                label: '取消', height: 44, fontSize: 15,
                background: Poster.cream, foreground: Poster.ink,
                onTap: onCancelPreview,
              )),
              const SizedBox(width: 8),
              Expanded(flex: 2, child: PosterButton(
                key: const ValueKey('ma-legs-confirm'),
                label: '确认走 $spaces 格', height: 44, fontSize: 16,
                background: Poster.yellow, foreground: Poster.ink,
                enabled: !busy,
                onTap: busy ? null : () => onAct('legs', 'legs'),
              )),
            ]),
          ]),
        );
      }
      return MaActionCard(
        key: const ValueKey('ma-roll-card'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (flatPrimary) ...[
              Row(children: [
                CharacterAvatar(id: current!, size: 58),
                const SizedBox(width: 10),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(maAthleteName(store, current),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: PosterText.cardTitle.copyWith(fontSize: 20)),
                    Text('正常掷骰，或先预览固定移动 $spaces 格的路线。',
                      style: PosterText.body.copyWith(fontSize: 12, height: 1.3),
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                )),
              ]),
              const SizedBox(height: 6),
            ],
            Row(children: [
              Expanded(
                child: PosterButton(
                  label: '长腿 · 固定移动 $spaces 格',
                  background: Poster.cream,
                  foreground: Poster.ink,
                  height: 46,
                  fontSize: 13,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  enabled: !busy,
                  onTap: !busy ? onPreview ?? () => onAct('legs', 'legs') : null,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(child: roll),
            ]),
          ],
        ),
      );
    }
    if (resolver == 'flip_flop') {
      final positions = maMap(race['positions']);
      final out = maStringList(race['tripped']).toSet()
        ..addAll(maStringList(race['eliminated']))
        ..addAll(maStringList(race['finished_order']));
      final targets = positions.keys
          .where((k) => k != current && !out.contains(k))
          .toList();
      return MaActionCard(
        key: const ValueKey('ma-roll-card'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            roll,
            const SizedBox(height: 6),
            Row(children: [
              if (current != null)
                AthleteAvatarButton(
                  key: const ValueKey('ma-flip-current'),
                  store: store,
                  id: current,
                  size: 34,
                ),
              const SizedBox(width: 4),
              const PosterIcon(
                icon: Icons.swap_horiz_rounded,
                size: 18,
                color: Poster.ink,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: targets.isEmpty
                    ? Text(
                        '暂无可换位目标',
                        style: PosterText.caption.copyWith(color: Poster.cap),
                      )
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: [
                          for (final t in targets)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: AthleteAvatarButton(
                                key: ValueKey('ma-flip-target-$t'),
                                store: store,
                                id: t,
                                size: 34,
                                enabled: !busy,
                                onTap: busy
                                    ? null
                                    : () => onAct(
                                        'flip:$t', 'flip_flop', {'target': t}),
                              ),
                            ),
                        ]),
                      ),
              ),
            ]),
          ],
        ),
      );
    }
    if (flatPrimary) return roll;
    return MaActionCard(
      key: const ValueKey('ma-roll-card'),
      child: roll,
    );
  }

  /// 掷骰入口（legs/flip_flop 也可正常掷骰，与技能按钮并存）。
  Widget _rollButton() {
    void roll() {
      store.sfx.play(SfxKind.dice);
      onAct('roll', 'roll');
    }

    if (flatPrimary) {
      return FilledButton.icon(
        key: const ValueKey('ma-roll-button'),
        onPressed: busy ? null : roll,
        icon: const PosterIcon(
            icon: Icons.casino_outlined, size: 20, color: Poster.ink),
        label: Text(busy ? '掷骰中…' : '点我掷骰', style: PosterText.cardTitle),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(46),
          backgroundColor: Poster.yellow,
          foregroundColor: Poster.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
            side: const BorderSide(color: Poster.ink, width: 1.5),
          ),
        ),
      );
    }
    return PosterGlossButton(
      key: const ValueKey('ma-roll-button'),
      label: busy ? '掷骰中…' : '点我掷骰',
      icon: Icons.casino_outlined,
      background: Poster.yellow,
      foreground: Poster.ink,
      height: 44,
      fontSize: 14,
      letterSpacing: 0.3,
      radius: Poster.radiusMini,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      mini: true,
      enabled: !busy,
      onTap: busy ? null : roll,
    );
  }
}

/// 2 人局出场顺序选择：初始不预填、不自动提交；按点击顺序生成 order。
/// 每次 order_select / race_index / 活跃选手集合变化时重置选择。
class MaRaceOrderPicker extends StatefulWidget {
  const MaRaceOrderPicker({
    super.key,
    required this.store,
    required this.v,
    required this.race,
    required this.busy,
    required this.onAct,
  });

  final AppStore store;
  final Map<String, Object?> v;
  final Map<String, Object?> race;
  final bool busy;
  final MaRaceAct onAct;

  @override
  State<MaRaceOrderPicker> createState() => _MaRaceOrderPickerState();
}

class _MaRaceOrderPickerState extends State<MaRaceOrderPicker> {
  final List<String> _picked = [];
  String _sig = '';

  /// 与本座、当前 race、positions 有键且未淘汰/未完赛的运动员（引擎 _setOrder 口径）。
  List<String> _activeIds() {
    final entries = maList(widget.v['entries']).map(maMap).toList();
    final raceIdx = (widget.v['race_index'] as num?)?.toInt();
    final positions = maMap(widget.race['positions']);
    final eliminated = maStringList(widget.race['eliminated']).toSet();
    final finished = maStringList(widget.race['finished_order']).toSet();
    bool active(String id) =>
        positions.containsKey(id) &&
        !eliminated.contains(id) &&
        !finished.contains(id);
    final ids = <String>[];
    for (final e in entries) {
      if ((e['seat'] as num?)?.toInt() != widget.store.mySeat) continue;
      if ((e['race_index'] as num?)?.toInt() != raceIdx) continue;
      final id = e['athlete_id'];
      if (id is String && active(id) && !ids.contains(id)) ids.add(id);
    }
    return ids;
  }

  String _signature() {
    final step = widget.v['variant'] == 'two_player' &&
            widget.race['turn_step'] == 'order_select'
        ? 'order_select'
        : 'other';
    return '${widget.store.mySeat}|${widget.v['race_index']}|$step|${_activeIds().join(',')}';
  }

  @override
  void initState() {
    super.initState();
    _sig = _signature();
  }

  @override
  void didUpdateWidget(covariant MaRaceOrderPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _signature();
    if (next != _sig) {
      _sig = next;
      _picked.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _activeIds();
    if (active.isEmpty) {
      return const MaRaceWaitingCard(text: '等待出场顺序…');
    }
    _picked.removeWhere((id) => !active.contains(id));
    final ready = !widget.busy && _picked.length == active.length;
    return MaActionCard(
      key: const ValueKey('ma-order-card'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '按出场顺序点击头像（先点先出场）',
            style: PosterText.label.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: Poster.ink,
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final id in active)
                Padding(
                  padding: const EdgeInsets.only(right: 2),
                  child: AthleteAvatarButton(
                    key: ValueKey('ma-order-avatar-$id'),
                    store: widget.store,
                    id: id,
                    size: 40,
                    selected: _picked.contains(id),
                    badge: _picked.contains(id)
                        ? '${_picked.indexOf(id) + 1}'
                        : null,
                    enabled: !widget.busy,
                    onTap: widget.busy
                        ? null
                        : () => setState(() {
                              if (_picked.contains(id)) {
                                _picked.remove(id);
                              } else {
                                _picked.add(id);
                              }
                            }),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: Text(
                '已选 ${_picked.length}/${active.length}',
                style: PosterText.data.copyWith(
                  fontSize: 12,
                  letterSpacing: 0,
                  color: Poster.ink,
                ),
              ),
            ),
            _maMiniChoice(
              key: const ValueKey('ma-order-confirm'),
              label: '确认出场顺序',
              enabled: ready,
              onTap: ready
                  ? () => widget
                      .onAct('order', 'set_order', {'order': List.of(_picked)})
                  : null,
            ),
          ]),
        ],
      ),
    );
  }
}

// ================= 行动区：待决能力 =================

class MaRacePendingPrompt extends StatelessWidget {
  const MaRacePendingPrompt({
    super.key,
    required this.store,
    required this.head,
    required this.busy,
    required this.onAct,
    required this.onInspect,
  });

  final AppStore store;
  final Map<String, Object?> head;
  final bool busy;
  final MaRaceAct onAct;
  final ValueChanged<String> onInspect;

  @override
  Widget build(BuildContext context) {
    final kind = head['kind'] as String? ?? '';
    final seat = (head['seat'] as num?)?.toInt() ?? 0;
    final data = maMap(head['data']);
    final athlete = head['athlete'] as String?;
    final actorId = maPendingAthlete(kind, athlete);
    final nick = maNick(store, seat);
    final preRace = maIsPreRaceKind(kind);
    final actor = actorId == null
        ? const PosterIcon(
            icon: Icons.hourglass_top_rounded,
            size: 16,
            color: Poster.ink,
          )
        : CharacterAvatar(id: actorId, size: 32);
    if (seat != store.mySeat) {
      return MaActionCard(
        key: const ValueKey('ma-pending-card'),
        child: Row(children: [
          actor,
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              preRace ? '等待 $nick 完成赛前准备…' : '等待 $nick 发动技能…',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PosterText.body.copyWith(
                fontSize: 13,
                height: 1.2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ]),
      );
    }
    final skippable = data['skippable'] == true || kind == 'genius_predict';
    final title = preRace
        ? '赛前准备 · $nick · ${maKindLabel(store, kind, athlete)}'
        : switch (kind) {
            'duel' => '选择决斗对手',
            'hypnotist' => '选择移到同格的选手',
            'copycat_pick' => '选择要复制的领跑者',
            'mastermind_predict' => '预测本场冠军',
            'third_wheel' => '选择目标格',
            'genius_predict' => '预测骰子点数',
            _ => '$nick · 能力发动',
          };

    Widget choice;
    switch (kind) {
      case 'egg_pick':
        choice = _pickRow(maStringList(data['drawn']));
      case 'twin_pick':
      case 'mastermind_predict':
      case 'copycat_pick':
      case 'hypnotist':
        choice = _pickRow(maStringList(data['options']));
      case 'duel':
        choice = _pickRow(maStringList(data['targets']));
      case 'third_wheel':
        choice = Wrap(spacing: 6, runSpacing: 4, children: [
          for (final pos
              in maList(data['options']).map((e) => (e as num).toInt()))
            _maMiniChoice(
              label: '格 $pos',
              enabled: !busy,
              onTap: busy
                  ? null
                  : () => onAct('third:$pos', kind, {'target_pos': pos}),
            ),
        ]);
      case 'genius_predict':
        choice = Wrap(spacing: 5, runSpacing: 4, children: [
          for (var n = 1; n <= 6; n++)
            SizedBox(
              width: 42,
              child: _maMiniChoice(
                label: '$n',
                enabled: !busy,
                onTap:
                    busy ? null : () => onAct('genius:$n', kind, {'value': n}),
              ),
            ),
        ]);
      default:
        choice = _maActionButton(
          label: busy ? '发动中…' : '发动技能',
          icon: Icons.bolt_rounded,
          enabled: !busy,
          onTap: () => onAct('fire', kind),
        );
    }
    return MaActionCard(
      key: const ValueKey('ma-pending-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            actor,
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style: PosterText.body.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: Poster.ink,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (skippable)
              _maMiniChoice(
                label: '跳过',
                enabled: !busy,
                onTap: busy ? null : () => onAct('skip', kind, {'skip': true}),
              ),
          ]),
          if (preRace) ...[
            const SizedBox(height: 3),
            Text(
              kind == 'egg_pick'
                  ? '从抽到的 3 名选手中选 1 名借用能力；选完开赛'
                  : '选 1 名既往胜者借用能力；选完开赛',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PosterText.body.copyWith(
                fontSize: 10.5,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: Poster.cap,
              ),
            ),
          ],
          const SizedBox(height: 6),
          choice,
        ],
      ),
    );
  }

  /// 点击头像预览，确认后才提交目标。
  Widget _pickRow(List<String> opts) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final id in opts)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: AthleteAvatarButton(
              key: ValueKey('ma-pick-$id'),
              store: store,
              id: id,
              size: 40,
              onTap: () => onInspect(id),
            ),
          ),
      ]),
    );
  }
}

// ================= 骰子与技能印章动效（自 ma_pages 迁入） =================

/// 掷骰动效：复用首页骰子的 13 帧（75ms）翻转 + 缩放 + 上下弹动，末帧定格结果。
class _MaDiceRoll extends StatefulWidget {
  const _MaDiceRoll(
      {super.key, required this.value, required this.trigger, this.size = 32});
  final int value;
  final int trigger;
  final double size;

  @override
  State<_MaDiceRoll> createState() => _MaDiceRollState();
}

class _MaDiceRollState extends State<_MaDiceRoll> {
  Timer? _timer;
  final math.Random _rng = math.Random();
  int _frame = 0;
  int _face = 1;
  bool _rolling = false;
  bool _started = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      if (widget.trigger > 0) _begin();
    }
  }

  @override
  void didUpdateWidget(covariant _MaDiceRoll old) {
    super.didUpdateWidget(old);
    if (widget.trigger != old.trigger) _begin();
  }

  void _begin() {
    _timer?.cancel();
    if (MediaQuery.of(context).disableAnimations) {
      _face = widget.value;
      _rolling = false;
      return;
    }
    _frame = 0;
    _face = widget.value;
    _rolling = true;
    _timer = Timer.periodic(const Duration(milliseconds: dieFrameMs), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _frame++;
        if (_frame >= dieRollFrames.length) {
          _rolling = false;
          _face = widget.value;
          t.cancel();
        } else {
          final f = dieRollFrames[_frame];
          _face = f.faceMode == 2 ? widget.value : 1 + _rng.nextInt(6);
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_rolling) return DiceFace(value: _face, size: widget.size);
    final f = dieRollFrames[_frame.clamp(0, dieRollFrames.length - 1)];
    return SizedBox(
      width: widget.size + 6,
      height: widget.size + 8,
      child: Center(
        child: Transform.translate(
          offset: Offset(0, f.translateY),
          child: Transform.rotate(
            angle: f.rotate * math.pi / 180,
            child: Transform.scale(
              scaleX: f.scaleX,
              scaleY: f.scaleY,
              child: DiceFace(value: _face, size: widget.size),
            ),
          ),
        ),
      ),
    );
  }
}
