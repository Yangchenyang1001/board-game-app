/// 2.5D 骰子按钮：点击原地翻滚出结果（茶杯头式逐帧 squash & stretch）。
/// 参数与帧表对应 docs/05-design/mockups/p1-home-v5/index.html。
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/poster_theme.dart';

/// 单帧：[旋转偏移(度), scaleX, scaleY, translateY, 阴影X, 阴影Y, 面模式(0保持/1随机/2结果), 冲击线]。
class DieFrame {
  const DieFrame(
    this.rotate,
    this.scaleX,
    this.scaleY,
    this.translateY,
    this.shadowX,
    this.shadowY,
    this.faceMode,
    this.impact,
  );
  final double rotate;
  final double scaleX;
  final double scaleY;
  final double translateY;
  final double shadowX;
  final double shadowY;
  final int faceMode;
  final bool impact;
}

/// 13 帧 × 75ms = 975ms，末帧回到基准角 + 360（视觉等同 -6°）。
const List<DieFrame> dieRollFrames = [
  DieFrame(0, 1.00, 1.00, 0, 3, 4, 0, false),
  DieFrame(-4, 1.10, 0.86, 2, 3, 4, 1, false),
  DieFrame(-14, 0.90, 1.12, -3, 6, 8, 1, false),
  DieFrame(40, 1.00, 1.00, -1, 6, 8, 1, false),
  DieFrame(95, 1.06, 0.94, 0, 7, 9, 1, false),
  DieFrame(150, 0.94, 1.06, 0, 6, 8, 1, false),
  DieFrame(205, 1.05, 0.95, 0, 7, 9, 1, false),
  DieFrame(260, 0.95, 1.05, 0, 6, 8, 1, false),
  DieFrame(315, 1.04, 0.96, 0, 7, 9, 1, false),
  DieFrame(364, 1.12, 0.86, 4, 2, 3, 2, true),
  DieFrame(356, 0.94, 1.08, -2, 6, 7, 2, true),
  DieFrame(362, 1.04, 0.96, 0, 3, 4, 2, false),
  DieFrame(360, 1.00, 1.00, 0, 3, 4, 2, false),
];

const int dieFrameMs = 75;

class DieButton extends StatefulWidget {
  const DieButton({super.key, this.onRoll, this.size = 104, this.showHint = true, this.leading});
  final VoidCallback? onRoll;
  final double size;
  final bool showHint;
  final Widget? leading;

  @override
  State<DieButton> createState() => _DieButtonState();
}

class _DieButtonState extends State<DieButton> {
  final math.Random _rng = math.Random();
  Timer? _timer;
  int _face = 5;
  int _frameIndex = 0;
  bool _rolling = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  int _randomFace(int not) {
    int f;
    do {
      f = 1 + _rng.nextInt(6);
    } while (f == not);
    return f;
  }

