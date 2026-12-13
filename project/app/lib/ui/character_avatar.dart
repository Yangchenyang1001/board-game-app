/// 原创茶杯头风格角色头像：36 名运动员各一个橡皮管漫画小怪物。
/// 纯矢量绘制（无官方美术资产，规避版权），粗墨线 + 饼切眼 + 硬投影 + 半调网点。
library;

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/cuphead_theme.dart';

/// 角色外观参数。shape/eyes/feature/mouth 为枚举索引。
class CharLook {
  final Color body;
  final Color accent;
  final int shape; // 0圆胖 1高瘦 2宽扁 3蛋 4香蕉 5气球 6蠕虫
  final int eyes; // 0饼切 1圆 2星 3眯
  final int feature; // 见 _feature 注释
  final int mouth; // 0微笑 1咧嘴 2张口 3O
  const CharLook(this.body, this.accent, {this.shape = 0, this.eyes = 0, this.feature = 0, this.mouth = 0});
}

// feature: 0无 1巫帽 2猫耳 3长耳 4角 5天线 6皇冠 7帽 8心 9蛙顶 10鱼鳍 11眼镜 12巨石 13双子 14灯泡
const Map<String, CharLook> kCharLooks = {
  'alchemist': CharLook(Cup.grape, Cup.teal, feature: 1, mouth: 1),
  'baba_yaga': CharLook(Cup.brown, Cup.mustard, shape: 1, feature: 1, eyes: 3),
  'banana': CharLook(Cup.mustard, Cup.brown, shape: 4, mouth: 1),
  'blimp': CharLook(Cup.sky, Cup.cherry, shape: 5, mouth: 3),
  'centaur': CharLook(Cup.brown, Cup.mustard, shape: 1, feature: 7, mouth: 1),
  'cheerleader': CharLook(Cup.cherry, Cup.mustard, feature: 6, mouth: 1),
  'coach': CharLook(Cup.teal, Cup.cream, feature: 7, mouth: 1),
  'copycat': CharLook(Cup.mustard, Cup.cherry, feature: 2, mouth: 1),
  'dicemonger': CharLook(Cup.grape, Cup.gold, feature: 5, eyes: 1),
  'duelist': CharLook(Cup.cherry, Cup.ink, feature: 4, eyes: 3, mouth: 1),
  'egg': CharLook(Cup.cream, Cup.mustard, shape: 3, mouth: 3),
  'flip_flop': CharLook(Cup.teal, Cup.sky, shape: 2, feature: 9, mouth: 1),
  'genius': CharLook(Cup.sky, Cup.cream, shape: 1, feature: 11, eyes: 1),
  'gunk': CharLook(Cup.teal, Cup.grape, shape: 6, eyes: 3, mouth: 2),
  'hare': CharLook(Cup.cream, Cup.cherry, feature: 3, mouth: 1),
  'heckler': CharLook(Cup.mustard, Cup.cherry, shape: 2, mouth: 2),
  'huge_baby': CharLook(Cup.sky, Cup.cherry, shape: 2, eyes: 1, mouth: 3),
  'hypnotist': CharLook(Cup.grape, Cup.gold, eyes: 2, mouth: 3),
  'inchworm': CharLook(Cup.teal, Cup.mustard, shape: 6, mouth: 0),
  'lackey': CharLook(Cup.brown, Cup.cream, eyes: 1, mouth: 0),
  'leaptoad': CharLook(Cup.teal, Cup.cherry, shape: 2, feature: 9, mouth: 1),
  'legs': CharLook(Cup.sky, Cup.mustard, shape: 1, mouth: 1),
  'lovable_loser': CharLook(Cup.sky, Cup.grape, eyes: 3, mouth: 0),
  'magician': CharLook(Cup.grape, Cup.gold, feature: 1, eyes: 2, mouth: 1),
  'mastermind': CharLook(Cup.inkSoft, Cup.gold, shape: 1, eyes: 2, feature: 11),
  'mouth': CharLook(Cup.cherry, Cup.cream, shape: 2, mouth: 2),
  'party_animal': CharLook(Cup.mustard, Cup.cherry, feature: 6, mouth: 2),
  'rocket_scientist': CharLook(Cup.sky, Cup.cherry, shape: 1, feature: 5, eyes: 1),
  'romantic': CharLook(Cup.cherry, Cup.cream, feature: 8, eyes: 3, mouth: 0),
  'scoocher': CharLook(Cup.teal, Cup.sky, shape: 6, eyes: 1, mouth: 1),
  'sisyphus': CharLook(Cup.brown, Cup.silver, feature: 12, eyes: 3, mouth: 0),
  'skipper': CharLook(Cup.sky, Cup.cream, feature: 7, mouth: 1),
  'stickler': CharLook(Cup.inkSoft, Cup.cream, feature: 11, eyes: 1, mouth: 0),
  'suckerfish': CharLook(Cup.sky, Cup.teal, shape: 2, feature: 10, mouth: 3),
  'third_wheel': CharLook(Cup.mustard, Cup.sky, feature: 14, eyes: 1, mouth: 3),
  'twin': CharLook(Cup.grape, Cup.cherry, feature: 13, mouth: 1),
};

