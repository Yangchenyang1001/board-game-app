/// 璀璨宝石对决占位贴图：宝石精灵 + 卡面。
/// 优先加载 assets/art/sd/gems|cards 下的真 PNG；缺图时 errorBuilder 回退
/// 程序化矢量（海报风配色），并带「占位」角标。将来把 PNG 丢进对应目录即自动覆盖。
library;

import 'package:flutter/material.dart';

import '../theme/poster_theme.dart';

/// 宝石中文名（与对决 TokenColor.name 对应）。
const Map<String, String> _kGemNames = {
  'white': '钻石',
  'blue': '蓝宝石',
  'green': '祖母绿',
  'red': '红宝石',
  'black': '黑宝石',
  'gold': '黄金',
  'pearl': '珍珠',
};

const Map<String, Color> _kGemColors = {
  'white': Poster.cream,
  'blue': Poster.blue,
  'green': Color(0xFF2F7D5B),
  'red': Poster.red,
  'black': Poster.inkSoft,
  'gold': Poster.yellow,
  'pearl': Color(0xFFF1E4D0),
};

/// 宝石精灵：真 PNG 优先，缺图回退程序化矢量宝石。
/// [badge]=true 时右上角加奶油底墨边「占位」角标。
class GemSprite extends StatelessWidget {
  final String color;
  final double size;
  final bool badge;
  const GemSprite(
      {super.key, required this.color, this.size = 24, this.badge = false});

  @override
  Widget build(BuildContext context) {
    Widget img = Image.asset(
      'assets/art/sd/gems/$color.png',
      width: size,
      height: size,
      errorBuilder: (_, __, ___) => _ProceduralGem(color: color, size: size),
    );
    if (badge) {
      img = Stack(clipBehavior: Clip.none, children: [
        img,
        Positioned(right: -2, top: -4, child: _placeholderBadge()),
      ]);
    }
    return Semantics(label: _kGemNames[color] ?? color, child: img);
  }
}

/// 卡图有效画面纵向范围：源图 300×420，上下奶油白带占 y=64..356，
/// 有效区高 292，故铺满卡片时按 420/292 放大并从中心裁掉白带与两侧。
const double _kCardArtContentScale = 420 / 292;

/// 卡面：真 PNG 优先（裁掉上下白带后铺满），缺图回退占位卡面。
/// 占位卡面 = 奶油底 + 墨边 + 居中大宝石（bonus 色，无 bonus 按等级 L1→green/L2→blue/L3→red）
/// + 左下 L$level + 右上「占位」角标。
class SdCardArt extends StatefulWidget {
  final String cardId;
  final int level;
  final String? bonusColor;
  final double width;
  final double height;
  const SdCardArt(
      {super.key,
      required this.cardId,
      required this.level,
      this.bonusColor,
      this.width = 64,
      this.height = 72});

  @override
  State<SdCardArt> createState() => _SdCardArtState();
}

class _SdCardArtState extends State<SdCardArt> {
  bool _failed = false;

  @override
  Widget build(BuildContext context) {
    if (_failed) return _placeholderCard();
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: ClipRect(
        child: Transform.scale(
          scale: _kCardArtContentScale,
          alignment: Alignment.center,
          child: Image.asset(
            'assets/art/sd/cards/${widget.cardId}.png',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && !_failed) {
                  setState(() => _failed = true);
                }
              });
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
  }

  Widget _placeholderCard() {
    final gem = widget.bonusColor ??
        (widget.level >= 3
            ? 'red'
            : widget.level == 2
                ? 'blue'
                : 'green');
    return LayoutBuilder(builder: (context, cons) {
      // Expanded 等紧约束下用实际尺寸；松约束（如弹窗预览）用 width/height 参数。
      final w = cons.hasTightWidth ? cons.maxWidth : widget.width;
      final h = cons.hasTightHeight ? cons.maxHeight : widget.height;
      final gemSize = (w < h ? w : h) * 0.5;
      return Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: Poster.cream,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Poster.ink, width: 2),
        ),
        child: Stack(children: [
          Center(child: GemSprite(color: gem, size: gemSize)),
          Positioned(
            left: 3,
            bottom: 1,
            child: Text(
              'L${widget.level}',
              style: PosterText.stubNo
                  .copyWith(fontSize: 10, color: Poster.ink, height: 1.1),
            ),
          ),
          Positioned(right: 2, top: 2, child: _placeholderBadge()),
        ]),
      );
    });
  }
}

/// 奶油底墨边「占位」角标。
Widget _placeholderBadge() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
      decoration: BoxDecoration(
        color: Poster.cream,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Poster.ink, width: 1),
      ),
      child: Text(
        '占位',
        style: PosterText.stubNo
            .copyWith(fontSize: 9, color: Poster.ink, height: 1.1),
      ),
    );