  void _roll() {
    if (_rolling) return;
    widget.onRoll?.call();
    final result = 1 + _rng.nextInt(6);
    if (MediaQuery.of(context).disableAnimations) {
      setState(() => _face = result);
      return;
    }
    _timer?.cancel();
    var idx = 0;
    var f = _face;
    setState(() {
      _rolling = true;
      _frameIndex = 0;
    });
    _timer = Timer.periodic(const Duration(milliseconds: dieFrameMs), (timer) {
      idx++;
      if (idx >= dieRollFrames.length) {
        timer.cancel();
        if (!mounted) return;
        setState(() {
          _rolling = false;
          _frameIndex = 0;
          _face = result;
        });
        return;
      }
      final fr = dieRollFrames[idx];
      if (fr.faceMode == 1) {
        f = _randomFace(f);
      } else if (fr.faceMode == 2) {
        f = result;
      }
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _frameIndex = idx;
        _face = f;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final fr = dieRollFrames[_rolling ? _frameIndex : 0];
    final rotation = (-6 + fr.rotate) * math.pi / 180;
    final transform = Matrix4.identity()
      ..translate(0.0, fr.translateY)
      ..rotateZ(rotation)
      ..scale(fr.scaleX, fr.scaleY);
    final die = Transform(
      alignment: const Alignment(0, 0.08),
      transform: transform,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: CustomPaint(
          painter: _DiePainter(
            face: _face,
            shadow: Offset(fr.shadowX, fr.shadowY),
            impact: _rolling && fr.impact,
          ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: '掷骰子',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _roll,
            child: widget.leading == null ? die : Row(
              mainAxisSize: MainAxisSize.min,
              children: [widget.leading!, die],
            ),
          ),
        ),
        if (widget.showHint) ...[
          const SizedBox(height: 5),
          Transform.rotate(
            angle: -3 * math.pi / 180,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _roll,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, 0.48, 1],
                    colors: [Poster.glossMiniTop, Poster.glossMiniMid, Poster.glossMiniDeep],
                  ),
                  borderRadius: BorderRadius.all(Radius.circular(7)),
                  border: Border.fromBorderSide(BorderSide(color: Poster.ink, width: 2)),
                  boxShadow: [
                    BoxShadow(color: Poster.ink, offset: Offset(2, 2.5), spreadRadius: 1.5),
                    BoxShadow(color: Poster.cream, spreadRadius: 1.5),
                  ],
                ),
                child: Stack(
                  fit: StackFit.passthrough,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      child: Text(
                        '点我掷骰',
                        style: PosterText.label.copyWith(color: Poster.cream, fontSize: 12),
                      ),
                    ),
                    Positioned(
                      left: 3,
                      right: 3,
                      top: 1,
                      height: 11,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Poster.cream.withValues(alpha: 0.45), Poster.cream.withValues(alpha: 0)],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ── 2.5D 骰子绘制（SVG viewBox 14 8 92 92 的 1:1 复刻）──

class _DiePainter extends CustomPainter {
  _DiePainter({required this.face, required this.shadow, required this.impact});
  final int face;
  final Offset shadow;
  final bool impact;

  static Path _shape() {
    final p = Path()
      ..moveTo(27.8, 48.5)
      ..quadraticBezierTo(27, 38, 33.7, 29.9)
      ..lineTo(35.3, 28.1)
      ..quadraticBezierTo(42, 20, 52.5, 19.2)
      ..lineTo(83.5, 16.8)
      ..quadraticBezierTo(94, 16, 94.8, 26.5)
      ..lineTo(97.2, 59.5)
      ..quadraticBezierTo(98, 70, 91.3, 78.1)
      ..lineTo(89.7, 79.9)
      ..quadraticBezierTo(83, 88, 72.5, 88.8)
      ..lineTo(41.5, 91.2)
      ..quadraticBezierTo(31, 92, 30.2, 81.5)
      ..close();
    return p;
  }

  static Path _left() => Path()
    ..moveTo(42.2, 19.5)
    ..quadraticBezierTo(42.9, 44, 46, 69.4)
    ..arcToPoint(const Offset(43.6, 76.1), radius: const Radius.circular(3.8), clockwise: false)
    ..quadraticBezierTo(38.5, 83.2, 32.5, 91)
    ..lineTo(24, 99)
    ..lineTo(8, 99)
    ..lineTo(8, 14)
    ..close();

  static Path _bottom() => Path()
    ..moveTo(49.8, 73.2)
    ..quadraticBezierTo(74, 72.4, 98.5, 69)
    ..lineTo(110, 62)
    ..lineTo(110, 100)
    ..lineTo(22, 100)
    ..lineTo(32.5, 91)
    ..quadraticBezierTo(38.5, 83.2, 43.6, 76.1)
    ..arcToPoint(const Offset(49.8, 73.2), radius: const Radius.circular(3.8), clockwise: false)
    ..close();

  static final Path _shapePath = _shape();
  static final Path _leftPath = _left();
  static final Path _bottomPath = _bottom();

  static const Map<int, List<Offset>> _faces = {
    1: [Offset(26, 26)],
    2: [Offset(11, 11), Offset(41, 41)],
    3: [Offset(10, 10), Offset(26, 26), Offset(42, 42)],
    4: [Offset(11, 11), Offset(41, 11), Offset(11, 41), Offset(41, 41)],
    5: [Offset(10, 10), Offset(42, 10), Offset(26, 26), Offset(10, 42), Offset(42, 42)],
    6: [Offset(13, 9), Offset(39, 9), Offset(13, 26), Offset(39, 26), Offset(13, 43), Offset(39, 43)],
  };

  void _paintPips(Canvas canvas) {
    final f = face.clamp(1, 6);
    final pts = _faces[f]!;
    final radius = (f == 1 ? 9.0 : 7.0) * 0.86 * 1.03;
    final color = (f == 1 || f == 4) ? Poster.accent : Poster.ink;
    final paint = Paint()..color = color;
    for (final p in pts) {
      // 内缩 0.86（绕 26,26），再贴到正面：matrix(1,-0.077,0.077,1.0385,42,20)
      final qx = 26 + (p.dx - 26) * 0.86;
      final qy = 26 + (p.dy - 26) * 0.86;
      final x = qx + 0.077 * qy + 42;
      final y = -0.077 * qx + 1.0385 * qy + 20;
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 92.0;
    canvas.save();
    canvas.scale(s);
    canvas.translate(-14, -8);

    // 硬投影（圆角外轮廓整体位移）
    canvas.save();
    canvas.translate(shadow.dx, shadow.dy);
    canvas.drawPath(_shapePath, Paint()..color = Poster.ink);
    canvas.restore();

    // 三面 + 圆弧接缝（裁在外轮廓内）
    canvas.save();
    canvas.clipPath(_shapePath);
    canvas.drawPath(_shapePath, Paint()..color = Poster.dieFront);
    canvas.drawPath(
      _leftPath,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(27, 50),
          const Offset(46, 62),
          const [Poster.dieLeftA, Poster.dieLeftB],
        ),
    );
    canvas.drawPath(
      _bottomPath,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(34, 92),
          const Offset(66, 73),
          const [Poster.dieBottomA, Poster.dieBottomB],
        ),
    );
    canvas.drawCircle(
      const Offset(46, 73.2),
      3.8,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(49, 69),
          const Offset(43, 79),
          const [Poster.dieJuncA, Poster.dieJuncB],
        ),
    );
    final seam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = Poster.dieSeam.withValues(alpha: 0.4);
    // 正面-左侧接缝
    canvas.drawPath(
      Path()
        ..moveTo(42.2, 19.5)
        ..quadraticBezierTo(42.9, 44, 46, 69.4),
      seam,
    );
    // 正面-底面接缝
    canvas.drawPath(
      Path()
        ..moveTo(98.5, 69)
        ..quadraticBezierTo(74, 72.4, 49.8, 73.2),
      seam,
    );
    // 左侧-底面接缝
    canvas.drawPath(
      Path()
        ..moveTo(43.6, 76.1)
        ..quadraticBezierTo(38.5, 83.2, 32.5, 91),
      seam,
    );
    canvas.restore();

    // 外轮廓
    canvas.drawPath(
      _shapePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.75
        ..strokeJoin = StrokeJoin.round
        ..color = Poster.ink,
    );

    // 点数
    _paintPips(canvas);

    // 落地冲击短线
    if (impact) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = Poster.ink;
      canvas.drawLine(const Offset(18, 79), const Offset(23.5, 81), p);
      canvas.drawLine(const Offset(16.5, 91), const Offset(22, 90), p);
      canvas.drawLine(const Offset(101, 85), const Offset(105.5, 81), p);
      canvas.drawLine(const Offset(100, 94), const Offset(105, 92), p);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DiePainter old) =>
      old.face != face || old.shadow != shadow || old.impact != impact;
}
