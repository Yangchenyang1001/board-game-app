// 冒烟脚本：纯 Dart 运行（dart run tool/smoke.dart），加载资产并跑通 MA 全流程。
// 不经 test runner（避免子进程管道沙箱边界）。
import 'dart:convert';
import 'dart:io';

import 'package:rules_core/rules_core.dart';

MaDefs loadDefs() {
  final base = Directory.current.path;
  final dir = '$base/../../app/assets/rules/magical_athlete';
  final athletesRaw = (jsonDecode(File('$dir/athletes.json').readAsStringSync()) as List)
      .map((e) => AthleteDef.fromJson((e as Map).cast<String, Object?>()))
      .toList();
  final tracksRaw = (jsonDecode(File('$dir/tracks.json').readAsStringSync()) as Map)
      .cast<String, Object?>();
  final chipsRaw = (jsonDecode(File('$dir/chips.json').readAsStringSync()) as Map)
      .cast<String, Object?>();
  final issues = [
    ...validateAthletes((jsonDecode(File('$dir/athletes.json').readAsStringSync()) as List)),
    ...validateTracks(tracksRaw),
    ...validateChips(chipsRaw),
  ];
  if (issues.isNotEmpty) {
    stderr.writeln('DATA ISSUES:\n${issues.join('\n')}');
    exit(2);
  }
  return MaDefs(
    athletes: {for (final a in athletesRaw) a.id: a},
    tracks: (tracksRaw['tracks'] as List)
        .map((e) => TrackDef.fromJson((e as Map).cast<String, Object?>()))
        .toList(),
    chips: ChipDef.fromJson(chipsRaw),
  );
}

void main() {
  final defs = loadDefs();
  final eng = MaEngine(defs);
  var s = eng.setup(seed: 42, seatCount: 4);
  print('setup ok: variant=${s.variant} pool=${s.draft.pool.length} order=${s.draft.pickOrder}');
  // 跑完轮抽
  var guard = 0;
  while (s.phase == 'draft' && guard++ < 200) {
    final seat = s.draft.currentPicker;
    final id = s.draft.pool.first;
    s = eng.applyAction(s, seat: seat, type: 'draft_pick', payload: {'athlete_id': id}).state;
  }
  print('after draft: phase=${s.phase} teams=${s.draft.teams}');
  // 暗选第一场
  for (var seat = 0; seat < s.seatCount; seat++) {
    final team = s.draft.teams[seat]!;
    s = eng.applyAction(s, seat: seat, type: 'select', payload: {'athlete_ids': [team[0]]}).state;
  }
  print('after select: phase=${s.phase} pending=${s.pending.map((p) => p.kind).toList()}');
  // 应答赛前待决
  guard = 0;
  while (s.pending.isNotEmpty && guard++ < 50) {
    final h = s.pending[0];
    Map<String, Object?> payload = {};
    if (h.kind == 'egg_pick') {
      payload = {'athlete_id': (h.data['options'] as List).first};
    } else if (h.kind == 'twin_pick') {
      payload = {'skip': true};
    }
    s = eng.applyAction(s, seat: h.seat, type: h.kind, payload: payload).state;
  }
  print('after pre_race: phase=${s.phase} flow=${s.flow} turnSeat=${s.turnSeat} current=${s.currentAthlete}');
  // 自动跑竞速：掷骰 + 应答所有待决（接受第一个目标/跳过可选）
  guard = 0;
  while (s.phase == 'race' && guard++ < 2000) {
    if (s.pending.isNotEmpty) {
      final h = s.pending[0];
      Map<String, Object?> payload = {'skip': true};
      if (h.kind == 'mastermind_predict') {
        payload = {'target': (h.data['options'] as List).first};
      } else if (h.kind == 'copycat_pick') {
        payload = {'target': (h.data['options'] as List).first};
      } else if (h.kind == 'hypnotist') {
        final opts = (h.data['options'] as List);
        payload = opts.isEmpty ? {'skip': true} : {'target': opts.first};
      } else if (h.kind == 'third_wheel') {
        final opts = (h.data['options'] as List);
        payload = opts.isEmpty ? {'skip': true} : {'target_pos': opts.first};
      } else if (h.kind == 'duel') {
        payload = {'target': (h.data['targets'] as List).first};
      } else if (h.kind == 'genius_predict') {
        payload = {'value': 3};
      }
      s = eng.applyAction(s, seat: h.seat, type: h.kind, payload: payload).state;
      continue;
    }
    if (s.flow == 'roll_wait') {
      s = eng.applyAction(s, seat: s.turnSeat, type: 'roll').state;
    } else if (s.isTwo && s.race.turnStep == 'order_select') {
      final mine = s.entries
          .where((e) => e.raceIndex == s.raceIndex && e.seat == s.turnSeat)
          .map((e) => e.athleteId)
          .toList();
      s = eng.applyAction(s, seat: s.turnSeat, type: 'set_order', payload: {'order': mine}).state;
    } else {
      stderr.writeln('STUCK: phase=${s.phase} flow=${s.flow} step=${s.race.turnStep}');
      exit(3);
    }
  }
  print('race loop ended: phase=${s.phase} guard=$guard finished=${s.races[0]?.finishedOrder}');
  print('SMOKE OK');
}
