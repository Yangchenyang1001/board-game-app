/// P4–P8 胡闹运动会：轮抽 / 派员 / 竞速 / 单场结算 / 终局。
library;

import 'package:flutter/material.dart';
import 'package:rules_core/rules_core.dart';

import '../state/app_store.dart';
import '../sfx/sfx.dart';
import '../theme/cuphead_theme.dart';
import 'athlete_icons.dart';
import 'character_avatar.dart';
import 'game_shell.dart';
import 'widgets.dart';

Map<String, Object?> _m(Object? v) =>
    v is Map ? v.cast<String, Object?>() : <String, Object?>{};
List<Object?> _l(Object? v) => v is List ? v : const [];
List<String> _ls(Object? v) => _l(v).map((e) => '$e').toList();

class MaGamePage extends StatelessWidget {
  const MaGamePage({super.key});
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final v = store.view ?? {};
    final phase = v['phase'] as String? ?? 'draft';
    switch (phase) {
      case 'draft':
        return const _MaDraft();
      case 'select':
        return const _MaSelect();
      case 'pre_race':
      case 'race':
        return const _MaRace();
      case 'race_result':
        return const _MaRaceResult();
      case 'final':
        return const MaFinalPage();
      default:
        return const _MaRace();
    }
  }
}

String _nick(AppStore store, int seat) {
  for (final p in store.players) {
    if ((p['seat'] as num?)?.toInt() == seat) {
      return p['nickname'] as String? ?? '座位$seat';
    }
  }
  return '座位$seat';
}

AthleteDef? _ath(AppStore store, String id) => store.assets?.ma.athletes[id];
String _athName(AppStore store, String id) => _ath(store, id)?.nameZh ?? id;

// ================= P4 轮抽 =================
class _MaDraft extends StatelessWidget {
  const _MaDraft();
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final v = store.view ?? {};
    final d = _m(v['draft']);
    final picker = (d['current_picker'] as num?)?.toInt() ?? 0;
    final pool = _ls(d['pool']);
    final myTeam = _ls(_m(d['teams'])['${store.mySeat}']);
    final myTurn = picker == store.mySeat;
    return GameScaffold(
      title: '轮抽运动员',
      body: ListView(padding: const EdgeInsets.all(12), children: [
        InkPanel(
          color: Cup.mustard.withValues(alpha: 0.3),
          child: Row(children: [
            Expanded(
                child: Text('第 ${d['round'] ?? 1} 轮 · 轮到 ${_nick(store, picker)}',
                    style: CupText.head)),
            StatusPill(myTurn ? '你的回合' : '等待', color: myTurn ? Cup.cherry : Cup.cream),
          ]),
        ),
        const SizedBox(height: 12),
        const SectionTitle('我的队伍', icon: Icons.groups),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < 4; i++)
            if (i < myTeam.length)
              _MiniAthlete(store: store, id: myTeam[i])
            else
              const _EmptySlot(),
        ]),
        const SizedBox(height: 12),
        const SectionTitle('明牌池', icon: Icons.style),
        const SizedBox(height: 6),
        AthleteIconGrid(
          store: store,
          ids: pool,
          actionable: myTurn,
          onTap: (id) => openAthleteSheet(
            context,
            store,
            id,
            actionLabel: myTurn ? '选取这名运动员' : null,
            onAction: myTurn ? () => store.act('draft_pick', {'athlete_id': id}) : null,
          ),
        ),
      ]),
    );
  }
}

/// 队伍中的小头像（点击查看技能）。
class _MiniAthlete extends StatelessWidget {
  final AppStore store;
  final String id;
  const _MiniAthlete({required this.store, required this.id});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => openAthleteSheet(context, store, id),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CharacterAvatar(id: id, size: 48),
          const SizedBox(height: 2),
          SizedBox(width: 60, child: Text(_athName(store, id), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: CupText.tiny)),
        ]),
      );
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot();
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: Cup.paperDark, shape: BoxShape.circle, border: Border.all(color: Cup.ink.withValues(alpha: 0.4), width: 2)),
          child: Icon(Icons.add, color: Cup.ink.withValues(alpha: 0.4), size: 20),
        ),
        const SizedBox(height: 2),
        const SizedBox(width: 60, child: Text('空位', textAlign: TextAlign.center, style: CupText.tiny)),
      ]);
}

