/// 茶杯头 / 1930s 迪士尼橡皮管漫画风格主题：
/// 做旧奶油纸底、粗墨线描边、硬投影、樱桃红/芥末黄/青绿点缀、圆胖字重。
library;

import 'package:flutter/material.dart';

class Cup {
  static const paper = Color(0xFFF3E7CE); // 做旧奶油纸
  static const paperDark = Color(0xFFE7D6B4);
  static const ink = Color(0xFF201812); // 墨黑
  static const inkSoft = Color(0xFF3A2E22);
  static const cherry = Color(0xFFD7263D); // 樱桃红
  static const mustard = Color(0xFFE8A33D); // 芥末黄
  static const teal = Color(0xFF2A9D8F); // 青绿
  static const sky = Color(0xFF4FA3D1); // 天蓝
  static const grape = Color(0xFF8E5AA8); // 葡萄紫
  static const cream = Color(0xFFFBF3E2);
  static const brown = Color(0xFF6B4A2B);
  static const gold = Color(0xFFE9C46A);
  static const silver = Color(0xFFC9CDD2);
  static const bronze = Color(0xFFCD8B52);
  static const white = Color(0xFFFFFFFF);
  static const gem = Color(0xFF3FA7D6);
  static const pearl = Color(0xFFF6F1E7);

  /// 宝石颜色映射（对决 TokenColor.name）。
  static const Map<String, Color> gemColor = {
    'white': Color(0xFFFBF3E2),
    'blue': sky,
    'green': teal,
    'red': cherry,
    'black': inkSoft,
    'gold': gold,
    'pearl': Color(0xFFF1E4D0),
  };

  /// 宝石中文名。
  static const Map<String, String> gemName = {
    'white': '钻石',
    'blue': '蓝宝石',
    'green': '祖母绿',
    'red': '红宝石',
    'black': '黑宝石',
    'gold': '黄金',
    'pearl': '珍珠',
  };
}

/// 粗墨线 + 硬投影面板装饰。
/// 面板填充统一保证「浅底」：把传入色（常为低透明度点缀色）叠到奶油纸上，
/// 若仍偏深则再提亮，确保深色墨线文字可读（修复深底深字看不清）。
BoxDecoration inkPanel(
    {Color color = Cup.cream,
    double radius = 18,
    double border = 3,
    bool shadow = true}) {
  var fill = Color.alphaBlend(color, Cup.cream);
  if (fill.computeLuminance() < 0.62) {
    fill = Color.alphaBlend(fill.withValues(alpha: 0.22), Cup.cream);
  }
  return BoxDecoration(
    color: fill,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: Cup.ink, width: border),
    boxShadow: shadow
        ? const [BoxShadow(color: Cup.ink, offset: Offset(4, 5), blurRadius: 0)]
        : null,
  );
}

/// 依据底色亮度选可读前景色：浅底用墨黑，深底用奶油白。
Color readableOn(Color bg) =>
    bg.computeLuminance() > 0.55 ? Cup.ink : Cup.cream;

/// 圆胖墨线按钮装饰。
BoxDecoration inkPill({Color color = Cup.mustard, double radius = 30}) =>
    BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: Cup.ink, width: 3),
      boxShadow: const [
        BoxShadow(color: Cup.ink, offset: Offset(3, 4), blurRadius: 0)
      ],
    );

class CupText {
  /// 中文展示字体：华文琥珀（STHupo，随包字体）。
  static const String displayFamily = 'STHupo';

  /// 英文/数字展示字体：Cooper Black（随包字体）。
  static const String latinDisplayFamily = 'CooperBlack';

  static const display = TextStyle(
    fontFamily: displayFamily,
    fontSize: 30,
    fontWeight: FontWeight.w400,
    color: Cup.ink,
    letterSpacing: 1.0,
    height: 1.1,
  );
  static const title = TextStyle(
    fontFamily: displayFamily,
    fontSize: 22,
    fontWeight: FontWeight.w400,
    color: Cup.ink,
    letterSpacing: 0.5,
  );
  static const button = TextStyle(
    fontFamily: displayFamily,
    fontSize: 19,
    fontWeight: FontWeight.w400,
    color: Cup.ink,
    letterSpacing: 1.0,
  );
  static const cardTitle = TextStyle(
    fontFamily: displayFamily,
    fontSize: 20,
    fontWeight: FontWeight.w400,
    color: Cup.ink,
    letterSpacing: 0.8,
  );
  static const latinDisplay = TextStyle(
    fontFamily: latinDisplayFamily,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: Cup.brown,
    letterSpacing: 1.1,
  );
  static const head =
      TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Cup.ink);
  static const body = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: Cup.inkSoft,
      height: 1.35);
  static const label = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w800,
      color: Cup.ink,
      letterSpacing: 0.6);
  static const tiny =
      TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Cup.inkSoft);
}

ThemeData cupheadTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: Cup.paper,
    colorScheme: const ColorScheme.light(
      primary: Cup.cherry,
      secondary: Cup.teal,
      surface: Cup.cream,
      onPrimary: Cup.cream,
      onSurface: Cup.ink,
      error: Cup.cherry,
    ),
    fontFamily: 'Roboto',
  );
  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: Cup.paper,
      foregroundColor: Cup.ink,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: CupText.title,
    ),
    textTheme: base.textTheme.copyWith(
      displaySmall: CupText.display,
      titleLarge: CupText.title,
      titleMedium: CupText.head,
      bodyMedium: CupText.body,
      labelLarge: CupText.label,
      bodySmall: CupText.tiny,
    ),
    dividerTheme: const DividerThemeData(color: Cup.ink, thickness: 2),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Cup.ink,
      contentTextStyle: CupText.body.copyWith(color: Cup.cream),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Cup.ink, width: 2)),
    ),
  );
}
