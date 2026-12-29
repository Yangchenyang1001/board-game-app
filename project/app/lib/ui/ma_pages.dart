/// P4–P8 胡闹运动会：轮抽 / 派员 / 竞速 / 单场结算 / 终局。
/// 设计：编辑海报风（docs/05-design/ui-style-spec.md §4.5–§4.6）；
/// 规则：轮抽/派员/竞速阶段一屏装下所有要素，不上下翻页（m02369）；
/// 竞速为单一共用蛇形赛道板（R-01），所有棋子同板；点击角色看技能不遮挡页面，
/// 固定高度「场上动态」面板向全员展示掷骰与技能发动结果（m02751）。
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rules_core/rules_core.dart' show AthleteDef;

import '../state/app_store.dart';
import '../sfx/sfx.dart';
import '../theme/poster_theme.dart';
import 'athlete_icons.dart';
import 'character_avatar.dart';
import 'game_shell.dart';
import 'ma_race_board.dart';
import 'ma_race_overlay.dart';
import 'ma_seat_colors.dart';
import 'poster_icons.dart';
import 'poster_ui.dart';
import 'rules_page.dart';
import 'settings_page.dart';
import 'widgets.dart';

// 视图辅助统一委托到 ma_race_overlay.dart，避免两处口径漂移。
Map<String, Object?> _m(Object? v) => maMap(v);
List<Object?> _l(Object? v) => maList(v);
List<String> _ls(Object? v) => maStringList(v);

class MaGamePage extends StatelessWidget {
  const MaGamePage({super.key});
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final v = store.view ?? {};
    final phase = v['phase'] as String? ?? 'draft';
    switch (phase) {
      case 'draft':
        return const _MaDraft();
      case 'select':
        return const _MaSelect();
      case 'pre_race':
      case 'race':
      case 'race_result':
        return const _MaRace();
      case 'final':
        return const MaFinalPage();
      default:
        return const _MaRace();
    }
  }
}

String _nick(AppStore store, int seat) => maNick(store, seat);

String _athName(AppStore store, String id) => maAthleteName(store, id);

/// 队伍容量：双人局每轮选 4 名、两轮共 8 名；标准局共 4 名（见 ma_engine）。
int _teamCap(Map<String, Object?> v) => v['variant'] == 'two_player' ? 8 : 4;

/// kind 的中文名：优先 pending.head 的 athlete，其次 kind 映射；绝不展示英文 kind。
String _kindLabel(AppStore store, String kind, [String? athlete]) =>
    maKindLabel(store, kind, athlete);

/// 把引擎日志里的运动员 id / 英文名替换为中文名（长键优先，大小写不敏感）。
String _zhText(AppStore store, String text) {
  final athletes = store.assets?.ma.athletes;
  if (athletes == null || text.isEmpty) return text;
  var out = text;
  final pairs = <String, String>{};
  athletes.forEach((id, a) {
    pairs[id] = a.nameZh;
    if (a.nameEn.isNotEmpty) pairs[a.nameEn] = a.nameZh;
  });
  final keys = pairs.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (final k in keys) {
    if (k.isEmpty) continue;
    final name = pairs[k]!;
    if (k == name) continue;
    out = out.replaceAll(RegExp(RegExp.escape(k), caseSensitive: false), name);
  }
  return out;
}

/// 竞速页 view 关键签名：用于解锁「处理中」状态。
String _raceSig(Map<String, Object?> v) {
  final raceIdx = (v['race_index'] as num?)?.toInt() ?? 0;
  final race = _m(_l(v['races'])[raceIdx]);
  final pending = _l(v['pending']).map(_m).toList();
  final head = pending.isNotEmpty ? pending.first : null;
  return [
    v['phase'],
    v['flow'],
    v['turn_seat'],
    v['race_index'],
    v['roll_value'],
    v['current_athlete'],
    head?['kind'],
    head?['seat'],
    head?['athlete'],
    head?['data'],
    race['positions'],
    race['finished_order'],
    race['tripped'],
    race['eliminated'],
    race['turn_step'],
    v['log'] is List ? (v['log'] as List).length : 0,
  ].join('|');
}

// ================= P4 轮抽 =================
class _MaDraft extends StatefulWidget {
  const _MaDraft();
  @override
  State<_MaDraft> createState() => _MaDraftState();
}

class _MaDraftState extends State<_MaDraft> {
  String? _inspectId;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final v = store.view ?? {};
    final d = _m(v['draft']);
    final picker = (d['current_picker'] as num?)?.toInt() ?? 0;
    final round = (d['round'] as num?)?.toInt() ?? 1;
    final pool = _ls(d['pool']);
    final myTeam = _ls(_m(d['teams'])['${store.mySeat}']);
    final myTurn = picker == store.mySeat;
    final cap = _teamCap(v);
    final inspect = _inspectId;
    final canPick = inspect != null && myTurn && pool.contains(inspect);
    void toggle(String id) =>
        setState(() => _inspectId = _inspectId == id ? null : id);
    return GameScaffold(
      title: '轮抽运动员',
      backgroundAsset: 'ma_board',
      body: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PosterCard(
            color: Poster.yellow,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Expanded(
                child: Text('第 $round 轮 · 轮到 ${_nick(store, picker)}',
                    style: PosterText.body.copyWith(fontSize: 15, fontWeight: FontWeight.w900, color: Poster.ink)),
              ),
              PosterPill(
                text: myTurn ? '你的回合' : '等待',
                dotColor: myTurn ? Poster.cream : Poster.cap,
                background: myTurn ? Poster.ink : Poster.cream,
                foreground: myTurn ? Poster.cream : Poster.ink,
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                PosterSection(label: '我的队伍', icon: Icons.groups_outlined, count: '${myTeam.length}/$cap'),
                const SizedBox(height: 8),
                LayoutBuilder(builder: (ctx, cons) {
                  final w = (cons.maxWidth - 6) / 4;
                  return Wrap(spacing: 2, runSpacing: 4, children: [
                    for (var i = 0; i < cap; i++)
                      SizedBox(
                        width: w,
                        child: i < myTeam.length
                            ? _MiniAthlete(
                                store: store,
                                id: myTeam[i],
                                onTap: () => toggle(myTeam[i]),
                              )
                            : const _EmptySlot(),
                      ),
                  ]);
                }),
                const SizedBox(height: 12),
                const PosterSection(label: '明牌池', icon: Icons.style_outlined),
                const SizedBox(height: 8),
                LayoutBuilder(builder: (ctx, cons) {
                  // 4 列网格：标准局每轮 2×人数（4/6/8/10/12）张；双人局 8 名 = 2 行×4（spec §4.6.2）。
                  final w = (cons.maxWidth - 3 * 4) / 4;
                  return Wrap(spacing: 4, runSpacing: 6, children: [
                    for (final id in pool)
                      SizedBox(
                        width: w,
                        child: AthleteIconTile(
                          store: store,
                          id: id,
                          actionable: myTurn,
                          selected: id == inspect,
                          onTap: () => toggle(id),
                        ),
                      ),
                  ]);
                }),
              ]),
            ),
          ),
          if (inspect == null) ...[
            const SizedBox(height: 8),
            PosterCard(
              key: const ValueKey('ma-skill-hint'),
              color: Poster.paper,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              radius: 12,
              child: Row(children: [
                const PosterIcon(icon: Icons.touch_app_rounded, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '点击运动员头像查看技能说明',
                    style: PosterText.body.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Poster.ink,
                    ),
                  ),
                ),
              ]),
            ),
          ] else ...[
            const SizedBox(height: 8),
            AthleteSkillPanel(
              store: store,
              id: inspect,
              showName: true,
              onClose: () => setState(() => _inspectId = null),
              onAction: canPick
                  ? () {
                      final id = inspect;
                      store.act('draft_pick', {'athlete_id': id});
                      setState(() => _inspectId = null);
                    }
                  : null,
              actionLabel: '选取这名运动员',
              actionColor: Poster.accent,
            ),
          ],
        ]),
      ),
    );
  }
}

