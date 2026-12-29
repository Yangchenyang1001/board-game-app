// 赛前准备（蛋/双胞胎）页面级测试：赛前不是“轮到你”，不显示掷骰/发动技能；
// 选完能力进入 race 后才恢复掷骰行动区。
import 'package:boardgame_app/net/assets_loader.dart';
import 'package:boardgame_app/state/app_store.dart';
import 'package:boardgame_app/ui/game_shell.dart';
import 'package:boardgame_app/ui/ma_pages.dart';
import 'package:boardgame_app/ui/ma_race_board.dart';
import 'package:boardgame_app/ui/ma_race_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeStore extends AppStore {
  _FakeStore(super.prefs, {this.seat = 0});

  final int seat;
  Map<String, Object?>? fakeView;
  final List<String> acts = [];

  @override
  Map<String, Object?>? get view => fakeView;

  @override
  List<Map<String, Object?>> get players => const [
        {'seat': 0, 'nickname': '玩家A'},
        {'seat': 1, 'nickname': '玩家B'},
      ];

  @override
  int get mySeat => seat;

  @override
  bool get isHost => seat == 0;

  @override
  void act(String kind, [Map<String, Object?> payload = const {}]) {
    acts.add(kind);
  }

  void setView(Map<String, Object?> v) {
    fakeView = v;
    notifyListeners();
  }
}

Future<_FakeStore> _store({int seat = 0}) async {
  SharedPreferences.setMockInitialValues({});
  rootBundle.clear();
  final prefs = await SharedPreferences.getInstance();
  final store = _FakeStore(prefs, seat: seat);
  store.assets = await loadGameAssets();
  store.muted = true;
  store.sfx.muted = true;
  return store;
}

Map<String, Object?> _view({
  required String phase,
  int pendingSeat = 1,
  int turnSeat = 0,
  String current = 'egg',
}) {
  final pre = phase == 'pre_race';
  return <String, Object?>{
    'phase': phase,
    'variant': 'two_player',
    'race_index': 0,
    'turn_seat': turnSeat,
    'flow': pre ? 'pre_race' : 'roll_wait',
    'current_athlete': current,
    'roll_value': null,
    'scores': <String, Object?>{
      'gold': {'0': 0, '1': 0},
      'silver': {'0': 0, '1': 0},
      'bronze': {'0': 0, '1': 0},
    },
    'pending': pre
        ? <Object?>[
            {
              'kind': 'egg_pick',
              'seat': pendingSeat,
              'athlete': 'egg',
              'data': {
                'drawn': ['egg', 'twin', 'legs'],
              },
            },
          ]
        : <Object?>[],
    'entries': <Object?>[
      {'seat': 0, 'athlete_id': 'egg', 'race_index': 0, 'slot': 0},
      {'seat': 0, 'athlete_id': 'twin', 'race_index': 0, 'slot': 1},
      {'seat': 1, 'athlete_id': 'legs', 'race_index': 0, 'slot': 0},
      {'seat': 1, 'athlete_id': 'coach', 'race_index': 0, 'slot': 1},
    ],
    'races': <Object?>[
      <String, Object?>{
        'positions': {'egg': 0, 'twin': 0, 'legs': 0, 'coach': 0},
        'finished_order': <String>[],
        'tripped': <String>[],
        'eliminated': <String>[],
      },
      <String, Object?>{},
      <String, Object?>{},
      <String, Object?>{},
    ],
    'log': <String>[],
  };
}

Widget _app(_FakeStore store) {
  return MaterialApp(
    home: StoreScope(
      store: store,
      child: const MaGamePage(),
    ),
  );
}

void main() {
  testWidgets('长腿预览可撤回，预览本身不会向房主提交行动', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await _store(seat: 1);
    final view = _view(phase: 'race', current: 'legs', turnSeat: 1);
    final race = (view['races'] as List).first as Map<String, Object?>;
    race['positions'] = {'egg': 0, 'twin': 18, 'legs': 13, 'coach': 5};
    store.fakeView = view;
    await tester.pumpWidget(_app(store));
    await tester.pump();
    final skill = find.textContaining('固定移动 5 格').first;
    await tester.tap(find.text('长腿 · 固定移动 5 格'));
    await tester.pump();
    expect(find.textContaining('13 → 18 格'), findsOneWidget);
    expect(store.acts, isEmpty);
    await tester.tap(find.text('取消'));
    await tester.pump();
    expect(skill, findsOneWidget);
    expect(store.acts, isEmpty);
    await tester.tap(find.text('长腿 · 固定移动 5 格'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('ma-legs-confirm')));
    await tester.pump();
    expect(store.acts, ['legs']);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('pre_race：对方选蛋时显示赛前准备，不显示轮到你/发动技能/掷骰', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await _store(seat: 0);
    // 即使引擎遗留 turn_seat=0（我方），赛前也不能显示成我的竞速回合。
    store.fakeView = _view(phase: 'pre_race', pendingSeat: 1, turnSeat: 0);
    await tester.pumpWidget(_app(store));
    await tester.pump();

    expect(find.byType(MaRaceBoard), findsOneWidget);
    expect(find.text('第 1/4 场'), findsOneWidget);
    expect(find.text('等待 玩家B 完成赛前准备…'), findsOneWidget);
    expect(find.textContaining('能力发动'), findsNothing);
    expect(find.textContaining('发动技能'), findsNothing);
    expect(find.text('轮到你'), findsNothing);
    expect(find.byKey(const ValueKey('ma-roll-button')), findsNothing);
    expect(find.byType(MaRaceActions), findsNothing);
  });

  testWidgets('pre_race：我方选蛋时在底部选择借用能力，不显示掷骰按钮', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await _store(seat: 1);
    store.fakeView = _view(phase: 'pre_race', pendingSeat: 1, turnSeat: 0);
    await tester.pumpWidget(_app(store));
    await tester.pump();

    expect(find.text('第 1/4 场'), findsOneWidget);
    expect(find.text('赛前准备 · 玩家B · 蛋'), findsOneWidget);
    expect(find.text('从抽到的 3 名选手中选 1 名借用能力；选完开赛'), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-pick-egg')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-pick-twin')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-pick-legs')), findsOneWidget);
    expect(find.textContaining('能力发动'), findsNothing);
    expect(find.textContaining('发动技能'), findsNothing);
    expect(find.text('轮到你'), findsNothing);
    expect(find.byKey(const ValueKey('ma-roll-button')), findsNothing);
    expect(find.byType(MaRaceActions), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pre_race → race：选完能力开赛后恢复我方掷骰行动区', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await _store(seat: 0);
    store.fakeView = _view(phase: 'pre_race', pendingSeat: 1, turnSeat: 0);
    await tester.pumpWidget(_app(store));
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-roll-button')), findsNothing);

    store.setView(_view(phase: 'race', pendingSeat: 1, turnSeat: 0));
    await tester.pump();

    expect(find.byKey(const ValueKey('ma-roll-button')), findsOneWidget);
    expect(find.text('点我掷骰'), findsOneWidget);
    expect(find.text('等待 玩家B 完成赛前准备…'), findsNothing);
    expect(find.byType(MaRaceActions), findsOneWidget);
  });
}
