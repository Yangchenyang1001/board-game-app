/// 编辑海报风（v5 首页基准）页面壳层与通用组件。
/// 规范见 docs/05-design/ui-style-spec.md §4 / §4.1 / §6.2：
/// 所有非首页页面必须使用本文件的壳层与组件，保持与首页一致的
/// 橙底竖条、墨线硬投影、票据/贴纸、统一返回按钮与底部导航规则。
library;

import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../sfx/sfx.dart';
import '../state/app_store.dart';
import '../theme/poster_theme.dart';
import 'poster_icons.dart';
import 'game_shell.dart' show StoreScope;

/// 一级页面标签（底部墨栏只在这些页面出现）。
enum PosterTab { home, rules, history, settings }

String sceneAsset(BuildContext context, String name) {
  final group = switch (name) {
    'ma_board' => 'M',
    'sd_board' => 'S',
    _ => null,
  };
  if (group == null) return 'assets/compact/$name.webp';
  final scope = context.dependOnInheritedWidgetOfExactType<StoreScope>();
  return scope?.notifier?.gamePicture(group) ?? 'assets/compact/${group}1.webp';
}

/// 统一轻提示（墨底奶油字，浮于内容上方）。
void posterToast(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        message,
        style: const TextStyle(
          fontFamily: PosterText.bodyFamily,
          fontFamilyFallback: PosterText.bodyFallback,
          fontSize: 13,
          height: 1.4,
          fontWeight: FontWeight.w700,
          color: Poster.cream,
        ),
      ),
      backgroundColor: error ? Poster.accent : Poster.ink,
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      margin: const EdgeInsets.fromLTRB(
          Poster.pagePadding, 0, Poster.pagePadding, 96),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      duration: const Duration(seconds: 2),
    ),
  );
}

/// 带声音反馈的静音切换：静音前先播一声，开启时立即提示。
Future<void> setMutedWithFeedback(
    BuildContext context, AppStore store, bool muted) async {
  if (store.muted == muted) return;
  if (muted) {
    // 先发起点击音（此时仍未静音），随后立即更新按钮与提示，不等原生播放结束。
    final feedback = store.sfx.play(SfxKind.tap);
    await store.setMuted(true);
    if (!context.mounted) return;
    posterToast(context, '已静音');
    await feedback;
  } else {
    await store.setMuted(false);
    if (!context.mounted) return;
    posterToast(context, '声音已开启');
    await store.sfx.play(SfxKind.join);
  }
}

/// 橙底 + 竖条纹 + 纸颗粒（所有海报风页面的公共背景）。
class PosterBackdrop extends StatelessWidget {
  const PosterBackdrop({super.key, this.baseColor});

  final Color? baseColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PosterBackdropPainter(baseColor ?? Poster.orange),
      child: const SizedBox.expand(),
    );
  }
}

/// 统一页面壳层：背景 → 顶栏 44 → 正文（左右 24）→ 可选底部墨栏。
/// 一级页（首页/规则库/设置）传 [dockPanel]；子页/对局/浮层不传。
class PosterPageScaffold extends StatelessWidget {
  const PosterPageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const <Widget>[],
    this.showBack = true,
    this.onBack,
    this.dockPanel,
    this.leading,
    this.backgroundAsset,
    this.padding = const EdgeInsets.fromLTRB(
        Poster.pagePadding, 12, Poster.pagePadding, 12),
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;

  /// 传入 `PosterDock` 时显示底部墨栏；子页面保持 null。
  final Widget? dockPanel;
  final Widget? leading;

  /// 对局按场次固定底图，其余页面使用同名压缩插画。
  final String? backgroundAsset;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final dockHeight =
        dockPanel != null ? media.padding.bottom + Poster.dockHeight : 0.0;
    return Scaffold(
      backgroundColor: Poster.orange,
      body: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(child: PosterBackdrop()),
            ),
          ),
          if (backgroundAsset != null)
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity:
                        const ['ma_board', 'sd_board'].contains(backgroundAsset)
                            ? 1
                            : 0.55,
                    child: Image.asset(
                      sceneAsset(context, backgroundAsset!),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
          SafeArea(
            bottom: false,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        Poster.pagePadding, 14, Poster.pagePadding, 0),
                    child: PosterTopBar(
                      title: title,
                      onColor: backgroundAsset == 'sd_board' ||
                          backgroundAsset == 'ma_board',
                      showBack: showBack,
                      onBack: onBack,
                      actions: actions,
                      leading: leading,
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding:
                          padding.copyWith(bottom: padding.bottom + dockHeight),
                      child: body,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (dockPanel != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: dockPanel!,
              ),
            ),
        ],
      ),
    );
  }
}

