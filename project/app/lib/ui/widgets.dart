/// 茶杯头风格通用组件：墨线按钮/面板、玩家徽章、筹码、奖牌、骰面、半调网点背景。
library;

import 'package:flutter/material.dart';

import '../theme/cuphead_theme.dart';

/// 圆胖墨线按钮（按压缩放反馈）。
class CartoonButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final IconData? icon;
  final bool small;
  final bool expand;
  const CartoonButton({
    super.key,
    required this.label,
    this.onPressed,
    this.color = Cup.mustard,
    this.icon,
    this.small = false,
    this.expand = false,
  });

  @override
  State<CartoonButton> createState() => _CartoonButtonState();
}

class _CartoonButtonState extends State<CartoonButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final bg = enabled ? widget.color : Cup.paperDark;
    final fg = enabled ? readableOn(bg) : Cup.inkSoft.withValues(alpha: 0.5);
    Widget content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[Icon(widget.icon, size: widget.small ? 16 : 20, color: fg), const SizedBox(width: 6)],
        Flexible(
          child: Text(widget.label,
              overflow: TextOverflow.ellipsis,
              style: (widget.small ? CupText.label : CupText.head).copyWith(color: fg)),
        ),
      ],
    );
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _down ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: widget.expand ? double.infinity : null,
          padding: EdgeInsets.symmetric(horizontal: widget.small ? 12 : 20, vertical: widget.small ? 8 : 13),
          decoration: inkPill(color: bg),
          child: content,
        ),
      ),
    );
  }
}

class InkPanel extends StatelessWidget {
  final Widget child;
  final Color color;
  final EdgeInsets padding;
  final double radius;
  const InkPanel({super.key, required this.child, this.color = Cup.cream, this.padding = const EdgeInsets.all(14), this.radius = 18});
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: inkPanel(color: color, radius: radius),
        child: child,
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final IconData? icon;
  const SectionTitle(this.text, {super.key, this.icon});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Row(children: [
          if (icon != null) ...[Icon(icon, size: 20, color: Cup.cherry), const SizedBox(width: 6)],
          Text(text, style: CupText.title),
        ]),
      );
}

/// 玩家徽章：圆脸 + 饼切眼 + 昵称 + 状态点。
class PlayerBadge extends StatelessWidget {
  final String nick;
  final bool isHost;
  final bool ready;
  final bool online;
  final Color color;
  final bool compact;
  const PlayerBadge({super.key, required this.nick, this.isHost = false, this.ready = false, this.online = true, this.color = Cup.teal, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final face = Container(
      width: compact ? 34 : 46,
      height: compact ? 34 : 46,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Cup.ink, width: 3)),
      child: Center(child: CustomPaint(size: Size(compact ? 20 : 28, compact ? 20 : 28), painter: _PieEyes())),
    );
    return Opacity(
      opacity: online ? 1 : 0.45,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Stack(clipBehavior: Clip.none, children: [
          face,
          if (isHost)
            Positioned(right: -4, top: -6, child: Icon(Icons.star, size: compact ? 14 : 18, color: Cup.mustard)),
        ]),
        const SizedBox(width: 8),
        Flexible(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(nick, overflow: TextOverflow.ellipsis, style: compact ? CupText.label : CupText.head),
            Row(children: [
              _dot(online ? Cup.teal : Cup.cherry),
              const SizedBox(width: 4),
              Text(online ? (ready ? '已准备' : '在线') : '离线', style: CupText.tiny),
            ]),
          ]),
        ),
      ]),
    );
  }

  Widget _dot(Color c) => Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Cup.ink, width: 1.5)));
}

class _PieEyes extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Cup.ink;
    final r = size.width * 0.16;
    for (final dx in [size.width * 0.32, size.width * 0.68]) {
      canvas.drawCircle(Offset(dx, size.height * 0.42), r, p);
      // 饼切缺口
      canvas.drawArc(Rect.fromCircle(center: Offset(dx, size.height * 0.42), radius: r), -0.6, 1.2, true, Paint()..color = Cup.cream);
    }
    final smile = Paint()..color = Cup.ink..style = PaintingStyle.stroke..strokeWidth = size.width * 0.07..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromLTWH(size.width * 0.3, size.height * 0.5, size.width * 0.4, size.height * 0.3), 0.2, 2.7, false, smile);
  }

  @override
  bool shouldRepaint(_) => false;
}

