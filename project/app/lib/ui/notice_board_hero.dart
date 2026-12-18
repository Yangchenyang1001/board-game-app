/// 首页主视觉：挂在墙上的双面公告牌（正面「摆局 / TableUp」↔ 背面「桌游派对」）。
/// 设计稿见 docs/05-design/mockups/p1-home-v8/index.html。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/poster_theme.dart';
import 'die_button.dart';

class NoticeBoardHero extends StatefulWidget {
  const NoticeBoardHero({super.key, required this.onRoll});

  /// 点右下角骰子时回调（由首页播放骰子音效）。
  final VoidCallback onRoll;

  @override
  State<NoticeBoardHero> createState() => _NoticeBoardHeroState();
}

class _NoticeBoardHeroState extends State<NoticeBoardHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flip = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  );

  bool get _showBack => _flip.value > 0.5;

  void _toggle() {
    if (MediaQuery.of(context).disableAnimations) {
      _flip.value = _showBack ? 0 : 1;
      return;
    }
    if (_showBack) {
      _flip.reverse();
    } else {
      _flip.forward();
    }
  }

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 公告牌是固定版式的装饰画，限制文字放大避免把纸面撑破。
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.05,
      child: SizedBox(
        height: 232,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: SizedBox(
                  width: 306,
                  height: 214,
                  child: Center(
                    child: Transform.rotate(
                      angle: -1.4 * math.pi / 180,
                      child: Transform.scale(
                        scale: 1.4434,
                        child:
                            SizedBox(width: 212, height: 148, child: _stage()),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Positioned(top: 4, right: 6, child: _FlipCue()),
          ],
        ),
      ),
    );
  }

  Widget _stage() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Semantics(
            button: true,
            label: '摆局 TableUp，轻点翻面查看桌游派对',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _toggle,
                child: AnimatedBuilder(
                  animation: _flip,
                  builder: (context, _) {
                    final back = _showBack;
                    final angle = _flip.value * math.pi + (back ? math.pi : 0);
                    final transform = Matrix4.identity()
                      ..setEntry(3, 2, 0.001)
                      ..rotateY(angle);
                    return Transform(
                      alignment: Alignment.center,
                      transform: transform,
                      child: back ? const _BoardBack() : const _BoardFront(),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        // 图钉与骰子不参与翻面。
        Positioned(
          top: 2,
          left: 0,
          right: 0,
          child: Center(
            child: Transform.rotate(
              angle: -16 * math.pi / 180,
              child: Container(
                width: 28,
                height: 10,
                decoration: BoxDecoration(
                  color: Poster.ink.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: Poster.ink.withValues(alpha: 0.3),
                      blurRadius: 2.5,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const Positioned(
          top: -7,
          left: 0,
          right: 0,
          child: Center(child: _Pin()),
        ),
        Positioned(
          right: -5,
          bottom: -2,
          child: Transform.rotate(
            angle: 4 * math.pi / 180,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Transform.rotate(
                  angle: -3 * math.pi / 180,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 5, right: 2),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                    decoration: BoxDecoration(
                      color: Poster.ink,
                      border: Border.all(color: Poster.cream, width: 1.2),
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: const [
                        BoxShadow(color: Poster.ink, spreadRadius: 1.2),
                      ],
                    ),
                    child: Text(
                      '点我掷骰',
                      style: TextStyle(
                        color: Poster.cream,
                        fontSize: 7.5,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        fontFamily: PosterText.bodyFamily,
                      ),
                    ),
                  ),
                ),
                DieButton(size: 46, showHint: false, onRoll: widget.onRoll),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FlipCue extends StatelessWidget {
  const _FlipCue();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Transform.rotate(
        angle: -3 * math.pi / 180,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.refresh_rounded, size: 13, color: Poster.ink),
            const SizedBox(width: 2),
            Text(
              '点击翻转',
              style: TextStyle(
                color: Poster.ink,
                fontSize: 11,
                height: 1,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.2,
                fontFamily: PosterText.bodyFamily,
                shadows: [
                  Shadow(
                    color: Colors.white.withValues(alpha: 0.35),
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Poster.ink, width: 2),
        gradient: const RadialGradient(
          center: Alignment(-0.3, -0.4),
          radius: 0.95,
          colors: [
            Color(0xFFFFB4A8),
            Color(0xFFE8473A),
            Color(0xFFA82016),
            Color(0xFF6F130D)
          ],
          stops: [0.08, 0.35, 0.72, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: Poster.ink.withValues(alpha: 0.55),
            offset: const Offset(1.5, 2),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: 4,
            top: 3,
            child: Transform.rotate(
              angle: -28 * math.pi / 180,
              child: Container(
                width: 8,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
          Center(
            child: Container(
              width: 3,
              height: 3,
              decoration: BoxDecoration(
                color: Poster.ink.withValues(alpha: 0.55),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const _paperFront = Color(0xFFFFFDF5);
const _paperBack = Color(0xFFFFD21E);
const _paperInkSoft = Color(0xFF6B533B);
const _woodDepth = Color(0xFF7A4528);
const _woodRope = Color(0xFF8A5635);
const _woodKnot = Color(0xFF6D4127);
const _woodGrainLight = Color(0xFFE7A56E);
const _woodGrainDark = Color(0xFF9F6038);
const _woodGrain = Color(0xFFAB6A41);
const _woodCrack = Color(0xFF87512F);
const _tapeOrange = Color(0xFFFF9A66);
const _tapeBlue = Color(0xFF4F70E8);
const _tapeBlueLight = Color(0xFFBFD0FF);

class _BoardFront extends StatelessWidget {
  const _BoardFront();

  @override
  Widget build(BuildContext context) {
    return _BoardFace(
      painter: const _BoardWoodPainter(),
      paper: Transform.translate(
        offset: const Offset(0, -1),
        child: Transform.rotate(
          angle: -1.2 * math.pi / 180,
          child: const _FrontSheet(),
        ),
      ),
    );
  }
}

class _BoardBack extends StatelessWidget {
  const _BoardBack();

  @override
  Widget build(BuildContext context) {
    return _BoardFace(
      painter: const _BoardWoodPainter(),
      paper: Transform.translate(
        offset: const Offset(0, 1),
        child: Transform.rotate(
          angle: 1.1 * math.pi / 180,
          child: const _BackSheet(),
        ),
      ),
    );
  }
}

class _BoardFace extends StatelessWidget {
  const _BoardFace({required this.painter, required this.paper});
  final CustomPainter painter;
  final Widget paper;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: CustomPaint(painter: painter)),
        Positioned(left: 21, right: 21, top: 14, bottom: 10, child: paper),
      ],
    );
  }
}

class _SheetBase extends StatelessWidget {
  const _SheetBase({required this.color, required this.child});
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: Poster.ink, width: 2.5),
        borderRadius: BorderRadius.zero,
        boxShadow: const [
          BoxShadow(color: Poster.ink, offset: Offset(3, 3.5)),
        ],
      ),
      child: child,
    );
  }
}

class _FrontSheet extends StatelessWidget {
  const _FrontSheet();

  @override
  Widget build(BuildContext context) {
    return _SheetBase(
      color: _paperFront,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: 3,
            top: 3,
            width: 52,
            height: 52,
            child: ClipOval(
              child: CustomPaint(
                painter: _HalftonePainter(
                    color: Poster.orange.withValues(alpha: 0.24)),
              ),
            ),
          ),
          Positioned(left: 10, top: 8, child: _NoticeTag()),
          Positioned(
            left: 10,
            top: 20,
            child: Text(
              '摆局',
              style: TextStyle(
                fontFamily: PosterText.titleFamily,
                fontSize: 50,
                height: 0.86,
                letterSpacing: 1,
                color: Poster.ink,
                shadows: const [
                  Shadow(color: Poster.yellow, offset: Offset(2.5, 2.5)),
                ],
              ),
            ),
          ),
          Positioned(
            right: 5,
            top: 23,
            child: Transform.rotate(
              angle: -12 * math.pi / 180,
              child: const _Stamp(),
            ),
          ),
          const Positioned(
            left: 11,
            top: 72,
            child: Text(
              '一桌好友 · 马上开局',
              style: TextStyle(
                fontFamily: PosterText.bodyFamily,
                fontSize: 9.5,
                height: 1.2,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.15,
                color: _paperInkSoft,
              ),
            ),
          ),
          Positioned(
            left: 10,
            bottom: 7,
            child: Transform.rotate(
              angle: -2 * math.pi / 180,
              child: const _EnSticker(),
            ),
          ),
          const Positioned(left: -10, top: -6, child: _Tape(blue: false)),
        ],
      ),
    );
  }
}

class _BackSheet extends StatelessWidget {
  const _BackSheet();

  @override
  Widget build(BuildContext context) {
    return _SheetBase(
      color: _paperBack,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 0,
            bottom: 0,
            width: 70,
            height: 60,
            child: ClipOval(
              child: CustomPaint(
                painter: _HalftonePainter(
                  color: Color(0x2E141414),
                  spacing: 6.5,
                  radius: 1.3,
                ),
              ),
            ),
          ),
          const Positioned(
            left: 8,
            right: 8,
            top: 1.5,
            height: 10,
            child: CustomPaint(painter: _BuntingPainter()),
          ),
          Positioned(
            right: 8,
            top: 10,
            child: Transform.rotate(
              angle: 6 * math.pi / 180,
              child: const _PartyBadge(),
            ),
          ),
          Positioned(
            left: 10.5,
            top: 31,
            width: 149,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontFamily: PosterText.titleFamily,
                    fontSize: 36,
                    height: 1,
                    letterSpacing: 0.2,
                    color: Poster.ink,
                    shadows: const [
                      Shadow(color: Color(0xD9FBF7EC), offset: Offset(2, 2)),
                    ],
                  ),
                  children: [
                    const TextSpan(text: '桌游'),
                    TextSpan(
                        text: '派对',
                        style: const TextStyle(color: Poster.accent)),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 10,
            top: 72,
            child: Transform.rotate(
              angle: -1 * math.pi / 180,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: Poster.cream,
                  border: Border.all(color: Poster.ink, width: 1.8),
                  boxShadow: const [
                    BoxShadow(color: Poster.ink, offset: Offset(2, 2)),
                  ],
                ),
                child: Text(
                  '和好友在同一 Wi-Fi 下开局',
                  style: TextStyle(
                    fontFamily: PosterText.bodyFamily,
                    fontSize: 9.5,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.1,
                    color: Poster.ink,
                  ),
                ),
              ),
            ),
          ),
          const Positioned(left: -10, top: -6, child: _Tape(blue: true)),
        ],
      ),
    );
  }
}

class _NoticeTag extends StatelessWidget {
  const _NoticeTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: Poster.ink,
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        '公告',
        style: TextStyle(
          color: Poster.cream,
          fontSize: 8.5,
          height: 1,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
          fontFamily: PosterText.bodyFamily,
        ),
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Poster.accent, width: 2),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '开桌',
            style: TextStyle(
              color: Poster.accent,
              fontSize: 9.5,
              height: 1.05,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.7,
              fontFamily: PosterText.bodyFamily,
            ),
          ),
          Text(
            'OPEN',
            style: TextStyle(
              color: Poster.accent,
              fontSize: 5.8,
              height: 1.05,
              letterSpacing: 0.1,
              fontFamily: PosterText.dataFamily,
            ),
          ),
        ],
      ),
    );
  }
}