// ================= P5 派员 =================
class _MaSelect extends StatefulWidget {
  const _MaSelect();
  @override
  State<_MaSelect> createState() => _MaSelectState();
}

class _MaSelectState extends State<_MaSelect> {
  final Set<String> _picked = {};
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final v = store.view ?? {};
    final d = _m(v['draft']);
    final myTeam = _ls(_m(d['teams'])['${store.mySeat}']);
    final used = _ls(v['used_athlete_ids']).toSet();
    final remaining = myTeam.where((id) => !used.contains(id)).toList();
    final need = (v['variant'] == 'two_player') ? 2 : 1;
    final confirmed = _m(v['confirmed']);
    final done = confirmed.values.where((e) => e == true).length;
    final total = store.players.length;
    final raceIdx = (v['race_index'] as num?)?.toInt() ?? 0;
    final face = _m(_l(v['races'])[raceIdx])['face'] ?? '';
    return GameScaffold(
      title: '第 ${raceIdx + 1} 场 · 派员',
      body: ListView(padding: const EdgeInsets.all(12), children: [
        InkPanel(
          color: Cup.sky.withValues(alpha: 0.25),
          child: Text('赛道面：${face == 'wild' ? '狂野' : '温和'} · 暗选 $need 名运动员',
              style: CupText.head),
        ),
        const SizedBox(height: 12),
        const SectionTitle('我的剩余队伍', icon: Icons.groups),
        const SizedBox(height: 6),
        AthleteIconGrid(
          store: store,
          ids: remaining,
          selected: _picked,
          actionable: true,
          onTap: (id) => openAthleteSheet(
            context,
            store,
            id,
            selected: _picked.contains(id),
            actionLabel: _picked.contains(id) ? '取消派出' : '加入派出',
            actionColor: _picked.contains(id) ? Cup.cream : Cup.cherry,
            onAction: () => setState(() {
              if (_picked.contains(id)) {
                _picked.remove(id);
              } else if (_picked.length < need) {
                _picked.add(id);
              } else {
                _picked.remove(_picked.first);
                _picked.add(id);
              }
            }),
          ),
        ),
        const SizedBox(height: 12),
        CartoonButton(
          label: '确认派出（${_picked.length}/$need）',
          icon: Icons.check,
          color: _picked.length == need ? Cup.cherry : Cup.cream,
          expand: true,
          onPressed: _picked.length == need
              ? () {
                  store.act('select', {'athlete_ids': _picked.toList()});
                  setState(_picked.clear);
                }
              : null,
        ),
        const SizedBox(height: 8),
        Center(child: Text('已确认 $done/$total', style: CupText.body)),
      ]),
    );
  }
}

// ================= P6 竞速 =================
class _MaRace extends StatelessWidget {
  const _MaRace();
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final v = store.view ?? {};
    final raceIdx = (v['race_index'] as num?)?.toInt() ?? 0;
    final race = _m(_l(v['races'])[raceIdx]);
    final pending = _l(v['pending']).map(_m).toList();
    final turnSeat = (v['turn_seat'] as num?)?.toInt() ?? 0;
    final myTurn = turnSeat == store.mySeat;
    return GameScaffold(
      title: '第 ${raceIdx + 1} 场 · 竞速',
      body: ListView(padding: const EdgeInsets.all(12), children: [
        _TrackView(store: store, race: race, raceIdx: raceIdx),
        const SizedBox(height: 12),
        InkPanel(
          color: Cup.mustard.withValues(alpha: 0.3),
          child: Row(children: [
            Expanded(child: Text('轮到 ${_nick(store, turnSeat)}', style: CupText.head)),
            if (v['roll_value'] != null)
              DiceFace(value: (v['roll_value'] as num).toInt(), size: 44),
          ]),
        ),
        const SizedBox(height: 12),
        if (pending.isNotEmpty)
          _MaPendingPrompt(store: store, head: pending.first)
        else if (myTurn)
          _RaceActions(store: store, v: v, race: race)
        else
          const EmptyHint('等待对手行动…', icon: Icons.hourglass_top),
        const SizedBox(height: 12),
        _Scoreboard(store: store, v: v),
        const SizedBox(height: 12),
        const SectionTitle('能力日志', icon: Icons.receipt_long),
        const SizedBox(height: 6),
        InkPanel(
          color: Cup.cream,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in _ls(v['log']).reversed.take(8))
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text('· $line', style: CupText.tiny),
                ),
            ],
          ),
        ),
      ]),
    );
  }
}

