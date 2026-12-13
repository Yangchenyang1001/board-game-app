/// 引擎非法行动异常（spec §7：apply_action 抛 IllegalAction，状态不变）。
library;

class IllegalAction implements Exception {
  final String code; // spec §5 M2 错误码，如 E_ILLEGAL / E_NOT_YOUR_TURN
  final String reason; // 中文具体原因

  const IllegalAction(this.code, this.reason);

  @override
  String toString() => 'IllegalAction($code): $reason';
}