class _EnSticker extends StatelessWidget {
  const _EnSticker();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Poster.yellow,
        border: Border.all(color: Poster.ink, width: 2),
        boxShadow: const [BoxShadow(color: Poster.ink, offset: Offset(2, 2))],
      ),
      child: Text(
        'TableUp',
        style: TextStyle(
          fontFamily: PosterText.dataFamily,
          fontSize: 16,
          height: 1,
          letterSpacing: 0.2,
          color: Poster.ink,
        ),
      ),
    );
  }
}

class _PartyBadge extends StatelessWidget {
  const _PartyBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 18,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Poster.orange,
        border: Border.all(color: Poster.ink, width: 1.6),
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(color: Poster.ink, offset: Offset(1.5, 1.5))
        ],
      ),
      child: Text(
        'PARTY!',
        style: TextStyle(
          fontFamily: PosterText.dataFamily,
          fontSize: 7,
          height: 1,
          letterSpacing: 0.1,
          color: Poster.cream,
        ),
      ),
    );
  }
}

class _Tape extends StatelessWidget {
  const _Tape({required this.blue});

  final bool blue;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -30 * math.pi / 180,
      child: Container(
        width: 32,
        height: 10,
        decoration: BoxDecoration(
          border: Border.all(color: Poster.ink, width: 1.5),
          boxShadow: const [
            BoxShadow(color: Poster.ink, offset: Offset(1.5, 1.5))
          ],
        ),
        child: CustomPaint(
          painter: _TapePainter(
            a: blue ? _tapeBlue : _tapeOrange,
            b: blue ? _tapeBlueLight : Poster.yellow,
          ),
        ),
      ),
    );
  }
}