class _RaceActions extends StatelessWidget {
  const _RaceActions({required this.store, required this.v, required this.race});
  final AppStore store;
  final Map<String, Object?> v, race;
  @override
  Widget build(BuildContext context) {
    final flow = v['flow'] as String? ?? '';
    final step = race['turn_step'] as String? ?? '';
    final current = v['current_athlete'] as String?;
    final powers = _m(race['powers']);
    final resolver = current == null
        ? ''
        : (powers[current] as String?) ?? _ath(store, current)?.resolver ?? '';
    if (v['variant'] == 'two_player' && step == 'order_select') {
      final mine = _ls(race['racer_order']);
      final entries = _l(v['entries']).map(_m).toList();
      final active = entries
          .where((e) =>
              (e['seat'] as num?)?.toInt() == store.mySeat &&
              (e['race_index'] as num?)?.toInt() ==
                  (v['race_index'] as num?)?.toInt())
          .map((e) => e['athlete_id'] as String)
          .toList();
      final order = mine.isNotEmpty ? mine : active;
      return CartoonButton(
        label: '确认出场顺序',
        icon: Icons.sort,
        color: Cup.cherry,
        expand: true,
        onPressed: () => store.act('set_order', {'order': order}),
      );
    }
    if (flow != 'roll_wait') {
      return const EmptyHint('结算中…', icon: Icons.hourglass_top);
    }
    if (resolver == 'legs') {
      return CartoonButton(
        label: 'Legs 固定移动',
        icon: Icons.directions_walk,
        color: Cup.cherry,
        expand: true,
        onPressed: () => store.act('legs'),
      );
    }
    if (resolver == 'flip_flop') {
      final positions = _m(race['positions']);
      final out = _ls(race['tripped']).toSet()
        ..addAll(_ls(race['eliminated']))
        ..addAll(_ls(race['finished_order']));
      final targets = positions.keys.where((k) => k != current && !out.contains(k)).toList();
      return InkPanel(
        child: Column(children: [
          const Text('Flip Flop：选择交换对象', style: CupText.body),
          const SizedBox(height: 8),
          for (final t in targets)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: CartoonButton(
                label: _athName(store, t),
                small: true,
                color: Cup.teal,
                expand: true,
                onPressed: () => store.act('flip_flop', {'target': t}),
              ),
            ),
        ]),
      );
    }
    return CartoonButton(
      label: '掷骰',
      icon: Icons.casino,
      color: Cup.cherry,
      expand: true,
      onPressed: () {
        store.sfx.play(SfxKind.dice);
        store.act('roll');
      },
    );
  }
}

