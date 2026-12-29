import 'package:flutter_test/flutter_test.dart';
import 'package:boardgame_app/sfx/sfx.dart';
import 'package:boardgame_app/state/event_feed.dart';
import 'package:rules_core/rules_core.dart';

void main() {
  final players = <Map<String, Object?>>[
    {'seat': 0, 'nickname': '房主甲'},
    {'seat': 1, 'nickname': '客人乙'},
  ];

  List<EventFeedEntry> run(List<Map<String, Object?>> events) =>
      translateGameEvents(events: events, players: players, assets: null);

  test('dice uses event seat rather than current turn', () {
    final out = run([
      {
        'kind': Ev.dice,
        'data': {'seat': 1, 'value': 5}
      },
    ]);
    expect(out, hasLength(1));
    expect(out.single.text, '客人乙 掷出 5 点');
    expect(out.single.sound, SfxKind.dice);
  });

  test('redacted reserve describes a deck draw without a card name', () {
    final out = run([
      {
        'kind': Ev.reserve,
        'data': {'seat': 0, 'source': 'deck', 'level': 2},
      },
    ]);
    expect(out.single.text, '房主甲 预留了一张 2 级顶牌');
  });

  test('purchase, privilege gain/use and win are translated', () {
    final out = run([
      {
        'kind': Ev.buy,
        'data': {'seat': 0, 'card_id': 'Carte_1'}
      },
      {
        'kind': Ev.privilege,
        'data': {'seat': 1, 'gained': 1}
      },
      {
        'kind': Ev.privilege,
        'data': {
          'seat': 0,
          'used': 2,
          'gained': ['blue', 'blue']
        }
      },
      {
        'kind': Ev.win,
        'data': {'seat': 1, 'condition': 'prestige'}
      },
    ]);
    expect(out, hasLength(4));
    expect(out[0].text, contains('房主甲'));
    expect(out[0].text, contains('Carte_1'));
    expect(out[0].sound, SfxKind.card);
    expect(out[1].text, '客人乙 获得 1 张特权卷');
    expect(out[2].text, '房主甲 使用特权卷拿取 2 颗筹码（蓝宝石）');
    expect(out[3].text, '客人乙 获胜！');
    expect(out[3].sound, SfxKind.win);
  });

  test(
      'sd ability token events use unified gem names, extra turn is not duplicated',
      () {
    final out = run([
      {
        'kind': Ev.ability,
        'data': {'seat': 0, 'kind': 'gain_token', 'color': 'blue'}
      },
      {
        'kind': Ev.ability,
        'data': {'seat': 1, 'kind': 'extra_turn'}
      },
      {
        'kind': Ev.ability,
        'data': {'seat': 0, 'kind': 'steal_token', 'color': 'black'}
      },
    ]);
    expect(out, hasLength(2));
    expect(out[0].text, '房主甲 拿取 1 颗蓝宝石');
    expect(out[1].text, '房主甲 偷取 1 颗黑宝石');
  });

  test('take count and royal fallback stay readable without assets', () {
    final out = run([
      {
        'kind': Ev.take,
        'data': {
          'seat': 0,
          'colors': ['blue', 'pearl', 'pearl']
        }
      },
      {
        'kind': Ev.royal,
        'data': {'seat': 1, 'royal_id': 'R_1'}
      },
      {
        'kind': Ev.preRace,
        'data': {'seat': 0}
      },
    ]);
    expect(out, hasLength(2));
    expect(out[0].text, contains('拿取 3 颗筹码'));
    expect(out[0].text, contains('蓝宝石'));
    expect(out[0].text, contains('珍珠'));
    expect(out[1].text, contains('皇室卡'));
    expect(out[1].text, contains('R_1'));
  });
}