/// 统一顶栏：44 高，STHupo 24 标题；带返回页时最左固定统一返回按钮。
class PosterTopBar extends StatelessWidget {
  const PosterTopBar({
    super.key,
    required this.title,
    this.showBack = false,
    this.onColor = false,
    this.onBack,
    this.actions = const <Widget>[],
    this.leading,
  });

  final String title;

  final bool onColor;

  /// 非一级页面（规则库/设置/加入房间/大厅等）必须为 true。
  final bool showBack;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          if (showBack) ...[
            PosterIconButton(
              icon: Icons.arrow_back_rounded,
              label: '返回',
              onTap: onBack ?? () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 10),
          ],
          if (leading != null) leading!,
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: PosterText.titleFamily,
                    fontSize: 24,
                    height: 1.1,
                    fontWeight: FontWeight.w400,
                    color: onColor ? Poster.cream : Poster.ink,
                    shadows: onColor
                        ? const [
                            Shadow(offset: Offset(1.5, 2), color: Poster.ink),
                            Shadow(offset: Offset(-1, -1), color: Poster.ink),
                            Shadow(offset: Offset(-1, 1), color: Poster.ink),
                            Shadow(offset: Offset(1, -1), color: Poster.ink),
                          ]
                        : null,
                  ),
                ),
              ),
            ),
          ),
          for (final action in actions)
            Padding(padding: const EdgeInsets.only(left: 8), child: action),
        ],
      ),
    );
  }
}

/// 统一方形图标按钮（返回/规则/设置/离开/关闭等）：视觉 36、热区 44。
/// `glossy` 为 v6 奶油反光款：奶油底顶部白边，或墨底顶部高光带，统一奶油描边环 + (2.5,3) 外扩 1.5 硬投影。
class PosterIconButton extends StatelessWidget {
  const PosterIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.background = Poster.cream,
    this.foreground = Poster.ink,
    this.iconSize = 20,
    this.size = 36,
    this.glossy = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color background;
  final Color foreground;
  final double iconSize;
  final double size;
  final bool glossy;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final isInk = background == Poster.ink;
    final glyph = PosterIcon(
        icon: icon,
        size: iconSize,
        color: enabled ? foreground : Poster.ink.withValues(alpha: 0.4));
    final BoxDecoration deco;
    if (!glossy) {
      deco = BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Poster.ink, width: Poster.border),
        boxShadow: enabled ? Poster.shadowTag : null,
      );
    } else {
      deco = BoxDecoration(
        color: isInk ? null : background,
        gradient: isInk
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Poster.glossMiniTop,
                  Poster.glossMiniMid,
                  Poster.glossMiniDeep
                ],
                stops: [0, 0.48, 1],
              )
            : null,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Poster.ink, width: Poster.border),
        boxShadow: enabled
            ? const [
                BoxShadow(
                    color: Poster.ink,
                    offset: Offset(2.5, 3),
                    spreadRadius: 1.5),
                BoxShadow(color: Poster.cream, spreadRadius: 1.5),
              ]
            : null,
      );
    }
    Widget? inner;
    if (glossy) {
      inner = Stack(
        children: [
          Center(child: glyph),
          if (enabled)
            if (isInk) ...[
              Positioned(
                left: 3,
                right: 3,
                top: 1.5,
                height: size * 0.42,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Poster.cream.withValues(alpha: 0.42),
                        Poster.cream.withValues(alpha: 0)
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 3,
                child: Container(color: const Color(0x80000000)),
              ),
            ] else
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 2,
                child: Container(color: Colors.white.withValues(alpha: 0.9)),
              ),
        ],
      );
    }
    return Semantics(
      button: true,
      label: label,
      enabled: enabled,
      child: _Pressable(
        onTap: onTap,
        child: SizedBox(
          width: Poster.touch,
          height: Poster.touch,
          child: Center(
            child: Container(
              width: size,
              height: size,
              clipBehavior: glossy && enabled ? Clip.antiAlias : Clip.none,
              decoration: deco,
              child: inner ?? glyph,
            ),
          ),
        ),
      ),
    );
  }
}

