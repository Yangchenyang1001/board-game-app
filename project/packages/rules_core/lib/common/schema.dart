/// 静态规则数据模型 + schema 校验（spec §5 M6/M9）。
/// 纯 Dart：只接收已解码 JSON，不做 IO。校验失败→DataIssue 列表，
/// 调用方（session/tools）据此禁止带病开局（E_DATA_INVALID）。
library;

import 'colors.dart';

class DataIssue {
  final String file;
  final String field;
  final String message;
  const DataIssue(this.file, this.field, this.message);
  @override
  String toString() => '$file: $field — $message';
}

// ---------- MA ----------

enum OptionalKind { can, mandatory, mixed }

class AthleteDef {
  final String id;
  final String nameEn;
  final String nameZh;
  final String abilityTextEn;
  final String abilityTextZh;
  final OptionalKind optional;
  final String resolver;
  final Map<String, Object?> params;
  final String paramsNotes;

  const AthleteDef({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.abilityTextEn,
    required this.abilityTextZh,
    required this.optional,
    required this.resolver,
    required this.params,
    this.paramsNotes = '',
  });

  bool get isOptional => optional == OptionalKind.can;

  static AthleteDef fromJson(Map<String, Object?> j) => AthleteDef(
        id: j['id'] as String,
        nameEn: j['name_en'] as String,
        nameZh: j['name_zh'] as String,
        abilityTextEn: j['ability_text_en'] as String,
        abilityTextZh: j['ability_text_zh'] as String,
        optional: OptionalKind.values.byName(j['optional'] as String),
        resolver: j['resolver'] as String,
        params: (j['params'] as Map?)?.cast<String, Object?>() ?? {},
        paramsNotes: (j['params_notes'] as String?) ?? '',
      );

  /// 数值参数读取（零硬编码：能力数值只来自 params）。
  int pInt(String key, {int fallback = 0}) =>
      (params[key] as num?)?.toInt() ?? fallback;
  String pStr(String key, {String fallback = ''}) =>
      (params[key] as String?) ?? fallback;
  bool pBool(String key, {bool fallback = false}) =>
      (params[key] as bool?) ?? fallback;
}

enum SquareType { normal, arrow, trip, star, mud, finish }

class SquareDef {
  final int index;
  final SquareType type;
  final int? param; // arrow=位移格数（可负）；mud=后退格数（默认 -1）
  const SquareDef(this.index, this.type, [this.param]);
  static SquareDef fromJson(Map<String, Object?> j) => SquareDef(
      j['index'] as int, SquareType.values.byName(j['type'] as String),
      (j['param'] as num?)?.toInt());
}

class TrackDef {
  final int raceIndex;
  final String face; // mild / wild
  final int length;
  final bool placeholder;
  final int? corner2Index;
  final List<SquareDef> squares;
  final String notes;

  const TrackDef({
    required this.raceIndex,
    required this.face,
    required this.length,
    required this.placeholder,
    required this.corner2Index,
    required this.squares,
    this.notes = '',
  });

  SquareDef squareAt(int index) => squares[index];

  static TrackDef fromJson(Map<String, Object?> j) => TrackDef(
        raceIndex: j['race_index'] as int,
        face: j['face'] as String,
        length: j['length'] as int,
        placeholder: j['placeholder'] as bool,
        corner2Index: (j['corner_2_index'] as num?)?.toInt(),
        squares: (j['squares'] as List)
            .map((e) => SquareDef.fromJson((e as Map).cast<String, Object?>()))
            .toList(),
        notes: (j['notes'] as String?) ?? '',
      );
}

