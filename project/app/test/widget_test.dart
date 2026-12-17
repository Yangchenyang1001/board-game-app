// 应用冒烟测试：mock 设置 + 真实规则资产 → 首页渲染创建/加入入口。
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardgame_app/main.dart';
import 'package:boardgame_app/state/app_store.dart';

void main() {
  testWidgets('首页渲染创建/加入入口，底部导航可进入战绩页', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'nick': '测试员', 'muted': true});
    final store = await AppStore.create();
    expect(store.loadError, isNull, reason: '规则资产应加载成功');
    expect(store.assets, isNotNull);

    await tester.pumpWidget(BoardGameApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('创建房间'), findsOneWidget);
    expect(find.text('加入房间'), findsOneWidget);
    expect(find.text('胡闹运动会'), findsWidgets);
    expect(find.text('璀璨宝石对决'), findsWidgets);
    expect(find.text('战绩'), findsOneWidget);

    await tester.tap(find.text('战绩'));
    await tester.pumpAndSettle();

    expect(find.text('战绩'), findsWidgets);
    expect(find.text('还没有对局记录'), findsOneWidget);
  });
}