/// 队伍中的小头像：点击底部技能面板展示只读技能介绍。
class _MiniAthlete extends StatelessWidget {
  final AppStore store;
  final String id;
  final VoidCallback? onTap;
  const _MiniAthlete({required this.store, required this.id, this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CharacterAvatar(id: id, size: 44),
          const SizedBox(height: 2),
          Text(
            _athName(store, id),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PosterText.label.copyWith(color: Poster.ink, fontSize: 12),
          ),
        ]),
      );
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot();
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 47,
      height: 47,
      decoration: BoxDecoration(
        color: Poster.cream.withValues(alpha: 0.40),
        border: Border.all(color: Poster.ink.withValues(alpha: 0.28), width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const PosterIcon(icon: Icons.add_rounded, color: Poster.cap, size: 21),
    ),
  );
}

// ================= P5 派员 =================
class _MaSelect extends StatefulWidget {
  const _MaSelect();
  @override
  State<_MaSelect> createState() => _MaSelectState();
}

class _MaSelectState extends State<_MaSelect> {
  final Set<String> _picked = {};
  bool _submitted = false;
  String? _inspectId;

  void _confirm(AppStore store, bool locked) {
    if (locked || _submitted) return;
    setState(() => _submitted = true);
    store.act('select', {'athlete_ids': _picked.toList()});
  }

  /// 切换 _picked：已选则取消；未满则加入；已满则顶替最早一名。
  void _togglePicked(String id, int need) {
    if (_picked.contains(id)) {
      _picked.remove(id);
    } else if (_picked.length < need) {
      _picked.add(id);
    } else {
      _picked.remove(_picked.first);
      _picked.add(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final v = store.view ?? {};
    final d = _m(v['draft']);
    final myTeam = _ls(_m(d['teams'])['${store.mySeat}']);
    final used = _ls(v['used_athlete_ids']).toSet();
    final remaining = myTeam.where((id) => !used.contains(id)).toList();
    final need = (v['variant'] == 'two_player') ? 2 : 1;
    final confirmed = _m(v['confirmed']);
    final locked = confirmed['${store.mySeat}'] == true || _submitted;
    final done = confirmed.values.where((e) => e == true).length;
    final total = store.players.length;
    final raceIdx = (v['race_index'] as num?)?.toInt() ?? 0;
    // 赛道面来自静态赛道定义；派员时本场 MaRace 尚未创建，不能从对局快照里取 face。
    final face = store.assets?.ma.tracks[raceIdx].face ??
        _m(_l(v['races'])[raceIdx])['face'] ??
        '';
    final inspect = _inspectId;
    final canAct = inspect != null && remaining.contains(inspect) && !locked;
    final feature = inspect ?? _picked.lastOrNull ?? remaining.firstOrNull;
    final full = _picked.length == need;
    final replacing = full && !_picked.contains(inspect);
    void remove(String id) {
      if (locked) return;
      store.sfx.play(SfxKind.tap);
      setState(() {
        _picked.remove(id);
        if (_inspectId == id) _inspectId = null;
      });
    }

    return GameScaffold(
      title: '第 ${raceIdx + 1} 场 · 派员',
      backgroundAsset: 'ma_board',
      body: SafeArea(
        top: false,
        child: LayoutBuilder(builder: (context, bounds) {
          final compact = bounds.maxHeight < 600;
          final short = bounds.maxHeight < 450;
          final skillOpen = inspect != null && bounds.maxHeight < 720;
          final heroHeight = (bounds.maxHeight * .29).clamp(108.0, 224.0);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _SelectionPoster(
              height: short ? 48 : (compact || skillOpen) ? 82 : heroHeight,
              athlete: feature,
              race: raceIdx + 1,
              surface: "${face == 'wild' ? '狂野' : '温和'}赛道面 · 暗选 $need 名",
              progress: '已确认 $done/$total',
            ),
            SizedBox(height: compact ? 8 : 13),
            const PosterSection(label: '我的剩余队伍', icon: Icons.groups_outlined),
            const SizedBox(height: 7),
            Expanded(
              child: SingleChildScrollView(
                child: AthleteIconGrid(
                  store: store,
                  ids: remaining,
                  selected: _picked,
                  actionable: !locked,
                  dim: locked,
                  compact: compact || (inspect != null && bounds.maxHeight < 704),
                  onTap: (id) {
                    store.sfx.play(SfxKind.tap);
                    setState(() => _inspectId = _inspectId == id ? null : id);
                  },
                ),
              ),
            ),
            if (inspect == null && feature != null && !compact) ...[
              const SizedBox(height: 7),
              _SkillTicket(
                store: store,
                id: feature,
                onTap: () => setState(() => _inspectId = feature),
              ),
            ],
            if (inspect != null) ...[
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: bounds.maxHeight * .33),
                child: SingleChildScrollView(
                  child: AthleteSkillPanel(
                    store: store,
                    id: inspect,
                    selected: _picked.contains(inspect),
                    onClose: () => setState(() => _inspectId = null),
                    onAction: canAct
                        ? () {
                            store.sfx.play(_picked.contains(inspect)
                                ? SfxKind.tap : SfxKind.card);
                            setState(() {
                              _togglePicked(inspect, need);
                              _inspectId = null;
                            });
                          }
                        : null,
                    actionLabel: _picked.contains(inspect)
                        ? '取消派出'
                        : replacing
                            ? '替换${_athName(store, _picked.first)}'
                            : '加入派出',
                    actionColor: _picked.contains(inspect)
                        ? Poster.cream : Poster.yellow,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            if (locked)
              const MaRaceWaitingCard(text: '已确认，等待其他玩家…')
            else ...[
              Row(children: [
                for (var i = 0; i < need; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _EntryStub(
                      athlete: _picked.elementAtOrNull(i),
                      store: store,
                      onRemove: remove,
                    ),
                  ),
                ],
              ]),
              const SizedBox(height: 8),
              PosterButton(
                label: '确认派出（${_picked.length}/$need）',
                icon: Icons.check_rounded,
                background: Poster.yellow,
                foreground: Poster.ink,
                height: compact ? 44 : 50,
                enabled: full,
                onTap: full ? () => _confirm(store, locked) : null,
              ),
            ],
          ]);
        }),
      ),
    );
  }
}

/// 展示海报主角的技能摘要，点击可查看完整技能。
class _SkillTicket extends StatelessWidget {
  const _SkillTicket({required this.store, required this.id, this.onTap});
  final AppStore store;
  final String id;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final athlete = store.assets?.ma.athletes[id];
    return GestureDetector(
      onTap: onTap,
      child: PosterCard(
        color: Poster.cream,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        radius: 11,
        shadow: false,
        child: Row(children: [
          CharacterAvatar(id: id, size: 43),
          const SizedBox(width: 9),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Poster.ink, borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text('技能', style: PosterText.mini.copyWith(color: Poster.cream)),
                ),
                const SizedBox(width: 5),
                Expanded(child: Text(athlete?.nameZh ?? id,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: PosterText.cardTitle.copyWith(fontSize: 17))),
              ]),
              const SizedBox(height: 4),
              Text(athlete?.abilityTextZh ?? '点头像查看技能',
                maxLines: 3, overflow: TextOverflow.ellipsis,
                style: PosterText.body.copyWith(fontSize: 12, height: 1.25)),
            ],
          )),
        ]),
      ),
    );
  }
}