class ChipDef {
  final List<int> goldStack; // 堆顶→底=第1→4场
  final List<int> silverStack;
  final int bronzeThreePoint;
  final int bronzeOnePoint;
  const ChipDef({
    required this.goldStack,
    required this.silverStack,
    required this.bronzeThreePoint,
    required this.bronzeOnePoint,
  });
  static ChipDef fromJson(Map<String, Object?> j) => ChipDef(
        goldStack: (j['gold_stack'] as List).cast<int>(),
        silverStack: (j['silver_stack'] as List).cast<int>(),
        bronzeThreePoint:
            ((j['bronze_supply'] as Map)['three_point'] as num).toInt(),
        bronzeOnePoint:
            ((j['bronze_supply'] as Map)['one_point'] as num).toInt(),
      );
}

// ---------- SD ----------

enum SdAbility { none, extraTurn, joker, gainToken, gainPrivilege, stealToken }

SdAbility _sdAbility(String s) => switch (s) {
      'none' => SdAbility.none,
      'extra_turn' => SdAbility.extraTurn,
      'joker' => SdAbility.joker,
      'gain_token' => SdAbility.gainToken,
      'gain_privilege' => SdAbility.gainPrivilege,
      'steal_token' => SdAbility.stealToken,
      _ => throw FormatException('unknown ability: $s'),
    };

class SdCardDef {
  final String id;
  final int level;
  final Map<TokenColor, int> cost;
  final TokenColor? bonus; // null=无 bonus 纯声望卡
  final int bonusCount; // 双 bonus=2；无 bonus=0
  final int prestige;
  final int crowns;
  final SdAbility ability;
  /// 附加能力（实现期新增字段，仅 Carte_71=joker+再动 双能力卡使用；
  /// 见 project/REVIEW-IMPL.md D-01，待用户追认）。
  final SdAbility? secondaryAbility;
  final bool verified;
  final String nameZh;
  final String notes;

  const SdCardDef({
    required this.id,
    required this.level,
    required this.cost,
    required this.bonus,
    required this.bonusCount,
    required this.prestige,
    required this.crowns,
    required this.ability,
    this.secondaryAbility,
    required this.verified,
    this.nameZh = '',
    this.notes = '',
  });

  bool get isJoker => ability == SdAbility.joker; // 判定式，不另设字段

  static SdCardDef fromJson(Map<String, Object?> j) => SdCardDef(
        id: j['id'] as String,
        level: j['level'] as int,
        cost: {
          for (final e in (j['cost'] as Map).entries)
            TokenColor.parse(e.key as String): (e.value as num).toInt(),
        },
        bonus: j['bonus'] == null ? null : TokenColor.parse(j['bonus'] as String),
        bonusCount: (j['bonus_count'] as num?)?.toInt() ?? 0,
        prestige: (j['prestige'] as num?)?.toInt() ?? 0,
        crowns: (j['crowns'] as num?)?.toInt() ?? 0,
        ability: _sdAbility(j['ability'] as String),
        secondaryAbility: j['secondary_ability'] == null
            ? null
            : _sdAbility(j['secondary_ability'] as String),
        verified: j['verified'] as bool? ?? false,
        nameZh: (j['name_zh'] as String?) ?? '',
        notes: (j['notes'] as String?) ?? '',
      );
}

class RoyalDef {
  final String id;
  final int prestige;
  final SdAbility ability;
  final String abilityTextEn;
  final String abilityTextZh;
  final bool verified;
  const RoyalDef({
    required this.id,
    required this.prestige,
    required this.ability,
    required this.abilityTextEn,
    required this.abilityTextZh,
    required this.verified,
  });
  static RoyalDef fromJson(Map<String, Object?> j) => RoyalDef(
        id: j['id'] as String,
        prestige: (j['prestige'] as num?)?.toInt() ?? 0,
        ability: _sdAbility(j['ability'] as String),
        abilityTextEn: (j['ability_text_en'] as String?) ?? '',
        abilityTextZh: (j['ability_text_zh'] as String?) ?? '',
        verified: j['verified'] as bool? ?? false,
      );
}

class SdConfig {
  final int winPrestige; // 20
  final int winCrowns; // 10
  final int winMono; // 10
  final Map<TokenColor, int> tokens; // 初始布袋构成
  final int privileges; // 3
  final List<int> royalThresholds; // [3,6]
  final int royalsPerPlayerMax; // 2
  final List<int> rows; // [5,4,3]
  final int reserveLimit; // 3
  final int handLimit; // 10
  final List<int> decks; // [30,24,13]

