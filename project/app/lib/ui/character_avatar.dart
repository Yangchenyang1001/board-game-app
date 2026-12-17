/// 运动员头像：统一走 ArtSlot 占位（assets/art/athletes/<id>.png）。
/// 缺图时显示海报风占位块（奶油底 + 墨边 + 「占位」角标）。
/// 旧的橡皮管小怪物矢量绘制已移除（规范：界面编辑海报风，不使用吉祥物/角色插画）。
library;

import 'package:flutter/material.dart';

import '../theme/poster_theme.dart';
import 'poster_ui.dart';

/// 运动员棋子：优先 `assets/art/athletes/token_<id>.png`，缺图回退为圆形头像。
class AthleteToken extends StatelessWidget {
  final String id;
  final double size;
  final bool dim;
  const AthleteToken({super.key, required this.id, this.size = 32, this.dim = false});

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(
      'assets/art/athletes/token_$id.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: '$id 棋子',
      errorBuilder: (_, __, ___) => CharacterAvatar(id: id, size: size),
    );
    return Opacity(opacity: dim ? 0.4 : 1, child: img);
  }
}

/// 角色头像。[size] 为直径；[selected] 选中黄圈；[dim] 置灰。
class CharacterAvatar extends StatelessWidget {
  final String id;
  final double size;
  final bool selected;
  final bool dim;
  const CharacterAvatar({super.key, required this.id, this.size = 64, this.selected = false, this.dim = false});

  @override
  Widget build(BuildContext context) {
    final slot = ArtSlot(
      assetId: 'athletes/$id',
      size: size,
      circle: true,
      label: id,
      icon: Icons.emoji_events_outlined,
      fit: BoxFit.cover,
    );
    final content = selected
        ? Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Poster.ink, width: 2.5),
              boxShadow: const [
                BoxShadow(color: Poster.yellow, offset: Offset(0, 0), spreadRadius: 3, blurRadius: 0),
              ],
            ),
            child: slot,
          )
        : slot;
    return Opacity(opacity: dim ? 0.4 : 1, child: content);
  }
}
