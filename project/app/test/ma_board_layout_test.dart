// MA 棋盘布局单测：31 格蛇形坐标、终点两格合并中心、tokenScale 单调夹紧。
import 'package:boardgame_app/ui/ma_board_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MaBoardLayout 常量', () {
    test('舞台与行列坐标', () {
      expect(MaBoardLayout.stageW, 375);
      expect(MaBoardLayout.stageH, 812);
      expect(MaBoardLayout.colX,
          const <double>[26, 72, 118, 164, 210, 256.6, 302.6, 348]);
      expect(MaBoardLayout.rowY, const <double>[162, 258, 354, 450]);
      expect(MaBoardLayout.cols, 8);
    });
  });

  group('MaBoardLayout.stationCenter', () {
    test('31 格：首格、行尾、换行、尾格、终点', () {
      expect(MaBoardLayout.stationCenter(0, 30), const Offset(26, 162));
      expect(MaBoardLayout.stationCenter(7, 30), const Offset(348, 162));
      expect(MaBoardLayout.stationCenter(8, 30), const Offset(348, 258));
      expect(MaBoardLayout.stationCenter(15, 30), const Offset(26, 258));
      expect(MaBoardLayout.stationCenter(16, 30), const Offset(26, 354));
      expect(MaBoardLayout.stationCenter(29, 30), const Offset(118, 450));
      expect(MaBoardLayout.stationCenter(30, 30), const Offset(49, 450));
    });

    test('越界索引夹紧', () {
      expect(MaBoardLayout.stationCenter(-1, 30), const Offset(26, 162));
      expect(MaBoardLayout.stationCenter(31, 30), const Offset(49, 450));
      expect(MaBoardLayout.stationCenter(99, 30), const Offset(49, 450));
    });

    test('相邻站点步进 8/1 的蛇形方向', () {
      // 偶数行向右：0→1 在 x 上增加；奇数行向左：8→9 在 x 上减少。
      expect(MaBoardLayout.stationCenter(1, 30).dx,
          greaterThan(MaBoardLayout.stationCenter(0, 30).dx));
      expect(MaBoardLayout.stationCenter(9, 30).dx,
          lessThan(MaBoardLayout.stationCenter(8, 30).dx));
      expect(MaBoardLayout.stationCenter(24, 30), const Offset(348, 450));
      expect(MaBoardLayout.stationCenter(25, 30), const Offset(302.6, 450));
    });
  });

  group('MaBoardLayout.tokenScale', () {
    test('首行 0.92，末行 1.06，中点 0.99', () {
      expect(MaBoardLayout.tokenScale(162), closeTo(0.92, 1e-9));
      expect(MaBoardLayout.tokenScale(450), closeTo(1.06, 1e-9));
      expect(MaBoardLayout.tokenScale(306), closeTo(0.99, 1e-9));
      expect(MaBoardLayout.tokenScale(MaBoardLayout.rowY[1]),
          closeTo(0.92 + 0.14 * 96 / 288, 1e-9));
    });

    test('y 夹紧到 [162, 450]', () {
      expect(MaBoardLayout.tokenScale(0), closeTo(0.92, 1e-9));
      expect(MaBoardLayout.tokenScale(-500), closeTo(0.92, 1e-9));
      expect(MaBoardLayout.tokenScale(999), closeTo(1.06, 1e-9));
    });

    test('随 y 单调不减', () {
      var prev = MaBoardLayout.tokenScale(0);
      for (var y = 0.0; y <= 600.0; y += 6) {
        final s = MaBoardLayout.tokenScale(y);
        expect(s, greaterThanOrEqualTo(prev), reason: 'y=$y');
        expect(s, inInclusiveRange(0.92, 1.06));
        prev = s;
      }
    });
  });
}
