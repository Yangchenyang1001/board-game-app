/// Splendor Duel 纯校验：拿取筹码、购买与预留可行性。
/// 供引擎与 UI 共用，保证按钮状态与最终裁决口径一致。
library;

import '../common/colors.dart';
import '../common/schema.dart';

class SdActionCheck {
  final bool allowed;
  final String? reason;
  const SdActionCheck.ok()
      : allowed = true,
        reason = null;
  const SdActionCheck.denied(String this.reason) : allowed = false;
}

class SdTokenRules {
  /// 强制拿取：1–3 枚、不重复、在盘上、非黄金、横/竖/斜不间断直线。
  static SdActionCheck validateTake({
    required List<TokenColor?> board,
    required List<int> positions,
  }) {
    if (positions.isEmpty || positions.length > 3) {
      return const SdActionCheck.denied('拿取数量须为 1–3 枚');
    }
    if (positions.toSet().length != positions.length) {
      return const SdActionCheck.denied('位置重复');
    }
    for (final i in positions) {
      if (i < 0 || i >= board.length) {
        return const SdActionCheck.denied('位置越界');
      }
      final c = board[i];
      if (c == null) return const SdActionCheck.denied('不能拿空位');
      if (c == TokenColor.gold) {
        return const SdActionCheck.denied('拿取行动不能拿黄金');
      }
    }
    if (positions.length > 1) {
      final sorted = [...positions]..sort((a, b) {
          final ra = a ~/ 5, rb = b ~/ 5;
          if (ra != rb) return ra.compareTo(rb);
          return (a % 5).compareTo(b % 5);
        });
      final dr = (sorted[1] ~/ 5) - (sorted[0] ~/ 5);
      final dc = (sorted[1] % 5) - (sorted[0] % 5);
      if (dr.abs() > 1 || dc.abs() > 1 || (dr == 0 && dc == 0)) {
        return const SdActionCheck.denied('必须相邻');
      }
      for (var k = 1; k < sorted.length; k++) {
        final r1 = sorted[k - 1] ~/ 5, c1 = sorted[k - 1] % 5;
        final r2 = sorted[k] ~/ 5, c2 = sorted[k] % 5;
        if (r2 - r1 != dr || c2 - c1 != dc) {
          return const SdActionCheck.denied('必须构成不间断直线');
        }
      }
    }
    return const SdActionCheck.ok();
  }
}

class SdPurchaseCheck {
  final bool allowed;

  /// 万能卡缺少可叠放的带折扣卡。
  final bool needsJokerHost;

  final Map<TokenColor, int> discountedCost;
  final Map<TokenColor, int> tokenPayment;

  /// 折扣后仍不足的宝石/珍珠（按原价颜色，尚未扣黄金）。
  final Map<TokenColor, int> gemShortfall;
  final int goldNeeded;
  final int goldShort;
  final int goldAvailable;

  const SdPurchaseCheck({
    required this.allowed,
    required this.needsJokerHost,
    required this.discountedCost,
    required this.tokenPayment,
    required this.gemShortfall,
    required this.goldNeeded,
    required this.goldShort,
    required this.goldAvailable,
  });
}

enum SdReserveBlock { none, limit, noGold }

abstract final class SdActionRules {
  /// 购买可行性：折扣只作用于宝石（珍珠与黄金不可折扣），缺口须由黄金补足。
  static SdPurchaseCheck checkPurchase({
    required SdCardDef def,
    required Map<TokenColor, int> tokens,
    required Map<TokenColor, int> bonuses,
    required bool hasBonusHost,
  }) {
    final needsJokerHost = def.isJoker && !hasBonusHost;
    final discountedCost = <TokenColor, int>{};
    final tokenPayment = <TokenColor, int>{};
    final shortfall = <TokenColor, int>{};
    var goldNeeded = 0;
    for (final e in def.cost.entries) {
      final disc = e.key.isDiscountable ? (bonuses[e.key] ?? 0) : 0;
      final need = (e.value - disc).clamp(0, e.value);
      final have = tokens[e.key] ?? 0;
      discountedCost[e.key] = need;
      final paid = have.clamp(0, need);
      if (paid > 0) tokenPayment[e.key] = paid;
      if (have < need) {
        final missing = need - have;
        shortfall[e.key] = missing;
        goldNeeded += missing;
      }
    }
    final goldAvailable = tokens[TokenColor.gold] ?? 0;
    final goldShort =
        goldNeeded > goldAvailable ? goldNeeded - goldAvailable : 0;
    return SdPurchaseCheck(
      allowed: !needsJokerHost && goldShort == 0,
      needsJokerHost: needsJokerHost,
      discountedCost: discountedCost,
      tokenPayment: tokenPayment,
      gemShortfall: shortfall,
      goldNeeded: goldNeeded,
      goldShort: goldShort,
      goldAvailable: goldAvailable,
    );
  }

  static SdReserveBlock checkReserve({
    required int reservedCount,
    required bool goldOnBoard,
    required int limit,
  }) {
    if (reservedCount >= limit) return SdReserveBlock.limit;
    if (!goldOnBoard) return SdReserveBlock.noGold;
    return SdReserveBlock.none;
  }
}
