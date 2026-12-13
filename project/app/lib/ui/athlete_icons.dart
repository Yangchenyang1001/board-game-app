/// 运动员图标网格 + 点击弹出技能详情（茶杯头风格）。
library;

import 'package:flutter/material.dart';

import '../state/app_store.dart';
import '../theme/cuphead_theme.dart';
import 'character_avatar.dart';
import 'widgets.dart';

/// 单个图标瓦片：头像 + 名字 + 可选/强制小标 + 选中环。点击弹技能详情。
class AthleteIconTile extends StatelessWidget {
  final AppStore store;
  final String id;
  final bool selected;
  final bool dim;
  final bool actionable; // 是否显示可操作手型
  final VoidCallback? onTap;
  const AthleteIconTile({super.key, required this.store, required this.id, this.selected = false, this.dim = false, this.actionable = false, this.onTap});
  @override
  Widget build(BuildContext context) {
    final a = store.assets?.ma.athletes[id];
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap ?? () => openAthleteSheet(context, store, id),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(clipBehavior: Clip.none, children: [
            CharacterAvatar(id: id, size: 66, selected: selected, dim: dim),
            if (selected)
              Positioned(right: -2, bottom: -2, child: _badge(Icons.check, Cup.teal)),
            if (actionable && !selected)
              Positioned(right: -2, bottom: -2, child: _badge(Icons.touch_app, Cup.cherry)),
          ]),
          const SizedBox(height: 4),
          SizedBox(
            width: 76,
            child: Text(a?.nameZh ?? id,
                textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: CupText.label),
          ),
          Text(a == null ? '' : (a.isOptional ? '可选' : '强制'),
              style: CupText.tiny.copyWith(color: a != null && a.isOptional ? Cup.teal : Cup.mustard, fontSize: 9)),
        ]),
      ),
    );
  }

  Widget _badge(IconData ic, Color c) => Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Cup.ink, width: 1.5)),
        child: Icon(ic, size: 12, color: Cup.cream),
      );
}

/// 图标网格（自适应换行）。
class AthleteIconGrid extends StatelessWidget {
  final AppStore store;
  final List<String> ids;
  final Set<String> selected;
  final bool actionable;
  final void Function(String id)? onTap;
  const AthleteIconGrid({super.key, required this.store, required this.ids, this.selected = const {}, this.actionable = false, this.onTap});
  @override
  Widget build(BuildContext context) {
    if (ids.isEmpty) return const EmptyHint('暂无运动员', icon: Icons.style);
    return Wrap(
      spacing: 4,
      runSpacing: 8,
      children: [
        for (final id in ids)
          AthleteIconTile(
            store: store,
            id: id,
            selected: selected.contains(id),
            actionable: actionable,
            onTap: onTap == null ? null : () => onTap!(id),
          ),
      ],
    );
  }
}

/// 技能详情底部弹层：大头像 + 名字 + 完整技能描述 + 可选操作按钮。
Future<void> openAthleteSheet(
  BuildContext context,
  AppStore store,
  String id, {
  String? actionLabel,
  VoidCallback? onAction,
  bool selected = false,
  Color actionColor = Cup.cherry,
}) {
  final a = store.assets?.ma.athletes[id];
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(18),
      decoration: inkPanel(color: Cup.cream, radius: 24),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CharacterAvatar(id: id, size: 92, selected: selected),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a?.nameZh ?? id, style: CupText.title),
                const SizedBox(height: 6),
                StatusPill(a != null && a.isOptional ? '可选能力' : '强制能力', color: a != null && a.isOptional ? Cup.teal : Cup.mustard),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          const SectionTitle('技能描述', icon: Icons.auto_stories),
          Text(a?.abilityTextZh ?? '（暂无描述）', style: CupText.body),
          if ((a?.abilityTextEn ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('英文原文', style: CupText.label.copyWith(color: Cup.inkSoft)),
            const SizedBox(height: 2),
            Text(a?.abilityTextEn ?? '', style: CupText.tiny.copyWith(fontStyle: FontStyle.italic, height: 1.3)),
          ],
          if (onAction != null) ...[
            const SizedBox(height: 18),
            CartoonButton(
              label: actionLabel ?? '确定',
              icon: selected ? Icons.close : Icons.check,
              color: actionColor,
              expand: true,
              onPressed: () {
                Navigator.of(ctx).pop();
                onAction();
              },
            ),
          ],
        ]),
      ),
    ),
  );
}
