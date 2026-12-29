/// MA 共用蛇形赛道棋盘：背景 → 特殊格贴图 → 站点圆点/数字 → 真实运动员 token。
/// 动效由页面按事件顺序传入 [MaRaceBoard.fxQueue]（tick 单调递增）；本组件只消费
/// 比上次已处理 tick 更新的条目，并在自身 Ticker 上驱动，动效结束后自动停止。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, Ticker;
import 'package:rules_core/rules_core.dart';

import '../theme/poster_theme.dart';
import 'character_avatar.dart';
import 'ma_board_layout.dart';
import 'ma_race_board_fx.dart';
import 'ma_seat_colors.dart';

export 'ma_race_board_fx.dart';

const double _kTokenBaseSize = 37;
const double _kTokenBox = 84;
const int _kHopMs = 280;
const int _kTripBurstMs = 1200;
const int _kStarBurstMs = 700;
const int _kAbilityBurstMs = 1200;
const double _kMoveArc = 19;

/// 赛道箭头牌配色：前进=青绿，后退=赤陶；与狂野荒野背景的木牌同一套墨线语言。
const Color _kArrowForward = Color(0xFF1D8A8A);
const Color _kArrowBack = Color(0xFFB9502D);
const Color _kArrowWood = Color(0xFF5D3B22);

/// MA 赛道棋盘。
///
/// 舞台固定 375×812 逻辑像素，用 `LayoutBuilder` + `FittedBox(BoxFit.contain)`
/// 适配父级约束；父级应给定有界宽高（如 `SizedBox` / `AspectRatio`）。
///
/// [fxQueue] 的初始内容只用于建立已消费基线（不播动画）；之后每次 `didUpdateWidget`
/// 只处理 `tick` 更大的条目。所有动画持续时长见本类静态常量。
class MaRaceBoard extends StatefulWidget {
  const MaRaceBoard({
    super.key,
    this.face = 'mild',
    this.length = 30,
    this.squares,
    required this.positions,
    this.racers = const <String>[],
    this.current,
    this.finished = const <String>{},
    this.tripped = const <String>{},
    this.eliminated = const <String>{},
    this.fxQueue = const <MaBoardFx>[],
    this.glowIds = const <String>{},
    this.onInspect,
    this.onMoveIdle,
    this.motionEnabled = true,
    this.owners = const <String, int>{},
    this.arena = false,
    this.onInspectGroup,
    this.showSeatNumbers = false,
    this.previewStart,
    this.previewEnd,
  });

  /// 赛道面：`'mild'` 或 `'wild'`；其他值按 mild 处理。决定背景图
  /// `assets/compact/ma_board_${face}.webp`（缺图退化为色块）。
  final String face;

  /// 赛道格数（终点索引为 length，默认 30 → 31 个落点）。
  final int length;

  /// 规则格位类型（`SquareDef.type`：normal/arrow/trip/star/mud/finish）；
  /// 缺省时仅 0 号为起点、length 为终点。
  final List<SquareDef>? squares;

  /// 运动员 id → 站点索引（最终位置）。仅渲染 here 有键的运动员。
  final Map<String, int> positions;

  /// 在场/参赛运动员 id；为空时由 [positions] 的键推导。顺序不影响渲染，
  /// 同站堆叠会按“当前棋手优先、其余按 id”稳定排序。
  final List<String> racers;

  /// 当前棋手 id（高亮环）。
  final String? current;

  /// 已完赛（旗帜徽标）。
  final Set<String> finished;

  /// 被绊倒（棋子周围 4 颗常驻金星；[MaTripFx] 另触发 1.2s 爆发）。
  final Set<String> tripped;

  /// 已淘汰（置灰 + 红叉）。
  final Set<String> eliminated;

  /// 待播放的动效事件队列；可保留历史条目，棋盘只消费更新的 tick。
  final List<MaBoardFx> fxQueue;

  /// 持续发光集合（金色光晕，不驱动 Ticker）。
  final Set<String> glowIds;

  /// 点击棋子回调（与现有 `_TrackView.onInspect` 一致：`ValueChanged<String>`）。
  final ValueChanged<String>? onInspect;

  /// 所有棋子位移动画全部结束（或本次更新没有位移）后触发一次；用于冲线动画落定后再切结算。
  final VoidCallback? onMoveIdle;

  /// 是否播动画；false 时（或系统 `disableAnimations` 开启时）直接落位、无过渡。
  final bool motionEnabled;

  /// 运动员 id → 所属玩家座位；用于棋子底座与玩家色环（缺省保持原配色）。
  final Map<String, int> owners;
  final bool arena;
  final ValueChanged<List<String>>? onInspectGroup;
  final bool showSeatNumbers;

  /// 本机技能草案，只标记路径，不改变棋子的权威位置。
  final int? previewStart, previewEnd;

  /// 单跳（一格）动画时长。
  static const Duration hopDuration = Duration(milliseconds: _kHopMs);

  /// 绊倒金星爆发时长。
  static const Duration tripBurstDuration =
      Duration(milliseconds: _kTripBurstMs);

  /// 星格金星上浮时长。
  static const Duration starBurstDuration =
      Duration(milliseconds: _kStarBurstMs);

  /// 技能多棋子发光脉冲时长。
  static const Duration abilityBurstDuration =
      Duration(milliseconds: _kAbilityBurstMs);

