// MA 竞速页 UI 组件测试：不依赖真实对局引擎会话。
// 覆盖：顶部半透明紧凑且不遮赛道（375×812 / 360×800）、底部积分板常驻 + 玩家色块/我、
// 对手回合无掷骰按钮但显示骰子、点击棋子底部技能面板（非模态/关闭/再点棋子/可选项按钮）、
// 待决优先级、顶部只显示最新一条事件、技能面板在两种屏宽下不溢出。
import 'package:boardgame_app/state/app_store.dart';
import 'package:boardgame_app/ui/athlete_icons.dart';
import 'package:boardgame_app/ui/ma_race_board.dart';
import 'package:boardgame_app/ui/ma_race_overlay.dart';
import 'package:boardgame_app/ui/ma_seat_colors.dart';
import 'package:boardgame_app/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _players = <Map<String, Object?>>[
  {'seat': 0, 'nickname': '我'},
  {'seat': 1, 'nickname': '对手B'},
];

const _scores = <String, Object?>{
  'gold': {'0': 2, '1': 1},
  'silver': {'0': 0, '1': 3},
  'bronze': {'0': 1, '1': 0},
};

Future<AppStore> _store() async {
  SharedPreferences.setMockInitialValues({});
  rootBundle.clear();
  final store = await AppStore.create();
  store.muted = true;
  store.sfx.muted = true;
  return store;
}

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Widget _app(Widget child) {
  return MaterialApp(
    home: Builder(
      builder: (ctx) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(disableAnimations: true),
        child: Scaffold(body: child),
      ),
    ),
  );
}

Widget _rollButton({VoidCallback? onTap}) {
  return SizedBox(
    height: 36,
    child: OutlinedButton(
      key: const ValueKey('test-roll'),
      onPressed: onTap ?? () {},
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(80, 36),
        padding: EdgeInsets.zero,
      ),
      child: const Text('点我掷骰'),
    ),
  );
}

Widget _stage({
  List<MaRaceEvent> events = const [],
  bool myTurn = true,
  int? diceValue,
  int diceTick = 0,
  String? diceLabel,
  Widget? rollAction,
  Widget? pendingAction,
  Widget? inspectAction,
}) {
  return MaRaceStage(
    board: const MaRaceBoard(
      positions: {'egg': 0, 'twin': 24},
      racers: ['egg', 'twin'],
      current: 'egg',
      motionEnabled: false,
    ),
    topHud: MaRaceTopHud(
      onBack: () {},
      onRules: () {},
      onSettings: () {},
      events: events,
      statusText: myTurn ? '轮到你' : '等待 对手B 行动',
    ),
    bottomHud: MaRaceBottomHud(
      players: _players,
      scores: _scores,
      diceValue: diceValue,
      diceTick: diceTick,
      diceLabel: diceLabel,
      myTurn: myTurn,
      mySeat: 0,
      pendingAction: pendingAction,
      rollAction: rollAction,
      inspectAction: inspectAction,
      waitingText: '等待 对手B 行动…',
    ),
  );
}

/// 页面点击棋子 → 底部技能面板的接线（与 ma_pages 的 toggle/close 语义一致）。
class _RaceHarness extends StatefulWidget {
  const _RaceHarness({required this.store, this.pending = false, this.onSelected});

  final AppStore store;
  final bool pending;
  final VoidCallback? onSelected;

  @override
  State<_RaceHarness> createState() => _RaceHarnessState();
}

class _RaceHarnessState extends State<_RaceHarness> {
  String? _inspectId;

  void _toggle(String id) =>
      setState(() => _inspectId = _inspectId == id ? null : id);
  void _close() => setState(() => _inspectId = null);

