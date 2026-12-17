/// RFC 7396 JSON Merge Patch（调试快照修改接口用）。
///
/// 规则：patch 是对象时逐键递归，值为 null 表示删除该键；数组与非对象整体替换。
/// 返回新的 Map/List/值，不修改入参。顶层 target 必须是 Map。
library;

Object? jsonMergePatch(Object? target, Object? patch) {
  if (patch is! Map) return _copy(patch);
  final out = <String, Object?>{};
  if (target is Map) {
    for (final e in target.entries) {
      out['${e.key}'] = _copy(e.value);
    }
  }
  for (final e in patch.entries) {
    final key = '${e.key}';
    final v = e.value;
    if (v == null) {
      out.remove(key);
    } else {
      out[key] = jsonMergePatch(out[key], v);
    }
  }
  return out;
}

Object? _copy(Object? v) {
  if (v is Map) {
    return {for (final e in v.entries) '${e.key}': _copy(e.value)};
  }
  if (v is List) return [for (final e in v) _copy(e)];
  return v;
}

/// 顶层合并补丁：patch 必须是 JSON 对象，返回新的快照 Map。
Map<String, Object?> applySnapshotPatch(Map<String, Object?> snapshot, Map<String, Object?> patch) {
  final merged = jsonMergePatch(snapshot, patch);
  if (merged is Map) return merged.cast<String, Object?>();
  throw const FormatException('patch 结果不是 JSON 对象');
}
