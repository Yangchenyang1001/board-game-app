// 竞速结算时序测试：引擎已给出 race_result 时，仍要等末位棋子位移落定再切结算页。
import 'package:boardgame_app/net/assets_loader.dart';
import 'package:boardgame_app/state/app_store.dart';
import 'package:boardgame_app/ui/game_shell.dart';
import 'package:boardgame_app/ui/ma_pages.dart';
import 'package:boardgame_app/ui/ma_race_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 只驱动 MaGamePage 的测试 store：view 可本地推进，不连会话/网络。
class _FakeStore extends AppStore {
  _FakeStore(super.prefs);

  Map<String, Object?>? fakeView;

  @override
  Map<String, Object?>? get view => fakeView;

  @override
  List<Map<String, Object?>> get players => const [
        {'seat': 0, 'nickname': '我'},
        {'seat': 1, 'nickname': '对手B'},
      ];

  @override
  int get mySeat => 0;

  @override
  bool get isHost => true;

  final List<String> acts = [];

  @override
  void act(String kind, [Map<String, Object?> payload = const {}]) {
    acts.add(kind);
  }

  void setView(Map<String, Object?> v) {
    fakeView = v;
    notifyListeners();
  }
}

Future<_FakeStore> _store() async {
  SharedPreferences.setMockInitialValues({});
  rootBundle.clear();
  final prefs = await SharedPreferences.getInstance();
  final store = _FakeStore(prefs);
  store.assets = await loadGameAssets();
  store.muted = true;
  store.sfx.muted = true;
  return store;
}

Map<String, Object?> _raceView({
  required String phase,
  required int eggPos,
  List<String> finished = const [],
}) {
  return <String, Object?>{
    'phase': phase,
    'variant': 'two_player',
    'race_index': 0,
    'turn_seat': 0,
    'flow': phase == 'race' ? 'roll_wait' : '',
    'current_athlete': 'egg',
    'roll_value': 3,
    'scores': <String, Object?>{
      'gold': {'0': 0, '1': 0},
      'silver': {'0': 0, '1': 0},
      'bronze': {'0': 0, '1': 0},
    },
    'pending': <Object?>[],
    'entries': <Object?>[
      {'seat': 0, 'athlete_id': 'egg', 'race_index': 0, 'slot': 0},
      {'seat': 0, 'athlete_id': 'twin', 'race_index': 0, 'slot': 1},
      {'seat': 1, 'athlete_id': 'legs', 'race_index': 0, 'slot': 0},
      {'seat': 1, 'athlete_id': 'coach', 'race_index': 0, 'slot': 1},
    ],
    'races': <Object?>[
      <String, Object?>{
        'positions': {'egg': eggPos, 'twin': 5, 'legs': 10, 'coach': 12},
        'finished_order': finished,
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
  testWidgets('race→race_result 先播完冲线位移再切结算页', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await _store();
    store.fakeView = _raceView(phase: 'race', eggPos: 27);
    await tester.pumpWidget(_app(store));
    await tester.pump();

    expect(find.byType(MaRaceBoard), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-roll-button')), findsOneWidget);
    expect(find.text('第 1 场 · 结算'), findsNothing);

    // 引擎已给出赛果（egg 27→30 共 3 跳 = 840ms）。
    store.setView(_raceView(
      phase: 'race_result',
      eggPos: 30,
      finished: const ['egg'],
    ));
    await tester.pump();
    expect(find.byType(MaRaceBoard), findsOneWidget, reason: '冲线动画期间仍显示棋盘');
    expect(find.text('第 1 场 · 结算'), findsNothing);
    expect(find.text('冲线！'), findsWidgets);
    expect(find.byKey(const ValueKey('ma-roll-button')), findsNothing,
        reason: '冲线等待期间不应再能掷骰');

    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MaRaceBoard), findsOneWidget);
    expect(find.text('第 1 场 · 结算'), findsNothing, reason: '不到 840ms 不能提前结算');

    await tester.pump(const Duration(milliseconds: 560)); // 总计 860ms > 840ms
    await tester.pump();
    expect(find.text('第 1 场 · 结算'), findsOneWidget);
    expect(find.byType(MaRaceBoard), findsNothing);
  });

  testWidgets('直接以 race_result 挂载（重连）时立即显示结算', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await _store();
    store.fakeView = _raceView(
      phase: 'race_result',
      eggPos: 30,
      finished: const ['egg'],
    );
    await tester.pumpWidget(_app(store));
    await tester.pump();

    expect(find.text('第 1 场 · 结算'), findsOneWidget);
    expect(find.byType(MaRaceBoard), findsNothing);
  });

  testWidgets('无位移的 race_result 在下一帧直接结算', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await _store();
    store.fakeView = _raceView(phase: 'race', eggPos: 30);
    await tester.pumpWidget(_app(store));
    await tester.pump();
    expect(find.byType(MaRaceBoard), findsOneWidget);
    expect(find.text('第 1 场 · 结算'), findsNothing);

    store.setView(_raceView(
      phase: 'race_result',
      eggPos: 30,
      finished: const ['egg'],
    ));
    await tester.pump();
    await tester.pump();
    expect(find.text('第 1 场 · 结算'), findsOneWidget);
    expect(find.byType(MaRaceBoard), findsNothing);
  });
}