class _SelectionPoster extends StatelessWidget {
  const _SelectionPoster({
    required this.height,
    required this.athlete,
    required this.race,
    required this.surface,
    required this.progress,
  });

  final double height;
  final String? athlete;
  final int race;
  final String surface, progress;

  @override
  Widget build(BuildContext context) {
    final hero = athlete;
    final compact = height < 100;
    return PosterCard(
      color: Poster.cream,
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Stack(children: [
            const Positioned.fill(child: CustomPaint(painter: _RacePrint())),
            if (hero != null && height > 60)
              Positioned(
                top: 0, right: 4, bottom: compact ? 2 : 10,
                width: height * .98,
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero : const Duration(milliseconds: 150),
                  child: ArtSlot(
                    key: ValueKey('ma-feature-$hero'),
                    assetId: 'athletes/$hero',
                    size: height * .95,
                  ),
                ),
              ),
            Positioned(
              left: 10, top: 6, bottom: compact ? 6 : 20,
              right: height * (height < 60 ? .15 : .90),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Poster.ink,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text('第 $race / 4 场   ·   $progress',
                            style: PosterText.caption.copyWith(color: Poster.cream)),
                      ),
                    ),
                  ),
                  if (!compact)
                    Expanded(
                      flex: 4,
                      child: FittedBox(
                        alignment: Alignment.centerLeft,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('派谁', style: PosterText.hero.copyWith(fontSize: 48)),
                          Text('出场？', style: PosterText.hero.copyWith(fontSize: 48, color: Poster.blue)),
                        ]),
                      ),
                    ),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ColoredBox(
                        color: Poster.yellow,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          child: Text(surface, style: PosterText.caption.copyWith(
                            color: Poster.ink, fontWeight: FontWeight.w900, letterSpacing: 0,
                          )),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _RacePrint extends CustomPainter {
  const _RacePrint();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final w = size.width, h = size.height;
    paint.color = const Color(0xFFF9AD62);
    final r = h * .49;
    for (var x = -r; x < r; x += 8) {
      for (var y = -r; y < r; y += 8) {
        final scale = 1 - (x * x + y * y) / (r * r);
        if (scale > 0) canvas.drawCircle(Offset(w * .73 + x, h * .5 + y), 2.4 * scale, paint);
      }
    }
    if (h < 100) return;
    for (var i = 0; i < 4; i++) {
      paint.color = Poster.orange;
      final y = h - 15 - i * 7;
      canvas.drawPath(Path()..moveTo(0, y)..lineTo(w, y - h * .20)
        ..relativeLineTo(0, 6)..lineTo(0, y + 6)..close(), paint);
    }
    for (var i = 0; i < w / 8; i++) {
      paint.color = Poster.ink;
      canvas.drawRect(Rect.fromLTWH(i * 8, h - (i.isEven ? 14 : 7), 8, 7), paint);
    }
  }

  @override
  bool shouldRepaint(_RacePrint oldDelegate) => false;
}

class _EntryStub extends StatelessWidget {
  const _EntryStub({required this.athlete, required this.store, required this.onRemove});
  final String? athlete;
  final AppStore store;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final id = athlete;
    final name = id == null ? '待选' : _athName(store, id);
    return Semantics(
      button: id != null,
      label: id == null ? '空出场位' : '移除$name',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: id == null ? null : () => onRemove(id),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero : const Duration(milliseconds: 140),
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          decoration: BoxDecoration(
            color: id == null ? Poster.inkSoft : Poster.cream,
            border: Border.all(color: Poster.ink, width: 2),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (id == null)
              Text('+', style: PosterText.cardTitle.copyWith(color: Poster.cream))
            else
              CharacterAvatar(id: id, size: 30),
            const SizedBox(width: 4),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(name, style: PosterText.label.copyWith(
                  color: id == null ? Poster.cream : Poster.ink,
                )),
              ),
            ),
            if (id != null) ...[
              const SizedBox(width: 5),
              const PosterIcon(icon: Icons.close_rounded, size: 15, color: Poster.ink),
            ],
          ]),
        ),
      ),
    );
  }
}

// ================= P6 竞速 =================
class _MaRace extends StatefulWidget {
  const _MaRace();
  @override
  State<_MaRace> createState() => _MaRaceState();
}

class _MaRaceState extends State<_MaRace> {
  // 本地事件推导基线（首次挂载只建基线，不播动画）。
  bool _hasBase = false;
  int? _baseRaceIdx;
  int? _baseRoll;
  int? _baseTurn;
  String? _basePendingKey;
  Map<String, int> _basePos = {};
  List<String> _baseFinished = [];
  Set<String> _baseTripped = {};
  Set<String> _baseElim = {};

  final List<MaRaceEvent> _events = [];
  int _diceTick = 0;
  int? _diceValue;
  String? _diceLabel;
  String? _inspectId;
  bool _resultReady = false;
  bool _holdingResult = false;
  String _lastPhase = '';

  /// 棋盘动效：tick 全局单调递增；队列只保留最近 32 条，棋盘只消费更新的 tick。
  int _fxTick = 0;
  final List<MaBoardFx> _fxQueue = [];
  int _boardEpoch = 0;
  int _lastVisualEventTick = -1;

  String? _inFlight;
  String? _inFlightSig;
  String? _legsPreviewSig;
  Timer? _lockTimer;

  @override
  void dispose() {
    _lockTimer?.cancel();
    super.dispose();
  }

