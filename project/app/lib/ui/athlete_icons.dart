/// 运动员图标网格 + 底部技能面板 + 纯头像按钮（编辑海报风占位版）。
/// 规则（m02324/m02369）：瓦片只显示头像 + 名字，不再出现「可选/强制」中文提示；
/// 可选项可点击，不可选项头像变暗；点击后在页面底部展开技能说明（可选项带操作按钮）。
library;

import 'package:flutter/material.dart';
import 'package:rules_core/rules_core.dart' show AthleteDef;

import '../state/app_store.dart';
import '../theme/poster_theme.dart';
import 'character_avatar.dart';
import 'poster_icons.dart';
import 'poster_ui.dart';
import 'widgets.dart';

/// 单个图标瓦片：头像 + 名字 + 选中环。
/// 点击行为完全由 [onTap] 决定；为 null 时仅展示、不响应点击。
class AthleteIconTile extends StatelessWidget {
  final AppStore store;
  final String id;
  final bool selected;
  final bool dim;
  final bool actionable;
  final bool compact;
  final VoidCallback? onTap;
  const AthleteIconTile({
    super.key,
    required this.store,
    required this.id,
    this.selected = false,
    this.dim = false,
    this.actionable = false,
    this.compact = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final a = store.assets?.ma.athletes[id];
    final avatarSize = compact ? 44.0 : 66.0;
    final nameWidth = compact ? 60.0 : 78.0;
    return Semantics(
      button: actionable && onTap != null,
      selected: selected,
      label: '${a?.nameZh ?? id}${dim ? '，不可选' : ''}',
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.all(compact ? 2 : 4),
          decoration: BoxDecoration(
            color: selected ? Poster.yellow : Poster.cream,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: Poster.ink, width: 1.5),
            boxShadow: const [
              BoxShadow(color: Poster.ink, offset: Offset(0, 2)),
            ],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: CharacterAvatar(id: id, size: avatarSize, selected: selected, dim: dim),
              ),
              if (selected)
                Positioned(right: -2, bottom: -2, child: _badge(Icons.check, Poster.yellow, Poster.ink)),
            ]),
            SizedBox(height: compact ? 2 : 4),
            SizedBox(
              width: nameWidth,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  a?.nameZh ?? id,
                  maxLines: 1,
                  style: PosterText.label.copyWith(color: Poster.ink, fontSize: compact ? 12 : 13),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _badge(IconData ic, Color bg, Color fg) => Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle, border: Border.all(color: Poster.ink, width: 1.5)),
        child: PosterIcon(icon: ic, size: 12, color: fg),
      );
}

/// 图标网格（自适应换行）。[dim] 整体置灰不可选；[compact] 用于对局内的能力选人。
class AthleteIconGrid extends StatelessWidget {
  static const columns = 4;

