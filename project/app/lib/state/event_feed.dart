/// 对局事件翻译：把规则引擎发出的 GameEvent 变成给玩家看的文字与音效。
/// 只负责展示与反馈，不改变任何规则状态；事件本身仍由引擎/宿主决定。
library;

import 'package:rules_core/rules_core.dart';
import 'package:session_core/session_core.dart';

import '../sfx/sfx.dart';

class EventFeedEntry {
  final String kind;
  final String text;
  final SfxKind? sound;
  const EventFeedEntry({required this.kind, required this.text, this.sound});
}

String _nickOf(List<Map<String, Object?>> players, int? seat) {
  if (seat == null) return '有玩家';
  for (final p in players) {
    if ((p['seat'] as num?)?.toInt() == seat) {
      final n = (p['nickname'] as String?)?.trim() ?? '';
      if (n.isNotEmpty) return n;
    }
  }
  return '玩家${seat + 1}';
}

String _gemName(String id) => switch (id) {
      'white' => '钻石',
      'blue' => '蓝宝石',
      'green' => '祖母绿',
      'red' => '红宝石',
      'black' => '黑宝石',
      'pearl' => '珍珠',
      'gold' => '黄金',
      _ => id,
    };

String _athleteName(GameAssets? assets, Object? id) {
  final key = id is String ? id : '';
  final a = assets?.ma.athletes[key];
  if (a != null && a.nameZh.trim().isNotEmpty) return a.nameZh;
  return key.isEmpty ? '选手' : key;
}

String _cardName(GameAssets? assets, Object? id) {
  final key = id is String ? id : '';
  final c = assets?.sd.cards[key];
  final n = c?.nameZh.trim() ?? '';
  if (n.isNotEmpty) return n;
  return key.isEmpty ? '卡牌' : key;
}

String _royalName(GameAssets? assets, Object? id) {
  final key = id is String ? id : '';
  final r = assets?.sd.royals[key];
  final n = r?.abilityTextZh.trim() ?? '';
  if (n.isNotEmpty) return n;
  return key.isEmpty ? '皇室卡' : key;
}

String _tokenSummary(Object? colors) {
  if (colors is List) {
    final names = <String>[];
    for (final c in colors) {
      final s = c is String ? _gemName(c) : '$c';
      if (!names.contains(s)) names.add(s);
    }
    if (names.isNotEmpty) return '（${names.join('、')}）';
  }
  return '';
}

