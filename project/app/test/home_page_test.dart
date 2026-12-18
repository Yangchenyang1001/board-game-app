// 首页公告牌：固定一页、可翻面、静音按钮有状态与声音反馈。
// 单独一个测试文件只加载一次 AppStore（SharedPreferences 在首个测试后重新获取会挂起）。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardgame_app/main.dart';
import 'package:boardgame_app/state/app_store.dart';

void main() {
  testWidgets('首页公告牌固定一页、可翻面、静音有反馈', (WidgetTester tester) async {
    const sfxChannel = MethodChannel('boardgame/sfx');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(sfxChannel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(sfxChannel, null));

    SharedPreferences.setMockInitialValues({'nick': '测试员', 'muted': false});
    final store = await AppStore.create();
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(BoardGameApp(store: store));
    await tester.pumpAndSettle();

    // 小屏也不出现滚动容器。
    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(find.text('摆局'), findsOneWidget);

    // 公告牌翻到背面：先起一帧启动 ticker，再推进动画时间。
    await tester.tap(find.text('摆局'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.text('PARTY!'), findsOneWidget);

    // 静音按钮有状态变化与提示。
    await tester.tap(find.byKey(const Key('home-mute')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(store.muted, isTrue);
    expect(find.text('已静音'), findsOneWidget);
  });
}