  final AppStore store;
  final List<String> ids;
  final Set<String> selected;
  final bool actionable;
  final bool dim;
  final bool compact;
  final void Function(String id)? onTap;
  const AthleteIconGrid({
    super.key,
    required this.store,
    required this.ids,
    this.selected = const {},
    this.actionable = false,
    this.dim = false,
    this.compact = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (ids.isEmpty) return const EmptyHint('暂无运动员', icon: Icons.style);
    return LayoutBuilder(builder: (context, bounds) {
      final width = (bounds.maxWidth - (columns - 1) * 8) / columns;
      return Wrap(
        spacing: 8,
        runSpacing: 9,
        children: [
          for (final id in ids)
            SizedBox(
              width: width.floorToDouble(),
              child: AthleteIconTile(
                store: store,
                id: id,
                selected: selected.contains(id),
                dim: dim,
                actionable: actionable,
                compact: compact,
                onTap: onTap == null ? null : () => onTap!(id),
              ),
            ),
        ],
      );
    });
  }
}

/// 纯头像按钮：只显示头像（可带选中环 / 序号徽标 / 禁用态），不显示可见中文名；
/// 中文名仅作为 Semantics / tooltip，用于竞速待决选择、换位目标与出场顺序选择。
class AthleteAvatarButton extends StatelessWidget {
  final AppStore store;
  final String id;
  final VoidCallback? onTap;
  final bool selected;
  final bool dim;
  final bool enabled;
  final String? badge;
  final double size;
  const AthleteAvatarButton({
    super.key,
    required this.store,
    required this.id,
    this.onTap,
    this.selected = false,
    this.dim = false,
    this.enabled = true,
    this.badge,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    final name = store.assets?.ma.athletes[id]?.nameZh ?? id;
    final active = enabled && onTap != null;
    return Semantics(
      button: active,
      enabled: active,
      selected: selected,
      label: name,
      child: Tooltip(
        message: name,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: active ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Stack(clipBehavior: Clip.none, children: [
              CharacterAvatar(id: id, size: size, selected: selected, dim: dim || !enabled),
              if (badge != null && badge!.isNotEmpty)
                Positioned(
                  right: -3,
                  top: -3,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Poster.yellow,
                      shape: BoxShape.circle,
                      border: Border.all(color: Poster.ink, width: 1.5),
                    ),
                    child: Text(
                      badge!,
                      maxLines: 1,
                      style: const TextStyle(
                        fontFamily: PosterText.titleFamily,
                        fontSize: 10,
                        height: 1.1,
                        fontWeight: FontWeight.w400,
                        color: Poster.ink,
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 页面底部技能面板：头像 40 + 标题 + 中文技能描述（内部滚动即可）+ 可选操作按钮 + 关闭。
/// 非模态，不改变页面其余部分的交互；[showName] 为 false 时标题固定为「技能说明」
/// （竞速中不显示角色中文名）。
class AthleteSkillPanel extends StatelessWidget {
  final AppStore store;
  final String id;
  final VoidCallback onClose;
  final VoidCallback? onAction;
  final String? actionLabel;
  final Color actionColor;
  final bool selected;
  final bool showName;
  final AthleteDef? borrowed;
  const AthleteSkillPanel({
    super.key,
    required this.store,
    required this.id,
    required this.onClose,
    this.onAction,
    this.actionLabel,
    this.actionColor = Poster.accent,
    this.selected = false,
    this.showName = true,
    this.borrowed,
  });

  @override
  Widget build(BuildContext context) {
    final a = store.assets?.ma.athletes[id];
    final fg = actionColor.computeLuminance() < 0.5 ? Poster.cream : Poster.ink;
    return Container(
      key: const ValueKey('ma-skill-panel'),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: Poster.cream,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Poster.ink, width: 2.5),
        boxShadow: const [BoxShadow(color: Poster.ink, offset: Offset(2, 3))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            CharacterAvatar(id: id, size: 40, selected: selected),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                borrowed != null ? '${a?.nameZh ?? id} · 借用${borrowed!.nameZh}'
                    : showName ? (a?.nameZh ?? id) : '技能说明',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PosterText.cardTitle.copyWith(fontSize: 15, color: Poster.ink),
              ),
            ),
            PosterIconButton(
              key: const ValueKey('ma-skill-close'),
              icon: Icons.close_rounded,
              label: '关闭技能',
              size: 30,
              iconSize: 16,
              onTap: onClose,
            ),
          ]),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 56),
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Text(
                (borrowed ?? a)?.abilityTextZh ?? '（暂无描述）',
                style: PosterText.body.copyWith(fontSize: 13, height: 1.35, color: Poster.ink),
              ),
            ),
          ),
          if (onAction != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: PosterGlossButton(
                key: const ValueKey('ma-skill-select'),
                label: actionLabel ?? '选择',
                icon: selected ? Icons.close_rounded : Icons.check_rounded,
                background: actionColor,
                foreground: fg,
                height: 32,
                radius: 8,
                expand: false,
                fontSize: 13,
                letterSpacing: 0.2,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                mini: true,
                onTap: onAction,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
