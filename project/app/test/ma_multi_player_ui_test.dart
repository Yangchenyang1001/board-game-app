// 标准 3–6 人（这里用 6 人）页面契约：轮抽 4 格/12 池、暗选 1 名、竞速无出场顺序、
// 6 座位色与 6 个玩家色箭头、单场结算与终局并列。
import 'package:boardgame_app/net/assets_loader.dart';
import 'package:boardgame_app/state/app_store.dart';
import 'package:boardgame_app/ui/athlete_icons.dart';
import 'package:boardgame_app/ui/game_shell.dart';
import 'package:boardgame_app/ui/ma_pages.dart';
import 'package:boardgame_app/ui/ma_race_board.dart';
import 'package:boardgame_app/ui/ma_race_overlay.dart';
import 'package:boardgame_app/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<String> _raceIds = [
  'legs',
  'coach',
  'gunk',
  'hare',
  'banana',
  'centaur',
];

const List<String> _allIds = [
  'alchemist',
  'baba_yaga',
  'banana',
  'blimp',
  'centaur',
  'cheerleader',
  'coach',
  'copycat',
  'dicemonger',
  'duelist',
  'egg',
  'flip_flop',
  'genius',
  'gunk',
  'hare',
  'heckler',
  'huge_baby',
  'hypnotist',
  'inchworm',
  'lackey',
  'leaptoad',
  'legs',
  'lovable_loser',
  'magician',
  'mastermind',
  'mouth',
  'party_animal',
  'rocket_scientist',
  'romantic',
  'scoocher',
  'sisyphus',
  'skipper',
  'stickler',
  'suckerfish',
  'third_wheel',
  'twin',
];

class _FakeStore extends AppStore {
  _FakeStore(super.prefs, {required this.seat, required this.fakePlayers});

  final int seat;
  final List<Map<String, Object?>> fakePlayers;
  Map<String, Object?>? fakeView;
  final List<String> acts = [];

  @override
  Map<String, Object?>? get view => fakeView;