class _MaPendingPrompt extends StatelessWidget {
  const _MaPendingPrompt({required this.store, required this.head});
  final AppStore store;
  final Map<String, Object?> head;
  @override
  Widget build(BuildContext context) {
    final kind = head['kind'] as String? ?? '';
    final seat = (head['seat'] as num?)?.toInt() ?? 0;
    final data = _m(head['data']);
    if (seat != store.mySeat) {
      return EmptyHint('等待 ${_nick(store, seat)} 处理能力「$kind」', icon: Icons.hourglass_top);
    }
    final skippable = data['skippable'] == true || kind == 'genius_predict';
    final athlete = head['athlete'] as String?;
    String title = '能力发动';
    if (athlete != null) title = '${_athName(store, athlete)} · $kind';

    Widget choice;
    switch (kind) {
      case 'egg_pick':
        choice = _pickAthlete(context, store, _ls(data['drawn']), (id) => store.act(kind, {'athlete_id': id}));
      case 'twin_pick':
        choice = _pickAthlete(context, store, _ls(data['options']), (id) => store.act(kind, {'athlete_id': id}));
      case 'mastermind_predict':
      case 'copycat_pick':
      case 'hypnotist':
        choice = _pickAthlete(context, store, _ls(data['options']), (id) => store.act(kind, {'target': id}));
      case 'duel':
        choice = _pickAthlete(context, store, _ls(data['targets']), (id) => store.act(kind, {'target': id}));
      case 'third_wheel':
        choice = Wrap(spacing: 6, runSpacing: 6, children: [
          for (final pos in _l(data['options']))
            CartoonButton(
              label: '格 $pos',
              small: true,
              color: Cup.teal,
              onPressed: () => store.act(kind, {'target_pos': (pos as num).toInt()}),
            ),
        ]);
      case 'genius_predict':
        choice = Wrap(spacing: 6, runSpacing: 6, children: [
          for (var n = 1; n <= 6; n++)
            CartoonButton(
              label: '$n',
              small: true,
              color: Cup.sky,
              onPressed: () => store.act(kind, {'value': n}),
            ),
        ]);
      default:
        choice = CartoonButton(
          label: '发动能力',
          icon: Icons.bolt,
          color: Cup.cherry,
          expand: true,
          onPressed: () => store.act(kind),
        );
    }
    return InkPanel(
      color: Cup.cherry.withValues(alpha: 0.15),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: CupText.head),
        const SizedBox(height: 8),
        choice,
        if (skippable) ...[
          const SizedBox(height: 8),
          CartoonButton(
            label: '跳过',
            small: true,
            color: Cup.cream,
            onPressed: () => store.act(kind, {'skip': true}),
          ),
        ],
      ]),
    );
  }

  Widget _pickAthlete(BuildContext context, AppStore store, List<String> opts, void Function(String) onPick) =>
      AthleteIconGrid(
        store: store,
        ids: opts,
        actionable: true,
        onTap: (id) => openAthleteSheet(context, store, id, actionLabel: '选择这名', onAction: () => onPick(id)),
      );
}

class _TrackView extends StatelessWidget {
  const _TrackView({required this.store, required this.race, required this.raceIdx});
  final AppStore store;
  final Map<String, Object?> race;
  final int raceIdx;
  @override
  Widget build(BuildContext context) {
    final track = store.assets?.ma.tracks[raceIdx];
    final len = track?.length ?? 30;
    final squares = track?.squares;
    final positions = _m(race['positions']);
    final finished = _ls(race['finished_order']).toSet();
    final tripped = _ls(race['tripped']).toSet();
    final eliminated = _ls(race['eliminated']).toSet();
    final current = store.view?['current_athlete'];
    final lanes = positions.entries.toList()
      ..sort((a, b) {
        final ca = a.key == current ? 0 : 1, cb = b.key == current ? 0 : 1;
        if (ca != cb) return ca.compareTo(cb);
        return (b.value as num).compareTo(a.value as num);
      });
    final face = track?.face ?? 'mild';
    final wild = face == 'wild';
    return InkPanel(
      color: Cup.cream,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.route, size: 18, color: Cup.ink),
          const SizedBox(width: 6),
          Text('赛道 · ${wild ? '狂野荒野' : '温和英里'}',
              style: CupText.label),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: inkPill(color: Cup.teal, radius: 12),
            child: Text('$len 格', style: CupText.tiny.copyWith(color: Cup.cream)),
          ),
        ]),
        const SizedBox(height: 6),
        // 图例
        Wrap(spacing: 8, runSpacing: 4, children: [
          const _Legend(color: Cup.mustard, label: '起点'),
          const _Legend(color: Cup.ink, label: '🏁 终点', checker: true),
          if (wild) ...[
            const _Legend(color: Cup.teal, label: '➜ 箭头'),
            const _Legend(color: Cup.cherry, label: '🪨 绊倒'),
            const _Legend(color: Cup.gold, label: '⭐ 星+1铜'),
          ],
        ]),
        const SizedBox(height: 8),
        for (final e in lanes)
          _BoardLane(
            store: store,
            athleteId: e.key,
            pos: (e.value as num).toInt(),
            len: len,
            squares: squares,
            isCurrent: e.key == current,
            isFinished: finished.contains(e.key),
            isTripped: tripped.contains(e.key),
            isEliminated: eliminated.contains(e.key),
          ),
        if (lanes.isEmpty) const EmptyHint('等待揭示派员', icon: Icons.flag),
      ]),
    );
  }
}