  void _dispatch(String key, String kind, [Map<String, Object?> payload = const {}]) {
    if (_inFlight != null || _holdingResult) return;
    final store = StoreScope.of(context);
    setState(() {
      _legsPreviewSig = null;
      _inFlight = key;
      _inFlightSig = _raceSig(store.view ?? {});
    });
    _lockTimer?.cancel();
    _lockTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() {
        _inFlight = null;
        _inFlightSig = null;
      });
    });
    if (payload.isEmpty) {
      store.act(kind);
    } else {
      store.act(kind, payload);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = StoreScope.of(context);
    final v = store.view ?? {};
    _ingest(store, v);
  }

  void _ingest(AppStore store, Map<String, Object?> v) {
    final gameEvents = _lastVisualEventTick == store.feedTick
        ? const <Map<String, Object?>>[]
        : store.latestGameEvents;
    _lastVisualEventTick = store.feedTick;
    final phase = v['phase'] as String? ?? 'race';
    final raceIdx = (v['race_index'] as num?)?.toInt() ?? 0;
    final race = _m(_l(v['races'])[raceIdx]);
    final pending = _l(v['pending']).map(_m).toList();
    final head = pending.isNotEmpty ? pending.first : null;
    final headKey = head == null
        ? null
        : '${head['kind']}|${head['seat']}|${head['athlete']}|${head['data']}';
    final positions = _m(race['positions']);
    final pos = {for (final e in positions.entries) e.key: ((e.value as num?)?.toInt() ?? 0)};
    final finished = _ls(race['finished_order']);
    final tripped = _ls(race['tripped']).toSet();
    final elim = _ls(race['eliminated']).toSet();
    final roll = (v['roll_value'] as num?)?.toInt();
    final turn = (v['turn_seat'] as num?)?.toInt();

    // view 变化后释放「处理中」锁。
    if (_legsPreviewSig != null && _raceSig(v) != _legsPreviewSig) {
      _legsPreviewSig = null;
    }
    if (_inFlight != null && _raceSig(v) != _inFlightSig) {
      _lockTimer?.cancel();
      _inFlight = null;
      _inFlightSig = null;
    }

    if (!_hasBase) {
      _hasBase = true;
      _rebaseline(raceIdx, roll, turn, headKey, pos, finished, tripped, elim);
      _resultReady = phase == 'race_result';
      _holdingResult = false;
      _lastPhase = phase;
      return;
    }
    if (raceIdx != _baseRaceIdx) {
      _events.clear();
      _diceValue = null;
      _diceLabel = null;
      _inspectId = null;
      _fxQueue.clear();
      _fxTick = 0;
      _boardEpoch++;
      _rebaseline(raceIdx, roll, turn, headKey, pos, finished, tripped, elim);
      _resultReady = phase == 'race_result';
      _holdingResult = false;
      _lastPhase = phase;
      return;
    }

    // 冲线动作触发的结算：先让棋盘把最终位移动画播完，再切结算页。
    if (phase == 'race_result' && _lastPhase != 'race_result') {
      _resultReady = false;
      _inspectId = null;
    }

    final evs = <MaRaceEvent>[];
    if (turn != _baseTurn && turn != null) {
      evs.add(MaRaceEvent('轮到 ${_nick(store, turn)}', Icons.person_outline_rounded));
    }
    if (roll != null && roll != _baseRoll) {
      _diceValue = roll;
      String? feedDice;
      for (var i = store.eventFeed.length - 1; i >= 0; i--) {
        if (store.eventFeed[i].kind == 'dice') {
          feedDice = store.eventFeed[i].text;
          break;
        }
      }
      _diceLabel = feedDice ??
          (turn == null ? '掷出 $roll 点' : '${_nick(store, turn)} 掷出 $roll 点');
      _diceTick++;
      evs.add(MaRaceEvent(_diceLabel!, Icons.casino_outlined, dice: true));
    }
    if (headKey != _basePendingKey) {
      if (head != null) {
        final seat = (head['seat'] as num?)?.toInt() ?? 0;
        final kind = head['kind'] as String? ?? '';
        final label = _kindLabel(store, kind, head['athlete'] as String?);
        if (maIsPreRaceKind(kind)) {
          evs.add(MaRaceEvent(
            seat == store.mySeat
                ? '轮到你进行赛前选择「$label」'
                : '${_nick(store, seat)} 进行赛前选择「$label」',
            Icons.hourglass_top_rounded,
          ));
        } else {
          evs.add(MaRaceEvent(
            seat == store.mySeat ? '轮到你发动「$label」' : '${_nick(store, seat)} 发动「$label」',
            Icons.auto_awesome,
            skill: true,
          ));
        }
        // 技能发光目标：本次技能涉及的运动员；空集时棋盘让全体在场者发光。
        final data = _m(head['data']);
        final ids = <String>{};
        void addId(Object? val) {
          if (val is String && val.isNotEmpty) ids.add(val);
          if (val is List) {
            for (final x in val) {
              if (x is String && x.isNotEmpty) ids.add(x);
            }
          }
        }

        addId(v['current_athlete']);
        addId(head['athlete']);
        for (final e in _l(v['entries']).map(_m)) {
          if ((e['seat'] as num?)?.toInt() == seat &&
              (e['race_index'] as num?)?.toInt() == raceIdx) {
            addId(e['athlete_id']);
          }
        }
        for (final e in _l(data['entries']).map(_m)) {
          if ((e['seat'] as num?)?.toInt() == seat &&
              (e['race_index'] as num?)?.toInt() == raceIdx) {
            addId(e['athlete_id']);
          }
        }
        for (final k in const [
          'drawn',
          'options',
          'targets',
          'athlete_id',
          'target',
          'athlete',
          'ids',
        ]) {
          addId(data[k]);
        }
        _fxQueue.add(MaAbilityFx(ids, ++_fxTick));
      } else {
        final wasPreRace = _basePendingKey != null &&
            (_basePendingKey!.startsWith('egg_pick|') || _basePendingKey!.startsWith('twin_pick|'));
        evs.add(MaRaceEvent(
          wasPreRace ? '赛前准备完成' : '技能结算完成',
          Icons.auto_awesome,
          skill: true,
        ));
      }
    }
    for (var i = 0; i < finished.length; i++) {
      final id = finished[i];
      if (!_baseFinished.contains(id)) {
        evs.add(MaRaceEvent('${_athName(store, id)} 冲线，第 ${i + 1} 名', Icons.flag_rounded));
      }
    }
    for (final id in tripped) {
      if (!_baseTripped.contains(id)) {
        evs.add(MaRaceEvent('${_athName(store, id)} 被绊倒', Icons.warning_amber_rounded));
        _fxQueue.add(MaTripFx(id, ++_fxTick));
      }
    }
    for (final id in elim) {
      if (!_baseElim.contains(id)) {
        evs.add(MaRaceEvent('${_athName(store, id)} 被淘汰', Icons.block_outlined));
      }
    }
    final pushes = <String, (int, String)>{};
    for (final event in gameEvents) {
      if (event['kind'] != 'pushback') continue;
      final data = _m(event['data']);
      if (data['athlete'] case final String athlete) {
        if ((data['from'], data['by']) case (final int landing, final String by)) {
          pushes.putIfAbsent(athlete, () => (landing, by));
        }
      }
    }
    for (final e in pos.entries) {
      final old = _basePos[e.key];
      final push = pushes[e.key];
      if (old != null && push != null) {
        final (landing, actor) = push;
        _fxQueue.add(MaMoveFx(e.key, old, e.value, ++_fxTick,
          via: [landing], pushActor: actor, pushFrom: landing));
        evs.add(MaRaceEvent('${_athName(store, actor)} 推回${_athName(store, e.key)}',
            Icons.reply_rounded, skill: true));
        continue;
      }
      if (old == null || old == e.value) continue;
      final dir = e.value > old ? '前进' : '后退';
      evs.add(MaRaceEvent('${_athName(store, e.key)} $dir到 ${e.value} 格', Icons.directions_run_rounded));
      _fxQueue.add(MaMoveFx(e.key, old, e.value, ++_fxTick));
    }
    if (_fxQueue.length > 32) {
      _fxQueue.removeRange(0, _fxQueue.length - 32);
    }
    if (evs.isNotEmpty) {
      _events.insertAll(0, evs.reversed);
      if (_events.length > 8) _events.removeRange(8, _events.length);
    }
    _rebaseline(raceIdx, roll, turn, headKey, pos, finished, tripped, elim);
    _holdingResult = phase == 'race_result' && !_resultReady;
    _lastPhase = phase;
  }

  void _rebaseline(int raceIdx, int? roll, int? turn, String? headKey,
      Map<String, int> pos, List<String> finished, Set<String> tripped, Set<String> elim) {
    _baseRaceIdx = raceIdx;
    _baseRoll = roll;
    _baseTurn = turn;
    _basePendingKey = headKey;
    _basePos = pos;
    _baseFinished = List.of(finished);
    _baseTripped = tripped;
    _baseElim = elim;
  }

  void _onBoardMoveIdle() {
    if (!mounted || _resultReady || !_holdingResult || _lastPhase != 'race_result') {
      return;
    }
    setState(() {
      _resultReady = true;
      _holdingResult = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final v = store.view ?? {};
    final phase = v['phase'] as String? ?? 'race';
    if (phase == 'race_result' && _resultReady) {
      return const _MaRaceResult();
    }
    final holdingResult = phase == 'race_result';
    final raceIdx = (v['race_index'] as num?)?.toInt() ?? 0;
    final race = _m(_l(v['races'])[raceIdx]);
    final pending = _l(v['pending']).map(_m).toList();
    final head = pending.isNotEmpty ? pending.first : null;
    final turnSeat = (v['turn_seat'] as num?)?.toInt() ?? 0;
    final preRace = phase == 'pre_race';
    final headSeat = (head?['seat'] as num?)?.toInt() ?? 0;
    final headKind = head?['kind'] as String? ?? '';
    final headLabel = head == null ? '' : _kindLabel(store, headKind, head['athlete'] as String?);
    final myTurn = phase == 'race' && turnSeat == store.mySeat;
    final busy = _inFlight != null || holdingResult;

    final track = store.assets?.ma.tracks[raceIdx];
    final face = track?.face ?? 'mild';
    final len = track?.length ?? 30;
    final squares = track?.squares;
    final rawPositions = _m(race['positions']);
    final positions = {
      for (final e in rawPositions.entries)
        e.key: ((e.value as num?)?.toInt() ?? 0),
    };
    final finished = _ls(race['finished_order']).toSet();
    final tripped = _ls(race['tripped']).toSet();
    final eliminated = _ls(race['eliminated']).toSet();
    final current = v['current_athlete'] as String?;
    // 名单按出场顺序固定，回合切换时不挪动触控目标。
    final racers = positions.keys.toList();
    final actor = head?['athlete'] as String? ?? current;
    AthleteDef? borrowedBy(String id) {
      if (headKind == 'copycat_pick' && actor == id) return null;
      final source = maRacePower(race, id);
      return source == id ? null : store.assets?.ma.athletes[source];
    }
    // 本场运动员 → 所属玩家座位（仅当前 race_index 的 entries）。
    final owners = <String, int>{};
    for (final e in _l(v['entries']).map(_m)) {
      if ((e['race_index'] as num?)?.toInt() != raceIdx) continue;
      final id = e['athlete_id'];
      final seat = (e['seat'] as num?)?.toInt();
      if (id is String && seat != null) owners[id] = seat;
    }

    // 待决候选（仅本人）：哪些运动员可选、提交到哪个字段。
    String? pickKind;
    String? pickField;
    List<String> pickIds = const [];
    if (head != null && ((head['seat'] as num?)?.toInt() ?? 0) == store.mySeat) {
      pickKind = head['kind'] as String? ?? '';
      final data = _m(head['data']);
      switch (pickKind) {
        case 'egg_pick':
          pickField = 'athlete_id';
          pickIds = _ls(data['drawn']);
        case 'twin_pick':
          pickField = 'athlete_id';
          pickIds = _ls(data['options']);
        case 'mastermind_predict':
        case 'copycat_pick':
        case 'hypnotist':
          pickField = 'target';
          pickIds = _ls(data['options']);
        case 'duel':
          pickField = 'target';
          pickIds = _ls(data['targets']);
        default:
          pickKind = null;
      }
    }
    final inspecting = holdingResult ? null : _inspectId;
    final canSelect = inspecting != null &&
        pickKind != null &&
        pickField != null &&
        pickIds.contains(inspecting) &&
        !busy;

    final fallbackEvents = [
      for (final line in _ls(v['log']).reversed.take(2))
        MaRaceEvent(_zhText(store, line), Icons.receipt_long_outlined),
    ];

    // 只展示能力的基础移动。场上加减速、越线和落格连锁由房主规则引擎结算。
    final preview = _legsPreviewSig != null && _legsPreviewSig == _raceSig(v)
        && v['flow'] == 'roll_wait' && current != null && maRacePower(race, current) == 'legs'
        && myTurn && !busy && head == null && _inspectId == null;
    final start = preview ? positions[current] : null;
    final spaces = store.assets?.ma.athletes['legs']?.pInt('spaces', fallback: 5) ?? 5;
    final target = start == null ? null : (start + spaces).clamp(0, len);
    String? hint;
    if (target != null) {
      final group = racers.where((id) => id != current &&
          positions[id] == target && !finished.contains(id) && !eliminated.contains(id));
      if (target == len) {
        hint = '接近终点，实际冲线以结算为准。';
      } else if (group.isNotEmpty) {
        hint = '同格有${_athName(store, group.first)}${group.length > 1 ? '等 ${group.length} 人' : ''}，实际以结算为准。';
      } else {
        hint = '未计入技能修正与落格效果。';
      }
    }

    void toggleInspect(String id) {
      if (_holdingResult) return;
      setState(() {
        _legsPreviewSig = null;
        _inspectId = _inspectId == id ? null : id;
      });
    }

    Future<void> inspectGroup(List<String> ids) async {
      final choices = ids.where(pickIds.contains).toSet();
      final selected = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        backgroundColor: Poster.paper,
        builder: (sheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 8),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Text(choices.isEmpty ? '同格选手' : '选择技能目标',
                    style: PosterText.cardTitle),
              ),
              for (final id in ids)
                ListTile(
                  key: ValueKey('ma-shared-space-$id'),
                  leading: CharacterAvatar(id: id, size: 34),
                  title: Text(_athName(store, id), style: PosterText.body),
                  subtitle: Text(
                    finished.contains(id) ? '已冲线'
                        : eliminated.contains(id) ? '已淘汰'
                        : choices.contains(id) ? '可选目标' : _nick(store, owners[id] ?? 0),
                  ),
                  trailing: Icon(Icons.chevron_right, color: maSeatColor(owners[id] ?? 0)),
                  enabled: choices.isEmpty || choices.contains(id),
                  onTap: () => Navigator.pop(sheet, id),
                ),
            ],
          ),
        ),
      );
      if (mounted && selected != null && !_holdingResult) {
        setState(() {
          _legsPreviewSig = null;
          _inspectId = selected;
        });
      }
    }

    // 被查看运动员技能面板：仅当在本次待决可选集合且非 busy 时显示「选择」。
    Widget? inspectAction;
    if (inspecting != null) {
      final id = inspecting;
      inspectAction = AthleteSkillPanel(
        store: store,
        id: id,
        borrowed: borrowedBy(id),
        showName: false,
        selected: canSelect,
        onClose: () => setState(() => _inspectId = null),
        onAction: canSelect
            ? () {
                setState(() => _inspectId = null);
                _dispatch('pick:$id', pickKind!, {pickField!: id});
              }
            : null,
        actionLabel: '选择',
        actionColor: Poster.yellow,
      );
    }

    Widget? pendingAction;
    if (head != null && !holdingResult) {
      pendingAction = MaRacePendingPrompt(
        store: store,
        head: head,
        busy: busy,
        onAct: _dispatch,
        onInspect: toggleInspect,
      );
    }

    final topHud = MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: MaRaceTopHud(
        onBack: () => store.leaveRoom(),
        onRules: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const RulesPage()),
        ),
        onSettings: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
        ),
        events: _events,
        fallbackEvents: fallbackEvents,
        raceTitle: '第 ${raceIdx + 1}/4 场',
        faceTitle: face == 'wild' ? '狂野赛道' : '温和赛道',
        scoreStrip: MaRaceScoreStrip(
          players: store.players,
          scores: _m(v['scores']),
          mySeat: store.mySeat,
          turnSeat: head != null ? headSeat : (preRace ? -1 : turnSeat),
        ),
        statusText: holdingResult
            ? '冲线！'
            : (preRace
                ? (head == null
                    ? '赛前准备'
                    : (headSeat == store.mySeat
                        ? '赛前准备：选择「$headLabel」要借用的能力'
                        : '赛前准备：等待 ${_nick(store, headSeat)} 完成「$headLabel」选择'))
                : (myTurn ? '轮到你' : '等待 ${_nick(store, turnSeat)} 行动')),
      ),
    );
    final highlights = _events.isEmpty ? fallbackEvents : _events;
    final activity = holdingResult || preRace
        ? null
        : (head == null && myTurn && _diceValue == null && current != null
            ? '轮到${_athName(store, current)}'
            : highlights.firstOrNull?.text);
    final bottomHud = MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: MaRaceBottomHud(
        players: store.players,
        scores: _m(v['scores']),
        showScoreboard: false,
        activity: activity,
        diceValue: _diceValue,
        diceTick: _diceTick,
        diceLabel: _diceLabel,
        myTurn: myTurn,
        mySeat: store.mySeat,
        inspectAction: inspectAction,
        pendingAction: pendingAction,
        rollAction: phase == 'race' && head == null && !holdingResult
            ? MaRaceActions(
                store: store,
                v: v,
                race: race,
                busy: busy,
                onAct: _dispatch,
                flatPrimary: true,
                previewStart: start,
                previewEnd: target,
                previewHint: hint,
                onPreview: () {
                  if (busy || current == null || !positions.containsKey(current)) return;
                  store.sfx.play(SfxKind.card);
                  setState(() => _legsPreviewSig = _raceSig(v));
                },
                onCancelPreview: () {
                  store.sfx.play(SfxKind.tap);
                  setState(() => _legsPreviewSig = null);
                },
              )
            : null,
        waitingText: holdingResult
            ? '冲线！'
            : (preRace ? '赛前准备中…' : '等待 ${_nick(store, turnSeat)} 行动…'),
      ),
    );
    return Scaffold(
      backgroundColor: Poster.paper,
      body: MaRaceStage(
        arena: true,
        lineup: _RaceLineup(
          store: store,
          racers: racers,
          owners: owners,
          positions: positions,
          current: actor,
          tripped: tripped,
          onInspect: holdingResult ? null : toggleInspect,
          finished: finished,
          eliminated: eliminated,
        ),
        raceProgress: _RaceProgress(
          store: store,
          racers: racers,
          positions: positions,
          finished: finished,
          eliminated: eliminated,
        ),
        raceActivity: _RaceActivity(
          events: highlights.where((event) => event.text != activity).take(3).toList(),
          focus: actor == null ? null : store.assets?.ma.athletes[actor],
          borrowed: actor == null ? null : borrowedBy(actor),
        ),
        board: MaRaceBoard(
          key: ValueKey('ma-race-board-$_boardEpoch'),
          face: face,
          length: len,
          previewStart: start,
          previewEnd: target,
          squares: squares,
          positions: positions,
          racers: racers,
          current: actor,
          finished: finished,
          tripped: tripped,
          eliminated: eliminated,
          fxQueue: List<MaBoardFx>.of(_fxQueue),
          onInspect: holdingResult ? null : toggleInspect,
          onInspectGroup: holdingResult ? null : inspectGroup,
          onMoveIdle: _onBoardMoveIdle,
          owners: owners,
          arena: true,
          showSeatNumbers: store.players.length == 6,
          glowIds: pickIds.toSet(),
        ),
        topHud: topHud,
        bottomHud: bottomHud,
      ),
    );
  }
}

