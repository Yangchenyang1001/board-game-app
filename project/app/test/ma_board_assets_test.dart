// MA 棋盘资源测试：wild 背景与三张特殊格贴图必须由 p5 矢量场景导出，
// 尺寸和透明通道正确，避免误提交旧图或白底贴图。
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

Future<Uint8List> _assetBytes(String path) async {
  final data = await rootBundle.load(path);
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

Future<ui.Image> _decode(String path) async {
  final bytes = await _assetBytes(path);
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

bool _isPng(Uint8List bytes) =>
    bytes.length >= 8 &&
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4E &&
    bytes[3] == 0x47 &&
    bytes[4] == 0x0D &&
    bytes[5] == 0x0A &&
    bytes[6] == 0x1A &&
    bytes[7] == 0x0A;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('wild 背景是 750x1624 的 WebP', () async {
    const path = 'assets/compact/ma_board_wild.webp';
    final bytes = await _assetBytes(path);
    expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WEBP');
    final image = await _decode(path);
    expect(image.width, 750);
    expect(image.height, 1624);
    image.dispose();
  });

  test('wild 三类特殊格贴图是透明 160x160 PNG', () async {
    const assets = <String, String>{
      'assets/art/ma/special_trip.png': '捕兽夹',
      'assets/art/ma/special_star.png': '宝箱',
      'assets/art/ma/special_mud.png': '流沙',
    };
    for (final entry in assets.entries) {
      final bytes = await _assetBytes(entry.key);
      expect(_isPng(bytes), isTrue, reason: '${entry.value} 必须是 PNG 文件');
      final image = await _decode(entry.key);
      expect(image.width, 160, reason: '${entry.value} 宽度');
      expect(image.height, 160, reason: '${entry.value} 高度');

      final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      expect(raw, isNotNull);
      final pixels = raw!.buffer.asUint8List();
      int alphaAt(int x, int y) => pixels[(y * 160 + x) * 4 + 3];

      expect(alphaAt(0, 0), 0, reason: '${entry.value} 左上角应透明');
      expect(alphaAt(159, 0), 0, reason: '${entry.value} 右上角应透明');
      expect(alphaAt(0, 159), 0, reason: '${entry.value} 左下角应透明');
      expect(alphaAt(159, 159), 0, reason: '${entry.value} 右下角应透明');
      expect(alphaAt(80, 80), greaterThan(0),
          reason: '${entry.value} 中心应有图案');
      image.dispose();
    }
  });
}