/// 图例小标。
class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, this.checker = false});
  final Color color;
  final String label;
  final bool checker;
  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: checker ? Cup.white : color,
          border: Border.all(color: Cup.ink, width: 1),
          borderRadius: BorderRadius.circular(2),
        ),
        child: checker
            ? const Center(child: Text('🏁', style: TextStyle(fontSize: 7)))
            : null,
      ),
      const SizedBox(width: 3),
      Text(label, style: CupText.tiny.copyWith(fontSize: 10)),
    ]);
  }
}

/// 一条泳道：离散格式棋盘 + 角色棋子落在当前格。
class _BoardLane extends StatelessWidget {
  const _BoardLane({
    required this.store,
    required this.athleteId,
    required this.pos,
    required this.len,
    required this.squares,
    required this.isCurrent,
    required this.isFinished,
    required this.isTripped,
    required this.isEliminated,
  });
  final AppStore store;
  final String athleteId;
  final int pos, len;
  final List<SquareDef>? squares;
  final bool isCurrent, isFinished, isTripped, isEliminated;

  @override
  Widget build(BuildContext context) {
    final name = _athName(store, athleteId);
    final nameColor = isEliminated
        ? Cup.cherry
        : isTripped
            ? Cup.mustard
            : Cup.ink;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 4, 6, 2),
        decoration: isCurrent
            ? inkPanel(color: Cup.mustard.withValues(alpha: 0.16), radius: 10, border: 2, shadow: false)
            : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CharacterAvatar(id: athleteId, size: 20, dim: isEliminated),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                name,
                style: CupText.tiny.copyWith(
                  fontWeight: isCurrent ? FontWeight.w900 : FontWeight.w700,
                  color: nameColor,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isCurrent)
              const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Text('▶', style: TextStyle(fontSize: 10, color: Cup.cherry)),
              ),
            if (isFinished)
              const Text('🏁', style: TextStyle(fontSize: 11))
            else if (isTripped)
              const Text('🪨', style: TextStyle(fontSize: 11))
            else if (isEliminated)
              const Text('💫', style: TextStyle(fontSize: 11)),
            const SizedBox(width: 5),
            Text('${pos.clamp(0, len)}/$len',
                style: CupText.tiny.copyWith(fontWeight: FontWeight.w900)),
          ]),
          const SizedBox(height: 2),
          LayoutBuilder(builder: (ctx, cons) {
            final w = cons.maxWidth;
            final n = len + 1;
            final cellW = w / n;
            const trackH = 16.0;
            const rowH = 30.0;
            const tokenSize = 24.0;
            final p = pos.clamp(0, len);
            final tokenLeft =
                (p * cellW + cellW / 2 - tokenSize / 2).clamp(0.0, w - tokenSize);
            return SizedBox(
              height: rowH + 11,
              child: Stack(clipBehavior: Clip.none, children: [
                // 格仔轨道
                Positioned(
                  left: 0,
                  right: 0,
                  top: (rowH - trackH) / 2 + 3,
                  height: trackH,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Cup.ink, width: 1.2),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Row(children: [
                      for (var k = 0; k < n; k++)
                        Expanded(
                          child: _BoardCell(
                            type: squares != null && k < squares!.length
                                ? squares![k].type.name
                                : (k == len ? 'finish' : 'normal'),
                            index: k,
                            len: len,
                          ),
                        ),
                    ]),
                  ),
                ),
                // 里程刻度
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 9,
                  child: Stack(children: [
                    for (final k in [0, 5, 10, 15, 20, 25, 30])
                      if (k <= len)
                        Positioned(
                          left: (k * cellW + cellW / 2 - 8).clamp(0.0, w - 16),
                          width: 16,
                          child: Text('$k',
                              textAlign: TextAlign.center,
                              style: CupText.tiny.copyWith(fontSize: 7.5)),
                        ),
                  ]),
                ),
                // 角色棋子
                Positioned(
                  left: tokenLeft,
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.all(1.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Cup.cream,
                      border: Border.all(
                        color: isFinished
                            ? Cup.gold
                            : isCurrent
                                ? Cup.cherry
                                : Cup.ink,
                        width: isFinished || isCurrent ? 2.2 : 1.4,
                      ),
                      boxShadow: const [
                        BoxShadow(color: Cup.ink, offset: Offset(1.5, 2), blurRadius: 0),
                      ],
                    ),
                    child: CharacterAvatar(id: athleteId, size: tokenSize - 5, dim: isEliminated),
                  ),
                ),
              ]),
            );
          }),
        ]),
      ),
    );
  }
}

