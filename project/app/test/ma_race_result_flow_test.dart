// 竞速结算时序测试：引擎已给出 race_result 时，仍要等末位棋子位移落定再切结算页。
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
  testWidgets('能力连续触发提前结束且无人冲线时解释空榜', (tester) async {
    final store = await _store();
    final view = _raceView(phase: 'race_result', eggPos: 8);
    ((view['races'] as List).first as Map)['ended_by_loop'] = true;
    store.fakeView = view;
    await tester.pumpWidget(_app(store));
    await tester.pump();
    expect(find.textContaining('连续技能达到上限'), findsOneWidget);
    expect(find.textContaining('无人冲线'), findsOneWidget);
    expect(find.text('+金筹码'), findsNothing);
    expect(find.text('下一场'), findsOneWidget);
  });

  testWidgets('起点名单位置固定，可直接查看借用后的实际能力', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await _store();
    final view = _raceView(phase: 'race', eggPos: 0);
    final race = (view['races'] as List).first as Map;
    race['positions'] = {'egg': 0, 'twin': 0, 'legs': 0, 'coach': 0};
    race['powers'] = {'egg': 'legs'};
    store.fakeView = view;
    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();
    expect(find.text('起点就位 · 4 名选手'), findsOneWidget);
    expect(find.text('长腿 · 固定移动 5 格'), findsOneWidget);
    final top = tester.getCenter(find.byKey(const ValueKey('ma-token-hit-egg')));
    final lower = tester.getCenter(find.byKey(const ValueKey('ma-token-hit-twin')));
    expect((lower.dy - top.dy).abs(), greaterThan(25));
    final egg = find.byKey(const ValueKey('ma-lineup-egg'));
    final initial = tester.getCenter(egg);
    store.setView({...view, 'current_athlete': 'coach'});
    await tester.pumpAndSettle();
    expect(tester.getCenter(egg), initial);
    await tester.tap(egg);
    await tester.pumpAndSettle();
    expect(find.textContaining('借用长腿'), findsOneWidget);
    expect(find.text(store.assets!.ma.athletes['legs']!.abilityTextZh), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('复制技能随领跑者变化，并排除冲线和淘汰选手', () {
    final race = <String, Object?>{
      'positions': {'copycat': 1, 'egg': 7, 'coach': 7, 'twin': 19},
      'powers': {'egg': 'legs'},
      'copycat_choice': 'egg',
      'eliminated': ['twin'],
    };
    expect(maRacePower(race, 'copycat'), 'legs');
    race['finished_order'] = ['egg'];
    expect(maRacePower(race, 'copycat'), 'coach');
  });

  testWidgets('终局结果尚未到达时用场上筹码计算排名', (tester) async {
    final store = await _store();
    final view = _raceView(phase: 'final', eggPos: 30);
    (view['scores'] as Map)['gold'] = {'0': 13, '1': 14};
    store.fakeView = view;
    await tester.pumpWidget(_app(store));
    await tester.pump();
    expect(find.text('冠军！'), findsOneWidget);
    expect(find.text('14'), findsOneWidget);
    expect(find.text('13'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('同格选手列表可准确确认被遮住的技能目标', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await _store();
    final view = _raceView(phase: 'race', eggPos: 5);
    view['pending'] = [
      {
        'kind': 'copycat_pick',
        'seat': 0,
        'athlete': 'egg',
        'data': {
          'options': ['twin']
        },
      },
    ];
    store.fakeView = view;
    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ma-token-hit-egg')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ma-shared-space-egg')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-shared-space-twin')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ma-shared-space-twin')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('选择'));
    expect(store.acts, ['copycat_pick']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('小屏竞速页保留赛道、固定操作区和推回的中间落点', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await _store();
    store.fakeView = _raceView(phase: 'race', eggPos: 3);
    await tester.pumpWidget(_app(store));
    await tester.pump();
    expect(find.text('第 1/4 场'), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-arena-background')), findsOneWidget);
    expect(find.text('冲线 0/2'), findsOneWidget);
    expect(find.byType(MaRaceScoreStrip), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-roll-button')).hitTestable(),
        findsOneWidget);
    final board = find.byType(MaRaceBoard);
    expect(tester.widget<MaRaceBoard>(board).arena, isTrue);
    expect(tester.getRect(board).bottom,
        lessThan(tester.getTopLeft(find.byType(MaRaceBottomHud)).dy));

    store.latestGameEvents = [
      {
        'kind': 'pushback',
        'data': {'athlete': 'egg', 'by': 'legs', 'from': 5, 'to': 4}
      },
    ];
    store.feedTick++;
    store.setView(_raceView(phase: 'race', eggPos: 4));
    await tester.pump();
    final move =
        tester.widget<MaRaceBoard>(board).fxQueue.whereType<MaMoveFx>().single;
    expect((move.from, move.via.single, move.to), (3, 5, 4));
    expect(move.pushActor, 'legs');
    expect(tester.takeException(), isNull);
  });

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
