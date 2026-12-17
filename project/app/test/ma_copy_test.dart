// MA 文案数据与技能面板测试：36 条文案全部去掉 AI/待校验标记、保持压缩长度、
// 关键规则语义未变；技能面板在 360/300 宽下能显示新文案且不溢出。
import 'package:boardgame_app/state/app_store.dart';
import 'package:boardgame_app/ui/athlete_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _renamed = <String, String>{
  'alchemist': '炼金师',
  'dicemonger': '骰贩',
  'huge_baby': '巨婴',
  'lovable_loser': '垫底王',
  'mastermind': '预言家',
  'party_animal': '派对狂',
  'rocket_scientist': '火箭博士',
  'romantic': '恋爱脑',
  'stickler': '较真鬼',
};

Future<AppStore> _store() async {
  SharedPreferences.setMockInitialValues({});
  return AppStore.create();
}

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  // 数据断言和面板渲染放在同一个 testWidgets 里：该文件只加载一次 AppStore，
  // 也避免无界面的首个测试结束后再取 SharedPreferences 造成测试挂起。
  testWidgets('36 条 MA 文案：无 AI 标记、已压缩、技能面板不溢出', (tester) async {
    final store = await _store();
    final athletes = store.assets!.ma.athletes;
    expect(athletes.length, 36);

    for (final entry in _renamed.entries) {
      expect(athletes[entry.key]?.nameZh, entry.value,
          reason: '${entry.key} 应使用简短好懂的新名字');
    }

    for (final a in athletes.values) {
      expect(a.nameZh, isNotEmpty);
      expect(a.nameZh.length, inInclusiveRange(1, 4), reason: a.id);
      expect(a.abilityTextZh, isNotEmpty);
      expect(a.abilityTextZh, isNot(contains('AI')), reason: a.id);
      expect(a.abilityTextZh, isNot(contains('待校验')), reason: a.id);
      expect(a.abilityTextZh, isNot(contains('Warp')), reason: a.id);
      expect(a.abilityTextZh, isNot(contains('主移动')), reason: a.id);
      expect(a.abilityTextZh, isNot(contains('勘误')), reason: a.id);
      expect(a.abilityTextZh.length, lessThanOrEqualTo(55),
          reason: '${a.id} 文案应压缩到技能面板三行内');
    }

    // 压缩不能把关键规则删没：抽查数字、方向、名次、例外。
    expect(athletes['alchemist']!.abilityTextZh, contains('4 格'));
    expect(athletes['gunk']!.abilityTextZh, contains('-1'));
    expect(athletes['huge_baby']!.abilityTextZh, contains('身后一格'));
    expect(athletes['huge_baby']!.abilityTextZh, contains('不算移动'));
    expect(athletes['hypnotist']!.abilityTextZh, contains('不算移动'));
    expect(athletes['rocket_scientist']!.abilityTextZh, contains('双倍'));
    expect(athletes['rocket_scientist']!.abilityTextZh, contains('绊倒'));
    expect(athletes['mastermind']!.abilityTextZh, contains('第 2 名'));
    expect(athletes['stickler']!.abilityTextZh, contains('正好到达终点'));
    expect(athletes['sisyphus']!.abilityTextZh, contains('扣 1 分'));
    expect(athletes['skipper']!.abilityTextZh, contains('左手边'));

    // 技能面板：最长 6 条文案 × 两个宽度，确认换行后不溢出。
    await _setSize(tester, const Size(360, 800));
    final samples = athletes.values.toList()
      ..sort((a, b) => b.abilityTextZh.length.compareTo(a.abilityTextZh.length));
    final picked = samples.take(6).toList();
    for (final width in const [320.0, 280.0]) {
      for (final a in picked) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: AthleteSkillPanel(
                    store: store,
                    id: a.id,
                    onClose: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byKey(const ValueKey('ma-skill-panel')), findsOneWidget);
        expect(find.text(a.abilityTextZh), findsOneWidget, reason: a.id);
        expect(tester.takeException(), isNull, reason: '${a.id} @ $width');
      }
    }
  });
}