/// 奶油反光按钮（v6）：墨 / 黄 / 奶油三套配色共享一套奶油描边环、顶部高光与硬投影。
/// 墨：渐变 #3A3026→#1F1812 46%→#0F0C09；大按钮环外扩 2、(4,5) 外扩 2、底部暗边 4、
/// 顶部高光带 44%、46×8 白色椭圆模糊 2.4；小按钮环 1.5、(2.5,3) 外扩 1.5、顶带 42%、无椭圆。
/// 黄：#FFE15A→#FFD21E 45%→#F2BE08 + 顶部白边 2。奶油：顶部白边 2 + 环 1.5 + (2.5,3) 硬投影。
class PosterGlossButton extends StatelessWidget {
  const PosterGlossButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.iconColor,
    this.iconSize,
    this.background = Poster.ink,
    this.foreground = Poster.cream,
    this.height = 54,
    this.radius = Poster.radiusButton,
    this.expand = true,
    this.enabled = true,
    this.fontSize = 18,
    this.letterSpacing = 0.6,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.mini = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? iconColor;
  final double? iconSize;
  final Color background;
  final Color foreground;
  final double height;
  final double radius;
  final bool expand;
  final bool enabled;
  final double fontSize;
  final double letterSpacing;
  final EdgeInsets padding;
  final bool mini;

  @override
  Widget build(BuildContext context) {
    final on = enabled && onTap != null;
    final fg = on ? foreground : Poster.ink.withValues(alpha: 0.4);
    final ic =
        on ? (iconColor ?? foreground) : Poster.ink.withValues(alpha: 0.4);
    final isInk = background == Poster.ink;
    final isYellow = background == Poster.yellow;
    final isCream = background == Poster.cream;
    final ring = mini ? 1.5 : 2.0;
    final shadowOff = mini ? const Offset(2.5, 3) : const Offset(4, 5);
    final isize = iconSize ?? (mini ? 15.0 : 20.0);

    BoxDecoration deco;
    if (!on) {
      deco = BoxDecoration(
        color: Poster.cream,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Poster.ink, width: Poster.border),
      );
    } else if (isInk) {
      deco = BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.46, 1],
          colors: mini
              ? const [
                  Poster.glossMiniTop,
                  Poster.glossMiniMid,
                  Poster.glossMiniDeep
                ]
              : const [
                  Poster.glossInkTop,
                  Poster.glossInkMid,
                  Poster.glossInkDeep
                ],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Poster.ink, width: Poster.border),
        boxShadow: [
          BoxShadow(color: Poster.ink, offset: shadowOff, spreadRadius: ring),
          BoxShadow(color: Poster.cream, spreadRadius: ring),
        ],
      );
    } else if (isYellow) {
      deco = BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, 0.45, 1],
          colors: [Poster.glossYellowLight, Poster.yellow, Poster.yellowDeep],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Poster.ink, width: Poster.border),
        boxShadow: [
          BoxShadow(color: Poster.ink, offset: shadowOff, spreadRadius: ring),
          BoxShadow(color: Poster.cream, spreadRadius: ring),
        ],
      );
    } else if (isCream) {
      deco = BoxDecoration(
        color: Poster.cream,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Poster.ink, width: Poster.border),
        boxShadow: [
          BoxShadow(color: Poster.ink, offset: shadowOff, spreadRadius: ring),
          BoxShadow(color: Poster.cream, spreadRadius: ring),
        ],
      );
    } else {
      deco = BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Poster.ink, width: Poster.border),
        boxShadow: const [BoxShadow(color: Poster.ink, offset: Offset(4, 5))],
      );
    }

    final overlays = <Widget>[];
    if (on) {
      if (isInk) {
        overlays.add(
          Positioned(
            left: mini ? 3 : 6,
            right: mini ? 3 : 6,
            top: mini ? 1.5 : 2,
            height: height * (mini ? 0.42 : 0.44),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(mini ? 7 : 9),
                  topRight: Radius.circular(mini ? 7 : 9),
                  bottomLeft: Radius.circular(mini ? 14 : 16),
                  bottomRight: Radius.circular(mini ? 14 : 16),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.6, 1],
                  colors: [
                    Poster.cream.withValues(alpha: mini ? 0.42 : 0.40),
                    Poster.cream.withValues(alpha: 0.09),
                    Poster.cream.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        );
        if (!mini) {
          overlays.add(
            Positioned(
              left: 16,
              top: 5,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 2.4, sigmaY: 2.4),
                child: Transform.rotate(
                  angle: -5 * math.pi / 180,
                  child: Container(
                    width: 46,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        overlays.add(
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: mini ? 3 : 4,
            child: Container(color: const Color(0x80000000)),
          ),
        );
      } else if (isYellow) {
        overlays.add(
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 2,
            child: Container(color: Colors.white.withValues(alpha: 0.55)),
          ),
        );
      } else if (isCream) {
        overlays.add(
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 2,
            child: Container(color: Colors.white.withValues(alpha: 0.9)),
          ),
        );
      }
    }

    final glyphAndLabel = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          PosterIcon(icon: icon, size: isize, color: ic),
          SizedBox(width: mini ? 4 : 8),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: PosterText.titleFamily,
              fontSize: fontSize,
              height: 1.1,
              fontWeight: FontWeight.w400,
              letterSpacing: letterSpacing,
              color: fg,
            ),
          ),
        ),
      ],
    );

    final box = Container(
      width: expand ? double.infinity : null,
      height: height,
      clipBehavior: overlays.isEmpty ? Clip.none : Clip.antiAlias,
      decoration: deco,
      child: overlays.isEmpty
          ? Padding(padding: padding, child: glyphAndLabel)
          : Stack(
              fit: StackFit.passthrough,
              children: [
                Padding(padding: padding, child: glyphAndLabel),
                ...overlays,
              ],
            ),
    );
    return Semantics(
      button: true,
      label: label,
      enabled: on,
      child: _Pressable(
          onTap: on ? onTap : null, scale: mini ? 0.95 : 0.96, child: box),
    );
  }
}

