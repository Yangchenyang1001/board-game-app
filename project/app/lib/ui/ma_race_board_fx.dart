/// MA 赛道棋盘动效事件模型：不可变，`tick` 由页面单调递增分配。
/// 页面按事件顺序把事件挂到 `MaRaceBoard.fxQueue`；棋盘只消费比已处理 tick 更新的条目。
library;

/// 棋盘动效公共基类。
sealed class MaBoardFx {
  const MaBoardFx(this.tick);

  /// 单调递增编号；相同 tick 的条目视为同一批已被消费。
  final int tick;
}

/// 逐格跳跃移动：`athlete` 从 `from` 逐格（可前进/后退/跨多格/传送）跳到 `to`。
final class MaMoveFx extends MaBoardFx {
  const MaMoveFx(
    this.athlete,
    this.from,
    this.to,
    int tick, {
    this.via = const [],
    this.pushActor,
    this.pushFrom,
  }) : super(tick);

  final String athlete;
  final int from;
  final int to;
  final List<int> via;
  final String? pushActor;
  final int? pushFrom;

  @override
  String toString() => 'MaMoveFx($athlete, $from→$to, tick=$tick)';
}

/// 绊倒爆发：为 `athlete` 播放约 1.2s 的金星爆发（常驻星标由 `tripped` 控制）。
final class MaTripFx extends MaBoardFx {
  const MaTripFx(this.athlete, int tick) : super(tick);

  final String athlete;

  @override
  String toString() => 'MaTripFx($athlete, tick=$tick)';
}

/// 星格拾取：为 `athlete` 播放短促金星上浮（约 0.7s）。
final class MaStarFx extends MaBoardFx {
  const MaStarFx(this.athlete, int tick) : super(tick);

  final String athlete;

  @override
  String toString() => 'MaStarFx($athlete, tick=$tick)';
}

/// 技能多棋子发光：`ids` 与在场棋子取交集；空集合表示全体在场棋子。
/// 每个命中的棋子同时显示约 1.2s 的金色径向脉冲光晕。
final class MaAbilityFx extends MaBoardFx {
  const MaAbilityFx(this.ids, int tick) : super(tick);

  final Set<String> ids;

  @override
  String toString() => 'MaAbilityFx(${ids.join(',')}, tick=$tick)';
}
