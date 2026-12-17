/// 本地历史档案：完整对局记录 + 中断对局恢复快照。
///
/// 主机：索引里存摘要，`snapshots/<matchId>.json` 存完整快照；
/// 客机：索引里只存恢复指针（主机地址/端口/join_token），不存对局状态。
/// 已完成的对局只保留摘要，不保留快照。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

class HistoryPlayer {
  final String name;
  final String uid;
  final int seat;
  final bool isHost;

  const HistoryPlayer({required this.name, this.uid = '', required this.seat, this.isHost = false});

  Map<String, Object?> toJson() => {'name': name, 'uid': uid, 'seat': seat, 'is_host': isHost};

  factory HistoryPlayer.fromJson(Map<String, Object?> j) => HistoryPlayer(
        name: (j['name'] as String?) ?? '玩家',
        uid: (j['uid'] as String?) ?? '',
        seat: _int(j['seat']),
        isHost: j['is_host'] == true,
      );
}

class MatchRecord {
  final String id;
  String roomId;
  final String gameId;
  final String role; // host / guest
  String status; // interrupted / completed
  final int startedAtMs;
  int updatedAtMs;
  int? finishedAtMs;
  List<HistoryPlayer> players;
  String progressLabel;
  String? winnerName;
  String? resultReason;
  Map<String, Object?>? resultSummary;
  int schemaVersion;
  String? hostAddress;
  int? port;
  String? joinToken; // 仅客机恢复指针

  MatchRecord({
    required this.id,
    required this.roomId,
    required this.gameId,
    required this.role,
    required this.status,
    required this.startedAtMs,
    required this.updatedAtMs,
    this.finishedAtMs,
    required this.players,
    this.progressLabel = '对局进行中',
    this.winnerName,
    this.resultReason,
    this.resultSummary,
    this.schemaVersion = 1,
    this.hostAddress,
    this.port,
    this.joinToken,
  });

  bool get isInterrupted => status == 'interrupted';
  bool get isCompleted => status == 'completed';
  bool get isHost => role == 'host';

  Map<String, Object?> toJson() => {
        'id': id,
        'room_id': roomId,
        'game_id': gameId,
        'role': role,
        'status': status,
        'started_at_ms': startedAtMs,
        'updated_at_ms': updatedAtMs,
        'finished_at_ms': finishedAtMs,
        'players': [for (final p in players) p.toJson()],
        'progress_label': progressLabel,
        'winner_name': winnerName,
        'result_reason': resultReason,
        'result_summary': resultSummary,
        'schema_version': schemaVersion,
        'host_address': hostAddress,
        'port': port,
        'join_token': joinToken,
      };

  factory MatchRecord.fromJson(Map<String, Object?> j) => MatchRecord(
        id: j['id'] as String,
        roomId: (j['room_id'] as String?) ?? '',
        gameId: (j['game_id'] as String?) ?? '',
        role: (j['role'] as String?) ?? 'host',
        status: (j['status'] as String?) ?? 'interrupted',
        startedAtMs: _int(j['started_at_ms']),
        updatedAtMs: _int(j['updated_at_ms']),
        finishedAtMs: j['finished_at_ms'] == null ? null : _int(j['finished_at_ms']),
        players: [
          for (final p in ((j['players'] as List?) ?? const []).whereType<Map>())
            HistoryPlayer.fromJson(p.cast<String, Object?>()),
        ],
        progressLabel: (j['progress_label'] as String?) ?? '对局进行中',
        winnerName: j['winner_name'] as String?,
        resultReason: j['result_reason'] as String?,
        resultSummary: (j['result_summary'] as Map?)?.cast<String, Object?>(),
        schemaVersion: _int(j['schema_version']),
        hostAddress: j['host_address'] as String?,
        port: j['port'] == null ? null : _int(j['port']),
        joinToken: j['join_token'] as String?,
      );
}

int _int(Object? v) {
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? 0;
  return 0;
}

class MatchHistoryStore {
  MatchHistoryStore._(this._dir, {this.maxRecords = 50, int Function()? clock})
      : _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  final Directory? _dir;
  final int maxRecords;
  final int Function() _clock;
  final List<MatchRecord> _records = [];
  Future<void> _tail = Future<void>.value();
  bool _disposed = false;
  int _tmpCounter = 0;