  const SdConfig({
    required this.winPrestige,
    required this.winCrowns,
    required this.winMono,
    required this.tokens,
    required this.privileges,
    required this.royalThresholds,
    required this.royalsPerPlayerMax,
    required this.rows,
    required this.reserveLimit,
    required this.handLimit,
    required this.decks,
  });

  static SdConfig fromJson(Map<String, Object?> j) => SdConfig(
        winPrestige: ((j['win'] as Map)['prestige_total'] as num).toInt(),
        winCrowns: ((j['win'] as Map)['crowns'] as num).toInt(),
        winMono: ((j['win'] as Map)['mono_color_prestige'] as num).toInt(),
        tokens: {
          for (final e in (j['tokens'] as Map).entries)
            TokenColor.parse(e.key as String): (e.value as num).toInt(),
        },
        privileges: (j['privileges'] as num).toInt(),
        royalThresholds: (j['royal_thresholds'] as List).cast<int>(),
        royalsPerPlayerMax: (j['royals_per_player_max'] as num).toInt(),
        rows: (j['rows'] as List).cast<int>(),
        reserveLimit: (j['reserve_limit'] as num).toInt(),
        handLimit: (j['hand_limit'] as num).toInt(),
        decks: (j['decks'] as List).cast<int>(),
      );
}

// ---------- 校验 ----------

const _costKeys = {'blue', 'white', 'green', 'black', 'red', 'pearl'};

List<DataIssue> validateAthletes(List<Object?> raw) {
  final issues = <DataIssue>[];
  const file = 'magical_athlete/athletes.json';
  if (raw.length != 36) {
    issues.add(DataIssue(file, 'length', '应为 36 名，实际 ${raw.length}'));
  }
  final ids = <String>{};
  var can = 0, mandatory = 0, mixed = 0;
  for (var i = 0; i < raw.length; i++) {
    final j = (raw[i] as Map).cast<String, Object?>();
    final id = j['id'] as String? ?? '';
    if (id.isEmpty || !ids.add(id)) {
      issues.add(DataIssue(file, '[$i].id', 'id 缺失或重复: $id'));
    }
    for (final f in ['name_en', 'name_zh', 'ability_text_en', 'ability_text_zh']) {
      if ((j[f] as String?)?.isEmpty ?? true) {
        issues.add(DataIssue(file, '[$i].$f', '必填字段缺失'));
      }
    }
    final opt = j['optional'] as String?;
    if (opt == 'can') {
      can++;
    } else if (opt == 'mandatory') {
      mandatory++;
    } else if (opt == 'mixed') {
      mixed++;
    } else {
      issues.add(DataIssue(file, '[$i].optional', '非法枚举: $opt'));
    }
    if (j['resolver'] != id) {
      issues.add(DataIssue(file, '[$i].resolver', 'resolver 应等于 id'));
    }
    if (j['params'] is! Map) {
      issues.add(DataIssue(file, '[$i].params', 'params 必须是对象'));
    }
  }
  if (can != 12 || mandatory != 23 || mixed != 1) {
    issues.add(DataIssue(file, 'optional',
        '分类计数 can=$can/mandatory=$mandatory/mixed=$mixed，期望 12/23/1（以研究文档为准时请人工复核）'));
  }
  return issues;
}

