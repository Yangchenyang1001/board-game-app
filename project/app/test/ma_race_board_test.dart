// MA 棋盘组件测试：真实 token 资产、背景/特殊格映射、逐格移动、绊倒金星、
// 技能多棋子发光、同站堆叠、点击回调与 motionEnabled=false 直接落位。
import 'package:boardgame_app/ui/ma_board_layout.dart';
import 'package:boardgame_app/ui/ma_race_board.dart';
import 'package:boardgame_app/ui/ma_seat_colors.dart';
import 'package:boardgame_app/theme/poster_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:rules_core/rules_core.dart';

/// 用 375×812 的测试窗口获得 1:1 的舞台坐标。
Future<void> _setStage(WidgetTester tester) async {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

class _BoardHost extends StatefulWidget {
  const _BoardHost({required this.board, this.reduceMotion = false});

  final MaRaceBoard board;
  final bool reduceMotion;

  @override
  State<_BoardHost> createState() => _BoardHostState();
}

class _BoardHostState extends State<_BoardHost> {
  late MaRaceBoard _board = widget.board;

  void update(MaRaceBoard board) => setState(() => _board = board);

  @override
  Widget build(BuildContext context) {
    if (widget.reduceMotion) {
      return MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _board,
      );
    }
    return _board;
  }
}

Future<_BoardHostState> _pumpBoard(
  WidgetTester tester,
  MaRaceBoard board, {
  bool reduceMotion = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: _BoardHost(board: board, reduceMotion: reduceMotion),
      ),
    ),
  );
  await tester.pump();
  return tester.state<_BoardHostState>(find.byType(_BoardHost));
}

MaRaceBoard _board({
  String face = 'mild',
  int length = 30,
  List<SquareDef>? squares,
  required Map<String, int> positions,
  List<String> racers = const <String>[],
  String? current,
  Set<String> finished = const <String>{},
  Set<String> tripped = const <String>{},
  Set<String> eliminated = const <String>{},
  List<MaBoardFx> fxQueue = const <MaBoardFx>[],
  Set<String> glowIds = const <String>{},
  Map<String, int> owners = const <String, int>{},
  ValueChanged<String>? onInspect,
  VoidCallback? onMoveIdle,
  bool motionEnabled = true,
}) {
  return MaRaceBoard(
    face: face,
    length: length,
    squares: squares,
    positions: positions,
    racers: racers,
    current: current,
    finished: finished,
    tripped: tripped,
    eliminated: eliminated,
    fxQueue: fxQueue,
    glowIds: glowIds,
    owners: owners,
    onInspect: onInspect,
    onMoveIdle: onMoveIdle,
    motionEnabled: motionEnabled,
  );
}

List<SquareDef> _wildSquares() {
  return <SquareDef>[
    for (var i = 0; i <= 30; i++)
      SquareDef(
        i,
        i == 3
            ? SquareType.arrow
            : i == 6
                ? SquareType.trip
                : i == 9
                    ? SquareType.star
                    : i == 12
                        ? SquareType.mud
                        : i == 30
                            ? SquareType.finish
                            : SquareType.normal,
        i == 3 ? 2 : null,
      ),
  ];
}

Offset _tokenCenter(WidgetTester tester, String id) =>
    tester.getCenter(find.byKey(ValueKey('ma-token-$id')));

String _assetOf(Image image) => (image.image as AssetImage).assetName;