  @override
  Widget build(BuildContext context) {
    final id = _inspectId;
    final canSelect = widget.pending && id == 'egg';
    return MaRaceStage(
      board: MaRaceBoard(
        positions: const {'egg': 0, 'twin': 24},
        racers: const ['egg', 'twin'],
        current: 'egg',
        motionEnabled: false,
        onInspect: _toggle,
      ),
      topHud: MaRaceTopHud(
        onRules: () {},
        onSettings: () {},
        events: const [MaRaceEvent('最新事件', Icons.bolt_outlined)],
        statusText: '轮到你',
      ),
      bottomHud: MaRaceBottomHud(
        players: _players,
        scores: _scores,
        myTurn: true,
        mySeat: 0,
        rollAction: _rollButton(),
        inspectAction: id == null
            ? null
            : AthleteSkillPanel(
                store: widget.store,
                id: id,
                showName: false,
                selected: canSelect,
                actionLabel: '选择',
                onClose: _close,
                onAction: canSelect
                    ? () {
                        _close();
                        widget.onSelected?.call();
                      }
                    : null,
              ),
        waitingText: '等待 对手B 行动…',
      ),
    );
  }
}

Finder _token(String id) => find.byKey(ValueKey('ma-token-hit-$id'));

void main() {
  testWidgets('顶部半透明紧凑且不遮赛道（375×812 与 360×800）', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    for (final size in const [Size(375, 812), Size(360, 800)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(_app(_stage(
        events: const [
          MaRaceEvent('最新事件', Icons.bolt_outlined),
          MaRaceEvent('较早事件', Icons.casino_outlined),
        ],
        rollAction: _rollButton(),
      )));
      await tester.pump();

      // 顶部不要整块标题卡片：只保留三个浮动按钮 + 半透明提示条。
      expect(find.byKey(const ValueKey('ma-race-title-bar')), findsNothing);
      expect(find.byKey(const ValueKey('ma-race-back')), findsOneWidget);
      expect(find.byKey(const ValueKey('ma-race-rules')), findsOneWidget);
      expect(find.byKey(const ValueKey('ma-race-settings')), findsOneWidget);
      final eventBar = tester.widget<Container>(
        find.byKey(const ValueKey('ma-race-event-bar')),
      );
      final eventDeco = eventBar.decoration! as BoxDecoration;
      expect(eventDeco.color!.a, lessThanOrEqualTo(0.65),
          reason: '$size 提示条应足够透明');
      expect(find.text('积分'), findsNothing, reason: '$size 不应有积分按钮');

      final topRect = tester.getRect(find.byType(MaRaceTopHud));
      expect(topRect.bottom, lessThanOrEqualTo(100),
          reason: '$size 顶部总占用应 ≤100');
      final bottomRect = tester.getRect(find.byType(MaRaceBottomHud));
      expect(bottomRect.top, greaterThanOrEqualTo(505),
          reason: '$size 底部 HUD 上沿应 ≥505');

      // 四行站点（0-7 / 8-15 / 16-23 / 24-30）都应在两条 HUD 之间。
      for (final station in const [0, 8, 16, 24]) {
        final rect =
            tester.getRect(find.byKey(ValueKey('ma-station-$station')));
        expect(rect.top, greaterThanOrEqualTo(topRect.bottom),
            reason: '$size 站 $station 被顶部提示遮挡');
        expect(rect.bottom, lessThanOrEqualTo(bottomRect.top),
            reason: '$size 站 $station 被底部 HUD 遮挡');
      }
      final egg = tester.getRect(find.byKey(const ValueKey('ma-token-egg')));
      final twin = tester.getRect(find.byKey(const ValueKey('ma-token-twin')));
      expect(egg.top, greaterThan(topRect.bottom),
          reason: '$size 第一行棋子应完全露出');
      expect(twin.bottom, lessThan(bottomRect.top),
          reason: '$size 最后一行棋子应完全露出');
    }
  });

  testWidgets('底部积分板首帧常驻可见（不点击、不弹层）+ 玩家色块与「我」标',
      (tester) async {
    await _setSize(tester, const Size(375, 812));
    await tester.pumpWidget(_app(_stage(
      myTurn: false,
      diceValue: 4,
      diceTick: 1,
      diceLabel: '对手B 掷出 4 点',
    )));
    // pumpWidget 后首帧直接断言，不等待/不点击。
    expect(find.byKey(const ValueKey('ma-race-scoreboard')), findsOneWidget);
    expect(find.descendant(
        of: find.byKey(const ValueKey('ma-race-scoreboard')),
        matching: find.text('我')),
        findsNWidgets(2)); // 昵称「我」+「我」标
    expect(find.descendant(
        of: find.byKey(const ValueKey('ma-race-scoreboard')),
        matching: find.text('对手B')),
        findsOneWidget);
    expect(find.descendant(
        of: find.byKey(const ValueKey('ma-score-seat-0-gold')),
        matching: find.text('2')),
        findsOneWidget);
    expect(find.descendant(
        of: find.byKey(const ValueKey('ma-score-seat-1-silver')),
        matching: find.text('3')),
        findsOneWidget);

    // 玩家座位色块：每个玩家都有，自己的名字旁有「我」标。
    for (final seat in [0, 1]) {
      final block = tester.widget<Container>(
          find.byKey(ValueKey('ma-seat-color-$seat')));
      final deco = block.decoration! as BoxDecoration;
      expect(deco.color, maSeatColor(seat),
          reason: 'seat $seat 色块应使用玩家色');
    }
    expect(find.byKey(const ValueKey('ma-seat-me-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-seat-me-1')), findsNothing);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('ma-seat-me-0')),
            matching: find.text('我')),
        findsOneWidget);

    expect(find.text('对手B 掷出 4 点'), findsOneWidget);
    expect(find.byType(DiceFace), findsOneWidget);
    expect(find.text('积分'), findsNothing);
  });

  testWidgets('对手回合无掷骰按钮但显示骰子；己方回合才显示掷骰', (tester) async {
    await _setSize(tester, const Size(375, 812));
    var taps = 0;
    await tester.pumpWidget(_app(_stage(
      myTurn: false,
      diceValue: 4,
      diceTick: 1,
      diceLabel: '对手B 掷出 4 点',
      rollAction: _rollButton(onTap: () => taps++),
    )));
    await tester.pump();

    expect(find.text('点我掷骰'), findsNothing);
    expect(find.byKey(const ValueKey('test-roll')), findsNothing);
    expect(find.text('对手B 掷出 4 点'), findsOneWidget);
    expect(find.byType(DiceFace), findsOneWidget);
    expect(find.text('等待 对手B 行动…'), findsOneWidget);

    await tester.pumpWidget(_app(_stage(
      myTurn: true,
      rollAction: _rollButton(onTap: () => taps++),
    )));
    await tester.pump();
    expect(find.byKey(const ValueKey('test-roll')), findsOneWidget);
    expect(find.text('点我掷骰'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('test-roll')));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('点击棋子打开底部技能面板：无遮罩/非模态；关闭/再点棋子可关闭',
      (tester) async {
    await _setSize(tester, const Size(375, 812));
    final store = await _store();
    final egg = store.assets!.ma.athletes['egg']!;
    await tester.pumpWidget(_app(_RaceHarness(store: store)));
    await tester.pump();

    expect(find.byKey(const ValueKey('ma-skill-panel')), findsNothing);
    expect(find.byKey(const ValueKey('ma-skill-card')), findsNothing);
    await tester.tapAt(tester.getCenter(_token('egg')));
    await tester.pump();

    expect(find.byKey(const ValueKey('ma-skill-panel')), findsOneWidget);
    // 旧弹层结构不应存在。
    expect(find.byKey(const ValueKey('ma-skill-card')), findsNothing);
    expect(find.byKey(const ValueKey('ma-skill-scrim')), findsNothing);
    // 面板挂在底部 HUD 内、位于屏幕下半部。
    expect(
        find.descendant(
            of: find.byType(MaRaceBottomHud),
            matching: find.byKey(const ValueKey('ma-skill-panel'))),
        findsOneWidget);
    final panelRect =
        tester.getRect(find.byKey(const ValueKey('ma-skill-panel')));
    expect(panelRect.bottom, lessThanOrEqualTo(812));
    expect(panelRect.top, greaterThan(560), reason: '技能面板应贴底部展示');
    expect(find.text('技能说明'), findsOneWidget);
    expect(find.text(egg.nameZh), findsNothing, reason: '竞速技能面板不显示角色中文名');
    expect(find.text(egg.abilityTextZh), findsOneWidget);
    // 非可选项只读：无按钮。
    expect(find.byKey(const ValueKey('ma-skill-select')), findsNothing);
    expect(find.text('选择'), findsNothing);

    // 非模态：点面板外棋盘区域不会关闭。
    await tester.tapAt(const Offset(8, 300));
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-skill-panel')), findsOneWidget);

    // 关闭按钮关闭。
    await tester.tap(find.byKey(const ValueKey('ma-skill-close')));
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-skill-panel')), findsNothing);

    // 再打开后，再点原棋子关闭。
    await tester.tapAt(tester.getCenter(_token('egg')));
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-skill-panel')), findsOneWidget);
    await tester.tapAt(tester.getCenter(_token('egg')));
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-skill-panel')), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('待选择能力：仅可选项显示「选择」按钮，点击触发回调并关闭',
      (tester) async {
    await _setSize(tester, const Size(375, 812));
    final store = await _store();
    var selected = 0;
    await tester.pumpWidget(_app(_RaceHarness(
      store: store,
      pending: true,
      onSelected: () => selected++,
    )));
    await tester.pump();

    // 可选项 egg：显示按钮。
    await tester.tapAt(tester.getCenter(_token('egg')));
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-skill-panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-skill-select')), findsOneWidget);
    expect(find.text('选择'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ma-skill-select')));
    await tester.pump();
    expect(selected, 1);
    expect(find.byKey(const ValueKey('ma-skill-panel')), findsNothing);

    // 非候选 twin：同一套面板但只读。
    await tester.tapAt(tester.getCenter(_token('twin')));
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-skill-panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-skill-select')), findsNothing);
    expect(find.text('选择'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('等待/待决状态优先展示等待提示，不出现掷骰按钮', (tester) async {
    await _setSize(tester, const Size(375, 812));
    await tester.pumpWidget(_app(_stage(
      myTurn: true,
      pendingAction: const MaRaceWaitingCard(text: '等待 对手B 发动技能…'),
      rollAction: _rollButton(),
    )));
    await tester.pump();

    expect(find.text('点我掷骰'), findsNothing);
    expect(find.byKey(const ValueKey('test-roll')), findsNothing);
    expect(find.text('等待 对手B 发动技能…'), findsOneWidget);

    // 没有行动回调时兜底为等待卡。
    await tester.pumpWidget(_app(_stage(myTurn: true)));
    await tester.pump();
    expect(find.text('点我掷骰'), findsNothing);
    expect(find.text('等待 对手B 行动…'), findsOneWidget);
  });

  testWidgets('顶部提示只显示最新一条事件，不放技能说明', (tester) async {
    await _setSize(tester, const Size(375, 812));
    await tester.pumpWidget(_app(_stage(
      events: const [
        MaRaceEvent('最新事件', Icons.bolt_outlined),
        MaRaceEvent('较早事件', Icons.casino_outlined),
        MaRaceEvent('更早事件', Icons.flag_rounded),
      ],
      rollAction: _rollButton(),
    )));
    await tester.pump();

    expect(find.text('最新事件'), findsOneWidget);
    expect(find.text('较早事件'), findsNothing);
    expect(find.text('更早事件'), findsNothing);
    expect(find.text('鸡蛋 · 技能'), findsNothing);
    expect(find.text('从抽取的蛋中选择'), findsNothing);
  });

  testWidgets('技能面板展开时 375×812 与 360×800 均不溢出', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    final store = await _store();
    for (final size in const [Size(375, 812), Size(360, 800)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(_app(_RaceHarness(store: store)));
      await tester.pump();
      await tester.tapAt(tester.getCenter(_token('egg')));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '$size 技能面板不应溢出');
      final panelRect =
          tester.getRect(find.byKey(const ValueKey('ma-skill-panel')));
      expect(panelRect.bottom, lessThanOrEqualTo(size.height));
      expect(panelRect.top, greaterThan(size.height * 0.55),
          reason: '$size 技能面板应贴底展示');
      await tester.pumpWidget(const SizedBox());
    }
    await tester.pumpWidget(const SizedBox());
  });
}