/// 将一条事件翻译成展示条目；返回 null 表示不进入玩家事件条（避免噪音）。
EventFeedEntry? translateGameEvent(
  Map<String, Object?> raw, {
  required List<Map<String, Object?>> players,
  required GameAssets? assets,
}) {
  final kind = raw['kind'] as String? ?? '';
  final data = raw['data'] is Map
      ? (raw['data'] as Map).cast<String, Object?>()
      : const <String, Object?>{};
  final seat = (data['seat'] as num?)?.toInt();
  final nick = _nickOf(players, seat);

  switch (kind) {
    case Ev.dice:
      final value = data['value'] ?? data['roll'];
      if (seat == null) {
        return EventFeedEntry(
            kind: kind, text: '掷出 ${value ?? '?'} 点', sound: SfxKind.dice);
      }
      return EventFeedEntry(
          kind: kind, text: '$nick 掷出 ${value ?? '?'} 点', sound: SfxKind.dice);
    case Ev.move:
      final athlete =
          _athleteName(assets, data['athlete'] ?? data['athlete_id']);
      final to = data['to'];
      return EventFeedEntry(
        kind: kind,
        text: to == null ? '$athlete 移动' : '$athlete 前进到第 $to 格',
        sound: SfxKind.tap,
      );
    case 'pushback':
      final actor = _athleteName(assets, data['by']);
      final target = _athleteName(assets, data['athlete']);
      return EventFeedEntry(kind: kind, text: '$actor 推回$target', sound: SfxKind.tap);
    case Ev.warp:
      final athlete =
          _athleteName(assets, data['athlete'] ?? data['athlete_id']);
      final to = data['to'];
      return EventFeedEntry(
        kind: kind,
        text: to == null ? '$athlete 被传送' : '$athlete 被传送到第 $to 格',
        sound: SfxKind.tap,
      );
    case Ev.trip:
      return const EventFeedEntry(
          kind: Ev.trip, text: '有选手绊倒了，停下休息', sound: SfxKind.tap);
    case Ev.star:
      return const EventFeedEntry(
          kind: Ev.star, text: '有选手踩到了星星', sound: SfxKind.tap);
    case Ev.eliminated:
      return const EventFeedEntry(
          kind: Ev.eliminated, text: '有选手被淘汰出局', sound: SfxKind.error);
    case Ev.ability:
      final sdKind = data['kind'];
      if (sdKind == 'extra_turn') return null; // 额外回合由 Ev.turn 播报，避免重复
      if (sdKind == 'steal_token' || sdKind == 'gain_token') {
        final color = data['color'];
        final name = color is String ? _gemName(color) : '筹码';
        return EventFeedEntry(
          kind: kind,
          text: '$nick ${sdKind == 'steal_token' ? '偷取' : '拿取'} 1 颗$name',
          sound: SfxKind.tap,
        );
      }
      final explicit = (data['text'] as String?)?.trim() ?? '';
      if (explicit.isNotEmpty) {
        return EventFeedEntry(kind: kind, text: explicit, sound: SfxKind.tap);
      }
      final athlete =
          _athleteName(assets, data['athlete'] ?? data['athlete_id']);
      return EventFeedEntry(
          kind: kind, text: '$athlete 发动能力', sound: SfxKind.tap);
    case Ev.chip:
      final chip = switch (data['kind']) {
        'gold' => '金牌',
        'silver' => '银牌',
        'bronze' => '铜牌',
        _ => '奖牌',
      };
      final value = data['value'];
      return EventFeedEntry(
        kind: kind,
        text: value == null ? '$nick 获得$chip' : '$nick 获得$chip +$value',
        sound: SfxKind.tap,
      );
    case Ev.pick:
      final athlete =
          _athleteName(assets, data['athlete'] ?? data['athlete_id']);
      return EventFeedEntry(
          kind: kind, text: '$nick 选择了 $athlete', sound: SfxKind.tap);
    case Ev.turn:
      if (data['extra_turn'] == true) {
        return EventFeedEntry(
            kind: kind, text: '$nick 获得额外回合', sound: SfxKind.tap);
      }
      return null;
    case Ev.take:
      final colors = data['colors'];
      final count = colors is List
          ? colors.length
          : (data['positions'] is List
              ? (data['positions'] as List).length
              : null);
      final detail = _tokenSummary(colors);
      return EventFeedEntry(
        kind: kind,
        text:
            count == null ? '$nick 拿取筹码$detail' : '$nick 拿取 $count 颗筹码$detail',
        sound: SfxKind.tap,
      );
    case Ev.reserve:
      final id = data['card_id'] ?? data['card'];
      final level = data['level'];
      final detail = id != null
          ? '「${_cardName(assets, id)}」'
          : level is int
              ? '一张 $level 级顶牌'
              : '一张牌堆顶卡';
      return EventFeedEntry(
          kind: kind, text: '$nick 预留了$detail', sound: SfxKind.card);
    case Ev.buy:
      final card = _cardName(assets, data['card_id'] ?? data['card']);
      return EventFeedEntry(
          kind: kind, text: '$nick 购买了「$card」', sound: SfxKind.card);
    case Ev.privilege:
      final usedRaw = data['used'];
      final gainedRaw = data['gained'];
      final usedList = usedRaw is List
          ? usedRaw
          : (gainedRaw is List ? gainedRaw : const <Object?>[]);
      final isUse = usedList.isNotEmpty || usedRaw is num || usedRaw is List;
      if (isUse) {
        final count = usedRaw is num ? usedRaw.toInt() : usedList.length;
        final detail = _tokenSummary(usedList);
        return EventFeedEntry(
          kind: kind,
          text: '$nick 使用特权卷拿取 $count 颗筹码$detail',
          sound: SfxKind.tap,
        );
      }
      final gained = gainedRaw is num ? gainedRaw.toInt() : 0;
      final giver = data['gained_by'];
      if (gained > 0 && giver is num) {
        return EventFeedEntry(
          kind: kind,
          text: '${_nickOf(players, giver.toInt())} 获得 $gained 张特权卷',
          sound: SfxKind.tap,
        );
      }
      return EventFeedEntry(
        kind: kind,
        text: gained > 0 ? '$nick 获得 $gained 张特权卷' : '$nick 获得特权卷',
        sound: SfxKind.tap,
      );
    case Ev.refill:
      return EventFeedEntry(
          kind: kind, text: '$nick 补充了市场', sound: SfxKind.tap);
    case Ev.royal:
      return EventFeedEntry(
        kind: kind,
        text:
            '$nick 获得皇室卡：${_royalName(assets, data['royal_id'] ?? data['royal'])}',
        sound: SfxKind.card,
      );
    case Ev.discard:
      final tokens = data['tokens'];
      final n = tokens is Map
          ? tokens.values.whereType<num>().fold<int>(0, (a, b) => a + b.toInt())
          : tokens;
      return EventFeedEntry(
        kind: kind,
        text: n is int && n > 0 ? '$nick 弃掉 $n 颗筹码' : '$nick 弃掉多余筹码',
        sound: SfxKind.tap,
      );
    case Ev.win:
      return EventFeedEntry(kind: kind, text: '$nick 获胜！', sound: SfxKind.win);
    case Ev.log:
      final text = (data['text'] as String?)?.trim() ?? '';
      return text.isEmpty
          ? null
          : EventFeedEntry(kind: kind, text: text, sound: null);
    default:
      return null;
  }
}

/// 翻译一批事件；每条输入对应 0..1 条展示。
List<EventFeedEntry> translateGameEvents({
  required List<Map<String, Object?>> events,
  required List<Map<String, Object?>> players,
  required GameAssets? assets,
}) {
  final out = <EventFeedEntry>[];
  for (final e in events) {
    final entry = translateGameEvent(e, players: players, assets: assets);
    if (entry != null) out.add(entry);
  }
  return out;
}