  @override
  List<Map<String, Object?>> get players => fakePlayers;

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

Future<_FakeStore> _store() async {
  SharedPreferences.setMockInitialValues({});
  rootBundle.clear();
  final prefs = await SharedPreferences.getInstance();
  final store = _FakeStore(
    prefs,
    seat: 0,
    fakePlayers: [
      for (var i = 0; i < 6; i++) {'seat': i, 'nickname': '玩家${i + 1}'},
    ],
  );
  store.assets = await loadGameAssets();
  store.muted = true;
  store.sfx.muted = true;
  return store;
}

Widget _app(_FakeStore store) {
  return MaterialApp(
    home: StoreScope(
      store: store,
      child: const MaGamePage(),
    ),
  );
}

Map<String, Object?> _scores6() => <String, Object?>{
      'gold': {for (var i = 0; i < 6; i++) '$i': 0},
      'silver': {for (var i = 0; i < 6; i++) '$i': 0},
      'bronze': {for (var i = 0; i < 6; i++) '$i': 0},
    };

Map<String, Object?> _teams6() => {
      for (var s = 0; s < 6; s++)
        '$s': _allIds.sublist(s * 4, s * 4 + 4),
    };

List<Object?> _races6({String face = 'mild'}) => [
      {
        'face': face,
        'positions': {for (final id in _raceIds) id: 0},
        'finished_order': <String>[],
        'tripped': <String>[],
        'eliminated': <String>[],
      },
      <String, Object?>{},
      <String, Object?>{},
      <String, Object?>{},
    ];

Map<String, Object?> _draftView() => {
      'phase': 'draft',
      'variant': 'standard',
      'race_index': 0,
      'turn_seat': 0,
      'flow': '',
      'scores': _scores6(),
      'draft': {
        'round': 1,
        'current_picker': 0,
        'pool': _allIds.sublist(24, 36),
        'pick_order': [0, 1, 2, 3, 4, 5, 5, 4, 3, 2, 1, 0],
        'pick_cursor': 0,
        'teams': _teams6(),
        'first_pick_seat': 0,
        'first_rolls': <Object?>[],
      },
      'races': _races6(),
      'entries': <Object?>[],
      'used_athlete_ids': <String>[],
      'log': <String>[],
    };

Map<String, Object?> _selectView() => {
      'phase': 'select',
      'variant': 'standard',
      'race_index': 0,
      'turn_seat': 0,
      'flow': '',
      'scores': _scores6(),
      'draft': {'teams': _teams6()},
      'confirmed': <String, Object?>{},
      'races': _races6(),
      'entries': <Object?>[],
      'used_athlete_ids': <String>[],
      'log': <String>[],
    };

Map<String, Object?> _raceView({String phase = 'race'}) => {
      'phase': phase,
      'variant': 'standard',
      'race_index': 0,
      'turn_seat': 0,
      'flow': phase == 'race' ? 'roll_wait' : '',
      'current_athlete': _raceIds.first,
      'roll_value': null,
      'scores': _scores6(),
      'pending': <Object?>[],
      'entries': [
        for (var i = 0; i < 6; i++)
          {'seat': i, 'athlete_id': _raceIds[i], 'race_index': 0, 'slot': 0},
      ],
      'races': _races6(),
      'used_athlete_ids': _raceIds,
      'log': <String>[],
    };

Map<String, Object?> _raceResultView() {
  final v = _raceView(phase: 'race_result');
  final races = v['races']! as List<Object?>;
  final r0 = races[0]! as Map<String, Object?>;
  r0['finished_order'] = [_raceIds[0], _raceIds[1]];
  r0['positions'] = {
    _raceIds[0]: 30,
    _raceIds[1]: 30,
    _raceIds[2]: 8,
    _raceIds[3]: 6,
    _raceIds[4]: 4,
    _raceIds[5]: 2,
  };
  v['scores'] = {
    'gold': {'0': 3},
    'silver': {'1': 2},
    'bronze': {'2': 1},
  };
  return v;
}

void main() {
  testWidgets('派员时八名选手每行四名，放大字体仍保持两行', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final store = await _store();
    store.fakeView = {
      ..._selectView(),
      'variant': 'two_player',
      'draft': {
        'teams': {'0': _allIds.take(8).toList()},
      },
    };
    for (final size in [const Size(393, 852), const Size(320, 568)]) {
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = size.width == 320 ? 1.3 : 1;
      await tester.pumpWidget(_app(store));
      await tester.pumpAndSettle();
      final cards = find.byType(AthleteIconTile);
      expect(cards, findsNWidgets(8));
      final rects = [for (var i = 0; i < 8; i++) tester.getRect(cards.at(i))];
      expect(rects[4].top, greaterThan(rects[0].bottom));
      for (var i = 0; i < 4; i++) {
        expect(rects[i].top, rects.first.top);
        expect(rects[i + 4].top, rects[4].top);
        expect(rects[i + 4].left, rects[i].left);
      }
      expect(rects.last.bottom, lessThan(tester.getTopLeft(find.text('确认派出（0/2）')).dy));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('窄屏放大字体时派员标题和操作栏完整显示', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await _store();
    store.fakeView = _selectView();
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(_app(store));
    await tester.pump();
    expect(find.text('我的剩余队伍'), findsOneWidget);
    final last = tester.getRect(find.byType(AthleteIconTile).last);
    expect(last.bottom, lessThan(tester.getTopLeft(find.text('确认派出（0/1）')).dy));
    expect(find.text('确认派出（0/1）'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('标准 6 人轮抽：4 个队伍格/12 张明牌池，底部技能面板按可选取策略显示按钮',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await _store();
    store.fakeView = _draftView();
    await tester.pumpWidget(_app(store));
    await tester.pump();

    expect(find.text('轮抽运动员'), findsOneWidget);
    expect(find.byType(AthleteIconTile), findsNWidgets(12));
    expect(find.byKey(const ValueKey('ma-skill-hint')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-skill-panel')), findsNothing);

    await tester.tap(find.byType(AthleteIconTile).first);
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-skill-panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-skill-select')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ma-skill-select')));
    await tester.pump();
    expect(store.acts, contains('draft_pick'));
    expect(find.byKey(const ValueKey('ma-skill-panel')), findsNothing);

    // 非我的回合：仍可看技能说明，但底部面板不显示“选取这名运动员”。
    final waiting = _draftView();
    (waiting['draft']! as Map<String, Object?>)['current_picker'] = 1;
    store.setView(waiting);
    await tester.pump();
    await tester.tap(find.byType(AthleteIconTile).first);
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-skill-panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-skill-select')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('标准 6 人派员：暗选 1 名，选 1 名后确认按钮可用并回传 select',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await _store();
    store.fakeView = _selectView();
    await tester.pumpWidget(_app(store));
    await tester.pump();

    expect(find.textContaining('暗选 1 名'), findsOneWidget);
    expect(find.text('确认派出（0/1）'), findsOneWidget);
    expect(find.byType(AthleteIconTile), findsNWidgets(4));

    final tile = find.byType(AthleteIconTile).first;
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pump();
    expect(find.byKey(const ValueKey('ma-skill-panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-skill-select')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('ma-skill-select')));
    await tester.tap(find.byKey(const ValueKey('ma-skill-select')));
    await tester.pump();
    expect(find.text('确认派出（1/1）'), findsOneWidget);

    await tester.ensureVisible(find.text('确认派出（1/1）'));
    await tester.tap(find.text('确认派出（1/1）'));
    await tester.pump();
    expect(store.acts, contains('select'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('派员页赛道面取静态赛道定义：第 2 场在本场对局尚未创建时也显示狂野',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await _store();
    final v = _selectView();
    v['race_index'] = 1;
    v['races'] = [
      <String, Object?>{},
      <String, Object?>{},
      <String, Object?>{},
      <String, Object?>{},
    ];
    store.fakeView = v;
    await tester.pumpWidget(_app(store));
    await tester.pump();

    expect(find.textContaining('狂野赛道面'), findsOneWidget);
    expect(find.textContaining('温和赛道面'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('标准 6 人竞速：360×800 与 375×812 底部无溢出，6 个玩家色标与 6 个底座齐全',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final size in const [Size(360, 800), Size(375, 812)]) {
      tester.view.physicalSize = size;
      final store = await _store();
      store.fakeView = _raceView();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(store));
      await tester.pump();

      expect(find.byType(MaRaceBoard), findsOneWidget, reason: '$size board');
      expect(find.byKey(const ValueKey('ma-roll-button')), findsOneWidget,
          reason: '$size roll');
      expect(find.byType(MaRaceWaitingCard), findsNothing, reason: '$size no waiting');
      expect(find.byType(MaRaceActions), findsOneWidget, reason: '$size actions');
      for (var i = 0; i < 6; i++) {
        expect(find.byKey(ValueKey('ma-seat-color-$i')), findsOneWidget,
            reason: '$size seat$i color');
        expect(find.byKey(ValueKey('ma-base-disc-${_raceIds[i]}')), findsOneWidget,
            reason: '$size ${_raceIds[i]} arrow');
        expect(tester.widget<Text>(
          find.byKey(ValueKey('ma-base-seat-${_raceIds[i]}')),
        ).data, '${i + 1}');
      }
      expect(tester.takeException(), isNull, reason: '$size no overflow');
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('标准 6 人单场结算与终局：6 人积分区正常，并列冠军/并列名次正确',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await _store();
    store.fakeView = _raceResultView();
    await tester.pumpWidget(_app(store));
    await tester.pump();
    expect(find.text('第 1 场 · 结算'), findsOneWidget);
    expect(find.byType(Medal), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    // 结算页底部积分板包含全部 6 名玩家。
    await tester.dragUntilVisible(
      find.text('玩家6'),
      find.byType(ListView).first,
      const Offset(0, -160),
    );
    await tester.pump();
    expect(find.text('玩家6'), findsOneWidget);
    expect(tester.takeException(), isNull);

    store.fakeView = {
      'phase': 'final',
      'variant': 'standard',
      'race_index': 3,
      'turn_seat': 0,
      'flow': '',
      'scores': _scores6(),
      'races': _races6(),
      'entries': <Object?>[],
      'pending': <Object?>[],
      'log': <String>[],
    };
    store.gameOverResult = {
      'ranking': [0, 1, 2, 3, 4, 5],
      'totals': {'0': 10, '1': 10, '2': 8, '3': 5, '4': 3, '5': 1},
      'scores': <String, Object?>{},
    };
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(store));
    await tester.pump();

    expect(find.text('终局 · 胡闹运动会'), findsOneWidget);
    expect(find.text('并列冠军！'), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-seat-tie-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-seat-tie-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('ma-seat-tie-2')), findsNothing);
    final medals = tester.widgetList<Medal>(find.byType(Medal)).map((m) => m.rank).toList();
    expect(medals.take(3).toList(), [1, 1, 3]);
    expect(tester.takeException(), isNull);
  });
}