class _RaceLineup extends StatelessWidget {
  const _RaceLineup({
    required this.store,
    required this.racers,
    required this.owners,
    required this.positions,
    required this.current,
    required this.tripped,
    required this.onInspect,
    required this.finished,
    required this.eliminated,
  });

  final AppStore store;
  final List<String> racers;
  final Map<String, int> owners, positions;
  final String? current;
  final Set<String> tripped;
  final ValueChanged<String>? onInspect;
  final Set<String> finished, eliminated;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, size) {
    if (racers.isEmpty) return const SizedBox.shrink();
    final columns = racers.length <= 4 ? racers.length : 3;
    final width = (size.maxWidth - (columns - 1) * 4) / columns;
    return Wrap(spacing: 4, runSpacing: 4, children: [
      for (final id in racers)
        GestureDetector(
          key: ValueKey('ma-lineup-$id'),
          behavior: HitTestBehavior.opaque,
          onTap: onInspect == null ? null : () => onInspect!(id),
          child: Container(
            width: width,
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
            decoration: BoxDecoration(
              color: id == current ? Poster.yellow : Poster.cream,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: id == current ? Poster.ink : Poster.ink.withValues(alpha: 0.35)),
            ),
            child: Row(children: [
              Container(width: 4, height: 26,
                  decoration: BoxDecoration(
                    color: maSeatColor(owners[id] ?? 0),
                    borderRadius: BorderRadius.circular(3),
                  )),
              const SizedBox(width: 3),
              CharacterAvatar(id: id, size: width < 87 ? 20 : 25),
              const SizedBox(width: 3),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(fit: BoxFit.scaleDown,
                      child: Text(_athName(store, id), style: PosterText.caption)),
                  Text(finished.contains(id) ? '已冲线'
                      : eliminated.contains(id) ? '已淘汰'
                      : tripped.contains(id) ? '绊倒'
                      : positions[id] == 0 ? '起点' : '${positions[id] ?? 0} 格',
                      maxLines: 1, style: PosterText.caption.copyWith(fontSize: 10)),
                ],
              )),
            ]),
          ),
        ),
    ]);
  });
}