class _TapePainter extends CustomPainter {
  const _TapePainter({required this.a, required this.b});
  final Color a;
  final Color b;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = b);
    final p = Paint()..color = a;
    // 45° 斜纹，间距 5。
    for (double x = -size.height; x < size.width + size.height; x += 5) {
      final path = Path()
        ..moveTo(x, 0)
        ..lineTo(x + 2.5, 0)
        ..lineTo(x + 2.5 + size.height, size.height)
        ..lineTo(x + size.height, size.height)
        ..close();
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      canvas.drawPath(path, p);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _TapePainter old) => old.a != a || old.b != b;
}

class _HalftonePainter extends CustomPainter {
  const _HalftonePainter({
    required this.color,
    this.spacing = 6,
    this.radius = 1.2,
  });
  final Color color;
  final double spacing;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    for (double y = radius; y < size.height; y += spacing) {
      for (double x = radius; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), radius, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HalftonePainter old) =>
      old.color != color || old.spacing != spacing || old.radius != radius;
}

class _BuntingPainter extends CustomPainter {
  const _BuntingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Poster.ink.withValues(alpha: 0.5)
      ..strokeWidth = 1.3;
    canvas.drawLine(const Offset(0, 0.6), Offset(size.width, 0.6), line);
    for (var i = 0; i < 6; i++) {
      final cx = size.width * (i + 0.5) / 6;
      final color =
          i % 2 == 1 ? Poster.orange : (i % 3 == 2 ? Poster.blue : Poster.ink);
      final path = Path()
        ..moveTo(cx - 3.6, 1)
        ..lineTo(cx + 3.6, 1)
        ..lineTo(cx, 7.2)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _BuntingPainter old) => false;
}