CharLook lookOf(String id) =>
    kCharLooks[id] ?? CharLook(Cup.teal, Cup.cream, feature: id.hashCode % 14);

/// 角色头像（圆形徽章底 + 小怪物）。[size] 为徽章直径。
class CharacterAvatar extends StatelessWidget {
  final String id;
  final double size;
  final bool selected;
  final bool dim;
  const CharacterAvatar({super.key, required this.id, this.size = 64, this.selected = false, this.dim = false});
  @override
  Widget build(BuildContext context) {
    final look = lookOf(id);
    return Opacity(
      opacity: dim ? 0.4 : 1,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: selected ? Cup.mustard : Cup.cream,
          shape: BoxShape.circle,
          border: Border.all(color: Cup.ink, width: size * 0.05),
          boxShadow: const [BoxShadow(color: Cup.ink, offset: Offset(2, 3), blurRadius: 0)],
        ),
        child: ClipOval(
          child: CustomPaint(size: Size(size, size), painter: _CharPainter(look)),
        ),
      ),
    );
  }
}

class _CharPainter extends CustomPainter {
  final CharLook look;
  _CharPainter(this.look);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100.0; // 归一化 100x100
    canvas.scale(s);
    final ink = Paint()..color = Cup.ink..style = PaintingStyle.stroke..strokeWidth = 3.2..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = look.body;
    final acc = Paint()..color = look.accent;
    final cream = Paint()..color = Cup.cream;

    // 背景半调网点
    final dot = Paint()..color = look.accent.withValues(alpha: 0.18);
    for (var y = 8.0; y < 100; y += 14) {
      for (var x = 8.0; x < 100; x += 14) {
        canvas.drawCircle(Offset(x, y), 1.6, dot);
      }
    }