class _RaceProgress extends StatelessWidget {
  const _RaceProgress({
    required this.store,
    required this.racers,
    required this.positions,
    required this.finished,
    required this.eliminated,
  });

  final AppStore store;
  final List<String> racers;
  final Map<String, int> positions;
  final Set<String> finished, eliminated;

  @override
  Widget build(BuildContext context) {
    final active = racers
        .where((id) => !finished.contains(id) && !eliminated.contains(id))
        .toList()
      ..sort((a, b) => (positions[b] ?? 0).compareTo(positions[a] ?? 0));
    final leader = active.firstOrNull;
    final leading = leader == null
        ? '赛道已清空'
        : active.every((id) => positions[id] == 0) && finished.isEmpty
            ? '起点就位 · ${active.length} 名选手'
        : active.length > 1 && positions[active[1]] == positions[leader]
            ? '并列领跑 · ${positions[leader]} 格'
            : '领跑 · ${_athName(store, leader)} ${positions[leader]} 格';
    return PosterCard(
      color: Poster.cream,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      radius: 8,
      shadow: false,
      child: Row(children: [
        Expanded(child: Text(leading, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: PosterText.caption)),
        Text('冲线 ${finished.length}/2', style: PosterText.caption),
      ]),
    );
  }
}

class _RaceActivity extends StatelessWidget {
  const _RaceActivity({required this.events, this.focus, this.borrowed});

