// MA 顶部互动覆盖层测试：行动区优先级、骰子全局显示、事件条、待决能力提示、
// 2 人 set_order 出场顺序选择（点选/取消/乱序/重置）、flip_flop / legs 双入口、
// 底部技能面板按钮策略与 375×812 顶部不侵入第一行赛道。
import 'package:boardgame_app/state/app_store.dart';
import 'package:boardgame_app/theme/poster_theme.dart';
import 'package:boardgame_app/ui/athlete_icons.dart';
import 'package:boardgame_app/ui/ma_race_board.dart';
import 'package:boardgame_app/ui/ma_race_overlay.dart';
import 'package:boardgame_app/ui/poster_ui.dart';
import 'package:boardgame_app/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _setStage(WidgetTester tester) async {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<AppStore> _store() async {
  SharedPreferences.setMockInitialValues({});
  // rootBundle 缓存的是跨 testWidgets zone 的 Future；每个用例需重建，
  // 否则第二次 await 缓存 Future 的续体会调度到上一个已结束的 fake-async zone。
  rootBundle.clear();
  final store = await AppStore.create();
  store.muted = true;
  store.sfx.muted = true;
  return store;
}

/// 在测试窗口内挂载：默认关闭动画，避免骰子/印章计时器残留。
Widget _host(Widget child, {bool reduceMotion = true}) {
  return MaterialApp(
    home: Builder(
      builder: (ctx) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(disableAnimations: reduceMotion),
        child: Scaffold(backgroundColor: const Color(0x00000000), body: child),
      ),
    ),
  );
}

const _players = <Map<String, Object?>>[
  {'seat': 0, 'nickname': '我'},
  {'seat': 1, 'nickname': '对手B'},
];
const _scores = <String, Object?>{
  'gold': {'0': 2, '1': 1},
  'silver': {'0': 0, '1': 3},
  'bronze': {'0': 1, '1': 0},
};

/// 底部互动白卡：key 内恰好一层 PosterCard 且奶油白底。
PosterCard _whiteActionCard(WidgetTester tester, String key) {
  final cards = find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(PosterCard),
  );
  expect(cards, findsOneWidget, reason: '$key 内应恰好一层白卡');
  final card = tester.widget<PosterCard>(cards);
  expect(card.color, Poster.cream, reason: '$key 应为奶油白互动框');
  return card;
}

const _orderV = <String, Object?>{
  'flow': 'roll_wait',
  'variant': 'two_player',
  'race_index': 0,
  'entries': [
    {'seat': 0, 'athlete_id': 'egg', 'race_index': 0, 'slot': 0},
    {'seat': 0, 'athlete_id': 'twin', 'race_index': 0, 'slot': 1},
    {'seat': 1, 'athlete_id': 'copycat', 'race_index': 0, 'slot': 0},
  ],
};

const _orderRace = <String, Object?>{
  'turn_step': 'order_select',
  'positions': {'egg': 0, 'twin': 1, 'copycat': 2},
};

