/// MA 座位配色：场上棋子/计分板/结算页统一用同一套「座位 → 玩家色」。
/// seat 超出 0..3 时循环取色，避免越界。
library;

import 'package:flutter/material.dart';

import '../theme/poster_theme.dart';

const List<Color> _maSeatColors = <Color>[
  Poster.blue,
  Poster.red,
  Color(0xFF2E8B57),
  Color(0xFF7A3EB1),
  Color(0xFFE07B1A),
  Color(0xFFD81B7A),
];

/// 座位颜色：seat0 蓝、seat1 红、seat2 绿、seat3 紫、seat4 橙、seat5 玫红；
/// 超过 6 人循环取色（黄保留给当前回合环）。
Color maSeatColor(int seat) => _maSeatColors[seat % _maSeatColors.length];