/// 单个棋盘格。
class _BoardCell extends StatelessWidget {
  const _BoardCell({required this.type, required this.index, required this.len});
  final String type;
  final int index, len;
  @override
  Widget build(BuildContext context) {
    Color bg;
    Widget? mark;
    switch (type) {
      case 'finish':
        bg = Cup.white;
        mark = const Text('🏁', style: TextStyle(fontSize: 8));
        break;
      case 'arrow':
        bg = Cup.teal;
        mark = const Icon(Icons.arrow_forward, size: 8, color: Cup.cream);
        break;
      case 'trip':
        bg = Cup.cherry;
        mark = const Text('🪨', style: TextStyle(fontSize: 7));
        break;
      case 'star':
        bg = Cup.gold;
        mark = const Text('⭐', style: TextStyle(fontSize: 7));
        break;
      default:
        if (index == 0) {
          bg = Cup.mustard;
          mark = const Text('起', style: TextStyle(fontSize: 7, fontWeight: FontWeight.w900, color: Cup.ink));
        } else {
          bg = index.isEven ? Cup.cream : Cup.paperDark;
        }
    }
    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: index == len
            ? null
            : const Border(right: BorderSide(color: Cup.ink, width: 0.5)),
      ),
      child: mark == null ? null : Center(child: mark),
    );
  }
}

class _Scoreboard extends StatelessWidget {
  const _Scoreboard({required this.store, required this.v});
  final AppStore store;
  final Map<String, Object?> v;
  @override
  Widget build(BuildContext context) {
    final scores = _m(v['scores']);
    final gold = _m(scores['gold']);
    final silver = _m(scores['silver']);
    final bronze = _m(scores['bronze']);
    return InkPanel(
      color: Cup.gold.withValues(alpha: 0.2),
      child: Column(children: [
        const SectionTitle('计分板', icon: Icons.emoji_events),
        for (final p in store.players)
          Builder(builder: (_) {
            final seat = '${(p['seat'] as num?)?.toInt() ?? 0}';
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Expanded(child: Text(p['nickname'] as String? ?? '?', style: CupText.body)),
                Text('🥇${gold[seat] ?? 0}', style: CupText.tiny),
                const SizedBox(width: 8),
                Text('🥈${silver[seat] ?? 0}', style: CupText.tiny),
                const SizedBox(width: 8),
                Text('🥉${bronze[seat] ?? 0}', style: CupText.tiny),
              ]),
            );
          }),
      ]),
    );
  }
}