class _BoardWoodPainter extends CustomPainter {
  const _BoardWoodPainter();

  static Path _silhouette() => Path()
    ..moveTo(7, 10)
    ..lineTo(188, 10)
    ..lineTo(188, 34.4)
    ..lineTo(190, 34.4)
    ..lineTo(190, 58.8)
    ..lineTo(189, 58.8)
    ..lineTo(189, 83.2)
    ..lineTo(188, 83.2)
    ..lineTo(188, 107.6)
    ..lineTo(190, 107.6)
    ..lineTo(190, 132)
    ..lineTo(6, 132)
    ..lineTo(6, 107.6)
    ..lineTo(3, 107.6)
    ..lineTo(3, 83.2)
    ..lineTo(9, 83.2)
    ..lineTo(9, 58.8)
    ..lineTo(4, 58.8)
    ..lineTo(4, 34.4)
    ..lineTo(7, 34.4)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 196;
    final sy = size.height / 132;
    canvas.save();
    canvas.scale(sx, sy);
    final path = _silhouette();

    // 木牌厚度（深色侧边）与外投影。
    canvas.save();
    canvas.translate(4.5, 5);
    canvas.drawPath(path, Paint()..color = _woodDepth);
    canvas.restore();
    canvas.save();
    canvas.translate(2, 2);
    canvas.drawPath(path, Paint()..color = Poster.ink);
    canvas.restore();

    // 五条木板：上下边保持一条直线，左右端直切并略微参差。
    const planks = [
      (7.0, 10.0, 181.0, 24.4, Color(0xFFDFA06C)),
      (4.0, 34.4, 186.0, 24.4, Color(0xFFD99A66)),
      (9.0, 58.8, 180.0, 24.4, Color(0xFFDC9C68)),
      (3.0, 83.2, 185.0, 24.4, Color(0xFFD89660)),
      (6.0, 107.6, 184.0, 24.4, Color(0xFFDA9862)),
    ];
    for (final p in planks) {
      canvas.drawRect(
          Rect.fromLTWH(p.$1, p.$2, p.$3, p.$4), Paint()..color = p.$5);
    }

