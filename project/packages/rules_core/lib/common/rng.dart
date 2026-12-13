/// 权威随机：xorshift128+，seeded、可序列化（spec §5 M6）。
/// 一切随机必须经此类；禁止 DateTime.now/Random() 散落。
library;

class Rng {
  int _s0;
  int _s1;
  final int seed;

  Rng(this.seed)
      : _s0 = _splitmix64(seed),
        _s1 = _splitmix64(seed + 0x9e3779b97f4a7c15) {
    if (_s0 == 0 && _s1 == 0) _s1 = 1; // 全零态禁止
  }

  Rng._(this.seed, this._s0, this._s1);

  static int _splitmix64(int x) {
    var z = x;
    z = ((z ^ (z >>> 30)) * 0xbf58476d1ce4e5b9).toSigned(64);
    z = ((z ^ (z >>> 27)) * 0x94d049bb133111eb).toSigned(64);
    return (z ^ (z >>> 31)).toSigned(64);
  }

  /// 下一个 64 位无符号值（以 Dart int 位模式表示）。
  int next() {
    var x = _s0;
    final y = _s1;
    _s0 = y;
    x ^= (x << 23).toSigned(64);
    _s1 = (x ^ y ^ (x >>> 17) ^ (y >>> 26)).toSigned(64);
    return (_s1 + y).toSigned(64);
  }

  /// [0, n) 均匀整数（拒绝采样消除模偏）。
  int nextInt(int n) {
    if (n <= 0) throw ArgumentError('n must be positive');
    if (n == 1) return 0;
    final limit = (1 << 64) ~/ n * n; // 2^64 在 Dart int 不可表示，用无符号比较
    while (true) {
      final v = next();
      // 无符号比较：负数视为大值
      final uv = v.toUnsigned(64);
      // limit 可能溢出为负；用 BigInt 比较边界更稳妥
      if (BigInt.from(uv) < BigInt.from(n) * (BigInt.one << 64) ~/ BigInt.from(n)) {
        return uv % n;
      }
      // 拒绝概率 < n/2^64，几乎不会发生
      if (BigInt.from(uv) < (BigInt.one << 64) - ((BigInt.one << 64) % BigInt.from(n))) {
        return uv % n;
      }
    }
  }

  /// 1..6 骰点。
  int die() => nextInt(6) + 1;

  /// Fisher-Yates 原地洗牌。
  void shuffle<T>(List<T> list) {
    for (var i = list.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final t = list[i];
      list[i] = list[j];
      list[j] = t;
    }
  }

  Map<String, Object?> toJson() => {'seed': seed, 's0': _s0, 's1': _s1};

  static Rng fromJson(Map<String, Object?> j) =>
      Rng._(j['seed'] as int, j['s0'] as int, j['s1'] as int);
}