// ================= P7 单场结算 =================
class _MaRaceResult extends StatelessWidget {
  const _MaRaceResult();
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final v = store.view ?? {};
    final raceIdx = (v['race_index'] as num?)?.toInt() ?? 0;
    final race = _m(_l(v['races'])[raceIdx]);
    final order = _ls(race['finished_order']);
    final nextIdx = raceIdx + 1;
    final hasNext = nextIdx < 4;
    return GameScaffold(
      title: '第 ${raceIdx + 1} 场 · 结算',
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const SectionTitle('名次', icon: Icons.emoji_events),
        const SizedBox(height: 8),
        for (var i = 0; i < order.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InkPanel(
              color: i == 0
                  ? Cup.gold.withValues(alpha: 0.3)
                  : i == 1
                      ? Cup.silver.withValues(alpha: 0.3)
                      : Cup.cream,
              child: Row(children: [
                Medal(rank: i + 1),
                const SizedBox(width: 10),
                CharacterAvatar(id: order[i], size: 40),
                const SizedBox(width: 8),
                Expanded(child: Text(_athName(store, order[i]), style: CupText.head)),
                Text(i == 0 ? '+金筹码' : i == 1 ? '+银筹码' : '+铜筹码', style: CupText.tiny),
              ]),
            ),
          ),
        const SizedBox(height: 16),
        _Scoreboard(store: store, v: v),
        const SizedBox(height: 16),
        if (hasNext)
          Center(child: Text('下一场：第 ${nextIdx + 1} 场', style: CupText.body)),
        const SizedBox(height: 8),
        if (store.isHost)
          CartoonButton(
            label: hasNext ? '下一场' : '查看终局',
            icon: Icons.play_arrow,
            color: Cup.cherry,
            expand: true,
            onPressed: () => store.act('continue'),
          )
        else
          const EmptyHint('等待房主继续…', icon: Icons.hourglass_top),
      ]),
    );
  }
}

// ================= P8 终局 =================
class MaFinalPage extends StatelessWidget {
  const MaFinalPage({super.key});
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final result = store.gameOverResult ?? {};
    final scores = _m(result['scores']);
    final gold = _m(scores['gold']);
    final silver = _m(scores['silver']);
    final bronze = _m(scores['bronze']);
    final chips = store.assets?.ma.chips;
    int total(String seat) {
      final g = (gold[seat] as num?)?.toInt() ?? 0;
      final s = (silver[seat] as num?)?.toInt() ?? 0;
      final b = (bronze[seat] as num?)?.toInt() ?? 0;
      // 金/银筹码面值取堆顶近似；铜按 3/1 分混合简化为计数×1（精确分值见筹码堆）
      final gv = chips?.goldStack.fold<int>(0, (a, x) => a + x) ?? 0;
      final sv = chips?.silverStack.fold<int>(0, (a, x) => a + x) ?? 0;
      return g * (gv ~/ 4) + s * (sv ~/ 4) + b;
    }

    final rows = store.players.map((p) {
      final seat = '${(p['seat'] as num?)?.toInt() ?? 0}';
      return (p, seat, total(seat));
    }).toList()
      ..sort((a, b) => b.$3.compareTo(a.$3));
    final top = rows.isEmpty ? 0 : rows.first.$3;
    final winners = rows.where((r) => r.$3 == top).toList();

    return GameScaffold(
      title: '终局 · 胡闹运动会',
      body: ListView(padding: const EdgeInsets.all(16), children: [
        InkPanel(
          color: Cup.gold.withValues(alpha: 0.35),
          child: Column(children: [
            const Icon(Icons.emoji_events, size: 48, color: Cup.cherry),
            const SizedBox(height: 8),
            Text(winners.map((w) => w.$1['nickname']).join('、'), style: CupText.title),
            Text(winners.length > 1 ? '并列冠军！' : '冠军！', style: CupText.head),
          ]),
        ),
        const SizedBox(height: 16),
        const SectionTitle('排名', icon: Icons.leaderboard),
        const SizedBox(height: 8),
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InkPanel(
              color: Cup.cream,
              child: Row(children: [
                Medal(rank: i + 1),
                const SizedBox(width: 10),
                Expanded(child: Text(rows[i].$1['nickname'] as String? ?? '?', style: CupText.head)),
                Text('${rows[i].$3} 分', style: CupText.head),
              ]),
            ),
          ),
        const SizedBox(height: 16),
        if (store.isHost) ...[
          CartoonButton(
            label: '再来一局',
            icon: Icons.replay,
            color: Cup.cherry,
            expand: true,
            onPressed: () => store.rematch(),
          ),
          const SizedBox(height: 8),
          CartoonButton(
            label: '回大厅',
            icon: Icons.home,
            color: Cup.cream,
            small: true,
            expand: true,
            onPressed: () => store.backToLobby(),
          ),
        ] else
          const EmptyHint('等待房主操作…', icon: Icons.hourglass_top),
      ]),
    );
  }
}