List<DataIssue> validateTracks(Map<String, Object?> raw) {
  final issues = <DataIssue>[];
  const file = 'magical_athlete/tracks.json';
  final tracks = raw['tracks'] as List?;
  if (tracks == null || tracks.length != 4) {
    issues.add(const DataIssue(file, 'tracks', '应为 4 条赛道'));
    return issues;
  }
  const faces = ['mild', 'wild', 'mild', 'wild'];
  for (var i = 0; i < tracks.length; i++) {
    final t = (tracks[i] as Map).cast<String, Object?>();
    if (t['race_index'] != i) {
      issues.add(DataIssue(file, '[$i].race_index', '应等于 $i'));
    }
    if (t['face'] != faces[i]) {
      issues.add(DataIssue(file, '[$i].face', '应为 ${faces[i]}'));
    }
    final length = (t['length'] as num?)?.toInt() ?? 0;
    if (length <= 0) {
      issues.add(DataIssue(file, '[$i].length', '必须为正'));
    }
    if (t['placeholder'] is! bool) {
      issues.add(DataIssue(file, '[$i].placeholder', '必须是布尔'));
    }
    final squares = t['squares'] as List?;
    if (squares == null || squares.length != length + 1) {
      issues.add(DataIssue(file, '[$i].squares', '格数应为 length+1'));
      continue;
    }
    for (var k = 0; k < squares.length; k++) {
      final s = (squares[k] as Map).cast<String, Object?>();
      if (s['index'] != k) {
        issues.add(DataIssue(file, '[$i].squares[$k].index', '应连续等于 $k'));
      }
      final type = s['type'] as String?;
      if (k == length && type != 'finish') {
        issues.add(DataIssue(file, '[$i].squares[$k].type', '末格必须 finish'));
      }
      if (type == 'arrow' && s['param'] is! num) {
        issues.add(DataIssue(file, '[$i].squares[$k].param', 'arrow 必须带位移数'));
      }
      if (type == 'mud' && s['param'] != null && s['param'] is! num) {
        issues.add(DataIssue(file, '[$i].squares[$k].param', 'mud 的 param 必须为数字'));
      }
    }
  }
  return issues;
}

List<DataIssue> validateChips(Map<String, Object?> raw) {
  final issues = <DataIssue>[];
  const file = 'magical_athlete/chips.json';
  final gold = raw['gold_stack'] as List?;
  final silver = raw['silver_stack'] as List?;
  if (gold == null || gold.length != 4) {
    issues.add(const DataIssue(file, 'gold_stack', '应为 4 场面值序列'));
  }
  if (silver == null || silver.length != 4) {
    issues.add(const DataIssue(file, 'silver_stack', '应为 4 场面值序列'));
  }
  final supply = raw['bronze_supply'] as Map?;
  if (supply == null ||
      supply['three_point'] is! num ||
      supply['one_point'] is! num) {
    issues.add(const DataIssue(file, 'bronze_supply', '缺 three_point/one_point'));
  }
  return issues;
}