/// 大号主按钮（高 54，STHupo 18）：委托 PosterGlossButton，保留旧签名。
class PosterButton extends StatelessWidget {
  const PosterButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.iconColor,
    this.background = Poster.ink,
    this.foreground = Poster.cream,
    this.height = 54,
    this.expand = true,
    this.enabled = true,
    this.fontSize = 18,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? iconColor;
  final Color background;
  final Color foreground;
  final double height;
  final bool expand;
  final bool enabled;
  final double fontSize;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => PosterGlossButton(
        label: label,
        onTap: onTap,
        icon: icon,
        iconColor: iconColor,
        background: background,
        foreground: foreground,
        height: height,
        expand: expand,
        enabled: enabled,
        fontSize: fontSize,
        padding: padding,
      );
}

/// 小号按钮（卡片内「规则/创建」等）：高 44 热区，STHupo 13，奶油反光款。
class PosterMiniButton extends StatelessWidget {
  const PosterMiniButton({
    super.key,
    required this.label,
    this.onTap,
    this.primary = false,
    this.enabled = true,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final bool enabled;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => PosterGlossButton(
        label: label,
        onTap: onTap,
        icon: icon,
        background: primary ? Poster.ink : Poster.cream,
        foreground: primary ? Poster.cream : Poster.ink,
        height: Poster.touch,
        radius: Poster.radiusMini,
        expand: false,
        enabled: enabled,
        fontSize: 13,
        letterSpacing: 0.2,
        padding: EdgeInsets.symmetric(horizontal: primary ? 7 : 8),
        mini: true,
      );
}

/// 切换/选中态芯片（游戏切换、MA/SD 切换等）：高 44 热区。
class PosterToggleChip extends StatelessWidget {
  const PosterToggleChip({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
    this.icon,
    this.background = Poster.ink,
    this.foreground = Poster.cream,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    final fg = selected ? foreground : Poster.ink;
    final box = Container(
      height: Poster.touch,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: selected ? background : Poster.cream,
        borderRadius: BorderRadius.circular(Poster.radiusMini),
        border: Border.all(color: Poster.ink, width: Poster.border),
        boxShadow: on ? Poster.shadowTag : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            PosterIcon(icon: icon, size: 16, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: PosterText.titleFamily,
                fontSize: 13,
                height: 1.1,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.2,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      enabled: on,
      child: _Pressable(onTap: on ? onTap : null, scale: 0.95, child: box),
    );
  }
}

/// 纸面板（墨边 2.5 + 圆角 14 + 硬投影 4,5）。
class PosterCard extends StatelessWidget {
  const PosterCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.color = Poster.paper,
    this.radius = Poster.radiusPanel,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final double radius;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: PosterDecoration.panel(
        color: color,
        radius: radius,
        shadow: shadow ? Poster.shadowHard : const <BoxShadow>[],
      ),
      child: child,
    );
  }
}

/// 分组标题：黄底标签（STHupo 15）+ Cooper 英文 + 虚线 + 可选计数。
class PosterSection extends StatelessWidget {
  const PosterSection({
    super.key,
    required this.label,
    this.en,
    this.icon,
    this.count,
    this.countSuffix = '',
    this.trailing,
  });

  final String label;
  final String? en;
  final IconData? icon;
  final String? count;
  final String countSuffix;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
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
                Text(label, style: PosterText.sectionTag),
              ],
            ),
          ),
          if (en != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(
                en!,
                style: PosterText.data.copyWith(color: Poster.ink),
              ),
            ),
          if (en != null) const SizedBox(width: 8),
          Expanded(
            child: PosterDashed(
              color: Poster.ink.withValues(alpha: 0.55),
              thickness: 2,
              dash: 5,
              gap: 3,
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: 8),
            Text(count!, style: PosterText.countNum),
            if (countSuffix.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  countSuffix,
                  style: PosterText.caption.copyWith(
                    color: Poster.ink,
                    letterSpacing: 0.2,
                    height: 1.0,
                  ),
                ),
              ),
          ],
          if (trailing != null)
            Padding(padding: const EdgeInsets.only(left: 8), child: trailing!),
        ],
      ),
    );
  }
}