    // 身体路径
    final body = _bodyPath(look.shape);
    canvas.drawPath(body, fill);
    // 肚皮
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 66), width: 34, height: 30), cream);
    canvas.drawPath(body, ink);

    // 手臂（圆胖/宽扁/高瘦）
    if (look.shape == 0 || look.shape == 1 || look.shape == 2) {
      final arm = Paint()..color = look.body..style = PaintingStyle.stroke..strokeWidth = 7..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(24, 60), const Offset(13, 72), arm);
      canvas.drawLine(const Offset(76, 60), const Offset(87, 72), arm);
      canvas.drawCircle(const Offset(13, 72), 4.5, fill);
      canvas.drawCircle(const Offset(87, 72), 4.5, fill);
      canvas.drawCircle(const Offset(13, 72), 4.5, ink);
      canvas.drawCircle(const Offset(87, 72), 4.5, ink);
    }

    _feature(canvas, look.feature, fill, acc, ink, cream);
    _eyes(canvas, look.eyes, ink, cream);
    _mouth(canvas, look.mouth, ink, cream);
  }

  Path _bodyPath(int shape) {
    final p = Path();
    switch (shape) {
      case 1: // 高瘦
        p.addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(30, 22, 40, 66), const Radius.circular(20)));
        break;
      case 2: // 宽扁
        p.addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(18, 38, 64, 48), const Radius.circular(24)));
        break;
      case 3: // 蛋
        p.moveTo(50, 20);
        p.cubicTo(74, 20, 82, 52, 82, 66);
        p.cubicTo(82, 84, 66, 92, 50, 92);
        p.cubicTo(34, 92, 18, 84, 18, 66);
        p.cubicTo(18, 52, 26, 20, 50, 20);
        p.close();
        break;
      case 4: // 香蕉
        p.moveTo(28, 24);
        p.cubicTo(20, 50, 26, 78, 50, 88);
        p.cubicTo(70, 94, 82, 84, 84, 74);
        p.cubicTo(70, 80, 52, 74, 44, 56);
        p.cubicTo(38, 42, 38, 30, 40, 24);
        p.close();
        break;
      case 5: // 气球
        p.addOval(const Rect.fromLTWH(22, 16, 56, 56));
        p.moveTo(42, 72);
        p.lineTo(58, 72);
        p.lineTo(56, 84);
        p.lineTo(44, 84);
        p.close();
        break;
      case 6: // 蠕虫
        p.addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(16, 48, 68, 34), const Radius.circular(17)));
        break;
      default: // 圆胖
        p.addOval(const Rect.fromLTWH(20, 26, 60, 62));
    }
    return p;
  }

  void _eyes(Canvas c, int kind, Paint ink, Paint cream) {
    final cy = look.shape == 6 ? 60.0 : (look.shape == 2 ? 54.0 : 50.0);
    for (final dx in [38.0, 62.0]) {
      final center = Offset(dx, cy);
      if (kind == 2) {
        _star(c, center, 7, ink);
        continue;
      }
      if (kind == 3) {
        final lp = Paint()..color = Cup.ink..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round;
        c.drawArc(Rect.fromCircle(center: center, radius: 6), math.pi * 1.1, math.pi * 0.8, false, lp);
        continue;
      }
      c.drawCircle(center, 7.5, cream);
      c.drawCircle(center, 7.5, ink);
      c.drawCircle(center, 4.6, ink);
      if (kind == 0) {
        // 饼切缺口
        c.drawArc(Rect.fromCircle(center: center, radius: 4.6), -0.7, 1.3, true, cream);
      } else {
        c.drawCircle(Offset(dx + 1.6, cy - 1.6), 1.5, cream);
      }
    }
  }

  void _mouth(Canvas c, int kind, Paint ink, Paint cream) {
    final cy = look.shape == 6 ? 72.0 : (look.shape == 2 ? 70.0 : 66.0);
    final lp = Paint()..color = Cup.ink..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round;
    switch (kind) {
      case 1: // 咧嘴
        c.drawArc(Rect.fromLTWH(38, cy - 6, 24, 16), 0.1, math.pi - 0.2, false, lp);
        c.drawLine(Offset(40, cy + 1), Offset(60, cy + 1), lp);
        break;
      case 2: // 张口
        c.drawOval(Rect.fromCenter(center: Offset(50, cy + 2), width: 20, height: 16), ink);
        c.drawOval(Rect.fromCenter(center: Offset(50, cy + 6), width: 10, height: 6), Paint()..color = Cup.cherry);
        break;
      case 3: // O
        c.drawCircle(Offset(50, cy + 2), 6, ink);
        break;
      default: // 微笑
        c.drawArc(Rect.fromLTWH(40, cy - 4, 20, 12), 0.2, math.pi - 0.4, false, lp);
    }
  }

  void _star(Canvas c, Offset o, double r, Paint ink) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final ang = -math.pi / 2 + i * math.pi / 5;
      final rad = i.isEven ? r : r * 0.45;
      final pt = Offset(o.dx + rad * math.cos(ang), o.dy + rad * math.sin(ang));
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    c.drawPath(p, ink);
  }

  void _feature(Canvas c, int f, Paint fill, Paint acc, Paint ink, Paint cream) {
    final top = look.shape == 2 ? 38.0 : (look.shape == 6 ? 48.0 : 26.0);
    switch (f) {
      case 1: // 巫帽
        final hat = Path()..moveTo(30, top + 4)..lineTo(50, top - 22)..lineTo(70, top + 4)..close();
        c.drawPath(hat, acc);
        c.drawPath(hat, ink);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(26, top + 1, 48, 7), const Radius.circular(3)), fill);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(26, top + 1, 48, 7), const Radius.circular(3)), ink);
        break;
      case 2: // 猫耳
        for (final dx in [32.0, 68.0]) {
          final ear = Path()..moveTo(dx - 8, top + 6)..lineTo(dx, top - 10)..lineTo(dx + 8, top + 6)..close();
          c.drawPath(ear, fill);
          c.drawPath(ear, ink);
        }
        break;
      case 3: // 长耳
        for (final dx in [38.0, 62.0]) {
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(dx - 5, top - 22, 10, 30), const Radius.circular(5)), fill);
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(dx - 5, top - 22, 10, 30), const Radius.circular(5)), ink);
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(dx - 2, top - 16, 4, 18), const Radius.circular(2)), acc);
        }
        break;
      case 4: // 角
        for (final dx in [32.0, 68.0]) {
          final horn = Path()..moveTo(dx - 6, top + 4)..quadraticBezierTo(dx - 10, top - 12, dx + 2, top - 12)..lineTo(dx + 4, top + 2)..close();
          c.drawPath(horn, acc);
          c.drawPath(horn, ink);
        }
        break;
      case 5: // 天线
        final lp = Paint()..color = Cup.ink..style = PaintingStyle.stroke..strokeWidth = 3;
        c.drawLine(Offset(50, top), Offset(50, top - 16), lp);
        c.drawCircle(Offset(50, top - 19), 5, acc);
        c.drawCircle(Offset(50, top - 19), 5, ink);
        break;
      case 6: // 皇冠
        final cr = Path()..moveTo(32, top + 2)..lineTo(32, top - 10)..lineTo(41, top - 2)..lineTo(50, top - 14)..lineTo(59, top - 2)..lineTo(68, top - 10)..lineTo(68, top + 2)..close();
        c.drawPath(cr, Paint()..color = Cup.gold);
        c.drawPath(cr, ink);
        break;
      case 7: // 帽
        c.drawArc(Rect.fromLTWH(30, top - 12, 40, 24), math.pi, math.pi, true, acc);
        c.drawArc(Rect.fromLTWH(30, top - 12, 40, 24), math.pi, math.pi, true, ink);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(28, top - 1, 44, 6), const Radius.circular(3)), acc);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(28, top - 1, 44, 6), const Radius.circular(3)), ink);
        break;
      case 8: // 心
        _heart(c, Offset(50, top - 8), 10, Paint()..color = Cup.cherry, ink);
        break;
      case 9: // 蛙顶（鼓眼）
        for (final dx in [36.0, 64.0]) {
          c.drawCircle(Offset(dx, top - 2), 9, fill);
          c.drawCircle(Offset(dx, top - 2), 9, ink);
          c.drawCircle(Offset(dx, top - 2), 4, cream);
          c.drawCircle(Offset(dx, top - 2), 2, ink);
        }
        break;
      case 10: // 鱼鳍
        final fin = Path()..moveTo(50, top)..lineTo(42, top - 14)..lineTo(60, top - 6)..close();
        c.drawPath(fin, acc);
        c.drawPath(fin, ink);
        break;
      case 11: // 眼镜
        final gp = Paint()..color = Cup.ink..style = PaintingStyle.stroke..strokeWidth = 2.5;
        final cy = look.shape == 2 ? 54.0 : 50.0;
        c.drawCircle(Offset(38, cy), 9, gp);
        c.drawCircle(Offset(62, cy), 9, gp);
        c.drawLine(Offset(47, cy), Offset(53, cy), gp);
        break;
      case 12: // 巨石
        c.drawCircle(const Offset(78, 78), 13, Paint()..color = Cup.silver);
        c.drawCircle(const Offset(78, 78), 13, ink);
        break;
      case 13: // 双子（第二头）
        c.drawCircle(Offset(74, top + 8), 12, fill);
        c.drawCircle(Offset(74, top + 8), 12, ink);
        c.drawCircle(Offset(71, top + 6), 2.4, ink);
        c.drawCircle(Offset(78, top + 6), 2.4, ink);
        break;
      case 14: // 灯泡
        c.drawCircle(Offset(50, top - 10), 9, Paint()..color = Cup.gold);
        c.drawCircle(Offset(50, top - 10), 9, ink);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(46, top - 3, 8, 6), const Radius.circular(2)), ink);
        break;
    }
  }

  void _heart(Canvas c, Offset o, double r, Paint fill, Paint ink) {
    final p = Path()
      ..moveTo(o.dx, o.dy + r * 0.7)
      ..cubicTo(o.dx - r * 1.4, o.dy - r * 0.4, o.dx - r * 0.5, o.dy - r * 1.2, o.dx, o.dy - r * 0.3)
      ..cubicTo(o.dx + r * 0.5, o.dy - r * 1.2, o.dx + r * 1.4, o.dy - r * 0.4, o.dx, o.dy + r * 0.7)
      ..close();
    c.drawPath(p, fill);
    c.drawPath(p, ink);
  }

  @override
  bool shouldRepaint(covariant _CharPainter old) => old.look != look;
}
