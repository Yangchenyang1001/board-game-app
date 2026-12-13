/// 启动加载规则资产（rootBundle JSON）→ GameAssets，含数量校验（E_DATA_INVALID）。
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:rules_core/rules_core.dart';
import 'package:session_core/session_core.dart';

Future<GameAssets> loadGameAssets() async {
  Future<Object?> read(String p) async => jsonDecode(await rootBundle.loadString(p));

  const maDir = 'assets/rules/magical_athlete';
  final athletes = ((await read('$maDir/athletes.json')) as List)
      .map((e) => AthleteDef.fromJson((e as Map).cast<String, Object?>()))
      .toList();
  final tracksRaw = (await read('$maDir/tracks.json')) as Map;
  final chipsRaw = (await read('$maDir/chips.json')) as Map;
  final ma = MaDefs(
    athletes: {for (final a in athletes) a.id: a},
    tracks: (tracksRaw['tracks'] as List).map((e) => TrackDef.fromJson((e as Map).cast<String, Object?>())).toList(),
    chips: ChipDef.fromJson(chipsRaw.cast<String, Object?>()),
  );

  const sdDir = 'assets/rules/splendor_duel';
  final cards = ((await read('$sdDir/cards.json')) as List)
      .map((e) => SdCardDef.fromJson((e as Map).cast<String, Object?>()))
      .toList();
  final royals = ((await read('$sdDir/royals.json')) as List)
      .map((e) => RoyalDef.fromJson((e as Map).cast<String, Object?>()))
      .toList();
  final config = SdConfig.fromJson(((await read('$sdDir/config.json')) as Map).cast<String, Object?>());
  final sd = SdDefs(
    cards: {for (final c in cards) c.id: c},
    royals: {for (final r in royals) r.id: r},
    config: config,
  );

  if (ma.athletes.length != 36) {
    throw StateError('E_DATA_INVALID:运动员数量 ${ma.athletes.length}≠36');
  }
  if (sd.cards.length != 67 || sd.royals.length != 4) {
    throw StateError('E_DATA_INVALID:对决卡 ${sd.cards.length}/皇室 ${sd.royals.length} 不符');
  }
  return GameAssets(ma: ma, sd: sd);
}