List<DataIssue> validateCards(List<Object?> raw) {
  final issues = <DataIssue>[];
  const file = 'splendor_duel/cards.json';
  if (raw.length != 67) {
    issues.add(DataIssue(file, 'length', '应为 67 张，实际 ${raw.length}'));
  }
  final ids = <String>{};
  final levelCount = [0, 0, 0];
  for (var i = 0; i < raw.length; i++) {
    final j = (raw[i] as Map).cast<String, Object?>();
    final id = j['id'] as String? ?? '';
    if (id.isEmpty || !ids.add(id)) {
      issues.add(DataIssue(file, '[$i].id', 'id 缺失或重复: $id'));
    }
    final level = (j['level'] as num?)?.toInt() ?? 0;
    if (level < 1 || level > 3) {
      issues.add(DataIssue(file, '[$i].level', '非法等级: $level'));
    } else {
      levelCount[level - 1]++;
    }
    final cost = j['cost'] as Map?;
    if (cost == null) {
      issues.add(DataIssue(file, '[$i].cost', 'cost 缺失'));
    } else {
      for (final k in cost.keys) {
        if (!_costKeys.contains(k)) {
          issues.add(DataIssue(file, '[$i].cost', '非法颜色键: $k'));
        }
      }
    }
    final bonus = j['bonus'];
    final bonusCount = (j['bonus_count'] as num?)?.toInt() ?? 0;
    final abilityStr = j['ability'] as String? ?? '';
    if (bonus == null && bonusCount != 0 && abilityStr != 'joker') {
      issues.add(DataIssue(file, '[$i].bonus_count',
          '无 bonus 卡 bonus_count 应为 0（joker 卡除外：万能 bonus 色运行时定）'));
    }
    if (bonus != null && !_costKeys.contains(bonus)) {
      issues.add(DataIssue(file, '[$i].bonus', '非法 bonus 颜色: $bonus'));
    }
    if (j['verified'] is! bool) {
      issues.add(DataIssue(file, '[$i].verified', '必须是布尔'));
    }
    try {
      _sdAbility(j['ability'] as String? ?? '');
    } on FormatException {
      issues.add(DataIssue(file, '[$i].ability', '非法枚举: ${j['ability']}'));
    }
  }
  if (levelCount[0] != 30 || levelCount[1] != 24 || levelCount[2] != 13) {
    issues.add(DataIssue(file, 'level',
        '等级分布 ${levelCount.join('/')}，期望 30/24/13'));
  }
  // joker 分布 4/3/2；纯声望卡每级 1 张（3/5/6 分）
  final jokerCount = [0, 0, 0];
  final purePrestige = <int, List<int>>{1: [], 2: [], 3: []};
  for (final e in raw) {
    final j = (e as Map).cast<String, Object?>();
    final level = (j['level'] as num?)?.toInt() ?? 0;
    if (level < 1 || level > 3) continue;
    if (j['ability'] == 'joker') jokerCount[level - 1]++;
    if (j['bonus'] == null && (j['bonus_count'] as num? ?? 0) == 0) {
      purePrestige[level]!.add((j['prestige'] as num?)?.toInt() ?? 0);
    }
  }
  if (jokerCount.join(',') != '4,3,2') {
    issues.add(DataIssue(file, 'joker', 'joker 分布 ${jokerCount.join('/')}，期望 4/3/2'));
  }
  const pureExpect = {1: [3], 2: [5], 3: [6]};
  for (final lv in [1, 2, 3]) {
    if (purePrestige[lv]!.join(',') != pureExpect[lv]!.join(',')) {
      issues.add(DataIssue(file, 'pure_prestige',
          'L$lv 纯声望卡 ${purePrestige[lv]}，期望 ${pureExpect[lv]}'));
    }
  }
  return issues;
}

List<DataIssue> validateRoyals(List<Object?> raw) {
  final issues = <DataIssue>[];
  const file = 'splendor_duel/royals.json';
  if (raw.length != 4) {
    issues.add(DataIssue(file, 'length', '应为 4 张皇室卡'));
  }
  final ids = <String>{};
  for (var i = 0; i < raw.length; i++) {
    final j = (raw[i] as Map).cast<String, Object?>();
    final id = j['id'] as String? ?? '';
    if (id.isEmpty || !ids.add(id)) {
      issues.add(DataIssue(file, '[$i].id', 'id 缺失或重复'));
    }
  }
  return issues;
}

List<DataIssue> validateSdConfig(Map<String, Object?> raw) {
  final issues = <DataIssue>[];
  const file = 'splendor_duel/config.json';
  try {
    final c = SdConfig.fromJson(raw);
    if (c.winPrestige != 20 || c.winCrowns != 10 || c.winMono != 10) {
      issues.add(const DataIssue(file, 'win', '阈值应为 20/10/10'));
    }
    if (c.privileges != 3 || c.reserveLimit != 3 || c.handLimit != 10) {
      issues.add(const DataIssue(file, 'limits', '特权/预留/手牌上限应为 3/3/10'));
    }
    if (c.rows.join(',') != '5,4,3' || c.decks.join(',') != '30,24,13') {
      issues.add(const DataIssue(file, 'rows/decks', '牌列 5/4/3、牌堆 30/24/13'));
    }
  } catch (e) {
    issues.add(DataIssue(file, '*', '解析失败: $e'));
  }
  return issues;
}
