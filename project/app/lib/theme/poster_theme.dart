/// 编辑海报风（v5 首页基准）设计令牌与通用装饰。
/// 规范见 docs/05-design/ui-style-spec.md：
/// 界面 = 编辑海报风（大色块、粗墨线、硬投影、票据/贴纸）；
/// 动效与贴图 = 沿用茶杯头 / 1930s rubber-hose（见 cuphead_theme.dart 与旧美术文档）。
library;

import 'package:flutter/material.dart';

/// 编辑海报风色板（对比度审计见 ui-style-spec.md §2）。
class Poster {
  static const orange = Color(0xFFFF5A1A);
  static const paper = Color(0xFFF7F2E6);
  static const cream = Color(0xFFFBF7EC);
  static const ink = Color(0xFF141414);
  static const inkSoft = Color(0xFF2B2620);
  static const yellow = Color(0xFFFFD21E);
  static const yellowDeep = Color(0xFFF2BE08);
  static const blue = Color(0xFF1F44D9);
  static const blueDeep = Color(0xFF1736B8);
  static const red = Color(0xFFFF2D2D);
  static const accent = Color(0xFFCC3E0A);
  static const cap = Color(0xFF4A4036);
  static const en = Color(0xFF3E352C);
  /// 银筹码（计分板硬币）。
  static const silver = Color(0xFFC9C0AE);

  /// 2.5D 骰子。
  static const dieFront = cream;
  static const dieLeftA = Color(0xFFE2D2B4);
  static const dieLeftB = Color(0xFFECDFC6);
  static const dieBottomA = Color(0xFFC9B28B);
  static const dieBottomB = Color(0xFFDECCA9);
  static const dieJuncA = Color(0xFFF3E8D3);
  static const dieJuncB = Color(0xFFE6D6B8);
  static const dieSeam = Color(0xFF3A2F24);

  // 尺寸令牌
  static const border = 2.5;
  static const radiusPanel = 14.0;
  static const radiusButton = 12.0;
  static const radiusMini = 10.0;
  static const radiusTag = 8.0;
  static const pagePadding = 24.0;
  static const dockHeight = 72.0;
  static const touch = 44.0;

  static const shadowHard = [BoxShadow(color: ink, offset: Offset(4, 5), blurRadius: 0)];
  static const shadowHero = [BoxShadow(color: ink, offset: Offset(5, 6), blurRadius: 0)];
  static const shadowTag = [BoxShadow(color: ink, offset: Offset(2.5, 3), blurRadius: 0)];
  static const shadowSticker = [BoxShadow(color: ink, offset: Offset(2, 2), blurRadius: 0)];
  static const shadowAccent = [BoxShadow(color: accent, offset: Offset(2, 2), blurRadius: 0)];

  // v6 奶油反光按钮渐变（第 1 档、中间、第 3 档）
  static const glossInkTop = Color(0xFF3A3026);
  static const glossInkMid = Color(0xFF1F1812);
  static const glossInkDeep = Color(0xFF0F0C09);
  static const glossMiniTop = Color(0xFF33291F);
  static const glossMiniMid = Color(0xFF1D1611);
  static const glossMiniDeep = Color(0xFF100D0A);
  static const glossYellowLight = Color(0xFFFFE15A);
  static const dockTop = Color(0xFF1F1812);
}

/// 编辑海报风文字样式：标题/标签用华文琥珀（仅 w400），拉丁数据用 Cooper Black，正文用随包 Noto Sans SC。
class PosterText {
  static const titleFamily = 'STHupo';
  static const dataFamily = 'CooperBlack';
  static const bodyFamily = 'NotoSansSC';
  static const bodyFallback = <String>['Noto Sans SC', 'Microsoft YaHei'];

  static const hero = TextStyle(
    fontFamily: titleFamily,
    fontSize: 48,
    height: 1.05,
    fontWeight: FontWeight.w400,
    color: Poster.ink,
  );
  static const sticker = TextStyle(
    fontFamily: titleFamily,
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w400,
    color: Poster.ink,
  );
  static const button = TextStyle(
    fontFamily: titleFamily,
    fontSize: 18,
    height: 1.1,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.6,
    color: Poster.cream,
  );
  static const sectionTag = TextStyle(
    fontFamily: titleFamily,
    fontSize: 15,
    height: 1.1,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.6,
    color: Poster.ink,
  );
  static const cardTitle = TextStyle(
    fontFamily: titleFamily,
    fontSize: 20,
    height: 1.2,
    fontWeight: FontWeight.w400,
    color: Poster.ink,
  );
  static const mini = TextStyle(
    fontFamily: titleFamily,
    fontSize: 13,
    height: 1.1,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.2,
    color: Poster.ink,
  );
  static const caption = TextStyle(
    fontFamily: bodyFamily,
    fontFamilyFallback: bodyFallback,
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.96,
    color: Poster.cap,
  );
  static const body = TextStyle(
    fontFamily: bodyFamily,
    fontFamilyFallback: bodyFallback,
    fontSize: 13.5,
    height: 1.5,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    color: Poster.ink,
  );
  static const pill = TextStyle(
    fontFamily: bodyFamily,
    fontFamilyFallback: bodyFallback,
    fontSize: 12,
    height: 1.0,
    fontWeight: FontWeight.w800,
    color: Poster.ink,
  );
  static const label = TextStyle(
    fontFamily: bodyFamily,
    fontFamilyFallback: bodyFallback,
    fontSize: 12,
    height: 1.0,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.2,
    color: Poster.ink,
  );
  static const dock = TextStyle(
    fontFamily: bodyFamily,
    fontFamilyFallback: bodyFallback,
    fontSize: 12,
    height: 1.0,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.3,
    color: Poster.cream,
  );