/// 宝石/筹码圆片。
class TokenChip extends StatelessWidget {
  final String color;
  final int count;
  final double size;
  const TokenChip({super.key, required this.color, this.count = 1, this.size = 30});
  @override
  Widget build(BuildContext context) {
    final c = Cup.gemColor[color] ?? Cup.paperDark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Cup.ink, width: 2.5)),
      child: Center(child: Text('$count', style: CupText.label.copyWith(fontSize: size * 0.42, color: _fg(c)))),
    );
  }

  Color _fg(Color c) => (c.computeLuminance() > 0.6) ? Cup.ink : Cup.cream;
}

class Medal extends StatelessWidget {
  final int rank;
  final double size;
  const Medal({super.key, required this.rank, this.size = 34});
  @override
  Widget build(BuildContext context) {
    final c = rank == 1 ? Cup.gold : rank == 2 ? Cup.silver : rank == 3 ? Cup.bronze : Cup.paperDark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Cup.ink, width: 2.5)),
      child: Center(child: Text('$rank', style: CupText.label.copyWith(fontSize: size * 0.46))),
    );
  }
}

/// 骰面（1–6 点）。
class DiceFace extends StatelessWidget {
  final int value;
  final double size;
  const DiceFace({super.key, required this.value, this.size = 54});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: inkPanel(color: Cup.cream, radius: size * 0.2, border: 3),
      child: CustomPaint(size: Size(size, size), painter: _Pips(value)),
    );
  }
}

class _Pips extends CustomPainter {
  final int v;
  _Pips(this.v);
  static const _layouts = {
    1: [Offset(0.5, 0.5)],
    2: [Offset(0.28, 0.28), Offset(0.72, 0.72)],
    3: [Offset(0.26, 0.26), Offset(0.5, 0.5), Offset(0.74, 0.74)],
    4: [Offset(0.3, 0.3), Offset(0.7, 0.3), Offset(0.3, 0.7), Offset(0.7, 0.7)],
    5: [Offset(0.28, 0.28), Offset(0.72, 0.28), Offset(0.5, 0.5), Offset(0.28, 0.72), Offset(0.72, 0.72)],
    6: [Offset(0.3, 0.26), Offset(0.7, 0.26), Offset(0.3, 0.5), Offset(0.7, 0.5), Offset(0.3, 0.74), Offset(0.7, 0.74)],
  };
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Cup.ink;
    for (final o in _layouts[v.clamp(1, 6)]!) {
      canvas.drawCircle(Offset(o.dx * size.width, o.dy * size.height), size.width * 0.085, p);
    }
  }

  @override
  bool shouldRepaint(covariant _Pips old) => old.v != v;
}

class StatusPill extends StatelessWidget {
  final String text;
  final Color color;
  const StatusPill(this.text, {super.key, this.color = Cup.teal});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20), border: Border.all(color: Cup.ink, width: 2)),
        child: Text(text, style: CupText.tiny.copyWith(color: readableOn(color))),
      );
}

class EmptyHint extends StatelessWidget {
  final String text;
  final IconData icon;
  const EmptyHint(this.text, {super.key, this.icon = Icons.inbox_outlined});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 48, color: Cup.inkSoft.withValues(alpha: 0.5)),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: CupText.body),
          ]),
        ),
      );
}

/// 半调网点背景（漫画纸质感）。
class Halftone extends StatelessWidget {
  final Widget child;
  const Halftone({super.key, required this.child});
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _HalftonePainter(), child: child);
}

class _HalftonePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Cup.ink.withValues(alpha: 0.045);
    const step = 16.0;
    for (double y = 0; y < size.height; y += step) {
      for (double x = (y ~/ step) % 2 == 0 ? 0 : step / 2; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.5, p);
      }
    }
  }

  @override
  bool shouldRepaint(_) => false;
}
