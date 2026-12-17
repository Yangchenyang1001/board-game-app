// 调试快照修改使用的 RFC 7396 JSON Merge Patch。
import 'package:flutter_test/flutter_test.dart';

import 'package:boardgame_app/state/snapshot_patch.dart';

void main() {
  test('嵌套合并且 null 删除键，数组整体替换', () {
    final target = <String, Object?>{
      'a': 1,
      'b': {'c': 2, 'd': 3},
      'list': [1, 2],
    };
    final out = applySnapshotPatch(target, {
      'a': null,
      'b': {'c': 9, 'd': null, 'e': 4},
      'list': [3],
    });
    expect(out.containsKey('a'), isFalse);
    expect(out['b'], {'c': 9, 'e': 4});
    expect(out['list'], [3]);
    // 不修改入参
    expect(target['a'], 1);
    expect(target['b'], {'c': 2, 'd': 3});
    expect(target['list'], [1, 2]);
  });

  test('非对象 patch 替换整体', () {
    expect(jsonMergePatch({'a': 1}, [1, 2]), [1, 2]);
    expect(jsonMergePatch({'a': 1}, 5), 5);
    expect(jsonMergePatch({'a': 1}, null), isNull);
  });
}