  /// 最近一次磁盘写失败信息（成功写入清空）；供调试接口/测试判断。
  String? lastWriteError;

  /// 记录列表（按写入顺序，解析时已去重；UI 自行排序筛选）。
  List<MatchRecord> get records => List.unmodifiable(_records);
  bool get persistent => _dir != null;

  void Function()? onChanged;

  static Future<MatchHistoryStore> open({Directory? directory, int maxRecords = 50, int Function()? clock}) async {
    Directory? dir = directory;
    // flutter test 环境下 path_provider 的平台通道不会返回：直接用内存模式，
    // 避免 AppStore.create 在单元/组件测试里挂起。需要落盘测试时显式传 directory。
    final inFlutterTest = Platform.environment.containsKey('FLUTTER_TEST') ||
        const bool.fromEnvironment('FLUTTER_TEST');
    if (dir == null && !inFlutterTest) {
      try {
        final base = await getApplicationDocumentsDirectory();
        dir = Directory('${base.path}/match_history');
      } catch (_) {
        dir = null; // 无 path_provider 插件时退化为内存模式
      }
    }
    final store = MatchHistoryStore._(dir, maxRecords: maxRecords, clock: clock);
    if (dir != null) {
      try {
        await dir.create(recursive: true);
      } catch (_) {
        // 保持内存模式可用
      }
    }
    await store.load();
    return store;
  }

  MatchRecord? byId(String id) {
    for (final r in _records) {
      if (r.id == id) return r;
    }
    return null;
  }

  Future<void> load() async {
    _records.clear();
    final dir = _dir;
    if (dir == null) return;
    try {
      final f = File('${dir.path}/index.json');
      if (!await f.exists()) return;
      final raw = jsonDecode(await f.readAsString());
      if (raw is! Map) throw const FormatException('history index is not an object');
      final list = raw['records'];
      if (list is! List) return;
      final seen = <String>{};
      for (final item in list.whereType<Map>()) {
        try {
          final rec = MatchRecord.fromJson(item.cast<String, Object?>());
          if (rec.id.isEmpty || !seen.add(rec.id)) continue;
          _records.add(rec);
        } catch (_) {
          // 跳过损坏的单条记录
        }
      }
    } catch (_) {
      // 索引损坏：保留原文件供排查，本次以空档案启动
      try {
        final f = File('${dir.path}/index.json');
        if (await f.exists()) await f.copy('${f.path}.corrupt');
      } catch (_) {}
    }
  }

  Future<void> _writeIndex() async {
    final dir = _dir;
    if (dir == null) return;
    final payload = {
      'version': 1,
      'records': [for (final r in _records) r.toJson()],
    };
    await _atomicWrite(File('${dir.path}/index.json'), jsonEncode(payload));
  }

  Future<void> _atomicWrite(File target, String text) async {
    final tmp = File('${target.path}.tmp${_tmpCounter++}');
    await tmp.writeAsString(text, flush: true);
    try {
      await tmp.rename(target.path);
    } catch (_) {
      // Windows 上 rename 覆盖已存在文件可能失败：降级为删除后重命名。
      if (await target.exists()) await target.delete();
      await tmp.rename(target.path);
    }
  }

  String _safeId(String id) => id.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
  File? _snapshotFile(String id) {
    final dir = _dir;
    if (dir == null) return null;
    return File('${dir.path}/snapshots/${_safeId(id)}.json');
  }

  Future<void> _writeSnapshot(String id, Map<String, Object?> snapshot) async {
    final f = _snapshotFile(id);
    if (f == null) return;
    await f.parent.create(recursive: true);
    await _atomicWrite(f, jsonEncode(snapshot));
  }