    // 木板接缝高光 / 暗线。
    final seam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.9
      ..color = _woodGrainDark.withValues(alpha: 0.5);
    canvas.drawLine(
        const Offset(8, 10.8),
        const Offset(186, 10.8),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = _woodGrainLight.withValues(alpha: 0.5));
    for (final y in [34.4, 58.8, 83.2, 107.6]) {
      canvas.drawLine(Offset(8, y), Offset(185, y), seam);
    }
    canvas.drawLine(
        const Offset(7, 131.2),
        const Offset(189, 131.2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = _woodGrainDark.withValues(alpha: 0.35));

    // 木纹（几条不规则的弧线）。
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = _woodGrain.withValues(alpha: 0.48);
    void wave(double x1, double y1, double x2, double y2, double x3, double y3,
        double x4, double y4, double w) {
      grain
        ..strokeWidth = w
        ..color = _woodGrain.withValues(alpha: 0.48);
      final p = Path()
        ..moveTo(x1, y1)
        ..cubicTo(x2, y2, x3, y3, x4, y4);
      canvas.drawPath(p, grain);
    }

    wave(13, 21.5, 30, 19.5, 48, 23, 67, 20.5, 1);
    wave(120, 26, 138, 24, 158, 27, 178, 24.5, 0.8);
    wave(86, 16.5, 95, 16, 104, 17, 113, 16.3, 0.7);
    wave(11, 45.5, 29, 43, 43, 46.5, 63, 44, 1);
    wave(130, 40, 148, 38, 163, 41, 179, 39, 0.8);
    wave(112, 51, 121, 50, 129, 52, 138, 50.5, 0.7);
    wave(17, 71.5, 36, 69, 51, 72.5, 73, 70, 1);
    wave(122, 64.5, 140, 62.5, 158, 66, 181, 63.5, 0.8);
    wave(88, 77, 97, 76.4, 105, 78, 114, 77, 0.7);
    wave(12, 95, 30, 92.5, 46, 96, 66, 93.5, 1);
    wave(130, 89, 148, 87, 164, 90, 182, 88, 0.8);
    wave(110, 101, 119, 100, 128, 102, 138, 100.5, 0.7);
    wave(15, 119, 36, 116.5, 54, 120, 78, 117.5, 1);
    wave(124, 113.5, 142, 111.5, 160, 115, 181, 112.5, 0.8);
    wave(90, 125, 99, 124.4, 108, 126, 116, 125, 0.7);

    // 小裂纹。
    final crack = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.8
      ..color = _woodCrack.withValues(alpha: 0.45);
    void crackCurve(List<Offset> pts) {
      final p = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final pt in pts.skip(1)) {
        p.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(p, crack);
    }

    crackCurve(const [
      Offset(11, 18),
      Offset(12.6, 19),
      Offset(12.6, 21),
      Offset(11, 22)
    ]);
    crackCurve(const [
      Offset(180, 26),
      Offset(178.4, 27),
      Offset(178.4, 29),
      Offset(180, 30)
    ]);
    crackCurve(
        const [Offset(58, 70), Offset(60, 72), Offset(60, 74), Offset(58, 76)]);
    crackCurve(const [
      Offset(36, 111),
      Offset(38, 113),
      Offset(38, 115),
      Offset(36, 117)
    ]);

    // 整牌粗黑外轮廓。
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeJoin = StrokeJoin.round
        ..color = Poster.ink,
    );

    // 两段挂绳：黑描边 + 棕色内芯，汇聚到顶部图钉。
    final rope = Path()
      ..moveTo(37, 12.4)
      ..cubicTo(55, 11.2, 77, 7.6, 98, 2.8)
      ..moveTo(145, 12.4)
      ..cubicTo(127, 11.2, 105, 7.6, 98, 2.8);
    canvas.drawPath(
      rope,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4.2
        ..color = Poster.ink,
    );
    canvas.drawPath(
      rope,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.2
        ..color = _woodRope,
    );

    // 绳结。
    for (final c in const [Offset(37, 12.4), Offset(145, 12.4)]) {
      canvas.drawCircle(c, 3, Paint()..color = _woodKnot);
      canvas.drawCircle(
        c,
        3,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = Poster.ink,
      );
      canvas.drawCircle(
          c.translate(-1, -1.1), 1, Paint()..color = const Color(0xFFA66B42));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BoardWoodPainter old) => false;
}
