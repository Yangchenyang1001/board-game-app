/// MA 共用赛道棋盘的固定舞台坐标（375×812 逻辑像素）。
/// 赛道为 8 列 × 4 行蛇形排布：0..length-1 为普通站点，index == length 为终点。
library;

import 'dart:ui' show Offset;

class MaBoardLayout {
  MaBoardLayout._();

  /// 设计舞台宽高（逻辑像素）；组件内用 FittedBox 等比缩放到可用空间。
  static const double stageW = 375;
  static const double stageH = 812;

  /// 8 列站点的圆心 x 坐标。
  static const List<double> colX = <double>[
    26,
    72,
    118,
    164,
    210,
    256.6,
    302.6,
    348
  ];

  /// 4 行站点的圆心 y 坐标。
  static const List<double> rowY = <double>[162, 258, 354, 450];

  /// 每行格数。
  static const int cols = 8;

  /// 站点 [index] 在舞台中的圆心；[length] 为赛道格数（终点索引为 length）。
  ///
  /// 蛇形规则：`row = i ~/ 8`，偶数行 `col = i % 8`，奇数行 `col = 7 - i % 8`。
  /// 终点占最后一行左侧若干格（31 格赛道为 col0-1），取该段中心 (49, 450)。
  static Offset stationCenter(int index, int length) {
    final len = length < 1 ? 1 : length;
    final i = _clampInt(index, 0, len);
    if (i == len) {
      final row = _clampInt(len ~/ cols, 0, rowY.length - 1);
      final baseCol = _colOf(len);
      final cells = len + 1;
      final rows = row + 1;
      final spare = rows * cols - cells;
      final extendCols = (spare > 0 && baseCol >= spare) ? spare : 0;
      final startCol = baseCol - extendCols;
      final x = (colX[startCol] + colX[baseCol]) / 2;
      return Offset(x, rowY[row]);
    }
    return Offset(colX[_colOf(i)], rowY[i ~/ cols]);
  }

  /// 棋子随行纵深缩放：y=162 → 0.92，y=450 → 1.06；y 先夹紧到 [162, 450]。
  static double tokenScale(double y) {
    final yy = y.isNaN ? 162.0 : y.clamp(162.0, 450.0).toDouble();
    return 0.92 + 0.14 * (yy - 162.0) / 288.0;
  }

  static int _colOf(int index) {
    final row = index ~/ cols;
    final off = index % cols;
    return row.isEven ? off : cols - 1 - off;
  }

  static int _clampInt(int v, int min, int max) =>
      v < min ? min : (v > max ? max : v);
}