  @override
  State<MaRaceBoard> createState() => _MaRaceBoardState();
}

class _MaRaceBoardState extends State<MaRaceBoard>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;

  /// 已处理的最大 tick；初始 fxQueue 只建立基线（避免重建页面时回放旧事件）。
  int _lastTick = -1;
  bool _reduceMotion = false;

  /// 位移动画空闲通知：用代次避免动画中途到达时旧回调误报空闲。
  int _moveGen = 0;
  bool _idleCheckScheduled = false;
  bool _moveIdleNotified = false;

  final Map<String, _MoveAnim> _moves = {};
  final List<_TimedBurst> _tripBursts = [];
  final List<_TimedBurst> _starBursts = [];
  final List<_AbilityBurst> _abilityBursts = [];

  /// 当前帧时间（毫秒）。所有动效的起止都挂在这个时钟上，测试的 pump 时长即可
  /// 直接推进动画；Ticker 只负责在动效未完成时持续请求帧，结束后停止。
  int get _nowMs =>
      SchedulerBinding.instance.currentSystemFrameTimeStamp.inMilliseconds;

  bool get _motionOn => widget.motionEnabled && !_reduceMotion;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _lastTick = _maxTick(widget.fxQueue);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce != _reduceMotion) {
      _reduceMotion = reduce;
      if (reduce) {
        _cancelAnimations();
        _scheduleMoveIdleCheck();
      }
    }
  }

  @override
  void didUpdateWidget(covariant MaRaceBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _moveIdleNotified = false;
    if (!_motionOn) _cancelAnimations();
    _processFx();
    _scheduleMoveIdleCheck();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  int _maxTick(List<MaBoardFx> queue) {
    var max = -1;
    for (final fx in queue) {
      if (fx.tick > max) max = fx.tick;
    }
    return max;
  }

  void _processFx() {
    final queue = widget.fxQueue;
    if (queue.isEmpty) return;
    final incoming = <MaBoardFx>[];
    var maxTick = _lastTick;
    for (final fx in queue) {
      if (fx.tick > _lastTick) {
        incoming.add(fx);
        if (fx.tick > maxTick) maxTick = fx.tick;
      }
    }
    if (incoming.isEmpty) return;
    incoming.sort((a, b) => a.tick.compareTo(b.tick));
    final now = _nowMs;
    if (_motionOn) {
      for (final fx in incoming) {
        switch (fx) {
          case MaMoveFx move:
            _startMove(move, now);
          case MaTripFx trip:
            if (_isPresent(trip.athlete)) {
              _tripBursts.add(_TimedBurst(
                  athlete: trip.athlete,
                  startMs: now,
                  durationMs: _kTripBurstMs));
            }
          case MaStarFx star:
            if (_isPresent(star.athlete)) {
              _starBursts.add(_TimedBurst(
                  athlete: star.athlete,
                  startMs: now,
                  durationMs: _kStarBurstMs));
            }
          case MaAbilityFx ability:
            _startAbility(ability, now);
        }
      }
    }
    _lastTick = maxTick;
    if (_motionOn && _hasActive(now)) _ensureTicker();
  }

  void _startMove(MaMoveFx fx, int now) {
    if (!_isPresent(fx.athlete)) return;
    final len = widget.length < 1 ? 1 : widget.length;
    final target = _clampInt(fx.to, 0, len);
    final active = _moves[fx.athlete];
    final double startStation;
    if (active != null && active.isActive(now)) {
      final sample = active.sample(now);
      startStation = sample?.station ?? active.from;
    } else {
      startStation = _clampInt(fx.from, 0, len).toDouble();
    }
    // 连续 fx 到达：从当前（可能是跳跃中的小数站点）位置继续走向最新目标，不瞬移。
    if ((startStation - target).abs() < 1e-6 && fx.via.isEmpty) {
      _moves.remove(fx.athlete);
      return;
    }
    _moves.remove(fx.athlete);
    _moveGen++;
    _moveIdleNotified = false;
    _moves[fx.athlete] = _MoveAnim(
      athlete: fx.athlete,
      from: startStation,
      to: target,
      via: [for (final stop in fx.via) _clampInt(stop, 0, len)],
      startMs: now,
      hopMs: _kHopMs,
      arc: _kMoveArc,
    );
    if (fx.pushActor case final String actor) {
      final beforePush = _moves[fx.athlete]!.hopsUntil(fx.pushFrom);
      _startAbility(MaAbilityFx({actor, fx.athlete}, fx.tick),
          now + beforePush * _kHopMs);
    }
  }

  void _startAbility(MaAbilityFx fx, int now) {
    final present = _racerIds().toSet();
    var ids = fx.ids.where(present.contains).toSet();
    if (ids.isEmpty) ids = present;
    if (ids.isEmpty) return;
    _abilityBursts.add(
        _AbilityBurst(ids: ids, startMs: now, durationMs: _kAbilityBurstMs));
  }

  void _ensureTicker() {
    if (!mounted) return;
    if (!_ticker.isActive) _ticker.start();
  }

  void _onTick(Duration _) {
    if (!mounted) return;
    final now = _nowMs;
    _prune(now);
    setState(() {});
    if (!_moveIdleNotified && !_hasActiveMoves(now)) {
      _scheduleMoveIdleCheck();
    }
    if (!_hasActive(now)) _ticker.stop();
  }

  void _prune(int now) {
    _moves.removeWhere((_, m) => !m.isActive(now));
    _tripBursts.removeWhere((b) => !b.isActive(now));
    _starBursts.removeWhere((b) => !b.isActive(now));
    _abilityBursts.removeWhere((b) => now >= b.startMs + b.durationMs);
  }

  bool _hasActiveMoves(int now) => _moves.values.any((m) => m.isActive(now));

  bool _hasActive(int now) =>
      _hasActiveMoves(now) ||
      _tripBursts.any((b) => b.isActive(now)) ||
      _starBursts.any((b) => b.isActive(now)) ||
      _abilityBursts.isNotEmpty;

  /// 在帧后检查位移是否全部落定；动画中途到达的新位移会重置代次，旧回调自动作废。
  void _scheduleMoveIdleCheck() {
    if (_idleCheckScheduled) return;
    _idleCheckScheduled = true;
    final gen = _moveGen;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _idleCheckScheduled = false;
      if (!mounted || _moveIdleNotified) return;
      final now = _nowMs;
      _prune(now);
      if (_hasActiveMoves(now)) return;
      if (gen != _moveGen) {
        _scheduleMoveIdleCheck();
        return;
      }
      _moveIdleNotified = true;
      widget.onMoveIdle?.call();
    });
  }

  void _cancelAnimations() {
    if (_ticker.isActive) _ticker.stop();
    _moves.clear();
    _moveGen++;
    _moveIdleNotified = false;
    _tripBursts.clear();
    _starBursts.clear();
    _abilityBursts.clear();
  }

  bool _isPresent(String id) => widget.positions.containsKey(id);

  int _clampInt(int v, int min, int max) => v < min ? min : (v > max ? max : v);

  int _posOf(String id) => _clampInt(
      widget.positions[id] ?? 0, 0, widget.length < 1 ? 1 : widget.length);

  List<String> _racerIds() {
    final pos = widget.positions;
    final ids = <String>[];
    final seen = <String>{};
    for (final id in widget.racers) {
      if (pos.containsKey(id) && seen.add(id)) ids.add(id);
    }
    for (final id in pos.keys) {
      if (seen.add(id)) ids.add(id);
    }
    ids.sort((a, b) {
      final ca = a == widget.current ? 0 : 1;
      final cb = b == widget.current ? 0 : 1;
      if (ca != cb) return ca.compareTo(cb);
      final pa = _posOf(a);
      final pb = _posOf(b);
      if (pa != pb) return pb.compareTo(pa);
      return a.compareTo(b);
    });
    return ids;
  }

  Offset _stackOffset(int k, int n) {
    if (n <= 1) return Offset.zero;
    // 每格横向只有 45 像素。沿赛道纵向展开，给头像和底座分别留位。
    if (n == 3) {
      return const [Offset(-11, -8), Offset(11, -8), Offset(0, 13)][k];
    }
    final rows = (n / 2).ceil();
    final row = k ~/ 2;
    final spacing = n <= 4 ? 30.0 : 25.0;
    final dy = (row - (rows - 1) / 2) * spacing - 3;
    if (n.isOdd && k == n - 1) return Offset(0, dy);
    final dx = k.isEven ? -11.0 : 11.0;
    return Offset(dx, dy);
  }

  Offset _fractionalCenter(double station, int len) {
    final s = station.clamp(0.0, len.toDouble()).toDouble();
    final lo = s.floor();
    final hi = s.ceil();
    if (lo == hi) return MaBoardLayout.stationCenter(lo, len);
    final a = MaBoardLayout.stationCenter(lo, len);
    final b = MaBoardLayout.stationCenter(hi, len);
    final f = s - lo;
    return Offset(a.dx + (b.dx - a.dx) * f, a.dy + (b.dy - a.dy) * f);
  }

  SquareType _typeAt(int i, int len) {
    if (i >= len) return SquareType.finish;
    final sq = widget.squares;
    if (sq != null && i < sq.length) return sq[i].type;
    return SquareType.normal;
  }

  SquareDef? _squareAt(int i, int len) {
    final sq = widget.squares;
    if (sq == null || i >= len || i >= sq.length) return null;
    return sq[i];
  }

  String? _specialAsset(SquareType type) {
    switch (type) {
      case SquareType.arrow:
        // 箭头格用动态圆角路牌（按 param 区分前进/后退），不再用固定贴图。
        return null;
      case SquareType.trip:
        return 'assets/art/ma/special_trip.png';
      case SquareType.star:
        return 'assets/art/ma/special_star.png';
      case SquareType.mud:
        return 'assets/art/ma/special_mud.png';
      case SquareType.normal:
      case SquareType.finish:
        return null;
    }
  }

  bool _isSpecial(SquareType type) =>
      type == SquareType.arrow ||
      type == SquareType.trip ||
      type == SquareType.star ||
      type == SquareType.mud;

  /// 特殊站角标：普通特殊格贴在图右下角；箭头牌立在赛道上，角标移到牌面下方。
  Widget _specialNumber(int index, Offset center, {bool belowSign = false}) {
    final double width;
    final double height;
    final double left;
    final double top;
    final double fontSize;
    if (belowSign) {
      width = 18;
      height = 15;
      left = (center.dx - width / 2)
          .clamp(4.0, MaBoardLayout.stageW - width - 4.0)
          .toDouble();
      top = center.dy + 13;
      fontSize = 9.0;
    } else {
      width = 22;
      height = 17;
      left = math.min(center.dx + 8, MaBoardLayout.stageW - width - 2);
      top = center.dy + 5;
      fontSize = 9.5;
    }
    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: IgnorePointer(
        child: Container(
          key: ValueKey('ma-station-$index'),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Poster.cream,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Poster.ink, width: 1.4),
            boxShadow: const [
              BoxShadow(
                  color: Poster.ink, offset: Offset(1, 1.4), blurRadius: 0)
            ],
          ),
          child: Text(
            '$index',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            style: TextStyle(
              fontFamily: PosterText.dataFamily,
              fontSize: fontSize,
              height: 1.0,
              fontWeight: FontWeight.w400,
              color: Poster.ink,
            ),
          ),
        ),
      ),
    );
  }

  Widget _stationDot(int index, SquareType type, Offset center) {
    if (widget.arena && type == SquareType.normal && index != 0) {
      return Positioned(
        left: center.dx - 9,
        top: center.dy - 7,
        width: 18,
        height: 14,
        child: IgnorePointer(
          child: Container(
            key: ValueKey('ma-station-$index'),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Poster.cream.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text('$index',
                style: PosterText.data.copyWith(
                    fontSize: 9,
                    height: 1,
                    letterSpacing: 0,
                    color: Poster.ink)),
          ),
        ),
      );
    }
    Color fill;
    Color fg;
    switch (type) {
      case SquareType.arrow:
        fill = Poster.blue;
        fg = Poster.cream;
      case SquareType.trip:
        fill = Poster.accent;
        fg = Poster.cream;
      case SquareType.star:
        fill = Poster.yellow;
        fg = Poster.ink;
      case SquareType.mud:
        fill = const Color(0xFF5C5140);
        fg = Poster.cream;
      case SquareType.finish:
        fill = Poster.yellow;
        fg = Poster.ink;
      case SquareType.normal:
        fill = index == 0 ? Poster.yellow : Poster.cream;
        fg = Poster.ink;
    }
    return Positioned(
      left: center.dx - 13,
      top: center.dy - 13,
      width: 26,
      height: 26,
      child: IgnorePointer(
        child: Container(
          key: ValueKey('ma-station-$index'),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: Border.all(color: Poster.ink, width: 2),
            boxShadow: const [
              BoxShadow(
                  color: Poster.ink, offset: Offset(1.5, 2), blurRadius: 0)
            ],
          ),
          child: Text(
            '$index',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            style: TextStyle(
              fontFamily: PosterText.dataFamily,
              fontSize: index >= 10 ? 10.5 : 11.5,
              height: 1.0,
              fontWeight: FontWeight.w400,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }

  /// 终点木牌：柱子和格子已烘在背景里，这里只叠奶油木牌。
  /// wild 使用 p5 荒野战的门体坐标（木牌贴在石门上方，1.2° 倾斜）；mild 保持旧几何。
  Widget _finishBanner(Offset center, {bool wild = false}) {
    if (wild) {
      final s = MaBoardLayout.tokenScale(center.dy);
      const cream = Color(0xFFF2E3C0);
      const ink = Color(0xFF14261B);
      return Positioned(
        left: center.dx - 22 * s,
        top: center.dy - 65 * s,
        width: 44 * s,
        height: 20 * s,
        child: IgnorePointer(
          child: Transform.rotate(
            angle: 1.2 * math.pi / 180,
            child: Container(
              key: const ValueKey('ma-finish'),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: cream,
                borderRadius: BorderRadius.circular(4 * s),
                border: Border.all(color: ink, width: 2 * s),
                boxShadow: [
                  BoxShadow(
                    color: ink,
                    offset: Offset(1.4 * s, 2 * s),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: Text(
                '终点',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
                style: TextStyle(
                  fontFamily: PosterText.titleFamily,
                  fontSize: 13 * s,
                  height: 1.0,
                  fontWeight: FontWeight.w400,
                  color: ink,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Positioned(
      left: center.dx - 28,
      top: center.dy - 38,
      width: 60,
      height: 19,
      child: IgnorePointer(
        child: Container(
          key: const ValueKey('ma-finish'),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Poster.paper,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: Poster.ink, width: 1.8),
            boxShadow: const [
              BoxShadow(
                  color: Poster.ink, offset: Offset(1.4, 2), blurRadius: 0)
            ],
          ),
          child: const Text(
            '终点',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            style: TextStyle(
              fontFamily: PosterText.titleFamily,
              fontSize: 11.5,
              height: 1.0,
              fontWeight: FontWeight.w400,
              color: Poster.ink,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = _nowMs;
    final len = widget.length < 1 ? 1 : widget.length;
    final racers = _racerIds();

    // 同站分组：以最终位置分组，偏移/缩放稳定，落地时不跳位。
    final groups = <int, List<String>>{};
    for (final id in racers) {
      groups.putIfAbsent(_posOf(id), () => <String>[]).add(id);
    }
    final offsets = <String, Offset>{};
    final scales = <String, double>{};
    for (final entry in groups.entries) {
      // 同格时切换行动光圈，保留选手原有位置。
      final ids = entry.value..sort();
      final n = ids.length;
      final groupScale = n == 1 ? 1.0 : (n <= 4 ? 0.66 : 0.57);
      for (var k = 0; k < n; k++) {
        offsets[ids[k]] = _stackOffset(k, n);
        scales[ids[k]] = groupScale;
      }
    }

    final children = <Widget>[];
    final face = widget.face == 'wild' ? 'wild' : 'mild';
    children.add(
      Positioned.fill(
        child: IgnorePointer(
          child: Image.asset(
            'assets/compact/ma_board_$face.webp',
            key: const ValueKey('ma-board-bg'),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => ColoredBox(
              color: face == 'wild' ? const Color(0xFFF0D9A8) : Poster.paper,
            ),
          ),
        ),
      ),
    );

    for (var i = 0; i < len; i++) {
      final type = _typeAt(i, len);
      final c = MaBoardLayout.stationCenter(i, len);
      if (type == SquareType.arrow) {
        final param = _squareAt(i, len)?.param ?? 0;
        children.add(
          Positioned(
            left: c.dx - 24,
            top: c.dy - 24,
            width: 48,
            height: 48,
            child: IgnorePointer(
              child: CustomPaint(
                key: ValueKey('ma-special-$i'),
                painter: MaBoardArrowSignPainter(
                  forward: param >= 0,
                  steps: param.abs(),
                ),
              ),
            ),
          ),
        );
        continue;
      }
      final asset = _specialAsset(type);
      if (asset == null) continue;
      children.add(
        Positioned(
          left: c.dx - 24,
          top: c.dy - 24,
          width: 48,
          height: 48,
          child: IgnorePointer(
            child: Image.asset(
              asset,
              key: ValueKey('ma-special-$i'),
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
      );
    }

    for (var i = 0; i < len; i++) {
      final type = _typeAt(i, len);
      final c = MaBoardLayout.stationCenter(i, len);
      if (_isSpecial(type)) {
        children.add(_specialNumber(i, c, belowSign: type == SquareType.arrow));
      } else {
        children.add(_stationDot(i, type, c));
      }
    }
    final start = widget.previewStart, end = widget.previewEnd;
    if (start != null && end != null && start >= 0 && end <= len && start < end) {
      for (var i = start + 1; i <= end; i++) {
        final center = MaBoardLayout.stationCenter(i, len);
        final radius = i == end ? 22.0 : 15.0;
        children.add(Positioned(
          left: center.dx - radius,
          top: center.dy - radius,
          width: radius * 2,
          height: radius * 2,
          child: IgnorePointer(
            child: DecoratedBox(
              key: ValueKey('ma-preview-station-$i'),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Poster.yellow, width: i == end ? 4 : 3),
                boxShadow: const [BoxShadow(
                  color: Poster.ink, spreadRadius: 1.5, blurStyle: BlurStyle.outer,
                )],
              ),
            ),
          ),
        ));
      }
    }
    if (!widget.arena || face == 'wild') {
      children.add(_finishBanner(
        MaBoardLayout.stationCenter(len, len),
        wild: face == 'wild',
      ));
    }

    // racers 已按“当前棋手最前”排序；逆序绘制让当前棋手在最上层。
    for (var i = racers.length - 1; i >= 0; i--) {
      final id = racers[i];
      children.add(
        _buildToken(
          id: id,
          now: now,
          len: len,
          offset: offsets[id] ?? Offset.zero,
          groupScale: scales[id] ?? 1.0,
          phaseOffset: i * 0.7,
          group: groups[_posOf(id)]!,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final fullStage = SizedBox(
          width: MaBoardLayout.stageW,
          height: MaBoardLayout.stageH,
          child: Stack(clipBehavior: Clip.none, children: children),
        );
        return FittedBox(
          fit: BoxFit.contain,
          child: widget.arena
              ? SizedBox(
                  width: MaBoardLayout.stageW,
                  height: 450,
                  child: Stack(children: [
                    Positioned(top: -57, left: 0, child: fullStage),
                  ]),
                )
              : fullStage,
        );
      },
    );
  }

  Widget _buildToken({
    required String id,
    required int now,
    required int len,
    required Offset offset,
    required double groupScale,
    required double phaseOffset,
    required List<String> group,
  }) {
    final staticCenter = MaBoardLayout.stationCenter(_posOf(id), len);
    Offset center = staticCenter + offset;
    double scaleX = 1;
    double scaleY = 1;
    double rowY = staticCenter.dy;

    final move = _moves[id];
    final sample = move?.sample(now);
    if (sample != null) {
      final base = _fractionalCenter(sample.station, len);
      center = base + offset + Offset(0, -sample.arcHeight);
      scaleX = sample.scaleX;
      scaleY = sample.scaleY;
      rowY = base.dy;
    }

    final tokenSize =
        _kTokenBaseSize * MaBoardLayout.tokenScale(rowY) * groupScale;

    var glow = widget.glowIds.contains(id) ? 0.62 : 0.0;
    for (final burst in _abilityBursts) {
      if (!burst.isActive(now) || !burst.ids.contains(id)) continue;
      final t = burst.progress(now);
      final v = 0.55 + 0.45 * math.sin(math.pi * t);
      if (v > glow) glow = v;
    }

    double? tripBurst;
    for (final burst in _tripBursts) {
      if (burst.athlete != id || !burst.isActive(now)) continue;
      final t = burst.progress(now);
      if (tripBurst == null || t > tripBurst) tripBurst = t;
    }
    double? starBurst;
    for (final burst in _starBursts) {
      if (burst.athlete != id || !burst.isActive(now)) continue;
      final t = burst.progress(now);
      if (starBurst == null || t > starBurst) starBurst = t;
    }

    final tripPhase = (now / 2600) * 2 * math.pi + phaseOffset;
    final seat = widget.owners[id];

    return Positioned(
      left: center.dx - _kTokenBox / 2,
      top: center.dy - _kTokenBox / 2,
      width: _kTokenBox,
      height: _kTokenBox,
      child: _TokenView(
        key: ValueKey('ma-token-$id'),
        id: id,
        tokenSize: tokenSize,
        boxSize: _kTokenBox,
        scaleX: scaleX,
        scaleY: scaleY,
        current: widget.current == id,
        finished: widget.finished.contains(id),
        tripped: widget.tripped.contains(id),
        eliminated: widget.eliminated.contains(id),
        glow: glow,
        tripPhase: tripPhase,
        tripBurst: tripBurst,
        starBurst: starBurst,
        ownerColor: seat == null ? null : maSeatColor(seat),
        seatNumber: widget.showSeatNumbers && seat != null ? seat + 1 : null,
        onTap: group.length > 1 && widget.onInspectGroup != null
            ? () => widget.onInspectGroup!(List.unmodifiable(group))
            : widget.onInspect == null
                ? null
                : () => widget.onInspect!(id),
      ),
    );
  }
}

/// 单次跳跃动画：按站点离散点逐格推进，每跳 [hopMs] 毫秒。
class _MoveAnim {
  _MoveAnim({
    required this.athlete,
    required this.from,
    required this.to,
    required this.via,
    required this.startMs,
    required this.hopMs,
    required this.arc,
  });

  final String athlete;

  /// 本段动画起点的站点索引（可为小数：上一段动画进行到一半时改目标）。
  final double from;
  final int to;
  final List<int> via;
  final int startMs;
  final int hopMs;
  final double arc;

  late final List<double> _waypoints = _buildWaypoints();

  List<double> _buildWaypoints() {
    final pts = <double>[from];
    for (final stop in [...via, to]) {
      final start = pts.last;
      if (stop > start) {
        for (var next = start.floor() + 1; next <= stop; next++) {
          pts.add(next.toDouble());
        }
      } else if (stop < start) {
        for (var next = start.ceil() - 1; next >= stop; next--) {
          pts.add(next.toDouble());
        }
      }
    }
    if (pts.length == 1) pts.add(to.toDouble());
    return pts;
  }

  int get _hops => _waypoints.length - 1;
  int hopsUntil(int? station) {
    if (station == null) return 0;
    final i = _waypoints.indexOf(station.toDouble());
    return i < 0 ? 0 : i;
  }

  int get totalMs => _hops * hopMs;

  bool isActive(int nowMs) => nowMs - startMs < totalMs;

  _MoveSample? sample(int nowMs) {
    final t = nowMs - startMs;
    if (t < 0) {
      return _MoveSample(station: from, arcHeight: 0, scaleX: 1, scaleY: 1);
    }
    if (t >= totalMs) return null;
    final hop = t ~/ hopMs;
    final p = (t - hop * hopMs) / hopMs;
    final a = _waypoints[hop];
    final b = _waypoints[hop + 1];
    final station = a + (b - a) * p;
    final lift = math.sin(math.pi * p);
    return _MoveSample(
      station: station,
      arcHeight: arc * lift,
      scaleX: 1.08 - 0.14 * lift,
      scaleY: 0.90 + 0.18 * lift,
    );
  }
}

class _MoveSample {
  const _MoveSample({
    required this.station,
    required this.arcHeight,
    required this.scaleX,
    required this.scaleY,
  });

  final double station;
  final double arcHeight;
  final double scaleX;
  final double scaleY;
}

class _TimedBurst {
  const _TimedBurst({
    required this.athlete,
    required this.startMs,
    required this.durationMs,
  });

  final String athlete;
  final int startMs;
  final int durationMs;

  bool isActive(int nowMs) {
    final t = nowMs - startMs;
    return t >= 0 && t < durationMs;
  }

  double progress(int nowMs) =>
      ((nowMs - startMs) / durationMs).clamp(0.0, 1.0).toDouble();
}

class _AbilityBurst {
  const _AbilityBurst({
    required this.ids,
    required this.startMs,
    required this.durationMs,
  });

  final Set<String> ids;
  final int startMs;
  final int durationMs;

  bool isActive(int nowMs) {
    final t = nowMs - startMs;
    return t >= 0 && t < durationMs;
  }

  double progress(int nowMs) =>
      ((nowMs - startMs) / durationMs).clamp(0.0, 1.0).toDouble();
}

/// 赛道箭头牌：圆角木牌 + 粗奶油箭头 + 黄色数字胶囊；前进=青绿，后退=赤陶。
/// 绘制坐标系以牌面中心为原点，整体 48×48 槽位（与旧特殊格贴图占位一致）。
class MaBoardArrowSignPainter extends CustomPainter {
  const MaBoardArrowSignPainter({
    required this.forward,
    required this.steps,
  });

  final bool forward;
  final int steps;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    canvas.save();
    canvas.translate(size.width / 2, size.height * 22 / 48);
    canvas.scale(size.width / 48, size.height / 48);
    canvas.rotate((forward ? -4 : 4) * math.pi / 180);

    // 两根木柱先画，牌面压在上面。
    for (final x in const [-9.0, 5.4]) {
      final post = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, 8, 3.6, 11),
        const Radius.circular(1.3),
      );
      canvas.drawRRect(post, Paint()..color = _kArrowWood);
      canvas.drawRRect(
        post,
        Paint()
          ..color = Poster.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }

    // 牌面硬投影与牌面。
    final shadow = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-19, -11, 42, 28),
      const Radius.circular(7),
    );
    canvas.drawRRect(
      shadow,
      Paint()..color = Poster.ink.withValues(alpha: 0.32),
    );
    final faceRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-21, -14, 42, 28),
      const Radius.circular(7),
    );
    canvas.drawRRect(
      faceRect,
      Paint()..color = forward ? _kArrowForward : _kArrowBack,
    );
    canvas.drawRRect(
      faceRect,
      Paint()
        ..color = Poster.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-18, -11, 36, 22),
        const Radius.circular(4.5),
      ),
      Paint()
        ..color = Poster.cream.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );

    // 粗圆角箭头。
    final arrow = Path();
    if (forward) {
      arrow
        ..moveTo(-14, 0)
        ..lineTo(-4, 0)
        ..moveTo(-9, -5.5)
        ..lineTo(-3.4, 0)
        ..lineTo(-9, 5.5);
    } else {
      arrow
        ..moveTo(3, 0)
        ..lineTo(-7, 0)
        ..moveTo(-2.4, -5.5)
        ..lineTo(-8, 0)
        ..lineTo(-2.4, 5.5);
    }
    canvas.drawPath(
      arrow,
      Paint()
        ..color = Poster.cream
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // 黄色数字胶囊（+N / −N 的 N 由牌面方向表达正负）。
    final pill = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4, -7.5, 14, 15),
      const Radius.circular(5.2),
    );
    canvas.drawRRect(pill, Paint()..color = Poster.yellow);
    canvas.drawRRect(
      pill,
      Paint()
        ..color = Poster.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    final text = TextPainter(
      text: TextSpan(
        text: '+$steps',
        style: TextStyle(
          fontFamily: PosterText.dataFamily,
          fontSize: steps >= 10 ? 8.2 : 9.6,
          height: 1.0,
          fontWeight: FontWeight.w400,
          color: Poster.ink,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset(11 - text.width / 2, -text.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant MaBoardArrowSignPainter oldDelegate) =>
      oldDelegate.forward != forward || oldDelegate.steps != steps;
}

/// 单个棋子：真实 token 贴图 + 底座圆盘/硬投影 + 当前环 + 状态徽标 + 金星/光晕。
class _TokenView extends StatelessWidget {
  const _TokenView({
    super.key,
    required this.id,
    required this.tokenSize,
    required this.boxSize,
    required this.scaleX,
    required this.scaleY,
    required this.current,
    required this.finished,
    required this.tripped,
    required this.eliminated,
    required this.glow,
    required this.tripPhase,
    required this.tripBurst,
    required this.starBurst,
    required this.onTap,
    this.ownerColor,
    this.seatNumber,
  });

  final String id;

  /// 棋子视觉直径（约 30–40px，随行 tokenScale 与同站组缩放）。
  final double tokenSize;
  final double boxSize;
  final double scaleX;
  final double scaleY;
  final bool current;
  final bool finished;
  final bool tripped;
  final bool eliminated;

  /// 0..1 金色光晕强度（`glowIds` 持续或 `MaAbilityFx` 脉冲）。
  final double glow;

  /// 常驻绊倒金星的旋转相位。
  final double tripPhase;

  /// 绊倒爆发进度 0..1（null 表示无爆发）。
  final double? tripBurst;

  /// 星格上浮进度 0..1（null 表示无）。
  final double? starBurst;
  final VoidCallback? onTap;

  /// 所属玩家颜色。未分配座位的棋子使用奶油色底座。
  final Color? ownerColor;
  final int? seatNumber;

  @override
  Widget build(BuildContext context) {
    final starSize = math.max(10.5, tokenSize * 0.30);
    final ringSize = tokenSize + 7;

    Widget piece = SizedBox(
      width: tokenSize + 12,
      height: tokenSize + 12,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned(
            bottom: 0,
            child: Container(
              width: tokenSize * 0.62,
              height: tokenSize * 0.16,
              decoration: BoxDecoration(
                color: Poster.ink.withValues(alpha: 0.30),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          if (current)
            Container(
              key: ValueKey('ma-current-ring-$id'),
              width: ringSize,
              height: ringSize,
              decoration: BoxDecoration(
                color: Poster.yellow,
                shape: BoxShape.circle,
                border: Border.all(color: Poster.ink, width: 2.4),
                boxShadow: const [
                  BoxShadow(
                      color: Poster.ink, offset: Offset(2, 3), blurRadius: 0)
                ],
              ),
            ),
          Transform.translate(
            offset: Offset(0, tokenSize * 0.50),
            child: Container(
              key: ValueKey('ma-base-disc-$id'),
              width: tokenSize * 0.88,
              height: tokenSize * 0.29,
              decoration: BoxDecoration(
                color: ownerColor ?? Poster.cream,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Poster.ink, width: 1.5),
                boxShadow: const [
                  BoxShadow(
                      color: Poster.ink,
                      offset: Offset(1.5, 2.5),
                      blurRadius: 0)
                ],
              ),
            ),
          ),
          AthleteToken(id: id, size: tokenSize, dim: eliminated),
          if (seatNumber case final int number)
            Transform.translate(
              offset: Offset(0, tokenSize * 0.57),
              child: Text(
                '$number',
                key: ValueKey('ma-base-seat-$id'),
                style: PosterText.caption.copyWith(
                  fontSize: math.max(7, tokenSize * 0.23),
                  height: 1,
                  fontWeight: FontWeight.w900,
                  color: (ownerColor ?? Poster.cream).computeLuminance() > 0.36
                      ? Poster.ink
                      : Poster.cream,
                ),
              ),
            ),
          if (eliminated)
            IgnorePointer(
              child: Container(
                key: ValueKey('ma-eliminated-$id'),
                width: tokenSize * 0.72,
                height: tokenSize * 0.72,
                alignment: Alignment.center,
                child: Icon(Icons.close_rounded,
                    size: tokenSize * 0.9, color: Poster.red),
              ),
            ),
        ],
      ),
    );

    return SizedBox(
      width: boxSize,
      height: boxSize,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (glow > 0)
            IgnorePointer(
              child: Transform.scale(
                scale: 0.9 + 0.22 * glow,
                child: Container(
                  key: ValueKey('ma-glow-$id'),
                  width: tokenSize * 1.95,
                  height: tokenSize * 1.95,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFFFFE15A).withValues(alpha: 0.92 * glow),
                        Poster.yellow.withValues(alpha: 0.55 * glow),
                        Poster.orange.withValues(alpha: 0.22 * glow),
                        Poster.orange.withValues(alpha: 0),
                      ],
                      stops: const [0, 0.42, 0.75, 1],
                    ),
                  ),
                ),
              ),
            ),
          if (tripped) ..._tripStars(starSize),
          Semantics(
            button: onTap != null,
            label: '棋子 $id',
            child: GestureDetector(
              key: ValueKey('ma-token-hit-$id'),
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child:
                  Transform.scale(scaleX: scaleX, scaleY: scaleY, child: piece),
            ),
          ),
          if (finished)
            Positioned(
              right: (boxSize - tokenSize) / 2 - 5,
              top: (boxSize - tokenSize) / 2 - 5,
              child: IgnorePointer(
                child: Container(
                  key: ValueKey('ma-finished-$id'),
                  width: 17,
                  height: 17,
                  decoration: BoxDecoration(
                    color: Poster.yellow,
                    shape: BoxShape.circle,
                    border: Border.all(color: Poster.ink, width: 1.4),
                    boxShadow: const [
                      BoxShadow(
                          color: Poster.ink,
                          offset: Offset(1, 1.5),
                          blurRadius: 0)
                    ],
                  ),
                  child: const Icon(Icons.flag_rounded,
                      size: 10, color: Poster.ink),
                ),
              ),
            ),
          if (tripBurst != null) ..._tripBurstStars(tripBurst!, starSize),
          if (starBurst != null) ..._starBurstStars(starBurst!),
        ],
      ),
    );
  }

  Iterable<Widget> _tripStars(double starSize) sync* {
    final radius = tokenSize * 0.54 + 3;
    for (var i = 0; i < 4; i++) {
      final angle = tripPhase + i * math.pi / 2 + 0.4;
      yield Transform.translate(
        offset: Offset(math.cos(angle) * radius, math.sin(angle) * radius),
        child: IgnorePointer(
          child:
              _StarGlyph(key: ValueKey('ma-trip-star-$id-$i'), size: starSize),
        ),
      );
    }
  }

  Iterable<Widget> _tripBurstStars(double t, double starSize) sync* {
    final radius = tokenSize * 0.5 + 16 * t;
    for (var i = 0; i < 4; i++) {
      final angle = t * 4.2 + i * math.pi / 2;
      yield Transform.translate(
        offset: Offset(math.cos(angle) * radius, math.sin(angle) * radius) +
            Offset(0, -4 * t),
        child: IgnorePointer(
          child: Opacity(
            opacity: (1 - t * 0.85).clamp(0.0, 1.0).toDouble(),
            child: _StarGlyph(
              key: ValueKey('ma-trip-burst-$id-$i'),
              size: starSize * (1.15 - 0.25 * t),
            ),
          ),
        ),
      );
    }
  }

  Iterable<Widget> _starBurstStars(double t) sync* {
    for (var i = 0; i < 3; i++) {
      final dx = (i - 1) * 10.0;
      final dy = -tokenSize * 0.4 - 26 * t - i * 2.0;
      yield Transform.translate(
        offset: Offset(dx, dy),
        child: IgnorePointer(
          child: Opacity(
            opacity: (1 - t).clamp(0.0, 1.0).toDouble(),
            child: _StarGlyph(key: ValueKey('ma-star-burst-$id-$i'), size: 13),
          ),
        ),
      );
    }
  }
}

/// 墨边金心五角星（浅/深背景都可辨）。
class _StarGlyph extends StatelessWidget {
  const _StarGlyph({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size + 2,
      height: size + 2,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(Icons.star_rounded, size: size + 2, color: Poster.ink),
          Positioned(
            left: 1,
            top: 1,
            child: Icon(Icons.star_rounded, size: size, color: Poster.yellow),
          ),
        ],
      ),
    );
  }
}