  final List<MaRaceEvent> events;
  final AthleteDef? focus, borrowed;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, bounds) {
    final athlete = focus;
    final skill = borrowed ?? athlete;
    final line = MediaQuery.textScalerOf(context).scale(12) * 1.4;
    final lines = ((bounds.maxHeight - 21) / line).floor();
    final showSkill = skill != null && lines >= 3;
    final count = (lines - (showSkill ? 3 : 0)).clamp(0, events.length);
    if (!showSkill && count == 0) return const SizedBox.shrink();
    return PosterCard(
      color: Poster.cream,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      radius: 8,
      shadow: false,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (showSkill && athlete != null)
          Row(children: [
            CharacterAvatar(id: athlete.id, size: 34),
            const SizedBox(width: 8),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(borrowed == null ? athlete.nameZh : '${athlete.nameZh} · 借用${skill.nameZh}',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: PosterText.caption.copyWith(fontWeight: FontWeight.w900)),
              Text(skill.abilityTextZh, style: PosterText.caption, maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ])),
          ]),
        if (count > 0 && showSkill) const Divider(height: 6),
        for (final event in events.take(count))
          Row(children: [
            PosterIcon(icon: event.icon, size: 13, color: Poster.ink),
            const SizedBox(width: 5),
            Expanded(child: Text(event.text, style: PosterText.caption,
                maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
      ]),
    );
  });
}

/// 紧凑计分板：每位玩家一行名字 + 金/银/铜筹码硬币 + 数字（浅底深字，v7 海报风）。
class _Scoreboard extends StatelessWidget {
  const _Scoreboard({required this.store, required this.v});
  final AppStore store;
  final Map<String, Object?> v;
  @override
  Widget build(BuildContext context) {
    final scores = _m(v['scores']);
    final gold = _m(scores['gold']);
    final silver = _m(scores['silver']);
    final bronze = _m(scores['bronze']);
    return Semantics(
      label: '计分板',
      child: PosterCard(
        color: Poster.cream,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: LayoutBuilder(builder: (ctx, cons) {
          final n = store.players.length;
          final cols = maScoreColumns(n);
          final w = (cons.maxWidth - (cols - 1) * 10) / cols;
          return Wrap(spacing: 10, runSpacing: 6, children: [
            for (final p in store.players)
              SizedBox(
                width: w,
                child: Builder(builder: (_) {
                  final seatNum = (p['seat'] as num?)?.toInt() ?? 0;
                  final seat = '$seatNum';
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      Container(
                        key: ValueKey('ma-seat-color-$seatNum'),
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
                          style: PosterText.body.copyWith(fontSize: 13, fontWeight: FontWeight.w900),
                        ),
                      ),
                      if (store.mySeat == seatNum) ...[
                        const SizedBox(width: 3),
                        Container(
                          key: ValueKey('ma-seat-me-$seatNum'),
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: Poster.yellow,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Poster.ink, width: 1),
                          ),
                          child: Text(
                            '我',
                            style: PosterText.label.copyWith(
                              fontSize: 9,
                              height: 1.0,
                              fontWeight: FontWeight.w900,
                              color: Poster.ink,
                            ),
                          ),
                        ),
                      ],
                    ]),
                    const SizedBox(height: 3),
                    Row(children: [
                      _ChipCount(icon: Icons.star_rounded, color: Poster.yellowDeep, label: '金', value: (gold[seat] as num?)?.toInt() ?? 0, dense: cols >= 3),
                      SizedBox(width: cols >= 3 ? 2 : 5),
                      _ChipCount(icon: Icons.star_rounded, color: Poster.silver, label: '银', value: (silver[seat] as num?)?.toInt() ?? 0, dense: cols >= 3),
                      SizedBox(width: cols >= 3 ? 2 : 5),
                      _ChipCount(icon: Icons.star_rounded, color: Poster.accent, label: '铜', value: (bronze[seat] as num?)?.toInt() ?? 0, dense: cols >= 3),
                    ]),
                  ]);
                }),
              ),
          ]);
        }),
      ),
    );
  }
}

class _ChipCount extends StatelessWidget {
  const _ChipCount({required this.icon, required this.color, required this.label, required this.value, this.dense = false});
  final IconData icon;
  final Color color;
  final String label;
  final int value;
  final bool dense;
  @override
  Widget build(BuildContext context) {
    final fg = color.computeLuminance() > 0.5 ? Poster.ink : Poster.cream;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Semantics(
        label: '$label筹码 $value',
        child: Container(
          width: dense ? 14 : 18,
          height: dense ? 14 : 18,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Poster.ink, width: 1.2),
            boxShadow: const [BoxShadow(color: Poster.ink, offset: Offset(1.2, 1.5), blurRadius: 0)],
          ),
          child: PosterIcon(icon: icon, size: dense ? 8 : 10, color: fg),
        ),
      ),
      SizedBox(width: dense ? 2 : 3),
      Text('$value', style: PosterText.data.copyWith(fontSize: dense ? 11 : 14, letterSpacing: 0, color: Poster.ink)),
    ]);
  }
}

// ================= P7 单场结算 =================
// 每名运动员整局只出场一次，场间与终局共用归属。
Map<String, int> _athleteOwners(Map<String, Object?> view) => {
  for (final entry in _l(view['entries']).map(_m))
    if (entry['athlete_id'] is String && entry['seat'] is int)
      entry['athlete_id'] as String: entry['seat'] as int,
};

class _MaRaceResult extends StatelessWidget {
  const _MaRaceResult();
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final v = store.view ?? {};
    final raceIdx = (v['race_index'] as num?)?.toInt() ?? 0;
    final race = _m(_l(v['races'])[raceIdx]);
    final order = _ls(race['finished_order']);
    final owners = _athleteOwners(v);
    final chips = store.assets?.ma.chips;
    final nextIdx = raceIdx + 1;
    final hasNext = nextIdx < 4;
    // 上一场结束后引擎可能已切到终局，scores 以最终结果视图为准。
    final result = store.gameOverResult ?? {};
    final scoreView = result['scores'] == null ? v : result;
    return GameScaffold(
      title: '第 ${raceIdx + 1} 场 · 结算',
      backgroundAsset: 'result',
      body: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const PosterSection(label: '名次', icon: Icons.emoji_events_outlined),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                if (race['ended_by_loop'] == true || order.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: PosterCard(
                      color: Poster.cream,
                      padding: const EdgeInsets.all(12),
                      child: Text([
                        if (race['ended_by_loop'] == true) '连续技能达到上限，本场提前结束。',
                        if (order.isEmpty) '无人冲线，本场不发金银筹码。'
                        else if (order.length == 1) '仅一名选手冲线，本场不发银筹码。',
                      ].join(''), style: PosterText.body),
                    ),
                  ),
                if (order.isNotEmpty)
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (var i = 0; i < order.length && i < 2; i++) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(child: Column(children: [
                        AthleteToken(id: order[i], size: i == 0 ? 100 : 80),
                        const SizedBox(height: 5),
                        PosterCard(
                          color: i == 0 ? Poster.yellow : Poster.cream,
                          padding: EdgeInsets.fromLTRB(6, i == 0 ? 18 : 8, 6, 12),
                          child: Column(children: [
                            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Medal(rank: i + 1, size: 26),
                              const SizedBox(width: 5),
                              Flexible(child: Text(_athName(store, order[i]),
                                  style: PosterText.cardTitle.copyWith(fontSize: 15),
                                  maxLines: 1, overflow: TextOverflow.ellipsis)),
                            ]),
                            if (owners[order[i]] case final int seat)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 7),
                                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  CircleAvatar(radius: 5, backgroundColor: maSeatColor(seat)),
                                  const SizedBox(width: 5),
                                  Flexible(child: Text(_nick(store, seat), maxLines: 1,
                                      overflow: TextOverflow.ellipsis, style: PosterText.caption)),
                                ]),
                              ),
                            PosterPill(
                              text: chips == null
                                  ? (i == 0 ? '+金筹码' : '+银筹码')
                                  : i == 0 ? '金筹码 +${chips.goldStack[raceIdx]}'
                                      : '银筹码 +${chips.silverStack[raceIdx]}',
                              dotColor: i == 0 ? Poster.yellowDeep : Poster.silver,
                            ),
                          ]),
                        ),
                      ])),
                    ],
                  ]),
                const SizedBox(height: 18),
                _Scoreboard(store: store, v: scoreView),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (store.isHost)
            PosterButton(
              label: hasNext ? '下一场' : '查看终局',
              icon: Icons.play_arrow_rounded,
              background: Poster.yellow,
              foreground: Poster.ink,
              onTap: () => store.act('continue'),
            )
          else
            const MaRaceWaitingCard(text: '等待房主继续…'),
        ]),
      ),
    );
  }
}

