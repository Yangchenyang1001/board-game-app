// 本地历史档案：中断记录/恢复快照、完成清理、客机指针与裁剪。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:boardgame_app/state/match_history.dart';

Map<String, Object?> _snapshot(String matchId, {String state = 'playing', int serverSeq = 1}) => {
      'schema_ver': 1,
      'epoch': 1,
      'room': {
        'room_id': 'r1',
        'game_id': 'splendor_duel',
        'state': state,
        'match_id': matchId,
        'created_at': 100,
        'server_seq': serverSeq,
        'players': [
          {'nickname': '房主', 'uid': 'h1', 'seat': 0, 'is_host': true},
          {'nickname': '客人', 'uid': 'g1', 'seat': 1, 'is_host': false},
        ],
      },
      'session': {
        'game_id': 'splendor_duel',
        'state': {'phase': 'playing', 'turn_step': 'mandatory'},
      },
    };

Map<String, Object?> _lobby(String matchId, {String gameId = 'splendor_duel', String state = 'playing'}) => {
      'room_id': 'r1',
      'game_id': gameId,
      'match_id': matchId,
      'state': state,
      'players': [
        {'nickname': '房主', 'uid': 'h1', 'seat': 0, 'is_host': true},
        {'nickname': '客人', 'uid': 'g1', 'seat': 1, 'is_host': false},
      ],
    };

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('bg_history_test_');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('主机快照落盘、完成后清理快照并重载', () async {
    final store = await MatchHistoryStore.open(directory: dir);
    await store.applyHostSnapshot(_snapshot('m1'));
    final rec = store.byId('m1')!;
    expect(rec.isInterrupted, isTrue);
    expect(rec.isHost, isTrue);
    expect(rec.progressLabel, '行动阶段');
    expect(await store.readHostSnapshot('m1'), isNotNull);

    await store.completeFromGameOver(
      matchId: 'm1',
      lobby: _lobby('m1'),
      role: 'host',
      result: {'win': 'prestige_total', 'winner_seat': 1},
    );
    final done = store.byId('m1')!;
    expect(done.isCompleted, isTrue);
    expect(done.winnerName, '客人');
    expect(done.resultReason, '20 声望');
    expect(await store.readHostSnapshot('m1'), isNull);

    final reloaded = await MatchHistoryStore.open(directory: dir);
    final r2 = reloaded.byId('m1')!;
    expect(r2.isCompleted, isTrue);
    expect(r2.winnerName, '客人');
  });

  test('客机只存恢复指针，进度可刷新且完成后保留结果', () async {
    final store = await MatchHistoryStore.open(directory: dir);
    await store.upsertGuest(
      matchId: 'g1',
      lobby: _lobby('g1'),
      hostAddress: '10.0.2.2',
      port: 47651,
      joinToken: 'tok',
      progress: '对局进行中',
    );
    expect(store.byId('g1')!.role, 'guest');
    expect(store.byId('g1')!.hostAddress, '10.0.2.2');
    await store.upsertGuest(
      matchId: 'g1',
      lobby: _lobby('g1', state: 'paused'),
      hostAddress: '10.0.2.2',
      port: 47651,
      joinToken: 'tok',
      progress: '对局暂停中',
    );
    expect(store.byId('g1')!.progressLabel, '对局暂停中');
    await store.upsertGuest(
      matchId: 'g1',
      lobby: _lobby('g1'),
      hostAddress: '10.0.2.2',
      port: 47651,
      joinToken: 'tok',
      progress: '对局进行中',
    );
    expect(store.byId('g1')!.progressLabel, '对局进行中');

    await store.completeFromGameOver(
      matchId: 'g1',
      lobby: _lobby('g1'),
      role: 'guest',
      result: {'win': 'crowns', 'winner_seat': 0},
      hostAddress: '10.0.2.2',
      port: 47651,
      joinToken: 'tok',
    );
    final rec = store.byId('g1')!;
    expect(rec.isCompleted, isTrue);
    expect(rec.winnerName, '房主');
    expect(rec.joinToken, 'tok');
    expect(rec.resultReason, '10 王冠');
  });

  test('已完成记录按上限裁剪，中断记录永不裁剪', () async {
    final store = await MatchHistoryStore.open(directory: dir, maxRecords: 2);
    await store.applyHostSnapshot(_snapshot('interrupted'));
    for (var i = 0; i < 3; i++) {
      await store.completeFromGameOver(
        matchId: 'c$i',
        lobby: _lobby('c$i'),
        role: 'host',
        result: {'win': 'prestige_total', 'winner_seat': 0},
      );
    }
    final completed = store.records.where((r) => r.isCompleted).toList();
    expect(completed.length, 2);
    expect(store.byId('interrupted')!.isInterrupted, isTrue);
    expect(store.records.length, 3);
  });

  test('替换主机快照/删除中断记录同步清理文件', () async {
    final store = await MatchHistoryStore.open(directory: dir);
    await store.applyHostSnapshot(_snapshot('m1'));
    await store.replaceHostSnapshot(
      matchId: 'm1',
      snapshot: _snapshot('m1', serverSeq: 77),
      players: const [
        HistoryPlayer(name: '新客人', uid: 'g1', seat: 1),
        HistoryPlayer(name: '新房主', uid: 'h1', seat: 0, isHost: true),
      ],
      progressLabel: '第 2 场 · 进行中',
    );
    expect(store.byId('m1')!.progressLabel, '第 2 场 · 进行中');
    final snap = await store.readHostSnapshot('m1');
    expect((snap!['room'] as Map)['server_seq'], 77);

    await store.delete('m1');
    expect(store.byId('m1'), isNull);
    expect(await store.readHostSnapshot('m1'), isNull);
    final reloaded = await MatchHistoryStore.open(directory: dir);
    expect(reloaded.records, isEmpty);
  });
}