  // Cooper Black 数据字
  static const data = TextStyle(
    fontFamily: dataFamily,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.96,
    color: Poster.ink,
  );
  static const cardEn = TextStyle(
    fontFamily: dataFamily,
    fontSize: 12,
    height: 1.2,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.96,
    color: Poster.en,
  );
  static const countNum = TextStyle(
    fontFamily: dataFamily,
    fontSize: 18,
    height: 1.0,
    fontWeight: FontWeight.w400,
    color: Poster.ink,
  );
  static const stubNo = TextStyle(
    fontFamily: dataFamily,
    fontSize: 10,
    height: 1.0,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.6,
  );
  static const stubCode = TextStyle(
    fontFamily: dataFamily,
    fontSize: 24,
    height: 1.0,
    fontWeight: FontWeight.w400,
  );
  static const serial = TextStyle(
    fontFamily: dataFamily,
    fontSize: 9,
    height: 1.0,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.54,
  );
  static const admit = TextStyle(
    fontFamily: dataFamily,
    fontSize: 8,
    height: 1.0,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.48,
    color: Poster.cream,
  );
  static const heroTab = TextStyle(
    fontFamily: dataFamily,
    fontSize: 10,
    height: 1.0,
    fontWeight: FontWeight.w400,
    letterSpacing: 1.0,
    color: Poster.cream,
  );
}

/// 面板/按钮/标签的硬投影装饰（全部 blur = 0）。
class PosterDecoration {
  static BoxDecoration panel({double radius = Poster.radiusPanel, List<BoxShadow> shadow = Poster.shadowHard, Color color = Poster.paper}) =>
      BoxDecoration(
        // 半透明面板必须先把底色合成到纸张色；否则硬投影会透过面板，深底深字。
        color: color.a >= 1 ? color : Color.alphaBlend(color, Poster.paper),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Poster.ink, width: Poster.border),
        boxShadow: shadow,
      );

  static BoxDecoration solidButton({required Color color, double radius = Poster.radiusButton}) => BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Poster.ink, width: Poster.border),
        boxShadow: Poster.shadowHard,
      );

  static BoxDecoration tag({Color color = Poster.yellow}) => BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(Poster.radiusTag),
        border: Border.all(color: Poster.ink, width: Poster.border),
        boxShadow: const [
          BoxShadow(color: Poster.ink, offset: Offset(2.5, 3), spreadRadius: 1.5),
          BoxShadow(color: Poster.cream, spreadRadius: 1.5),
        ],
      );

  static BoxDecoration pill({Color color = Poster.cream}) => BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Poster.ink, width: 2),
      );

  static BoxDecoration mini({required Color color}) => BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(Poster.radiusMini),
        border: Border.all(color: Poster.ink, width: 2),
      );

  static BoxDecoration sticker({
    Color color = Poster.yellow,
    double radius = 6,
    List<BoxShadow> shadow = const [
      BoxShadow(color: Poster.ink, offset: Offset(2, 2), spreadRadius: 1.5),
      BoxShadow(color: Poster.cream, spreadRadius: 1.5),
    ],
  }) =>
      BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Poster.ink, width: 2),
        boxShadow: shadow,
      );
}

/// 虚线（横/竖），用于分组线、票根撕线、便签提示线。
class PosterDashed extends StatelessWidget {
  const PosterDashed({
    super.key,
    this.axis = Axis.horizontal,
    this.color = Poster.ink,
    this.thickness = 2,
    this.dash = 4,
    this.gap = 4,
  });

  final Axis axis;
  final Color color;
  final double thickness;
  final double dash;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedPainter(axis: axis, color: color, thickness: thickness, dash: dash, gap: gap),
      child: axis == Axis.horizontal
          ? SizedBox(height: thickness, width: double.infinity)
          : SizedBox(width: thickness, height: double.infinity),
    );
  }
}

class _DashedPainter extends CustomPainter {
  _DashedPainter({required this.axis, required this.color, required this.thickness, required this.dash, required this.gap});
  final Axis axis;
  final Color color;
  final double thickness;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.butt;
    final length = axis == Axis.horizontal ? size.width : size.height;
    var pos = 0.0;
    while (pos < length) {
      final end = (pos + dash).clamp(0.0, length);
      if (axis == Axis.horizontal) {
        canvas.drawLine(Offset(pos, thickness / 2), Offset(end, thickness / 2), paint);
      } else {
        canvas.drawLine(Offset(thickness / 2, pos), Offset(thickness / 2, end), paint);
      }
      pos += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedPainter old) =>
      old.axis != axis || old.color != color || old.thickness != thickness || old.dash != dash || old.gap != gap;
}