/// 奶油底小胶囊（人数/时长/状态等）：高 23，Noto 12 w800。
class PosterPill extends StatelessWidget {
  const PosterPill({
    super.key,
    required this.text,
    this.dotColor,
    this.icon,
    this.background = Poster.cream,
    this.foreground = Poster.ink,
  });

  final String text;
  final Color? dotColor;
  final IconData? icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final hasLead = dotColor != null || icon != null;
    return Container(
      height: 23,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: PosterDecoration.pill(color: background),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null)
            Container(
              width: 6,
              height: 6,
              decoration:
                  BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
          if (icon != null) PosterIcon(icon: icon, size: 12, color: foreground),
          if (hasLead) const SizedBox(width: 3),
          Text(text, style: PosterText.pill.copyWith(color: foreground)),
        ],
      ),
    );
  }
}

/// 统一输入框（奶油底、墨边 2.5、圆角 10、Noto 13.5 正文）。
class PosterInput extends StatelessWidget {
  const PosterInput({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.enabled = true,
    this.keyboardType,
    this.textInputAction,
    this.maxLength,
    this.onChanged,
    this.onSubmitted,
    this.prefixIcon,
    this.autofocus = false,
    this.obscure = false,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final IconData? prefixIcon;
  final bool autofocus;
  final bool obscure;

  OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(Poster.radiusMini),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      maxLength: maxLength,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      autofocus: autofocus,
      obscureText: obscure,
      style: PosterText.body.copyWith(color: Poster.ink),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: enabled ? Poster.cream : Poster.paper,
        labelText: label,
        hintText: hint,
        labelStyle: PosterText.label.copyWith(color: Poster.cap),
        floatingLabelStyle: PosterText.label.copyWith(color: Poster.cap),
        hintStyle: PosterText.body.copyWith(color: Poster.cap),
        prefixIcon: prefixIcon == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(left: 10, right: 4),
                child:
                    PosterIcon(icon: prefixIcon, size: 18, color: Poster.ink),
              ),
        prefixIconConstraints:
            const BoxConstraints(minWidth: 30, minHeight: 20),
        counterText: '',
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        border: _border(Poster.ink, Poster.border),
        enabledBorder: _border(Poster.ink, Poster.border),
        focusedBorder: _border(Poster.accent, Poster.border),
        disabledBorder: _border(Poster.ink.withValues(alpha: 0.35), 2),
      ),
    );
  }
}