  Future<void> _deleteSnapshot(String id) async {
    final f = _snapshotFile(id);
    if (f == null) return;
    try {
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final c = Completer<void>();
    _tail = _tail.then((_) async {
      try {
        await action();
        lastWriteError = null;
      } catch (e) {
        lastWriteError = e.toString();
      } finally {
        c.complete();
      }
    });
    return c.future;
  }

  Future<void> flush() => _tail;

  void _notify() {
    if (!_disposed) onChanged?.call();
  }

  void _sortAndPrune() {
    // 只淘汰最旧的已完成记录；中断对局永远保留。
    final completed = _records.where((r) => r.isCompleted).toList()
      ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    if (completed.length <= maxRecords) return;
    final removeIds = completed.skip(maxRecords).map((r) => r.id).toSet();
    _records.removeWhere((r) => removeIds.contains(r.id));
  }

  List<HistoryPlayer> _playersFrom(Object? raw, {required bool hostSnapshot}) {
    final out = <HistoryPlayer>[];
    if (raw is! List) return out;
    var i = 0;
    for (final item in raw.whereType<Map>()) {
      final p = item.cast<String, Object?>();
      out.add(HistoryPlayer(
        name: (p['nickname'] as String?) ?? (p['name'] as String?) ?? '玩家',
        uid: hostSnapshot ? ((p['uid'] as String?) ?? '') : '',
        seat: _int(p['seat'] ?? i),
        isHost: p['is_host'] == true,
      ));
      i++;
    }
    return out;
  }

  static bool _isOver(String gameId, Map<String, Object?>? state) {
    if (state == null) return false;
    if (gameId == 'splendor_duel') return state['phase'] == 'over';
    if (gameId == 'magical_athlete') return state['phase'] == 'final';
    return false;
  }

  static String progressLabel(String gameId, Map<String, Object?>? state) {
    if (state == null) return '对局进行中';
    if (gameId == 'magical_athlete') {
      final phase = state['phase'] as String? ?? '';
      final race = _int(state['race_index']) + 1;
      switch (phase) {
        case 'draft':
          return '轮抽进行中';
        case 'select':
          return '第 $race 场 · 派员';
        case 'pre_race':
          return '第 $race 场 · 赛前';
        case 'race':
          return '第 $race 场 · 进行中';
        case 'race_result':
          return '第 $race 场 · 已结算';
        case 'final':
          return '已结束';
      }
      return '对局进行中';
    }
    if (gameId == 'splendor_duel') {
      if (state['phase'] == 'over') return '已结束';
      switch (state['turn_step'] as String?) {
        case 'optional_privilege':
          return '可选特权阶段';
        case 'optional_refill':
          return '可选补牌阶段';
        case 'mandatory':
          return '行动阶段';
        case 'end_check':
          return '回合结算';
      }
    }
    return '对局进行中';
  }

  /// 解析结果（只取展示摘要，不保存完整 state）。返回 winner/reason/summary。
  static Map<String, Object?>? summarizeResult(
    String gameId,
    Map<String, Object?> result,
    List<HistoryPlayer> players,
  ) {
    String nameForSeat(int seat) {
      for (final p in players) {
        if (p.seat == seat) return p.name;
      }
      return '玩家${seat + 1}';
    }

    if (gameId == 'splendor_duel') {
      final ws = result['winner_seat'];
      if (ws is! num) return null;
      final win = result['win'] as String?;
      final reason = switch (win) {
        'prestige_total' => '20 声望',
        'crowns' => '10 王冠',
        'mono_color_prestige' => '同色 10 声望',
        _ => null,
      };
      return {
        'winner': nameForSeat(ws.toInt()),
        'reason': reason,
        'summary': {'win': win, 'winner_seat': ws.toInt()},
      };
    }
    if (gameId == 'magical_athlete') {
      Map<String, Object?>? scores;
      final raw = result['scores'];
      if (raw is Map) {
        scores = raw.cast<String, Object?>();
      } else if (result['state'] is Map) {
        final st = (result['state'] as Map).cast<String, Object?>();
        if (st['scores'] is Map) scores = (st['scores'] as Map).cast<String, Object?>();
      }
      if (scores == null) return null;
      final totals = <int, int>{};
      for (final medal in ['gold', 'silver', 'bronze']) {
        final m = scores[medal];
        if (m is! Map) continue;
        for (final e in m.entries) {
          final seat = _int(e.key);
          totals[seat] = (totals[seat] ?? 0) + _int(e.value);
        }
      }
      if (totals.isEmpty) return null;
      final best = totals.values.fold<int>(0, (a, b) => b > a ? b : a);
      final winners = [
        for (final e in totals.entries)
          if (e.value == best) nameForSeat(e.key),
      ];
      return {
        'winner': winners.join('、'),
        'reason': '总分最高（$best 分）',
        'summary': {'scores': scores},
      };
    }
    return null;
  }

  void _applyResult(MatchRecord rec, Map<String, Object?>? result, {Map<String, Object?>? state}) {
    Map<String, Object?>? payload = result;
    if (payload == null && state != null) {
      if (rec.gameId == 'splendor_duel') {
        payload = {'win': state['win'], 'winner_seat': state['winner_seat']};
      } else if (rec.gameId == 'magical_athlete') {
        final s = state['scores'];
        if (s is Map) payload = {'scores': s};
      }
    }
    if (payload == null) return;
    final info = summarizeResult(rec.gameId, payload, rec.players);
    if (info == null) return;
    rec.winnerName = (info['winner'] as String?) ?? rec.winnerName;
    rec.resultReason = (info['reason'] as String?) ?? rec.resultReason;
    final summary = info['summary'];
    if (summary is Map) rec.resultSummary = summary.cast<String, Object?>();
  }

  /// 主机每次持久化：upsert 中断记录并写完整快照；对局结束时转已完成并清理快照。
  Future<void> applyHostSnapshot(Map<String, Object?> snap) async {
    final room = (snap['room'] as Map?)?.cast<String, Object?>();
    if (room == null) return;
    final matchId = (room['match_id'] as String?) ?? '';
    if (matchId.isEmpty) return;
    final gameId = (room['game_id'] as String?) ?? '';
    if (gameId != 'magical_athlete' && gameId != 'splendor_duel') return;
    final state = (room['state'] as String?) ?? '';
    if (state == 'lobby' || state == 'dissolved') return;
    final session = (snap['session'] as Map?)?.cast<String, Object?>();
    final gameState = (session?['state'] as Map?)?.cast<String, Object?>();
    final over = state == 'over' || _isOver(gameId, gameState);
    final now = _clock();
    final players = _playersFrom(room['players'], hostSnapshot: true);

    var rec = byId(matchId);
    if (rec == null) {
      rec = MatchRecord(
        id: matchId,
        roomId: (room['room_id'] as String?) ?? '',
        gameId: gameId,
        role: 'host',
        status: over ? 'completed' : 'interrupted',
        startedAtMs: _int(room['created_at']) == 0 ? now : _int(room['created_at']),
        updatedAtMs: now,
        finishedAtMs: over ? now : null,
        players: players,
        progressLabel: over ? '已结束' : progressLabel(gameId, gameState),
        schemaVersion: _int(snap['schema_ver']),
      );
      _records.insert(0, rec);
    } else {
      if (rec.isCompleted) return; // 已完成记录不被后续写入降级
      rec.roomId = (room['room_id'] as String?) ?? rec.roomId;
      rec.players = players;
      rec.updatedAtMs = now;
      rec.schemaVersion = _int(snap['schema_ver']);
      rec.progressLabel = over ? '已结束' : progressLabel(gameId, gameState);
    }
    if (over) {
      rec.status = 'completed';
      rec.finishedAtMs ??= now;
      rec.progressLabel = '已结束';
      _applyResult(rec, null, state: gameState);
    }
    _sortAndPrune();
    _notify();
    await _enqueue(() async {
      if (over) {
        await _deleteSnapshot(matchId);
      } else {
        await _writeSnapshot(matchId, snap);
      }
      await _writeIndex();
    });
  }

  /// 客机记录指针 upsert（不存对局状态）。
  Future<void> upsertGuest({
    required String matchId,
    required Map<String, Object?> lobby,
    required String hostAddress,
    required int port,
    required String joinToken,
    String? progress,
  }) async {
    if (matchId.isEmpty) return;
    final gameId = (lobby['game_id'] as String?) ?? '';
    if (gameId != 'magical_athlete' && gameId != 'splendor_duel') return;
    final state = (lobby['state'] as String?) ?? '';
    if (state != 'playing' && state != 'paused' && state != 'over') return;
    final now = _clock();
    final players = _playersFrom(lobby['players'], hostSnapshot: false);
    var rec = byId(matchId);
    if (rec == null) {
      rec = MatchRecord(
        id: matchId,
        roomId: (lobby['room_id'] as String?) ?? '',
        gameId: gameId,
        role: 'guest',
        status: state == 'over' ? 'completed' : 'interrupted',
        startedAtMs: now,
        updatedAtMs: now,
        finishedAtMs: state == 'over' ? now : null,
        players: players,
        progressLabel: progress ?? '对局进行中',
        schemaVersion: 1,
      );
      _records.insert(0, rec);
    } else {
      rec.players = players;
      rec.updatedAtMs = now;
      if (progress != null) rec.progressLabel = progress;
    }
    rec.roomId = (lobby['room_id'] as String?) ?? rec.roomId;
    rec.hostAddress = hostAddress;
    rec.port = port;
    rec.joinToken = joinToken;
    if (state == 'over') {
      rec.status = 'completed';
      rec.finishedAtMs ??= now;
      rec.progressLabel = '已结束';
    } else if (!rec.isCompleted) {
      rec.status = 'interrupted';
      rec.finishedAtMs = null;
    }
    _sortAndPrune();
    _notify();
    await _enqueue(_writeIndex);
  }

  /// 对局结束：把记录标为已完成、写入结果摘要并删除主机快照。
  Future<void> completeFromGameOver({
    required String matchId,
    required Map<String, Object?> lobby,
    required String role,
    Map<String, Object?>? result,
    String? hostAddress,
    int? port,
    String? joinToken,
    String? progress,
  }) async {
    if (matchId.isEmpty) return;
    final gameId = (lobby['game_id'] as String?) ?? '';
    if (gameId != 'magical_athlete' && gameId != 'splendor_duel') return;
    final now = _clock();
    final isHost = role == 'host';
    var rec = byId(matchId);
    if (rec == null) {
      rec = MatchRecord(
        id: matchId,
        roomId: (lobby['room_id'] as String?) ?? '',
        gameId: gameId,
        role: role,
        status: 'completed',
        startedAtMs: now,
        updatedAtMs: now,
        finishedAtMs: now,
        players: _playersFrom(lobby['players'], hostSnapshot: isHost),
        progressLabel: '已结束',
        schemaVersion: 1,
      );
      _records.insert(0, rec);
    }
    rec.players = _playersFrom(lobby['players'], hostSnapshot: isHost);
    rec.status = 'completed';
    rec.finishedAtMs ??= now;
    rec.updatedAtMs = now;
    rec.progressLabel = '已结束';
    if (!isHost) {
      if (hostAddress != null) rec.hostAddress = hostAddress;
      if (port != null) rec.port = port;
      if (joinToken != null) rec.joinToken = joinToken;
    }
    if (progress != null) rec.progressLabel = progress;
    final state = result?['state'] is Map ? ((result!['state'] as Map).cast<String, Object?>()) : null;
    _applyResult(rec, result, state: state);
    _sortAndPrune();
    _notify();
    await _enqueue(() async {
      await _deleteSnapshot(matchId);
      await _writeIndex();
    });
  }

  /// 替换一条主机中断记录的完整快照（调试接口使用；调用方负责校验）。
  Future<void> replaceHostSnapshot({
    required String matchId,
    required Map<String, Object?> snapshot,
    required List<HistoryPlayer> players,
    required String progressLabel,
  }) async {
    final rec = byId(matchId);
    if (rec == null || !rec.isHost || !rec.isInterrupted) return;
    rec.players = players;
    rec.progressLabel = progressLabel;
    rec.updatedAtMs = _clock();
    rec.status = 'interrupted';
    rec.finishedAtMs = null;
    _notify();
    await _enqueue(() async {
      await _writeSnapshot(matchId, snapshot);
      await _writeIndex();
    });
  }

  Future<Map<String, Object?>?> readHostSnapshot(String matchId) async {
    await flush();
    final f = _snapshotFile(matchId);
    if (f == null || !await f.exists()) return null;
    try {
      final raw = jsonDecode(await f.readAsString());
      if (raw is Map) return raw.cast<String, Object?>();
    } catch (_) {}
    return null;
  }

  Future<void> delete(String matchId) async {
    final before = _records.length;
    _records.removeWhere((r) => r.id == matchId);
    _notify();
    await _enqueue(() async {
      await _deleteSnapshot(matchId);
      if (_records.length != before) await _writeIndex();
    });
  }

  Future<void> clear() async {
    _records.clear();
    _notify();
    await _enqueue(() async {
      final dir = _dir;
      if (dir != null) {
        try {
          final snaps = Directory('${dir.path}/snapshots');
          if (await snaps.exists()) await snaps.delete(recursive: true);
        } catch (_) {}
      }
      await _writeIndex();
    });
  }

  void dispose() {
    _disposed = true;
    onChanged = null;
  }
}