/// 缺图回退：程序化矢量宝石（CustomPaint，海报风配色）。
class _ProceduralGem extends StatelessWidget {
  final String color;
  final double size;
  const _ProceduralGem({required this.color, required this.size});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _GemPainter(color)),
      );
}

class _GemPainter extends CustomPainter {
  final String color;
  _GemPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final base = _kGemColors[color] ?? Poster.yellow;
    final light = Color.lerp(base, Poster.cream, 0.5)!;
    final dark = Color.lerp(base, Poster.ink, 0.35)!;
    final strokeW = (s * 0.08).clamp(1.0, 2.0).toDouble();
    final outline = Paint()
      ..color = Poster.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeJoin = StrokeJoin.round;
    final facet = Paint()
      ..color = Poster.ink.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW * 0.5;
    Offset p(double x, double y) => Offset(x * s, y * s);
    Path poly(List<Offset> pts) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final pt in pts.skip(1)) {
        path.lineTo(pt.dx, pt.dy);
      }
      return path..close();
    }

    void fill(List<Offset> pts, Color c) =>
        canvas.drawPath(poly(pts), Paint()..color = c);

    switch (color) {
      case 'white': // 钻石明亮式：五角轮廓 + 台面/冠部/亭部切面
        final o = [
          p(0.22, 0.16),
          p(0.78, 0.16),
          p(0.96, 0.42),
          p(0.50, 0.95),
          p(0.04, 0.42)
        ];
        fill(o, base);
        fill([p(0.04, 0.42), p(0.96, 0.42), p(0.50, 0.95)], dark); // 亭部压暗
        final table = [
          p(0.32, 0.26),
          p(0.68, 0.26),
          p(0.78, 0.42),
          p(0.22, 0.42)
        ];
        fill(table, light); // 台面提亮
        canvas.drawPath(poly(table), facet);
        for (final pair in [
          [p(0.22, 0.16), p(0.22, 0.42)],
          [p(0.78, 0.16), p(0.78, 0.42)],
          [p(0.22, 0.42), p(0.50, 0.95)],
          [p(0.78, 0.42), p(0.50, 0.95)],
          [p(0.50, 0.42), p(0.50, 0.95)],
        ]) {
          canvas.drawLine(pair[0], pair[1], facet);
        }
        canvas.drawPath(poly(o), outline);
      case 'pearl': // 圆珠 + 左上高光 + 底暗弧
        final c = p(0.5, 0.52);
        final r = s * 0.42;
        canvas.drawCircle(c, r, Paint()..color = base);
        canvas.drawArc(
            Rect.fromCircle(center: c, radius: r * 0.86),
            0.35,
            2.4,
            false,
            Paint()
              ..color = dark
              ..style = PaintingStyle.stroke
              ..strokeWidth = s * 0.07
              ..strokeCap = StrokeCap.round);
        canvas.drawCircle(p(0.36, 0.36), s * 0.10, Paint()..color = light);
        canvas.drawCircle(c, r, outline);
      case 'gold': // 圆币 + 内环 + 高光
        final c = p(0.5, 0.5);
        final r = s * 0.44;
        canvas.drawCircle(c, r, Paint()..color = base);
        canvas.drawCircle(
            c,
            r * 0.66,
            Paint()
              ..color = dark
              ..style = PaintingStyle.stroke
              ..strokeWidth = s * 0.05);
        canvas.drawArc(
            Rect.fromCircle(center: c, radius: r * 0.82),
            -2.6,
            1.0,
            false,
            Paint()
              ..color = light
              ..style = PaintingStyle.stroke
              ..strokeWidth = s * 0.07
              ..strokeCap = StrokeCap.round);
        canvas.drawCircle(c, r, outline);
      default: // 其余（blue/green/red/black）：六角祖母绿切工
        final o = [
          p(0.30, 0.07),
          p(0.70, 0.07),
          p(0.95, 0.50),
          p(0.70, 0.93),
          p(0.30, 0.93),
          p(0.05, 0.50)
        ];
        final t = [
          p(0.40, 0.28),
          p(0.60, 0.28),
          p(0.72, 0.50),
          p(0.60, 0.72),
          p(0.40, 0.72),
          p(0.28, 0.50)
        ];
        fill(o, base);
        fill([o[0], o[1], t[1], t[0]], light); // 顶亮切面
        fill([o[3], o[4], t[4], t[3]], dark); // 底暗切面
        fill(t, Color.lerp(base, Poster.cream, 0.22)!); // 内台面
        for (var i = 0; i < 6; i++) {
          canvas.drawLine(o[i], t[i], facet);
        }
        canvas.drawPath(poly(t), facet);
        canvas.drawPath(poly(o), outline);
    }
  }

  @override
  bool shouldRepaint(covariant _GemPainter old) => old.color != color;
}
