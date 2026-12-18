/// 引擎事件：UI 动画队列与能力日志的数据源（spec §5 M7）。
/// kind 为稳定字符串；data 为可 JSON 序列化载荷。
library;

class GameEvent {
  final String kind;
  final Map<String, Object?> data;

  const GameEvent(this.kind, [this.data = const {}]);

  Map<String, Object?> toJson() => {'kind': kind, 'data': data};

  static GameEvent fromJson(Map<String, Object?> j) =>
      GameEvent(j['kind'] as String,
          (j['data'] as Map?)?.cast<String, Object?>() ?? const {});

  @override
  String toString() => '$kind($data)';
}

/// 常用事件 kind 常量（协议两侧共用）。
abstract final class Ev {
  static const dice = 'dice'; // {seat, athlete?, value}
  static const move = 'move'; // {athlete, from, to, main:bool}
  static const warp = 'warp'; // {athlete, from, to}
  static const trip = 'trip'; // {athlete}
  static const star = 'star'; // {athlete, bronze}
  static const ability = 'ability'; // {athlete, text, optional:bool}
  static const abilityAsk = 'ability_ask'; // {seat, athlete, targets?}
  static const chip = 'chip'; // {seat, kind:gold|silver|bronze, value}
  static const pick = 'pick'; // {seat, athlete}
  static const reveal = 'reveal'; // {entries:[{seat,athlete,slot}]}
  static const orderSelect = 'order_select'; // {seat, order:[athlete,athlete]}
  static const raceEnd = 'race_end'; // {order:[athlete...], chips:[...]}
  static const finalResult = 'final_result'; // {ranking:[{seat,gold,silver,bronze,total}]}
  static const turn = 'turn'; // SD: {seat, extra_turn, step}; MA: {seat, step?}
  static const buy = 'buy'; // {seat, card_id, from, payment}
  static const reserve = 'reserve'; // {seat, source, card_id}
  static const take = 'take'; // {seat, positions, colors}
  static const privilege = 'privilege'; // SD use: {seat, used, gained}; grant: {seat, gained}
  static const refill = 'refill'; // {seat, placed, positions?, colors?}
  static const royal = 'royal'; // {seat, royal_id}
  static const discard = 'discard'; // {seat, tokens}
  static const win = 'win'; // {seat, condition}
  static const log = 'log'; // {text} 结算链文本
  static const eliminated = 'eliminated'; // {athlete, by}
  static const preRace = 'pre_race'; // {seat, athlete, kind}
}
