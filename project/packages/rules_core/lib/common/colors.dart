/// 筹码颜色（SD 六色 + MA 筹码种类）。
library;

enum TokenColor {
  blue,
  white,
  green,
  black,
  red,
  pearl,
  gold;

  static TokenColor parse(String s) => TokenColor.values.byName(s);

  bool get isGem => index <= TokenColor.red.index; // 蓝白绿黑红
  bool get isDiscountable => isGem; // 珍珠不可折扣
}

/// 宝石五色（单色声望统计用）。
const gemColors = [
  TokenColor.blue,
  TokenColor.white,
  TokenColor.green,
  TokenColor.black,
  TokenColor.red,
];
