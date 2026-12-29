import 'dart:math';

/// A shuffled cycle with no repeated picture at the boundary.
class SceneDeck {
  SceneDeck(this.count, {Random? random})
      : assert(count > 1),
        _random = random ?? Random();
  final int count;
  final Random _random;
  final _bag = <int>[];
  int? _last;

  int draw() {
    if (_bag.isEmpty) {
      _bag.addAll(List.generate(count, (i) => i + 1)..shuffle(_random));
      if (_bag.last == _last) _bag.insert(0, _bag.removeLast());
    }
    return _last = _bag.removeLast();
  }
}