/// 海报风开关（54×30，黄轨 + 墨钮），用于设置页等。
class PosterSwitch extends StatelessWidget {
  const PosterSwitch(
      {super.key, required this.value, required this.onChanged, this.label});

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final on = onChanged != null;
    return Semantics(
      toggled: value,
      label: label,
      enabled: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: on ? () => onChanged!(!value) : null,
        child: SizedBox(
          width: 62,
          height: Poster.touch,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOut,
              width: 54,
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: value ? Poster.yellow : Poster.cream,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Poster.ink, width: Poster.border),
                boxShadow: on ? Poster.shadowTag : null,
              ),
              child: Align(
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: value ? Poster.ink : Poster.cream,
                    shape: BoxShape.circle,
                    border: Border.all(color: Poster.ink, width: 2),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 贴图占位槽（规范 §6.2）：优先 assets/art/<assetId>.png，缺图回退海报占位块 +
/// 「占位」角标 + 语义标签；正式 PNG 放入对应分类目录后自动替换，无需改代码。
class ArtSlot extends StatelessWidget {
  const ArtSlot({
    super.key,
    required this.assetId,
    this.size = 48,
    this.width,
    this.height,
    this.label,
    this.icon,
    this.circle = false,
    this.radius = 10,
    this.fallback,
    this.fit = BoxFit.contain,
  });

  /// 相对 assets/art/ 的资源 id，如 `athletes/alchemist`、`ui/avatar_player`、
  /// `icons/sd_joker`、`backgrounds/home`（可带 `.png`）。
  final String assetId;
  final double size;
  final double? width;
  final double? height;

  /// 语义名（玩家头像 / 房主徽章 / 运动员头像…）；缺省用 assetId 末段。
  final String? label;
  final IconData? icon;
  final bool circle;
  final double radius;

  /// 程序占位（如已有程序头像），仍保留「占位」角标直到美术 PNG 落地。
  final Widget? fallback;
  final BoxFit fit;

  String get _path {
    if (assetId.startsWith('athletes/') || assetId.startsWith('sd/cards/')) {
      return 'assets/compact/$_shortLabel.webp';
    }
    return assetId.endsWith('.png')
        ? 'assets/art/$assetId'
        : 'assets/art/$assetId.png';
  }

  String get _shortLabel {
    final clean = assetId.endsWith('.png')
        ? assetId.substring(0, assetId.length - 4)
        : assetId;
    final idx = clean.lastIndexOf('/');
    return idx == -1 ? clean : clean.substring(idx + 1);
  }

  @override
  Widget build(BuildContext context) {
    final w = width ?? size;
    final h = height ?? size;
    final placeholder = _ArtPlaceholder(
      width: w,
      height: h,
      label: label ?? _shortLabel,
      icon: icon,
      circle: circle,
      radius: radius,
      fallback: fallback,
    );
    Widget image = Image.asset(
      _path,
      width: w,
      height: h,
      fit: fit,
      errorBuilder: (_, __, ___) => placeholder,
    );
    image = circle
        ? ClipOval(child: image)
        : ClipRRect(borderRadius: BorderRadius.circular(radius), child: image);
    return Semantics(
      image: true,
      label: label ?? assetId.replaceAll('/', ' '),
      child: SizedBox(width: w, height: h, child: image),
    );
  }
}

class _ArtPlaceholder extends StatelessWidget {
  const _ArtPlaceholder({
    required this.width,
    required this.height,
    required this.label,
    this.icon,
    required this.circle,
    required this.radius,
    this.fallback,
  });

  final double width;
  final double height;
  final String label;
  final IconData? icon;
  final bool circle;
  final double radius;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
      decoration: BoxDecoration(
          color: Poster.ink, borderRadius: BorderRadius.circular(3)),
      child: const Text(
        '占位',
        style: TextStyle(
          fontFamily: PosterText.titleFamily,
          fontSize: 7,
          height: 1.1,
          fontWeight: FontWeight.w400,
          color: Poster.cream,
        ),
      ),
    );
    final inner = fallback != null
        ? Center(child: fallback)
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null)
                PosterIcon(
                    icon: icon,
                    size: (width < height ? width : height) * 0.36,
                    color: Poster.ink.withValues(alpha: 0.5)),
              if ((width < height ? width : height) >= 40)
                Padding(
                  padding: const EdgeInsets.only(top: 2, left: 3, right: 3),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosterText.stubNo.copyWith(
                        fontSize: 8, color: Poster.cap, letterSpacing: 0.2),
                  ),
                ),
            ],
          );
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: circle
                  ? BorderRadius.circular(width / 2)
                  : BorderRadius.circular(radius),
              child: CustomPaint(
                foregroundPainter: _HatchPainter(),
                child: Container(
                  decoration: BoxDecoration(
                    color: Poster.cream,
                    borderRadius: circle
                        ? BorderRadius.circular(width / 2)
                        : BorderRadius.circular(radius),
                    border: Border.all(color: Poster.ink, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: inner,
                ),
              ),
            ),
          ),
          if (circle)
            Positioned(
                left: 0, right: 0, bottom: 2, child: Center(child: badge))
          else
            Positioned(right: 0, top: 0, child: badge),
        ],
      ),
    );
  }
}