void main() {
  testWidgets('mild 终点木牌保持旧几何', (tester) async {
    await _setStage(tester);
    await _pumpBoard(
      tester,
      _board(
        face: 'mild',
        squares: _wildSquares(),
        positions: const <String, int>{'alchemist': 2, 'egg': 8},
        racers: const <String>['alchemist', 'egg'],
        current: 'alchemist',
      ),
    );
    await tester.pump();

    final bg = tester.widget<Image>(find.byKey(const ValueKey('ma-board-bg')));
    expect(_assetOf(bg), 'assets/art/backgrounds/ma_board_mild.png');
    final finishRect =
        tester.getRect(find.byKey(const ValueKey('ma-finish')));
    final finishCenter = MaBoardLayout.stationCenter(30, 30);
    expect(finishRect.width, closeTo(60, 0.01));
    expect(finishRect.height, closeTo(19, 0.01));
    expect(finishRect.center.dx, closeTo(finishCenter.dx + 2, 0.01));
    expect(finishRect.top, closeTo(finishCenter.dy - 38, 0.01));
  });

  testWidgets('渲染背景、真实 token 贴图、特殊格贴图与站点编号', (tester) async {
    await _setStage(tester);

    // token 资产必须真实存在（背景/特殊格贴图缺失由 errorBuilder 容忍）。
    final alchemistBytes =
        await rootBundle.load('assets/art/athletes/token_alchemist.png');
    expect(alchemistBytes.lengthInBytes, greaterThan(0));
    final eggBytes = await rootBundle.load('assets/art/athletes/token_egg.png');
    expect(eggBytes.lengthInBytes, greaterThan(0));

    await _pumpBoard(
      tester,
      _board(
        face: 'wild',
        squares: _wildSquares(),
        positions: const <String, int>{'alchemist': 2, 'egg': 8},
        racers: const <String>['alchemist', 'egg'],
        current: 'alchemist',
      ),
    );
    await tester.pump();

    final bg = tester.widget<Image>(find.byKey(const ValueKey('ma-board-bg')));
    expect(_assetOf(bg), 'assets/art/backgrounds/ma_board_wild.png');

    // wild 终点木牌对齐 p5 荒野战门：44×20 的木牌缩放 1.06 后贴在格纹带上方。
    // 木牌带 1.2° 倾斜，getRect 会返回旋转后的非 AABB 宽高，所以这里校验未旋转的尺寸与中心。
    final finishFinder = find.byKey(const ValueKey('ma-finish'));
    final finishSize = tester.getSize(finishFinder);
    final finishNowCenter = tester.getCenter(finishFinder);
    final finishCenter = MaBoardLayout.stationCenter(30, 30);
    final finishScale = MaBoardLayout.tokenScale(finishCenter.dy);
    expect(finishSize.width, closeTo(44 * finishScale, 0.01));
    expect(finishSize.height, closeTo(20 * finishScale, 0.01));
    expect(finishNowCenter.dx, closeTo(finishCenter.dx, 0.01));
    expect(finishNowCenter.dy,
        closeTo(finishCenter.dy - 55 * finishScale, 0.01));

    Image? alchemistImage;
    for (final widget in tester.widgetList<Image>(find.byType(Image))) {
      if (widget.image is AssetImage &&
          (widget.image as AssetImage).assetName ==
              'assets/art/athletes/token_alchemist.png') {
        alchemistImage = widget;
      }
    }
    expect(alchemistImage, isNotNull, reason: '真实 token_alchemist.png 应被引用');
    expect(alchemistImage!.errorBuilder, isNotNull);
    expect(find.text('终点'), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-finish')), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('29'), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-station-30')), findsNothing);

    // 箭头格改成动态圆角路牌；其余特殊格继续使用固定贴图。
    final signPaint = tester.widget<CustomPaint>(
        find.byKey(const ValueKey('ma-special-3')));
    expect(signPaint.painter, isA<MaBoardArrowSignPainter>());
    final sign = signPaint.painter! as MaBoardArrowSignPainter;
    expect(sign.forward, isTrue);
    expect(sign.steps, 2);
    expect(find.text('+2'), findsNothing,
        reason: '数字由 painter 绘制，不新增可重复文本节点');

    final specials = <int, String>{
      6: 'assets/art/ma/special_trip.png',
      9: 'assets/art/ma/special_star.png',
      12: 'assets/art/ma/special_mud.png',
    };
    for (final entry in specials.entries) {
      final image =
          tester.widget<Image>(find.byKey(ValueKey('ma-special-${entry.key}')));
      expect(_assetOf(image), entry.value);
    }
    // normal/finish 不叠加特殊格贴图。
    expect(find.byKey(const ValueKey('ma-special-0')), findsNothing);
    expect(find.byKey(const ValueKey('ma-special-30')), findsNothing);

    expect(find.byKey(const ValueKey('ma-current-ring-alchemist')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('ma-current-ring-egg')), findsNothing);

    // 测试结束前不改状态；下面只验证 mild 的旧几何不受 wild 改动影响。

    // 状态徽标。
    final state = tester.state<_BoardHostState>(find.byType(_BoardHost));
    state.update(
      _board(
        face: 'wild',
        squares: _wildSquares(),
        positions: const <String, int>{'alchemist': 2, 'egg': 8},
        racers: const <String>['alchemist', 'egg'],
        current: 'alchemist',
        finished: const <String>{'egg'},
        eliminated: const <String>{'alchemist'},
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-finished-egg')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('ma-eliminated-alchemist')), findsOneWidget);
  });

  testWidgets('逐格移动：中间位置在起终点之间且弧线抬起，结束后落在最终站点', (tester) async {
    await _setStage(tester);
    final state = await _pumpBoard(
      tester,
      _board(
        positions: const <String, int>{'alchemist': 2},
        racers: const <String>['alchemist'],
      ),
    );

    final start = _tokenCenter(tester, 'alchemist');
    final startStation = MaBoardLayout.stationCenter(2, 30);
    expect(start.dx, closeTo(startStation.dx, 0.6));
    expect(start.dy, closeTo(startStation.dy, 0.6));

    state.update(
      _board(
        positions: const <String, int>{'alchemist': 5},
        racers: const <String>['alchemist'],
        fxQueue: const <MaBoardFx>[MaMoveFx('alchemist', 2, 5, 1)],
      ),
    );
    await tester.pump(); // 消费 fx，动效在本帧开始
    final atStart = _tokenCenter(tester, 'alchemist');
    expect(atStart.dx, closeTo(startStation.dx, 0.6));
    expect(atStart.dy, closeTo(startStation.dy, 0.6));

    // 2→5 共 3 跳 × 280ms；420ms 时在第 2 跳（3→4）中点，站点 3.5。
    await tester.pump(const Duration(milliseconds: 420));
    final mid = _tokenCenter(tester, 'alchemist');
    final endStation = MaBoardLayout.stationCenter(5, 30);
    expect(mid.dx, greaterThan(startStation.dx));
    expect(mid.dx, lessThan(endStation.dx));
    expect(mid.dy, lessThan(startStation.dy - 10), reason: '跳跃弧高应在 16-22px 量级');

    await tester.pump(const Duration(milliseconds: 500));
    final settled = _tokenCenter(tester, 'alchemist');
    expect(settled.dx, closeTo(endStation.dx, 0.6));
    expect(settled.dy, closeTo(endStation.dy, 0.6));
    await tester.pumpAndSettle();
  });

  testWidgets('onMoveIdle：冲线多格位移全部落定才通知一次，期间重建不提前触发',
      (tester) async {
    await _setStage(tester);
    var idle = 0;
    void onIdle() => idle++;

    final state = await _pumpBoard(
      tester,
      _board(
        positions: const <String, int>{'alchemist': 27},
        racers: const <String>['alchemist'],
        onMoveIdle: onIdle,
      ),
    );
    expect(idle, 0);

    state.update(_board(
      positions: const <String, int>{'alchemist': 30},
      racers: const <String>['alchemist'],
      fxQueue: const <MaBoardFx>[MaMoveFx('alchemist', 27, 30, 1)],
      onMoveIdle: onIdle,
    ));
    await tester.pump(); // 消费 fx，3 跳共 840ms 开始
    expect(idle, 0);

    // 动画中途无新 fx 的重建不应误报空闲。
    await tester.pump(const Duration(milliseconds: 300));
    state.update(_board(
      positions: const <String, int>{'alchemist': 30},
      racers: const <String>['alchemist'],
      onMoveIdle: onIdle,
    ));
    await tester.pump();
    expect(idle, 0, reason: '仍有位移动画时不能通知空闲');

    await tester.pump(const Duration(milliseconds: 560)); // 总计 860ms > 840ms
    await tester.pump();
    expect(idle, 1, reason: '最后一跳落定后通知一次');
    await tester.pumpAndSettle();
    expect(idle, 1, reason: '同一段空闲不重复通知');
  });

  testWidgets('onMoveIdle：motionEnabled=false 无过渡时下一帧通知',
      (tester) async {
    await _setStage(tester);
    var idle = 0;
    void onIdle() => idle++;

    final state = await _pumpBoard(
      tester,
      _board(
        positions: const <String, int>{'alchemist': 27},
        racers: const <String>['alchemist'],
        motionEnabled: false,
        onMoveIdle: onIdle,
      ),
    );
    expect(idle, 0);

    state.update(_board(
      positions: const <String, int>{'alchemist': 30},
      racers: const <String>['alchemist'],
      fxQueue: const <MaBoardFx>[MaMoveFx('alchemist', 27, 30, 1)],
      motionEnabled: false,
      onMoveIdle: onIdle,
    ));
    await tester.pump();
    await tester.pump();
    expect(idle, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('连续 MaMoveFx 以最新目标为准，从当前位置续跳不瞬移', (tester) async {
    await _setStage(tester);
    final state = await _pumpBoard(
      tester,
      _board(
        positions: const <String, int>{'alchemist': 2},
        racers: const <String>['alchemist'],
      ),
    );

    state.update(
      _board(
        positions: const <String, int>{'alchemist': 8},
        racers: const <String>['alchemist'],
        fxQueue: const <MaBoardFx>[MaMoveFx('alchemist', 2, 8, 1)],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420)); // 站点 3.5
    final before = _tokenCenter(tester, 'alchemist');
    expect(before.dx, closeTo(187, 0.8));

    // 改目标为 1：应从 3.5 反向续跳，而不是回到 2 或直接瞬移到 1。
    state.update(
      _board(
        positions: const <String, int>{'alchemist': 1},
        racers: const <String>['alchemist'],
        fxQueue: const <MaBoardFx>[
          MaMoveFx('alchemist', 2, 8, 1),
          MaMoveFx('alchemist', 2, 1, 2),
        ],
      ),
    );
    await tester.pump();
    final retarget = _tokenCenter(tester, 'alchemist');
    // 站点位置不瞬移；新起跳时弧高归零，所以只比较 x 与所在行。
    expect((retarget.dx - before.dx).abs(), lessThan(1.0));
    expect(retarget.dy, closeTo(MaBoardLayout.stationCenter(3, 30).dy, 0.6));

    await tester.pump(const Duration(milliseconds: 140)); // 3.5 → 3 的半程 = 3.25
    final after = _tokenCenter(tester, 'alchemist');
    final x3 = MaBoardLayout.stationCenter(3, 30).dx;
    final x2 = MaBoardLayout.stationCenter(2, 30).dx;
    expect(after.dx, greaterThan(x2));
    expect(after.dx, lessThan(before.dx));
    expect(after.dx, closeTo((x3 + before.dx) / 2, 0.8));

    await tester.pumpAndSettle();
    final endStation = MaBoardLayout.stationCenter(1, 30);
    final settled = _tokenCenter(tester, 'alchemist');
    expect(settled.dx, closeTo(endStation.dx, 0.6));
    expect(settled.dy, closeTo(endStation.dy, 0.6));
  });

  testWidgets('绊倒显示 4 颗金星：1.2s 爆发后保留常驻星标，Ticker 会停止', (tester) async {
    await _setStage(tester);
    final state = await _pumpBoard(
      tester,
      _board(
        face: 'wild',
        positions: const <String, int>{'alchemist': 4},
        racers: const <String>['alchemist'],
      ),
    );
    expect(
        find.byKey(const ValueKey('ma-trip-star-alchemist-0')), findsNothing);

    state.update(
      _board(
        face: 'wild',
        positions: const <String, int>{'alchemist': 4},
        racers: const <String>['alchemist'],
        tripped: const <String>{'alchemist'},
        fxQueue: const <MaBoardFx>[MaTripFx('alchemist', 1)],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(ValueKey('ma-trip-star-alchemist-$i')), findsOneWidget);
      expect(
          find.byKey(ValueKey('ma-trip-burst-alchemist-$i')), findsOneWidget);
    }

    await tester.pump(const Duration(milliseconds: 1000));
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(ValueKey('ma-trip-star-alchemist-$i')), findsOneWidget);
      expect(find.byKey(ValueKey('ma-trip-burst-alchemist-$i')), findsNothing);
    }
    await tester.pumpAndSettle();

    // 不再 tripped 后常驻星标消失。
    state.update(
      _board(
        face: 'wild',
        positions: const <String, int>{'alchemist': 4},
        racers: const <String>['alchemist'],
      ),
    );
    await tester.pump();
    expect(
        find.byKey(const ValueKey('ma-trip-star-alchemist-0')), findsNothing);
  });

  testWidgets('MaAbilityFx 多个 id 同时发光；空集合全体发光；glowIds 持续发光', (tester) async {
    await _setStage(tester);
    final state = await _pumpBoard(
      tester,
      _board(
        positions: const <String, int>{'alchemist': 2, 'egg': 5, 'genius': 8},
        racers: const <String>['alchemist', 'egg', 'genius'],
      ),
    );
    expect(find.byKey(const ValueKey('ma-glow-alchemist')), findsNothing);

    state.update(
      _board(
        positions: const <String, int>{'alchemist': 2, 'egg': 5, 'genius': 8},
        racers: const <String>['alchemist', 'egg', 'genius'],
        fxQueue: const <MaBoardFx>[
          MaAbilityFx(<String>{'alchemist', 'egg'}, 1)
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('ma-glow-alchemist')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-glow-egg')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-glow-genius')), findsNothing);

    final glow = tester
        .widget<Container>(find.byKey(const ValueKey('ma-glow-alchemist')));
    final glowDeco = glow.decoration! as BoxDecoration;
    expect(glowDeco.shape, BoxShape.circle);
    final gradient = glowDeco.gradient! as RadialGradient;
    expect(gradient.colors.first.a, greaterThan(0.5));

    await tester.pump(const Duration(milliseconds: 900)); // 总计 1200ms，脉冲结束
    expect(find.byKey(const ValueKey('ma-glow-alchemist')), findsNothing);
    expect(find.byKey(const ValueKey('ma-glow-egg')), findsNothing);

    // 空 ids → 全体在场棋子同时发光。
    state.update(
      _board(
        positions: const <String, int>{'alchemist': 2, 'egg': 5, 'genius': 8},
        racers: const <String>['alchemist', 'egg', 'genius'],
        fxQueue: const <MaBoardFx>[MaAbilityFx(<String>{}, 2)],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    for (final id in const <String>['alchemist', 'egg', 'genius']) {
      expect(find.byKey(ValueKey('ma-glow-$id')), findsOneWidget,
          reason: '空集合应点亮 $id');
    }
    await tester.pump(const Duration(milliseconds: 1200));
    for (final id in const <String>['alchemist', 'egg', 'genius']) {
      expect(find.byKey(ValueKey('ma-glow-$id')), findsNothing);
    }

    // glowIds 持续发光不依赖动画事件。
    state.update(
      _board(
        positions: const <String, int>{'alchemist': 2, 'egg': 5, 'genius': 8},
        racers: const <String>['alchemist', 'egg', 'genius'],
        fxQueue: const <MaBoardFx>[MaAbilityFx(<String>{}, 2)],
        glowIds: const <String>{'genius'},
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-glow-genius')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-glow-alchemist')), findsNothing);
    await tester.pumpAndSettle();

    // 交集：ids 里不在场的被忽略；交集为空时退化为全体（与空集合一致）。
    state.update(
      _board(
        positions: const <String, int>{'alchemist': 2, 'egg': 5, 'genius': 8},
        racers: const <String>['alchemist', 'egg', 'genius'],
        fxQueue: const <MaBoardFx>[
          MaAbilityFx(<String>{}, 2),
          MaAbilityFx(<String>{'not-present'}, 3),
        ],
      ),
    );
    await tester.pump();
    for (final id in const <String>['alchemist', 'egg', 'genius']) {
      expect(find.byKey(ValueKey('ma-glow-$id')), findsOneWidget);
    }
    await tester.pumpAndSettle();
  });

  testWidgets('同站多棋子偏移堆叠，不互相完全盖住', (tester) async {
    await _setStage(tester);
    await _pumpBoard(
      tester,
      _board(
        positions: const <String, int>{'alchemist': 4, 'egg': 4, 'genius': 4},
        racers: const <String>['alchemist', 'egg', 'genius'],
        current: 'alchemist',
      ),
    );

    final centers = <Offset>[
      for (final id in const <String>['alchemist', 'egg', 'genius'])
        _tokenCenter(tester, id),
    ];
    final station = MaBoardLayout.stationCenter(4, 30);
    for (var i = 0; i < centers.length; i++) {
      expect((centers[i] - station).distance, lessThan(14),
          reason: '第 $i 枚仍应贴近站点');
      for (var j = i + 1; j < centers.length; j++) {
        expect((centers[i] - centers[j]).distance, greaterThan(8),
            reason: '第 $i/$j 枚不应完全重叠');
      }
    }
  });

  testWidgets('点击棋子触发 onInspect(athleteId)', (tester) async {
    await _setStage(tester);
    final inspected = <String>[];
    await _pumpBoard(
      tester,
      _board(
        positions: const <String, int>{'alchemist': 2, 'egg': 5},
        racers: const <String>['alchemist', 'egg'],
        onInspect: inspected.add,
      ),
    );

    await tester.tap(find.byKey(const ValueKey('ma-token-egg')));
    await tester.pump();
    expect(inspected, const <String>['egg']);

    await tester.tap(find.byKey(const ValueKey('ma-token-alchemist')));
    await tester.pump();
    expect(inspected, const <String>['egg', 'alchemist']);
  });

  testWidgets('motionEnabled=false 时直接落位、不播放过渡', (tester) async {
    await _setStage(tester);
    final state = await _pumpBoard(
      tester,
      _board(
        positions: const <String, int>{'alchemist': 2},
        racers: const <String>['alchemist'],
        motionEnabled: false,
      ),
    );

    state.update(
      _board(
        positions: const <String, int>{'alchemist': 5},
        racers: const <String>['alchemist'],
        fxQueue: const <MaBoardFx>[
          MaMoveFx('alchemist', 2, 5, 1),
          MaTripFx('alchemist', 2),
          MaStarFx('alchemist', 3),
          MaAbilityFx(<String>{'alchemist'}, 4),
        ],
        motionEnabled: false,
      ),
    );
    await tester.pump();

    final center = _tokenCenter(tester, 'alchemist');
    final end = MaBoardLayout.stationCenter(5, 30);
    expect(center.dx, closeTo(end.dx, 0.6));
    expect(center.dy, closeTo(end.dy, 0.6));
    expect(
        find.byKey(const ValueKey('ma-trip-burst-alchemist-0')), findsNothing);
    expect(
        find.byKey(const ValueKey('ma-star-burst-alchemist-0')), findsNothing);
    expect(find.byKey(const ValueKey('ma-glow-alchemist')), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('系统 disableAnimations 时同样直接落位', (tester) async {
    await _setStage(tester);
    final state = await _pumpBoard(
      tester,
      _board(
        positions: const <String, int>{'alchemist': 2},
        racers: const <String>['alchemist'],
      ),
      reduceMotion: true,
    );

    state.update(
      _board(
        positions: const <String, int>{'alchemist': 5},
        racers: const <String>['alchemist'],
        fxQueue: const <MaBoardFx>[MaMoveFx('alchemist', 2, 5, 1)],
      ),
    );
    await tester.pump();

    final center = _tokenCenter(tester, 'alchemist');
    final end = MaBoardLayout.stationCenter(5, 30);
    expect(center.dx, closeTo(end.dx, 0.6));
    expect(center.dy, closeTo(end.dy, 0.6));
    await tester.pumpAndSettle();
  });

  test('maSeatColor：座位 0..5 六色互不相同且超出循环', () {
    expect(maSeatColor(0), Poster.blue);
    expect(maSeatColor(1), Poster.red);
    expect(maSeatColor(2), const Color(0xFF2E8B57));
    expect(maSeatColor(3), const Color(0xFF7A3EB1));
    expect(maSeatColor(4), const Color(0xFFE07B1A));
    expect(maSeatColor(5), const Color(0xFFD81B7A));
    expect({for (var i = 0; i < 6; i++) maSeatColor(i)}.length, 6);
    expect(maSeatColor(6), Poster.blue);
    expect(maSeatColor(9), const Color(0xFF7A3EB1));
  });

  testWidgets('玩家归属吊牌：上方座位色圆角小牌、底座奶油色、当前黄环保留、无 owners/部分 owners 兼容、点击热区不变',
      (tester) async {
    await _setStage(tester);
    final inspected = <String>[];
    final state = await _pumpBoard(
      tester,
      _board(
        positions: const <String, int>{'alchemist': 2, 'egg': 8},
        racers: const <String>['alchemist', 'egg'],
        current: 'alchemist',
        owners: const <String, int>{'alchemist': 0, 'egg': 1},
        onInspect: inspected.add,
      ),
    );
    await tester.pump();

    for (final entry in const <String, int>{'alchemist': 0, 'egg': 1}.entries) {
      final id = entry.key;
      final seat = entry.value;
      final arrowFinder = find.byKey(ValueKey('ma-owner-arrow-$id'));
      expect(arrowFinder, findsOneWidget);
      final arrow = tester.widget<CustomPaint>(arrowFinder);
      expect(arrow.painter, isA<MaOwnerArrowPainter>());
      expect((arrow.painter! as MaOwnerArrowPainter).color, maSeatColor(seat),
          reason: '$id 归属牌应为玩家色');
      expect(find.byKey(ValueKey('ma-owner-ring-$id')), findsNothing);
      final base = tester.widget<Container>(
          find.byKey(ValueKey('ma-base-disc-$id')));
      expect((base.decoration! as BoxDecoration).color, Poster.cream,
          reason: '$id 底座不再用玩家色');
      final hitRect =
          tester.getRect(find.byKey(ValueKey('ma-token-hit-$id')));
      final arrowRect = tester.getRect(arrowFinder);
      expect(arrowRect.center.dx, closeTo(hitRect.center.dx, 0.5));
      expect(arrowRect.bottom, lessThanOrEqualTo(hitRect.top - 0.5),
          reason: '$id 归属牌应在棋子上方，不圈住角色');
    }

    // 当前回合黄环保留；黄环与棋子同心。
    final currentRect =
        tester.getRect(find.byKey(const ValueKey('ma-current-ring-alchemist')));
    final hitRect = tester
        .getRect(find.byKey(const ValueKey('ma-token-hit-alchemist')));
    expect((currentRect.center - hitRect.center).distance, lessThan(0.5));
    final currentDeco = tester
        .widget<Container>(
            find.byKey(const ValueKey('ma-current-ring-alchemist')))
        .decoration! as BoxDecoration;
    expect(currentDeco.color, Poster.yellow);
    final arrowRect = tester
        .getRect(find.byKey(const ValueKey('ma-owner-arrow-alchemist')));
    expect(arrowRect.bottom, lessThanOrEqualTo(currentRect.top - 1.0));

    await tester.tap(find.byKey(const ValueKey('ma-token-hit-alchemist')));
    await tester.pump();
    expect(inspected, const <String>['alchemist']);

    // 无 owners：不渲染玩家色箭头，底座默认米色，点击热区不变。
    state.update(
      _board(
        positions: const <String, int>{'alchemist': 2, 'egg': 8},
        racers: const <String>['alchemist', 'egg'],
        current: 'alchemist',
        onInspect: inspected.add,
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-owner-arrow-alchemist')), findsNothing);
    expect(find.byKey(const ValueKey('ma-owner-arrow-egg')), findsNothing);
    final base = tester.widget<Container>(
        find.byKey(const ValueKey('ma-base-disc-alchemist')));
    expect((base.decoration! as BoxDecoration).color, Poster.cream);
    expect(
        tester.getRect(find.byKey(const ValueKey('ma-token-hit-alchemist'))),
        hitRect);
    await tester.tap(find.byKey(const ValueKey('ma-token-hit-alchemist')));
    await tester.pump();
    expect(inspected, const <String>['alchemist', 'alchemist']);

    // 仅部分棋子有 owner：只给有 owner 的棋子画箭头。
    state.update(
      _board(
        positions: const <String, int>{'alchemist': 2, 'egg': 8},
        racers: const <String>['alchemist', 'egg'],
        current: 'alchemist',
        owners: const <String, int>{'egg': 3},
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-owner-arrow-alchemist')), findsNothing);
    expect(find.byKey(const ValueKey('ma-owner-arrow-egg')), findsOneWidget);
    final eggArrow = tester.widget<CustomPaint>(
        find.byKey(const ValueKey('ma-owner-arrow-egg')));
    expect((eggArrow.painter! as MaOwnerArrowPainter).color, maSeatColor(3));
  });

  testWidgets('箭头路牌按 SquareDef.param 区分前进与后退', (tester) async {
    await _setStage(tester);
    final squares = <SquareDef>[
      for (var i = 0; i <= 10; i++)
        SquareDef(
          i,
          i == 3
              ? SquareType.arrow
              : i == 7
                  ? SquareType.arrow
                  : i == 10
                      ? SquareType.finish
                      : SquareType.normal,
          i == 3 ? -3 : (i == 7 ? 2 : null),
        ),
    ];
    await _pumpBoard(
      tester,
      _board(
        face: 'wild',
        length: 10,
        squares: squares,
        positions: const <String, int>{'alchemist': 0},
        racers: const <String>['alchemist'],
      ),
    );
    await tester.pump();

    final back = tester
        .widget<CustomPaint>(find.byKey(const ValueKey('ma-special-3')))
        .painter! as MaBoardArrowSignPainter;
    expect(back.forward, isFalse);
    expect(back.steps, 3);
    final forward = tester
        .widget<CustomPaint>(find.byKey(const ValueKey('ma-special-7')))
        .painter! as MaBoardArrowSignPainter;
    expect(forward.forward, isTrue);
    expect(forward.steps, 2);
    expect(find.byKey(const ValueKey('ma-station-3')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-station-7')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('同格 3–6 枚棋子：每枚偏移互不重叠、归属牌齐全且无布局异常', (tester) async {
    await _setStage(tester);
    const ids = ['alchemist', 'egg', 'legs', 'coach', 'gunk', 'hare'];
    for (final n in [3, 4, 5, 6]) {
      final active = ids.take(n).toList();
      await tester.pumpWidget(const SizedBox());
      await _pumpBoard(
        tester,
        _board(
          positions: {for (final id in active) id: 4},
          racers: active,
          owners: {for (var i = 0; i < n; i++) active[i]: i},
          current: active.first,
        ),
      );
      await tester.pump();
      final centers = [
        for (final id in active)
          tester.getCenter(find.byKey(ValueKey('ma-token-$id')))
      ];
      for (var i = 0; i < n; i++) {
        expect(find.byKey(ValueKey('ma-token-hit-${active[i]}')), findsOneWidget,
            reason: '$n 枚：${active[i]} 热区存在');
        expect(find.byKey(ValueKey('ma-owner-arrow-${active[i]}')), findsOneWidget,
            reason: '$n 枚：${active[i]} 归属牌存在');
        for (var j = i + 1; j < n; j++) {
          expect(
            (centers[i] - centers[j]).distance,
            greaterThan(1.0),
            reason: '$n 枚：${active[i]} 与 ${active[j]} 中心不应重合',
          );
        }
      }
      expect(tester.takeException(), isNull, reason: '$n 枚同格无溢出');
    }
    await tester.pumpWidget(const SizedBox());
  });
}
