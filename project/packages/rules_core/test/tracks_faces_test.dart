// 官方赛道面交替策略（FR-8）数据契约测试：
// 4 场固定 mild → wild → mild → wild，每面各 2 场。
// 数据从真实 tracks.json 读取并经公开 loader 解析，不硬编码绕过资产。
import 'dart:convert';
import 'dart:io';

import 'package:rules_core/rules_core.dart';
import 'package:test/test.dart';

const _expectedFaces = ['mild', 'wild', 'mild', 'wild'];

/// 支持从 packages/rules_core、project、app 或仓库根目录运行测试。
String _locateTracksAsset() {
  final root = Directory.current.path;
  final candidates = [
    '$root/../../app/assets/rules/magical_athlete/tracks.json', // cwd = packages/rules_core
    '$root/../app/assets/rules/magical_athlete/tracks.json', // cwd = packages
    '$root/assets/rules/magical_athlete/tracks.json', // cwd = app
    '$root/project/app/assets/rules/magical_athlete/tracks.json', // cwd = repo root
  ];
  for (final p in candidates) {
    if (File(p).existsSync()) return File(p).absolute.path;
  }
  throw StateError('找不到 tracks.json，已尝试：\n${candidates.join('\n')}');
}

void main() {
  late Map<String, Object?> raw;
  late List<TrackDef> tracks;

  setUpAll(() {
    final file = File(_locateTracksAsset());
    raw = (jsonDecode(file.readAsStringSync()) as Map).cast<String, Object?>();
    tracks = (raw['tracks'] as List)
        .map((e) => TrackDef.fromJson((e as Map).cast<String, Object?>()))
        .toList();
  });

  test('官方默认策略：4 场 faces 严格交替 mild,wild,mild,wild 且每面各 2 场', () {
    expect(raw['tracks'], hasLength(4), reason: '官方固定 4 场');
    expect(tracks.map((t) => t.raceIndex).toList(), [0, 1, 2, 3],
        reason: 'race_index 应按场次递增');
    final faces = tracks.map((t) => t.face).toList();
    expect(faces, _expectedFaces);
    for (var i = 1; i < faces.length; i++) {
      expect(faces[i], isNot(faces[i - 1]),
          reason: '第 ${i + 1} 场应与上一场面不同，必须严格交替');
    }
    expect(faces.where((f) => f == 'mild').length, 2,
        reason: 'Mild 面应各出现 2 场');
    expect(faces.where((f) => f == 'wild').length, 2,
        reason: 'Wild 面应各出现 2 场');
    expect(faces.toSet(), {'mild', 'wild'}, reason: '仅允许 mild / wild 两种面');
  });

  test('真实 tracks.json 通过 validateTracks 校验（含官方 faces 顺序约束）', () {
    expect(validateTracks(raw), isEmpty);
  });
}