void main() {
  testWidgets('我的回合：显示掷骰并回调 roll', (tester) async {
    await _setStage(tester);
    final store = await _store();
    final acts = <(String, String)>[];
    await tester.pumpWidget(_host(MaRaceBottomHud(
      players: _players,
      scores: _scores,
      myTurn: true,
      rollAction: MaRaceActions(
        store: store,
        v: const {'flow': 'roll_wait', 'variant': 'standard'},
        race: const {'powers': <String, Object?>{}, 'positions': <String, Object?>{}},
        busy: false,
        onAct: (key, kind, [payload = const {}]) => acts.add((key, kind)),
      ),
    )));
    await tester.pump();

    expect(find.byKey(const ValueKey('ma-roll-button')), findsOneWidget);
    expect(find.text('点我掷骰'), findsOneWidget);
    _whiteActionCard(tester, 'ma-roll-card');
    await tester.tap(find.text('点我掷骰'));
    await tester.pump();
    expect(acts, [('roll', 'roll')]);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('非我的回合：即使传入 rollAction 也不渲染掷骰按钮，仍显示骰子与等待',
      (tester) async {
    await _setStage(tester);
    final store = await _store();
    final acts = <(String, String)>[];
    await tester.pumpWidget(_host(MaRaceBottomHud(
      players: _players,
      scores: _scores,
      myTurn: false,
      diceValue: 4,
      diceTick: 1,
      diceLabel: '对手B 掷出 4 点',
      waitingText: '等待 对手B 行动…',
      rollAction: MaRaceActions(
        store: store,
        v: const {'flow': 'roll_wait', 'variant': 'standard'},
        race: const {'powers': <String, Object?>{}, 'positions': <String, Object?>{}},
        busy: false,
        onAct: (key, kind, [payload = const {}]) => acts.add((key, kind)),
      ),
    )));
    await tester.pump();

    expect(find.text('点我掷骰'), findsNothing);
    expect(find.byType(MaRaceActions), findsNothing);
    expect(find.text('对手B 掷出 4 点'), findsOneWidget);
    expect(find.text('等待 对手B 行动…'), findsOneWidget);
    _whiteActionCard(tester, 'ma-waiting-card');
    final dice = tester.widget<DiceFace>(find.byType(DiceFace));
    expect(dice.value, 4);
    expect(acts, isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('2 人局 set_order：初始不预填且确认禁用；点选/取消/乱序后提交正确 order',
      (tester) async {
    await _setStage(tester);
    final store = await _store();
    final calls = <(String, String, Map<String, Object?>)>[];
    await tester.pumpWidget(_host(MaRaceActions(
      store: store,
      v: _orderV,
      race: _orderRace,
      busy: false,
      onAct: (key, kind, [payload = const {}]) =>
          calls.add((key, kind, Map<String, Object?>.of(payload))),
    )));
    await tester.pump();

    expect(find.text('点我掷骰'), findsNothing);
    expect(find.byKey(const ValueKey('ma-order-card')), findsOneWidget);
    _whiteActionCard(tester, 'ma-order-card');
    expect(find.text('按出场顺序点击头像（先点先出场）'), findsOneWidget);
    expect(find.text('已选 0/2'), findsOneWidget);
    expect(find.text('确认出场顺序'), findsOneWidget);
    PosterGlossButton confirm() => tester.widget<PosterGlossButton>(
        find.byKey(const ValueKey('ma-order-confirm')));
    expect(confirm().enabled, isFalse, reason: '未选满时确认应禁用');

    await tester.tap(find.text('确认出场顺序'), warnIfMissed: false);
    await tester.pump();
    expect(calls, isEmpty);

    // 乱序点选：先点 twin 再点 egg。
    await tester.tap(find.byKey(const ValueKey('ma-order-avatar-twin')));
    await tester.pump();
    expect(find.text('已选 1/2'), findsOneWidget);
    expect(confirm().enabled, isFalse);
    await tester.tap(find.byKey(const ValueKey('ma-order-avatar-egg')));
    await tester.pump();
    expect(find.text('已选 2/2'), findsOneWidget);
    expect(confirm().enabled, isTrue);

    await tester.tap(find.text('确认出场顺序'));
    await tester.pump();
    expect(calls, hasLength(1));
    expect(calls.single.$1, 'order');
    expect(calls.single.$2, 'set_order');
    expect((calls.single.$3['order'] as List).cast<String>(), ['twin', 'egg']);

    // 点已选头像取消，再点一次重新排到末尾。
    await tester.tap(find.byKey(const ValueKey('ma-order-avatar-twin')));
    await tester.pump();
    expect(find.text('已选 1/2'), findsOneWidget);
    expect(confirm().enabled, isFalse);
    await tester.tap(find.byKey(const ValueKey('ma-order-avatar-twin')));
    await tester.pump();
    expect(find.text('已选 2/2'), findsOneWidget);

    await tester.tap(find.text('确认出场顺序'));
    await tester.pump();
    expect(calls, hasLength(2));
    expect((calls[1].$3['order'] as List).cast<String>(), ['egg', 'twin']);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('出场顺序：busy 不可点选/确认；仅本座活跃选手；0 人等待、1 人仍需点选',
      (tester) async {
    await _setStage(tester);
    final store = await _store();
    final calls = <(String, String, Map<String, Object?>)>[];
    MaRaceAct recorder() => (key, kind, [payload = const {}]) =>
        calls.add((key, kind, Map<String, Object?>.of(payload)));

    // busy：头像不可点，确认禁用。
    await tester.pumpWidget(_host(MaRaceActions(
      store: store,
      v: _orderV,
      race: _orderRace,
      busy: true,
      onAct: recorder(),
    )));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('ma-order-avatar-egg')),
        warnIfMissed: false);
    await tester.pump();
    expect(find.text('已选 0/2'), findsOneWidget);
    expect(
        tester
            .widget<PosterGlossButton>(
                find.byKey(const ValueKey('ma-order-confirm')))
            .enabled,
        isFalse);

    // 仅 1 名活跃选手（twin 已淘汰）：仍要手动点选 + 确认。
    const oneV = <String, Object?>{
      'flow': 'roll_wait',
      'variant': 'two_player',
      'race_index': 0,
      'entries': [
        {'seat': 0, 'athlete_id': 'egg', 'race_index': 0, 'slot': 0},
        {'seat': 0, 'athlete_id': 'twin', 'race_index': 0, 'slot': 1},
      ],
    };
    await tester.pumpWidget(_host(MaRaceActions(
      store: store,
      v: oneV,
      race: const {
        'turn_step': 'order_select',
        'positions': {'egg': 0, 'twin': 1},
        'eliminated': ['twin'],
      },
      busy: false,
      onAct: recorder(),
    )));
    await tester.pump();
    expect(find.text('已选 0/1'), findsOneWidget);
    await tester.tap(find.text('确认出场顺序'), warnIfMissed: false);
    await tester.pump();
    expect(calls, isEmpty);
    await tester.tap(find.byKey(const ValueKey('ma-order-avatar-egg')));
    await tester.pump();
    expect(find.text('已选 1/1'), findsOneWidget);
    await tester.tap(find.text('确认出场顺序'));
    await tester.pump();
    expect(calls, hasLength(1));
    expect((calls.single.$3['order'] as List).cast<String>(), ['egg']);

    // 0 名活跃选手：回退等待，不显示确认按钮。
    await tester.pumpWidget(_host(MaRaceActions(
      store: store,
      v: oneV,
      race: const {
        'turn_step': 'order_select',
        'positions': {'egg': 0, 'twin': 1},
        'eliminated': ['egg', 'twin'],
      },
      busy: false,
      onAct: recorder(),
    )));
    await tester.pump();
    expect(find.text('等待出场顺序…'), findsOneWidget);
    expect(find.text('确认出场顺序'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('出场顺序：race_index / 活跃集合变化时清空已选', (tester) async {
    await _setStage(tester);
    final store = await _store();
    MaRaceAct noop() => (_, __, [___ = const {}]) {};
    await tester.pumpWidget(_host(MaRaceActions(
      store: store,
      v: _orderV,
      race: _orderRace,
      busy: false,
      onAct: noop(),
    )));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('ma-order-avatar-egg')));
    await tester.pump();
    expect(find.text('已选 1/2'), findsOneWidget);

    // race_index 变化：选中清空。
    await tester.pumpWidget(_host(MaRaceActions(
      store: store,
      v: const {
        'flow': 'roll_wait',
        'variant': 'two_player',
        'race_index': 1,
        'entries': [
          {'seat': 0, 'athlete_id': 'egg', 'race_index': 1, 'slot': 0},
          {'seat': 0, 'athlete_id': 'twin', 'race_index': 1, 'slot': 1},
        ],
      },
      race: const {
        'turn_step': 'order_select',
        'positions': {'egg': 0, 'twin': 1},
      },
      busy: false,
      onAct: noop(),
    )));
    await tester.pump();
    expect(find.text('已选 0/2'), findsOneWidget);

    // 活跃集合变化（同一 race_index 下一名选手被淘汰）：选中清空。
    await tester.tap(find.byKey(const ValueKey('ma-order-avatar-twin')));
    await tester.pump();
    expect(find.text('已选 1/2'), findsOneWidget);
    await tester.pumpWidget(_host(MaRaceActions(
      store: store,
      v: const {
        'flow': 'roll_wait',
        'variant': 'two_player',
        'race_index': 1,
        'entries': [
          {'seat': 0, 'athlete_id': 'egg', 'race_index': 1, 'slot': 0},
          {'seat': 0, 'athlete_id': 'twin', 'race_index': 1, 'slot': 1},
        ],
      },
      race: const {
        'turn_step': 'order_select',
        'positions': {'egg': 0, 'twin': 1},
        'eliminated': ['twin'],
      },
      busy: false,
      onAct: noop(),
    )));
    await tester.pump();
    expect(find.text('已选 0/1'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('flip_flop：掷骰入口与换位目标头像并存；过滤非法目标；无角色中文名',
      (tester) async {
    await _setStage(tester);
    final store = await _store();
    final calls = <(String, String, Map<String, Object?>)>[];
    await tester.pumpWidget(_host(MaRaceBottomHud(
      players: _players,
      scores: _scores,
      myTurn: true,
      rollAction: MaRaceActions(
        store: store,
        v: const {
          'flow': 'roll_wait',
          'variant': 'standard',
          'current_athlete': 'flip_flop',
        },
        race: const {
          'resolver': 'flip_flop',
          'powers': <String, Object?>{},
          'positions': {
            'flip_flop': 0,
            'egg': 1,
            'twin': 2,
            'alchemist': 3,
            'genius': 4,
          },
          'tripped': ['twin'],
          'eliminated': <String>[],
          'finished_order': ['genius'],
        },
        busy: false,
        onAct: (key, kind, [payload = const {}]) =>
            calls.add((key, kind, Map<String, Object?>.of(payload))),
      ),
    )));
    await tester.pump();

    // 两种入口同时存在，且共用同一张白色互动框（无嵌套卡片）。
    expect(find.byKey(const ValueKey('ma-roll-button')), findsOneWidget);
    expect(find.text('点我掷骰'), findsOneWidget);
    _whiteActionCard(tester, 'ma-roll-card');
    expect(find.byKey(const ValueKey('ma-flip-current')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-flip-target-egg')), findsOneWidget);
    // 自己 / tripped / finished 都不是合法目标。
    expect(find.byKey(const ValueKey('ma-flip-target-flip_flop')), findsNothing);
    expect(find.byKey(const ValueKey('ma-flip-target-twin')), findsNothing);
    expect(find.byKey(const ValueKey('ma-flip-target-genius')), findsNothing);
    expect(find.text('翻转蛋 · 换位'), findsNothing);
    for (final a in store.assets!.ma.athletes.values) {
      expect(find.text(a.nameZh), findsNothing, reason: '竞速动作区不显示角色中文名');
    }

    await tester.tap(find.byKey(const ValueKey('ma-roll-button')));
    await tester.pump();
    expect(calls, hasLength(1));
    expect(calls.last.$1, 'roll');
    expect(calls.last.$2, 'roll');

    await tester.tap(find.byKey(const ValueKey('ma-flip-target-egg')));
    await tester.pump();
    expect(calls, hasLength(2));
    expect(calls.last.$1, 'flip:egg');
    expect(calls.last.$2, 'flip_flop');
    expect(calls.last.$3['target'], 'egg');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('legs：同时显示掷骰入口与长腿技能按钮', (tester) async {
    await _setStage(tester);
    final store = await _store();
    final calls = <(String, String)>[];
    await tester.pumpWidget(_host(MaRaceBottomHud(
      players: _players,
      scores: _scores,
      myTurn: true,
      rollAction: MaRaceActions(
        store: store,
        v: const {
          'flow': 'roll_wait',
          'variant': 'standard',
          'current_athlete': 'legs',
        },
        race: const {
          'resolver': 'legs',
          'powers': <String, Object?>{},
          'positions': {'legs': 0},
        },
        busy: false,
        onAct: (key, kind, [payload = const {}]) => calls.add((key, kind)),
      ),
    )));
    await tester.pump();

    expect(find.byKey(const ValueKey('ma-roll-button')), findsOneWidget);
    expect(find.text('点我掷骰'), findsOneWidget);
    _whiteActionCard(tester, 'ma-roll-card');
    expect(find.text('长腿 · 固定移动 5 格'), findsOneWidget);

    await tester.tap(find.text('长腿 · 固定移动 5 格'));
    await tester.pump();
    expect(calls, [('legs', 'legs')]);
    await tester.tap(find.byKey(const ValueKey('ma-roll-button')));
    await tester.pump();
    expect(calls, [('legs', 'legs'), ('roll', 'roll')]);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('flow != roll_wait：不显示掷骰，显示结算等待文案', (tester) async {
    await _setStage(tester);
    final store = await _store();
    await tester.pumpWidget(_host(MaRaceActions(
      store: store,
      v: const {'flow': 'settle', 'variant': 'standard'},
      race: const {'powers': <String, Object?>{}, 'positions': <String, Object?>{}},
      busy: false,
      onAct: (_, __, [___ = const {}]) {},
    )));
    await tester.pump();

    expect(find.text('点我掷骰'), findsNothing);
    expect(find.text('结算中…'), findsOneWidget);
    _whiteActionCard(tester, 'ma-waiting-card');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('待决提示：标题/等待文案无角色中文名，候选为纯头像按钮且不显示名字',
      (tester) async {
    await _setStage(tester);
    final store = await _store();
    final fireActs = <(String, String)>[];
    await tester.pumpWidget(_host(Column(children: [
      MaRacePendingPrompt(
        store: store,
        head: const {
          'kind': 'alchemist',
          'seat': 0,
          'athlete': 'alchemist',
          'data': <String, Object?>{},
        },
        busy: false,
        onAct: (key, kind, [payload = const {}]) => fireActs.add((key, kind)),
        onInspect: (_) {},
      ),
    ])));
    await tester.pump();

    expect(find.text('${maNick(store, 0)} · 能力发动'), findsOneWidget);
    expect(find.text('发动技能'), findsOneWidget);
    _whiteActionCard(tester, 'ma-pending-card');
    for (final a in store.assets!.ma.athletes.values) {
      expect(find.text(a.nameZh), findsNothing, reason: '待决标题不显示角色中文名');
    }
    await tester.tap(find.text('发动技能'));
    await tester.pump();
    expect(fireActs, [('fire', 'alchemist')]);

    // 非本座：等待文案用昵称 + 通用「发动技能」，不含角色中文名。
    await tester.pumpWidget(_host(Column(children: [
      MaRacePendingPrompt(
        store: store,
        head: const {
          'kind': 'egg_pick',
          'seat': 1,
          'athlete': 'egg',
          'data': {
            'drawn': ['egg', 'twin'],
          },
        },
        busy: false,
        onAct: (_, __, [___ = const {}]) {},
        onInspect: (_) {},
      ),
    ])));
    await tester.pump();
    expect(find.text('等待 ${maNick(store, 1)} 完成赛前准备…'), findsOneWidget);
    expect(find.textContaining('发动技能'), findsNothing);
    _whiteActionCard(tester, 'ma-pending-card');

    await tester.pumpWidget(const SizedBox());

    // 本座候选：纯头像按钮，点击仍回调 onInspect。
    final inspected = <String>[];
    await tester.pumpWidget(_host(Column(children: [
      MaRacePendingPrompt(
        store: store,
        head: const {
          'kind': 'egg_pick',
          'seat': 0,
          'athlete': 'egg',
          'data': {
            'drawn': ['egg', 'twin'],
          },
        },
        busy: false,
        onAct: (_, __, [___ = const {}]) {},
        onInspect: inspected.add,
      ),
    ])));
    await tester.pump();

    expect(
      find.text('赛前准备 · ${maNick(store, 0)} · ${store.assets!.ma.athletes['egg']!.nameZh}'),
      findsOneWidget,
    );
    expect(find.text('从抽到的 3 名选手中选 1 名借用能力；选完开赛'), findsOneWidget);
    expect(find.textContaining('能力发动'), findsNothing);

    expect(find.byType(AthleteIconTile), findsNothing);
    expect(find.byType(AthleteAvatarButton), findsNWidgets(2));
    expect(find.byKey(const ValueKey('ma-pick-egg')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-pick-twin')), findsOneWidget);
    for (final id in const ['egg', 'twin']) {
      expect(find.text(store.assets!.ma.athletes[id]!.nameZh), findsNothing,
          reason: '候选不显示角色中文名');
    }
    await tester.tap(find.byKey(const ValueKey('ma-pick-egg')));
    await tester.pump();
    expect(inspected, ['egg']);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('赛前待决：双胞胎显示赛前准备标题与说明', (tester) async {
    await _setStage(tester);
    final store = await _store();
    final twin = store.assets!.ma.athletes['twin']!;
    await tester.pumpWidget(_host(Column(children: [
      MaRacePendingPrompt(
        store: store,
        head: const {
          'kind': 'twin_pick',
          'seat': 0,
          'athlete': 'twin',
          'data': {
            'options': ['egg', 'coach'],
          },
        },
        busy: false,
        onAct: (_, __, [___ = const {}]) {},
        onInspect: (_) {},
      ),
    ])));
    await tester.pump();

    expect(
      find.text('赛前准备 · ${maNick(store, 0)} · ${twin.nameZh}'),
      findsOneWidget,
    );
    expect(find.text('选 1 名既往胜者借用能力；选完开赛'), findsOneWidget);
    expect(find.textContaining('能力发动'), findsNothing);
    expect(find.text('发动技能'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('底部技能面板：头像+标题+中文描述+按钮策略+关闭', (tester) async {
    await _setStage(tester);
    final store = await _store();
    final egg = store.assets!.ma.athletes['egg']!;
    var closed = 0;
    var acted = 0;

    // 竞速形态：showName=false，标题固定「技能说明」，不出现角色中文名。
    await tester.pumpWidget(_host(Align(
      alignment: Alignment.bottomCenter,
      child: AthleteSkillPanel(
        store: store,
        id: 'egg',
        showName: false,
        selected: true,
        actionLabel: '选择',
        onAction: () => acted++,
        onClose: () => closed++,
      ),
    )));
    await tester.pump();

    expect(find.byKey(const ValueKey('ma-skill-panel')), findsOneWidget);
    expect(find.text('技能说明'), findsOneWidget);
    expect(find.text(egg.nameZh), findsNothing);
    expect(find.text(egg.abilityTextZh), findsOneWidget);
    expect(find.text('选择'), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-skill-select')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ma-skill-select')));
    await tester.pump();
    expect(acted, 1);
    await tester.tap(find.byKey(const ValueKey('ma-skill-close')));
    await tester.pump();
    expect(closed, 1);

    // 只读形态（轮抽非我回合/派员已锁定/竞速非可选项）：保留标题头像描述，无按钮。
    await tester.pumpWidget(_host(Align(
      alignment: Alignment.bottomCenter,
      child: AthleteSkillPanel(
        store: store,
        id: 'egg',
        showName: true,
        onClose: () {},
      ),
    )));
    await tester.pump();
    expect(find.text(egg.nameZh), findsOneWidget);
    expect(find.text('技能说明'), findsNothing);
    expect(find.byKey(const ValueKey('ma-skill-select')), findsNothing);
    expect(find.byKey(const ValueKey('ma-skill-close')), findsOneWidget);
    expect(find.text(egg.abilityTextZh), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('375×812：顶部 HUD 不压第一行棋子，底部计分板常驻且不压底行',
      (tester) async {
    await _setStage(tester);
    final store = await _store();
    final ids = store.assets!.ma.athletes.keys.take(2).toList();
    expect(ids.length, 2);
    await tester.pumpWidget(_host(MaRaceStage(
      board: MaRaceBoard(
        face: 'mild',
        length: 30,
        positions: {ids[0]: 0, ids[1]: 24},
        racers: ids,
        current: ids[0],
        motionEnabled: false,
      ),
      topHud: MaRaceTopHud(
        onBack: () {},
        onRules: () {},
        onSettings: () {},
        events: const [MaRaceEvent('最新事件', Icons.bolt_outlined)],
        statusText: '轮到你',
      ),
      bottomHud: MaRaceBottomHud(
        players: _players,
        scores: _scores,
        myTurn: true,
        rollAction: MaRaceActions(
          store: store,
          v: const {'flow': 'roll_wait', 'variant': 'standard'},
          race: const {'powers': <String, Object?>{}, 'positions': <String, Object?>{}},
          busy: false,
          onAct: (_, __, [___ = const {}]) {},
        ),
      ),
    )));
    await tester.pump();

    final topBottom = tester.getRect(find.byType(MaRaceTopHud)).bottom;
    final row0TokenTop =
        tester.getRect(find.byKey(ValueKey('ma-token-${ids[0]}'))).top;
    expect(topBottom, lessThanOrEqualTo(100));
    expect(topBottom, lessThan(row0TokenTop));

    final bottomTop = tester.getRect(find.byType(MaRaceBottomHud)).top;
    final row3TokenBottom =
        tester.getRect(find.byKey(ValueKey('ma-token-${ids[1]}'))).bottom;
    expect(bottomTop, greaterThanOrEqualTo(505));
    expect(bottomTop, greaterThan(row3TokenBottom));
    expect(find.byKey(const ValueKey('ma-race-scoreboard')), findsOneWidget);
    expect(find.text('计分板'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });
}
