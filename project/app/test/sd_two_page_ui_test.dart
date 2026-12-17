// 璀璨宝石对决两页版契约：
// 1) 市场页 5/4/3 三行不横向滚动；公共筹码卡与底部操作托盘分离；
// 2) 筹码页选 3 颗后底部确认，动作上报 take_tokens，清空并回到市场页；
// 3) 卡片右上角徽章顺序：折扣宝石 → 声望 → 王冠，能力图标留在左上角。
import 'package:boardgame_app/net/assets_loader.dart';
import 'package:boardgame_app/state/app_store.dart';
import 'package:boardgame_app/ui/game_shell.dart';
import 'package:boardgame_app/ui/poster_icons.dart';
import 'package:boardgame_app/ui/sd_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSdStore extends AppStore {
  _FakeSdStore(super.prefs);

  Map<String, Object?>? fakeView;
  final List<Map<String, Object?>> calls = [];

  @override
  Map<String, Object?>? get view => fakeView;

  @override
  List<Map<String, Object?>> get players => const [
        {'seat': 0, 'nickname': '玩家1'},
        {'seat': 1, 'nickname': '玩家2'},
      ];

  @override
  int get mySeat => 0;

  @override
  bool get isHost => true;

  @override
  void act(String kind, [Map<String, Object?> payload = const {}]) {
    calls.add({'kind': kind, ...payload});
  }

  void setView(Map<String, Object?> v) {
    fakeView = v;
    notifyListeners();
  }
}

Future<_FakeSdStore> _store() async {
  SharedPreferences.setMockInitialValues({});
  rootBundle.clear();
  final prefs = await SharedPreferences.getInstance();
  final store = _FakeSdStore(prefs);
  store.assets = await loadGameAssets();
  store.muted = true;
  store.sfx.muted = true;
  return store;
}

Map<String, Object?> _sdView(_FakeSdStore store, {String turnStep = 'mandatory'}) {
  final known = {'Carte_35', 'Carte_5', 'Carte_38'};
  final rest = store.assets!.sd.cards.keys.where((id) => !known.contains(id)).toList();
  final row0 = ['Carte_35', 'Carte_5', 'Carte_38', ...rest.take(2)];
  final row1 = rest.skip(2).take(4).toList();
  final row2 = rest.skip(6).take(3).toList();
  const board = <Object?>[
    'blue', 'white', 'red', 'green', 'black',
    'pearl', 'blue', 'white', null, 'red',
    'black', 'red', 'green', 'pearl', 'blue',
    'red', null, 'white', 'gold', null,
    'green', null, null, null, null,
  ];
  return {
    'turn_seat': 0,
    'turn_step': turnStep,
    'extra_turn': false,
    'pending': <String, Object?>{},
    'boards': [
      {
        'seat': 0,
        'tokens': {'white': 2, 'blue': 1, 'pearl': 1},
        'cards': ['Carte_5'],
        'reserved': <String>[],
        'privileges': 2,
        'royals': <String>[],
        'joker_on': <String, String>{},
      },
      {
        'seat': 1,
        'tokens': {'red': 1, 'black': 1},
        'cards': <String>[],
        'reserved': ['hidden'],
        'privileges': 1,
        'royals': <String>[],
        'joker_on': <String, String>{},
      },
    ],
    'market': {
      'rows': [row0, row1, row2],
      'board': board,
      'deck_remaining': [25, 20, 10],
    },
    'log': ['你 拿取了 蓝×1', '对手 预留了 1 张牌'],
  };
}

