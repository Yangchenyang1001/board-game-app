import 'package:flutter/material.dart';

import '../theme/poster_theme.dart';

/// 玩家可选头像（与 assets/art/athletes/<id>.png 对应）。
const kProfileAvatarIds = <String>[
  'alchemist',
  'banana',
  'centaur',
  'dicemonger',
  'egg',
  'hare',
  'magician',
  'rocket_scientist',
  'skipper',
  'twin',
  'party_animal',
  'mastermind',
];

const kProfileDefaultAvatar = 'alchemist';
const kProfileDefaultColor = 'ruby';

class ProfileColorOption {
  final String id;
  final String label;
  final Color color;
  const ProfileColorOption(this.id, this.label, this.color);
}

const kProfileColors = <ProfileColorOption>[
  ProfileColorOption('ruby', '红宝石', Poster.red),
  ProfileColorOption('sapphire', '蓝宝石', Poster.blue),
  ProfileColorOption('amber', '琥珀', Poster.yellowDeep),
  ProfileColorOption('emerald', '祖母绿', Color(0xFF1FA97A)),
  ProfileColorOption('violet', '紫水晶', Color(0xFF7B3FE4)),
  ProfileColorOption('teal', '绿松石', Color(0xFF0E9AA7)),
  ProfileColorOption('ink', '墨黑', Poster.ink),
  ProfileColorOption('peach', '蜜桃', Poster.accent),
];

Color profileColor(String id) {
  for (final c in kProfileColors) {
    if (c.id == id) return c.color;
  }
  return kProfileColors.first.color;
}

String profileColorLabel(String id) {
  for (final c in kProfileColors) {
    if (c.id == id) return c.label;
  }
  return kProfileColors.first.label;
}
