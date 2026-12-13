/// 快照持久化（M3）：保留最近 2 份，写失败不阻塞对局，连续失败计数供 UI 提示。
library;

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

class SnapshotStore {
  Directory? _dir;
  int consecutiveFailures = 0;
  static const int keep = 2;

  Future<Directory> _ensure() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/snapshots');
    if (!await d.exists()) await d.create(recursive: true);
    _dir = d;
    return d;
  }

  /// 轮转写入：current → prev，新写 current。失败累计计数。
  Future<void> save(Map<String, Object?> snap) async {
    try {
      final d = await _ensure();
      final cur = File('${d.path}/current.json');
      final prev = File('${d.path}/prev.json');
      if (await cur.exists()) {
        await cur.copy(prev.path);
      }
      await cur.writeAsString(jsonEncode(snap), flush: true);
      consecutiveFailures = 0;
    } catch (_) {
      consecutiveFailures++;
    }
  }

  /// 读取最近一份有效快照（current 优先，损坏回退 prev）。
  Future<Map<String, Object?>?> load() async {
    try {
      final d = await _ensure();
      for (final name in ['current.json', 'prev.json']) {
        final f = File('${d.path}/$name');
        if (!await f.exists()) continue;
        try {
          final j = jsonDecode(await f.readAsString());
          if (j is Map) return j.cast<String, Object?>();
        } catch (_) {
          continue;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> clear() async {
    try {
      final d = await _ensure();
      for (final name in ['current.json', 'prev.json']) {
        final f = File('${d.path}/$name');
        if (await f.exists()) await f.delete();
      }
    } catch (_) {}
  }
}
