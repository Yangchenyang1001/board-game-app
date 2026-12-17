/// 编辑海报风通用组件（v5 首页基准）：墨线按钮/面板、玩家徽章、筹码、奖牌、骰面、背景。
/// 视觉规则见 docs/05-design/ui-style-spec.md；贴图位用 ArtSlot 占位。
library;

import 'package:flutter/material.dart';

import '../theme/cuphead_theme.dart';
import '../theme/poster_theme.dart';
import 'gem_sprite.dart';
import 'poster_icons.dart';
import 'poster_ui.dart';

/// 墨线主按钮（按压缩放反馈）。保留旧组件名以兼容对局页调用。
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
    final bg = enabled ? widget.color : Poster.cream;
    final fg = enabled ? readableOn(bg) : Poster.ink.withValues(alpha: 0.4);
    final radius = widget.small ? Poster.radiusMini : Poster.radiusButton;
    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[
          PosterIcon(icon: widget.icon, size: widget.small ? 16 : 20, color: fg),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: (widget.small ? PosterText.mini : PosterText.button).copyWith(color: fg),
          ),
        ),
      ],
    );
    final box = GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _down ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: widget.expand ? double.infinity : null,
          constraints: BoxConstraints(minHeight: Poster.touch),
          padding: EdgeInsets.symmetric(horizontal: widget.small ? 10 : 16, vertical: widget.small ? 0 : 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Poster.ink, width: widget.small ? 2 : Poster.border),
            boxShadow: enabled ? (widget.small ? Poster.shadowTag : Poster.shadowHard) : null,
          ),
          child: content,
        ),
      ),
    );
    return Semantics(button: true, label: widget.label, enabled: enabled, child: box);
  }
}

class InkPanel extends StatelessWidget {
  final Widget child;
  final Color color;
  final EdgeInsets padding;
  final double radius;
  const InkPanel({super.key, required this.child, this.color = Poster.paper, this.padding = const EdgeInsets.all(14), this.radius = Poster.radiusPanel});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: PosterDecoration.panel(color: color, radius: radius),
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
        child: Row(
          children: [
            Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: PosterDecoration.tag(color: Poster.yellow),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    PosterIcon(icon: icon, size: 15, color: Poster.ink),
                    const SizedBox(width: 5),
                  ],
                  Text(text, style: PosterText.sectionTag),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: PosterDashed(color: Poster.ink.withValues(alpha: 0.55), thickness: 2, dash: 5, gap: 3)),
          ],
        ),
      );
}

/// 玩家徽章：头像贴图位（ArtSlot 占位）+ 昵称 + 状态点 + 房主/准备徽章贴图位。
/// 头像与徽章后续由美术把 PNG 放入 assets/art/ui/ 自动替换。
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
    final avatarSize = compact ? 34.0 : 46.0;
    return Opacity(
      opacity: online ? 1 : 0.45,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              ArtSlot(
                assetId: 'ui/avatar_player',
                size: avatarSize,
                circle: true,
                label: '玩家头像',
                icon: Icons.person_outline,
              ),
              if (isHost)
                Positioned(
                  right: -8,
                  top: -8,
                  child: ArtSlot(
                    assetId: 'ui/role_host',
                    size: compact ? 16 : 20,
                    label: '房主徽章',
                    icon: Icons.star_outline,
                  ),
                ),
              if (ready && !isHost)
                Positioned(
                  right: -8,
                  bottom: -8,
                  child: ArtSlot(
                    assetId: 'ui/role_ready',
                    size: compact ? 16 : 20,
                    label: '已准备徽章',
                    icon: Icons.check,
                  ),
                )
              else if (!isHost)
                Positioned(
                  right: -8,
                  bottom: -8,
                  child: ArtSlot(
                    assetId: online ? 'ui/role_guest' : 'ui/role_offline',
                    size: compact ? 16 : 20,
                    label: online ? '访客徽章' : '离线徽章',
                    icon: online ? Icons.person_outline : Icons.cloud_off_outlined,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  nick,
                  overflow: TextOverflow.ellipsis,
                  style: PosterText.cardTitle.copyWith(fontSize: compact ? 14 : 16),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _dot(online ? Cup.teal : Poster.red),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        online ? (ready ? '已准备' : '在线') : '离线',
                        overflow: TextOverflow.ellipsis,
                        style: PosterText.caption.copyWith(color: Poster.cap, letterSpacing: 0.2),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dot(Color c) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Poster.ink, width: 1.5)),
      );
}

/// 宝石/筹码：宝石贴图 + 右下角奶油计数徽章。
class TokenChip extends StatelessWidget {
  final String color;
  final int count;
  final double size;
  const TokenChip({super.key, required this.color, this.count = 1, this.size = 30});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GemSprite(color: color, size: size),
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
              decoration: BoxDecoration(
                color: Poster.cream,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: Poster.ink, width: 1.2),
              ),
              child: Text(
                '$count',
                style: PosterText.label.copyWith(fontSize: size * 0.36, color: Poster.ink, height: 1.1, letterSpacing: 0),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 奖牌贴图位：ArtSlot('icons/chip_*') 占位，正式图落地后自动替换。
class Medal extends StatelessWidget {
  final int rank;
  final double size;
  const Medal({super.key, required this.rank, this.size = 34});

  @override
  Widget build(BuildContext context) {
    final id = rank == 1
        ? 'icons/chip_gold'
        : rank == 2
            ? 'icons/chip_silver'
            : rank == 3
                ? 'icons/chip_bronze3'
                : 'icons/chip_bronze1';
    return ArtSlot(
      assetId: id,
      size: size,
      label: '$rank 名奖牌',
      icon: Icons.emoji_events_outlined,
      fallback: Text(
        '$rank',
        style: PosterText.label.copyWith(fontSize: size * 0.42, color: Poster.ink, letterSpacing: 0),
      ),
    );
  }
}

/// 骰面（1–6 点），编辑海报风墨线骰子。
class DiceFace extends StatelessWidget {
  final int value;
  final double size;
  const DiceFace({super.key, required this.value, this.size = 54});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Poster.cream,
        borderRadius: BorderRadius.circular(size * 0.2),
        border: Border.all(color: Poster.ink, width: Poster.border),
        boxShadow: Poster.shadowTag,
      ),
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
    final p = Paint()..color = Poster.ink;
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
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Poster.ink, width: 2),
        ),
        child: Text(
          text,
          maxLines: 1,
          style: PosterText.pill.copyWith(color: readableOn(color)),
        ),
      );
}

class EmptyHint extends StatelessWidget {
  final String text;
  final IconData icon;
  const EmptyHint(this.text, {super.key, this.icon = Icons.inbox_outlined});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PosterIcon(icon: icon, size: 40, color: Poster.ink.withValues(alpha: 0.5)),
              const SizedBox(height: 8),
              Text(
                text,
                textAlign: TextAlign.center,
                style: PosterText.body.copyWith(color: Poster.ink),
              ),
            ],
          ),
        ),
      );
}

/// 兼容旧调用：现在页面各自使用 PosterBackdrop，Halftone 仅透传子组件。
class Halftone extends StatelessWidget {
  final Widget child;
  const Halftone({super.key, required this.child});

  @override
  Widget build(BuildContext context) => child;
}