// ================= P8 终局 =================
class MaFinalPage extends StatelessWidget {
  const MaFinalPage({super.key});
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final result = store.gameOverResult ?? {};
    final scores = _m(result['scores'] ?? store.view?['scores']);
    final totals = _m(result['totals']);
    final ranking = _ls(result['ranking']).map(int.tryParse).whereType<int>().toList();

    int total(String seat) {
      final t = (totals[seat] as num?)?.toInt();
      if (t != null) return t;
      int part(String k) {
        final m = _m(scores[k]);
        return (m[seat] as num?)?.toInt() ?? 0;
      }

      // 引擎 MaScores.total = gold + silver + bronze（筹码面值已在结算时计入）。
      return part('gold') + part('silver') + part('bronze');
    }

    final races = _l(store.view?['races']);
    final finishes = [
      for (final race in races) _ls(_m(race)['finished_order']).take(2).toList(),
    ];
    final owners = _athleteOwners(store.view ?? {});
    final bySeat = <String, Map<String, dynamic>>{};
    for (final p in store.players) {
      bySeat['${(p['seat'] as num?)?.toInt() ?? 0}'] = p;
    }
    final seats = ranking.map((s) => '$s').where(bySeat.containsKey).toList();
    if (seats.isEmpty) {
      seats.addAll(bySeat.keys);
      seats.sort((a, b) => total(b).compareTo(total(a)));
    }
    final rows = [for (final s in seats) (bySeat[s]!, s, total(s))];
    final top = rows.isEmpty ? 0 : rows.first.$3;
    final winners = rows.where((r) => r.$3 == top).toList();
    // 并列名次：同分同名次（如 96、96、90 → 1、1、3）。
    final rankBySeat = <String, int>{};
    final tieCount = <int, int>{};
    for (final r in rows) {
      final rank = 1 + rows.where((o) => o.$3 > r.$3).length;
      rankBySeat[r.$2] = rank;
      tieCount[rank] = (tieCount[rank] ?? 0) + 1;
    }

    return GameScaffold(
      title: '终局 · 胡闹运动会',
      backgroundAsset: 'result',
      body: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PosterCard(
            color: Poster.yellow,
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(children: [
              const ArtSlot(
                assetId: 'icons/chip_gold',
                size: 40,
                label: '冠军奖杯',
                icon: Icons.emoji_events_outlined,
              ),
              const SizedBox(height: 4),
              Text(
                winners.map((w) => w.$1['nickname']).join('、'),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: PosterText.cardTitle.copyWith(fontSize: 22, color: Poster.ink),
              ),
              const SizedBox(height: 2),
              PosterPill(
                text: winners.length > 1 ? '并列冠军！' : '冠军！',
                dotColor: Poster.red,
              ),
            ]),
          ),
          const SizedBox(height: 10),
          const PosterSection(label: '排名', icon: Icons.leaderboard_outlined),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (var i = 0; i < rows.length; i++)
                  Builder(builder: (_) {
                    final seat = rows[i].$2;
                    final seatNum = int.tryParse(seat) ?? 0;
                    final rank = rankBySeat[seat] ?? i + 1;
                    final tied = (tieCount[rank] ?? 1) > 1;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: PosterCard(
                        padding: const EdgeInsets.all(10),
                        child: Row(children: [
                          Medal(rank: rank, size: 28),
                          const SizedBox(width: 8),
                          Container(
                            key: ValueKey('ma-seat-color-$seatNum'),
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: maSeatColor(seatNum),
                              borderRadius: BorderRadius.circular(3),
                              border: Border.all(color: Poster.ink, width: 1.2),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(rows[i].$1['nickname'] as String? ?? '?',
                                style: PosterText.cardTitle.copyWith(fontSize: 15),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                          ),
                          if (tied) ...[
                            const SizedBox(width: 4),
                            Container(
                              key: ValueKey('ma-seat-tie-$seatNum'),
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: Poster.yellow,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Poster.ink, width: 1),
                              ),
                              child: Text(
                                '并列',
                                style: PosterText.label.copyWith(
                                  fontSize: 9,
                                  height: 1.0,
                                  fontWeight: FontWeight.w900,
                                  color: Poster.ink,
                                ),
                              ),
                            ),
                          ],
                          Text('${rows[i].$3}', style: PosterText.data.copyWith(fontSize: 18, letterSpacing: 0)),
                          const SizedBox(width: 3),
                          Text('分', style: PosterText.caption.copyWith(letterSpacing: 0)),
                        ]),
                      ),
                    );
                  }),
                if (races.any((race) => race != null)) ...[
                  const SizedBox(height: 8),
                  const Text('各场冲线记录', style: PosterText.cardTitle),
                  const SizedBox(height: 6),
                  PosterCard(
                    color: Poster.cream,
                    padding: const EdgeInsets.all(10),
                    child: Column(children: [
                      for (var i = 0; i < finishes.length; i++)
                        if (races[i] != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(children: [
                              Text('第 ${i + 1} 场', style: PosterText.caption),
                              if (finishes[i].isEmpty)
                                const Expanded(child: Center(child: Text('无人冲线')))
                              else
                                for (var rank = 0; rank < 2; rank++)
                                  Expanded(child: Row(children: [
                                    if (rank < finishes[i].length) ...[
                                      const SizedBox(width: 8),
                                      Medal(rank: rank + 1, size: 18),
                                      CharacterAvatar(id: finishes[i][rank], size: 28),
                                      if (owners[finishes[i][rank]] case final int seat)
                                        Expanded(child: Text(_nick(store, seat), maxLines: 1,
                                            overflow: TextOverflow.ellipsis, style: PosterText.caption)),
                                    ],
                                  ])),
                            ]),
                          ),
                    ]),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (store.isHost) ...[
            PosterButton(
              label: '再来一局',
              icon: Icons.replay_rounded,
              background: Poster.yellow,
              foreground: Poster.ink,
              onTap: () => store.rematch(),
            ),
            const SizedBox(height: 8),
            PosterButton(
              label: '回大厅',
              icon: Icons.home_outlined,
              background: Poster.cream,
              foreground: Poster.ink,
              height: 44,
              fontSize: 15,
              onTap: () => store.backToLobby(),
            ),
          ] else
            const MaRaceWaitingCard(text: '等待房主操作…'),
        ]),
      ),
    );
  }
}