/// 底部墨栏（只用于一级页面：首页 / 规则库 / 战绩 / 设置）。
class PosterDock extends StatelessWidget {
  const PosterDock({super.key, required this.active, required this.onSelect});

  final PosterTab active;
  final ValueChanged<PosterTab> onSelect;

  static const _items = <(PosterTab, String, IconData)>[
    (PosterTab.home, '首页', Icons.home_outlined),
    (PosterTab.rules, '规则库', Icons.menu_book_outlined),
    (PosterTab.history, '战绩', Icons.history),
    (PosterTab.settings, '设置', Icons.tune),
  ];

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      height: Poster.dockHeight + bottom,
      padding: EdgeInsets.fromLTRB(12, 8, 12, 12 + bottom),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Poster.dockTop, Poster.ink],
        ),
      ),
      child: Row(
        children: [
          for (final (tab, label, icon) in _items)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Semantics(
                  button: true,
                  selected: active == tab,
                  label: label,
                  child: _Pressable(
                    onTap: () => onSelect(tab),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      curve: Curves.easeOut,
                      height: 52,
                      clipBehavior: active == tab ? Clip.antiAlias : Clip.none,
                      decoration: BoxDecoration(
                        gradient: active == tab
                            ? const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: [0, 0.45, 1],
                                colors: [
                                  Poster.glossYellowLight,
                                  Poster.yellow,
                                  Poster.yellowDeep
                                ],
                              )
                            : null,
                        color: active == tab ? null : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (active == tab)
                            Positioned(
                              left: 2,
                              right: 2,
                              top: 0,
                              height: 2,
                              child: Container(
                                  color: Colors.white.withValues(alpha: 0.5)),
                            ),
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              PosterIcon(
                                  icon: icon,
                                  size: 21,
                                  color: active == tab
                                      ? Poster.ink
                                      : Poster.cream),
                              const SizedBox(height: 2),
                              Text(
                                label,
                                style: PosterText.dock.copyWith(
                                    color: active == tab
                                        ? Poster.ink
                                        : Poster.cream),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 按下缩放反馈（统一 0.95 / 0.96），替代 Material InkWell 水波纹。
class _Pressable extends StatefulWidget {
  const _Pressable({required this.child, this.onTap, this.scale = 0.95});

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTap: !enabled
          ? null
          : () {
              final store =
                  context.getInheritedWidgetOfExactType<StoreScope>()?.notifier;
              store?.sfx.play(SfxKind.tap);
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _down ? widget.scale : 1.0,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 80),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class _PosterBackdropPainter extends CustomPainter {
  _PosterBackdropPainter(this.base);

  final Color base;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = base);
    final stripe = Paint()..color = Poster.ink.withValues(alpha: 0.055);
    for (var x = 28.0; x < size.width; x += 32) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 4, size.height), stripe);
    }
    final dot = Paint()..color = Poster.ink.withValues(alpha: 0.04);
    const step = 20.0;
    for (var y = 0.0; y < size.height; y += step) {
      final offset = ((y / step).round().isEven) ? 0.0 : step / 2;
      for (var x = offset; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 0.7, dot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PosterBackdropPainter old) => old.base != base;
}

class _HatchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Poster.ink.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var x = -size.height; x < size.width; x += 7) {
      canvas.drawLine(
          Offset(x, size.height), Offset(x + size.height, 0), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HatchPainter old) => false;
}