Future<void> _pumpSd(
  WidgetTester tester,
  _FakeSdStore store, {
  Size size = const Size(375, 812),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
      child: StoreScope(
        store: store,
        child: KeyedSubtree(key: UniqueKey(), child: const SdGamePage()),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('375×812 与 360×800：市场/筹码两页不溢出，筹码卡与底部托盘分离', (tester) async {
    for (final size in const [Size(375, 812), Size(360, 800)]) {
      final store = await _store();
      store.setView(_sdView(store));
      await _pumpSd(tester, store, size: size);

      expect(find.byKey(const ValueKey('sd-market-page')), findsOneWidget);
      expect(find.byKey(const ValueKey('sd-market-card-Carte_35')), findsOneWidget);
      expect(find.byKey(const ValueKey('sd-market-card-Carte_38')), findsOneWidget);
      expect(find.byKey(const ValueKey('sd-action-tray')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('sd-tab-tokens')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sd-tokens-page')), findsOneWidget);
      expect(find.byKey(const ValueKey('sd-token-board-card')), findsOneWidget);
      expect(find.byKey(const ValueKey('sd-token-rules')), findsOneWidget);
      expect(find.byKey(const ValueKey('sd-token-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('sd-token-24')), findsOneWidget);

      final board = tester.getRect(find.byKey(const ValueKey('sd-token-board-card')));
      final tray = tester.getRect(find.byKey(const ValueKey('sd-action-tray')));
      expect(tray.top - board.bottom, greaterThanOrEqualTo(8),
          reason: '公共筹码卡与底部交互托盘必须分开，不能连成一张卡');
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('筹码页：选 3 颗 → 底部确认后上报 take_tokens、清空选择并回到市场页', (tester) async {
    final store = await _store();
    store.setView(_sdView(store));
    await _pumpSd(tester, store);

    await tester.tap(find.byKey(const ValueKey('sd-tab-tokens')));
    await tester.pumpAndSettle();
    for (final i in const [0, 6, 12]) {
      await tester.tap(find.byKey(ValueKey('sd-token-$i')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('已选 3 颗'), findsOneWidget);
    expect(find.byKey(const ValueKey('sd-tab-tokens-badge')), findsOneWidget);
    expect(find.text('拿取 3 颗'), findsOneWidget);

    await tester.tap(find.text('拿取 3 颗'));
    await tester.pumpAndSettle();
    expect(store.calls.last['kind'], 'take_tokens');
    expect((store.calls.last['positions'] as List).cast<int>(), [0, 6, 12]);
    expect(find.byKey(const ValueKey('sd-market-page')), findsOneWidget);
    expect(find.byKey(const ValueKey('sd-tab-tokens-badge')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('市场卡右上角徽章：折扣宝石在前，其后声望、王冠；能力图标在左上角', (tester) async {
    final store = await _store();
    store.setView(_sdView(store));
    await _pumpSd(tester, store);

    const id = 'Carte_38'; // bonus blue×1, prestige 2, crown 1
    final badges = find.byKey(const ValueKey('sd-card-badges-$id'));
    expect(badges, findsOneWidget);
    final card = tester.getRect(find.byKey(const ValueKey('sd-market-card-$id')));
    final row = tester.getRect(badges);
    expect(row.right, closeTo(card.right, 10));
    expect(row.top, lessThan(card.top + card.height / 2));

    final gem = tester.getRect(find.byKey(const ValueKey('sd-bonus-$id-0')));
    final icons = find.descendant(of: badges, matching: find.byType(PosterIcon));
    expect(icons, findsNWidgets(2));
    final prestige = tester.getRect(icons.at(0));
    final crown = tester.getRect(icons.at(1));
    expect(gem.left, lessThan(prestige.left));
    expect(prestige.left, lessThanOrEqualTo(crown.left));

    // 双折扣卡显示 2 颗折扣宝石
    const doubleId = 'Carte_35';
    expect(find.byKey(const ValueKey('sd-bonus-$doubleId-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('sd-bonus-$doubleId-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('sd-bonus-$doubleId-2')), findsNothing);

    // Carte_5 有再动能力：能力图标在左上，不在右上徽章行内
    const abilityId = 'Carte_5';
    expect(find.byKey(const ValueKey('sd-card-ability-$abilityId')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('sd-card-badges-$abilityId')),
        matching: find.byKey(const ValueKey('sd-card-ability-$abilityId')),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('可选补牌步骤：特殊操作区在独立滚动容器中，页面不溢出', (tester) async {
    final store = await _store();
    store.setView(_sdView(store, turnStep: 'optional_refill'));
    await _pumpSd(tester, store);
    expect(find.byKey(const ValueKey('sd-action-tray')), findsOneWidget);
    expect(find.byKey(const ValueKey('sd-action-tray-scroll')), findsOneWidget);
    expect(find.text('补充市场'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
