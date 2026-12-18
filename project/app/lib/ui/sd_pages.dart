/// P9–P10 璀璨宝石对决：对局 / 结算。
library;

import 'package:flutter/material.dart';
import 'package:rules_core/rules_core.dart';

import '../state/app_store.dart';
import '../theme/poster_theme.dart';
import 'game_shell.dart';
import 'gem_sprite.dart';
import 'poster_icons.dart';
import 'poster_ui.dart';
import 'widgets.dart';

Map<String, Object?> _m(Object? v) =>
    v is Map ? v.cast<String, Object?>() : <String, Object?>{};
List<Object?> _l(Object? v) => v is List ? v : const [];
List<String> _ls(Object? v) => _l(v).map((e) => '$e').toList();
int _i(Object? v) => v is bool ? (v ? 1 : 0) : (v as num?)?.toInt() ?? 0;

const _gemNames = <String, String>{
  'white': '钻石',
  'blue': '蓝宝石',
  'green': '祖母绿',
  'red': '红宝石',
  'black': '黑宝石',
  'pearl': '珍珠',
  'gold': '黄金',
};
String _gemName(String key) => _gemNames[key] ?? key;

Color _gemColor(String key) => switch (key) {
      'white' => Poster.cap,
      'blue' => Poster.blue,
      'green' => Poster.yellowDeep,
      'red' => Poster.red,
      'black' => Poster.inkSoft,
      'pearl' => Poster.cream,
      'gold' => Poster.yellow,
      _ => Poster.paper,
    };

EdgeInsets _listPad(BuildContext context) => EdgeInsets.only(
    top: 12, bottom: 24 + MediaQuery.of(context).padding.bottom);

enum _SdPage { market, tokens }

class SdGamePage extends StatefulWidget {
  const SdGamePage({super.key});
  @override
  State<SdGamePage> createState() => _SdGamePageState();
}

class _SdGamePageState extends State<SdGamePage> {
  final Set<int> _selPos = {};
  final Map<String, int> _privPicked = {};
  final Map<String, int> _discard = {};
  _SdPage _page = _SdPage.market;
  String? _turnKey;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final v = StoreScope.of(context).view ?? {};
    final key = '${v['turn_seat']}|${v['turn_step']}|${v['pending']}';
    if (_turnKey != null && _turnKey != key) {
      _selPos.clear();
      _privPicked.clear();
      _discard.clear();
      final step = v['turn_step'] as String? ?? '';
      final pendingType = _m(v['pending'])['type'];
      if (pendingType == 'gain_token_pick' || step == 'optional_privilege') {
        _page = _SdPage.tokens;
      } else if (step == 'mandatory') {
        _page = _SdPage.market;
      }
    }
    _turnKey = key;
  }

  int _privTotal() => _privPicked.values.fold<int>(0, (a, b) => a + b);

  void _togglePrivate(
      AppStore store, String color, int maxPriv, Map<String, int> available) {
    if (maxPriv <= 0) return;
    final avail = available[color] ?? 0;
    if (avail <= 0) return;
    final cur = _privPicked[color] ?? 0;
    if (cur >= avail) {
      store.toast('盘面只有 $avail 枚${_gemName(color)}');
      return;
    }
    if (_privTotal() >= maxPriv) {
      store.toast('最多使用 $maxPriv 张特权卷');
      return;
    }
    setState(() => _privPicked[color] = cur + 1);
  }

  void _removePrivate(String color) {
    final cur = _privPicked[color] ?? 0;
    if (cur <= 0) return;
    setState(() {
      if (cur == 1) {
        _privPicked.remove(color);
      } else {
        _privPicked[color] = cur - 1;
      }
    });
  }

  void _confirmPrivilege(AppStore store) {
    if (_privPicked.isEmpty) return;
    final picks = <String>[];
    for (final c in TokenColor.values) {
      for (var i = 0; i < (_privPicked[c.name] ?? 0); i++) {
        picks.add(c.name);
      }
    }
    if (picks.isEmpty) return;
    store.act('use_privilege', {'colors': picks});
    setState(() {
      _privPicked.clear();
      _page = _SdPage.market;
    });
  }

  void _gainPick(AppStore store, String color, int pos) {
    final v = store.view ?? {};
    final board = _l(_m(v['market'])['board']);
    if (pos < 0 || pos >= board.length || board[pos] != color) {
      store.toast('该位置没有${_gemName(color)}');
      return;
    }
    store.act('gain_token_pick', {'pos': pos});
  }

  void _onTake(AppStore store) {
    final v = store.view ?? {};
    final boards = _l(v['boards']).map(_m).toList();
    if (boards.length < 2) return;
    final board = _l(_m(v['market'])['board']);
    final check = SdTokenRules.validateTake(
      board: _tokenBoard(board),
      positions: _selPos.toList(),
    );
    final canAct = v['turn_seat'] == store.mySeat &&
        v['turn_step'] == 'mandatory' &&
        _m(v['pending']).isEmpty;
    if (!canAct || !check.allowed) {
      store.toast(check.allowed ? '当前不能拿取筹码' : (check.reason ?? '拿取方式不合法'));
      return;
    }
    store.act('take_tokens', {'positions': _selPos.toList()});
    setState(() {
      _selPos.clear();
      _page = _SdPage.market;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final v = store.view ?? {};
    final boards = _l(v['boards']).map(_m).toList();
    if (boards.length < 2) {
      return const GameScaffold(
        title: '璀璨宝石对决',
        backgroundAsset: 'sd_board',
        body: Center(child: EmptyHint('等待开局…')),
      );
    }
    final mySeat = store.mySeat;
    final me = boards[mySeat];
    final opp = boards[1 - mySeat];
    final turnSeat = _i(v['turn_seat']);
    final myTurn = turnSeat == mySeat;
    final step = v['turn_step'] as String? ?? '';
    final pending = _m(v['pending']);
    final market = _m(v['market']);
    final defs = store.assets?.sd;
    final canAct = myTurn && step == 'mandatory' && pending.isEmpty;
    final board = _l(market['board']);
    final selectedColors = <String>[
      for (final i in _selPos)
        if (i >= 0 && i < board.length && board[i] is String) '${board[i]}',
    ];
    final takeCheck = SdTokenRules.validateTake(
      board: _tokenBoard(board),
      positions: _selPos.toList(),
    );
    final takeAllowed = canAct && takeCheck.allowed;
    final takeReason =
        !canAct ? '当前不能拿取筹码' : takeCheck.reason ?? '请选择相邻直线的 1–3 颗筹码';
    final priv = _i(me['privileges']);
    final privAvailable = <String, int>{};
    for (final c in _tokenBoard(board)) {
      if (c != null && c != TokenColor.gold) {
        privAvailable[c.name] = (privAvailable[c.name] ?? 0) + 1;
      }
    }
    final canPrivPick =
        myTurn && step == 'optional_privilege' && pending.isEmpty && priv > 0;
    final pendingType = pending['type'] as String? ?? '';
    final gainColor = myTurn && pendingType == 'gain_token_pick'
        ? _m(pending['data'])['color'] as String?
        : null;
    final canGainPick = gainColor != null;
    final specialDock = pending.isNotEmpty ||
        (myTurn && (step == 'optional_privilege' || step == 'optional_refill'));
    final engineLogs = _ls(v['log']);
    final feedLogs = [for (final e in store.eventFeed) e.text];
    final displayLogs = store.eventFeed.isEmpty ? engineLogs : feedLogs;
    final lastLog = displayLogs.isEmpty ? '' : displayLogs.last;

    return GameScaffold(
      title: '璀璨宝石对决',
      backgroundAsset: 'sd_board',
      body: LayoutBuilder(builder: (context, cons) {
        final safeBottom = MediaQuery.of(context).padding.bottom;
        final dock = pending.isNotEmpty
            ? _PendingPanel(
                store: store,
                pending: pending,
                me: me,
                opp: opp,
                v: v,
                discard: _discard,
                onDiscardChange: () => setState(() {}),
              )
            : (myTurn && step == 'optional_privilege')
                ? _PrivilegeStep(
                    priv: priv,
                    available: privAvailable,
                    selected: _privPicked,
                    onAdd: (c) => _togglePrivate(store, c, priv, privAvailable),
                    onRemove: _removePrivate,
                    onConfirm: () => _confirmPrivilege(store),
                    onSkip: () => store.act('skip_privilege'),
                  )
                : (myTurn && step == 'optional_refill')
                    ? _RefillStep(
                        store: store,
                        bagRemaining: _i(market['bag_remaining']),
                        canRefill: market['can_refill'] == true,
                      )
                    : _SdNormalTray(
                        page: _page,
                        myTurn: myTurn,
                        canAct: canAct,
                        selectedColors: selectedColors,
                        takeAllowed: takeAllowed,
                        takeReason: takeReason,
                        onClear: () => setState(_selPos.clear),
                        onTake: () => _onTake(store),
                      );
        final dockWidget = KeyedSubtree(
          key: const ValueKey('sd-action-tray'),
          child: specialDock
              ? ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: cons.maxHeight * 0.55),
                  child: SingleChildScrollView(
                    key: const ValueKey('sd-action-tray-scroll'),
                    child: dock,
                  ),
                )
              : dock,
        );
        return Column(children: [
          _PlayerSummaryPair(
            store: store,
            me: me,
            opp: opp,
            myTurn: myTurn,
            extraTurn: v['extra_turn_active'] == true,
          ),
          const SizedBox(height: 6),
          _VictoryLine(store: store),
          const SizedBox(height: 6),
          _SdTabs(
            page: _page,
            selectedCount: _selPos.length,
            onSelect: (p) => setState(() => _page = p),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _page == _SdPage.market
                ? _SdMarketPage(
                    store: store,
                    market: market,
                    myBoard: me,
                    oppBoard: opp,
                    enabled: canAct,
                    showDefs: defs != null,
                    lastLog: lastLog,
                    onOpenCard: (id, from, level, index) => _showCard(
                        context, store, id, from, level, index, canAct),
                    onOpenLog: () => _showLogSheet(context, displayLogs),
                  )
                : _SdTokensPage(
                    market: market,
                    selPos: _selPos,
                    enabled: canAct || canPrivPick || canGainPick,
                    privilegeMode: canPrivPick,
                    privSelected: _privPicked,
                    onPrivAdd: (c) =>
                        _togglePrivate(store, c, priv, privAvailable),
                    onPrivRemove: _removePrivate,
                    gainPickColor: gainColor,
                    onGainPick: gainColor == null
                        ? null
                        : (i) => _gainPick(store, gainColor, i),
                    onToggle: (i) => setState(() {
                      if (_selPos.contains(i)) {
                        _selPos.remove(i);
                      } else if (_selPos.length < 3) {
                        _selPos.add(i);
                      }
                    }),
                  ),
          ),
          const SizedBox(height: 10),
          dockWidget,
          SizedBox(height: safeBottom),
        ]);
      }),
    );
  }
}

class _PlayerSummaryPair extends StatelessWidget {
  const _PlayerSummaryPair({
    required this.store,
    required this.me,
    required this.opp,
    required this.myTurn,
    required this.extraTurn,
  });
  final AppStore store;
  final Map<String, Object?> me;
  final Map<String, Object?> opp;
  final bool myTurn;
  final bool extraTurn;

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: _PlayerSummaryCard(
          key: const ValueKey('sd-player-me'),
          store: store,
          board: me,
          title: '我',
          activeTurn: myTurn,
          status: myTurn ? '你的回合${extraTurn ? ' · 额外' : ''}' : '等待中',
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _PlayerSummaryCard(
          key: const ValueKey('sd-player-opp'),
          store: store,
          board: opp,
          title: '对手',
          activeTurn: !myTurn,
          status: myTurn ? '等待中' : '对手回合${extraTurn ? ' · 额外' : ''}',
        ),
      ),
    ]);
  }
}

class _PlayerSummaryCard extends StatelessWidget {
  const _PlayerSummaryCard({
    super.key,
    required this.store,
    required this.board,
    required this.title,
    required this.activeTurn,
    required this.status,
  });
  final AppStore store;
  final Map<String, Object?> board;
  final String title;
  final bool activeTurn;
  final String status;

  @override
  Widget build(BuildContext context) {
    final cfg = store.assets?.sd.config;
    final st = _stats(store, board);
    final bonuses = _bonuses(store, board);
    final tokens = _m(board['tokens']);
    final hand =
        TokenColor.values.fold<int>(0, (a, c) => a + _i(tokens[c.name]));
    final reserved = _ls(board['reserved']).length;
    final priv = _i(board['privileges']);
    final wp = cfg?.winPrestige ?? 20;
    final wc = cfg?.winCrowns ?? 10;
    final ratio = wp == 0 ? 0.0 : (st.$1 / wp).clamp(0.0, 1.0).toDouble();
    final capStyle = PosterText.caption.copyWith(
        fontSize: 9,
        letterSpacing: 0,
        height: 1.1,
        fontWeight: FontWeight.w800);
    final numStyle =
        PosterText.data.copyWith(fontSize: 9, letterSpacing: 0, height: 1);

    return PosterCard(
      color: activeTurn ? Poster.yellow.withValues(alpha: 0.30) : Poster.cream,
      padding: const EdgeInsets.fromLTRB(9, 6, 9, 6),
      radius: 12,
      shadow: false,
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Text(title,
                  style: const TextStyle(
                      fontFamily: PosterText.titleFamily,
                      fontSize: 15,
                      height: 1,
                      color: Poster.ink)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: activeTurn ? Poster.yellow : Poster.cream,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Poster.ink, width: 1),
                ),
                child: Text(status, style: capStyle),
              ),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const PosterIcon(
                        icon: Icons.star_rounded,
                        name: 'status_prestige',
                        size: 11,
                        color: Poster.ink),
                    const SizedBox(width: 2),
                    Text('声望 ${st.$1}/$wp', style: capStyle),
                  ]),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const PosterIcon(
                        icon: Icons.workspace_premium,
                        name: 'status_crown',
                        size: 11,
                        color: Poster.ink),
                    const SizedBox(width: 2),
                    Text('王冠 ${st.$2}/$wc', style: capStyle),
                  ]),
                ),
              ),
            ]),
            const SizedBox(height: 3),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 3,
                backgroundColor: Poster.paper,
                valueColor: AlwaysStoppedAnimation<Color>(
                    activeTurn ? Poster.accent : Poster.blue),
              ),
            ),
            const SizedBox(height: 3),
            Row(children: [
              Text('奖励', style: capStyle),
              const SizedBox(width: 3),
              Expanded(
                child: bonuses.isEmpty
                    ? Text('—', style: capStyle)
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          for (final c in TokenColor.values)
                            if ((bonuses[c.name] ?? 0) > 0)
                              Padding(
                                padding: const EdgeInsets.only(right: 3),
                                child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      GemSprite(color: c.name, size: 11),
                                      Text('${bonuses[c.name]}',
                                          style: numStyle),
                                    ]),
                              ),
                        ]),
                      ),
              ),
            ]),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '特权 $priv/${cfg?.privileges ?? 3} · 预留 $reserved/${cfg?.reserveLimit ?? 3} · 筹码 $hand/${cfg?.handLimit ?? 10}',
                style: capStyle,
              ),
            ),
          ]),
    );
  }
}

class _VictoryLine extends StatelessWidget {
  const _VictoryLine({required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final cfg = store.assets?.sd.config;
    final style = PosterText.caption.copyWith(
        fontSize: 10,
        letterSpacing: 0,
        height: 1.2,
        fontWeight: FontWeight.w800);
    Widget item(IconData icon, String name, String text) =>
        Row(mainAxisSize: MainAxisSize.min, children: [
          PosterIcon(icon: icon, name: name, size: 11, color: Poster.ink),
          const SizedBox(width: 2),
          Text(text, style: style),
        ]);
    return PosterCard(
      color: Poster.cream,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      radius: 10,
      shadow: false,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('胜利线', style: style.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(width: 8),
          item(Icons.star_rounded, 'status_prestige',
              '声望 ${cfg?.winPrestige ?? 20}'),
          const SizedBox(width: 8),
          item(Icons.workspace_premium, 'status_crown',
              '王冠 ${cfg?.winCrowns ?? 10}'),
          const SizedBox(width: 8),
          Text('单色 ${cfg?.winMono ?? 10}', style: style),
        ]),
      ),
    );
  }
}

class _SdTabs extends StatelessWidget {
  const _SdTabs(
      {required this.page,
      required this.selectedCount,
      required this.onSelect});
  final _SdPage page;
  final int selectedCount;
  final ValueChanged<_SdPage> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        child: _SdTab(
          key: const ValueKey('sd-tab-market'),
          label: '宝石市场',
          selected: page == _SdPage.market,
          onTap: () => onSelect(_SdPage.market),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _SdTab(
          key: const ValueKey('sd-tab-tokens'),
          label: '公共筹码 5×5',
          selected: page == _SdPage.tokens,
          badge: selectedCount > 0 ? '已选 $selectedCount' : null,
          onTap: () => onSelect(_SdPage.tokens),
        ),
      ),
    ]);
  }
}

class _SdTab extends StatelessWidget {
  const _SdTab(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap,
      this.badge});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? Poster.yellow : Poster.cream,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Poster.ink, width: 2),
            boxShadow: selected
                ? const [
                    BoxShadow(
                        color: Poster.ink,
                        offset: Offset(1.5, 2),
                        blurRadius: 0)
                  ]
                : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label,
                  style: const TextStyle(
                      fontFamily: PosterText.titleFamily,
                      fontSize: 13.5,
                      height: 1,
                      color: Poster.ink)),
              if (badge != null) ...[
                const SizedBox(width: 5),
                Container(
                  key: const ValueKey('sd-tab-tokens-badge'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: BoxDecoration(
                      color: Poster.ink,
                      borderRadius: BorderRadius.circular(6)),
                  child: Text(
                    badge!,
                    style: PosterText.caption.copyWith(
                      fontSize: 9,
                      letterSpacing: 0,
                      height: 1,
                      color: Poster.cream,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

(int, int, int) _stats(AppStore store, Map<String, Object?> board) {
  final defs = store.assets?.sd;
  if (defs == null) return (0, 0, 0);
  var prestige = 0, crowns = 0;
  final mono = <String, int>{};
  for (final id in _ls(board['cards'])) {
    final c = defs.cards[id];
    if (c == null) continue;
    prestige += c.prestige;
    crowns += c.crowns;
    final col = _effectiveBonus(store, board, id);
    if (col != null) mono[col] = (mono[col] ?? 0) + c.prestige;
  }
  for (final id in _ls(board['royals'])) {
    prestige += defs.royals[id]?.prestige ?? 0;
  }
  final maxMono = mono.values.fold<int>(0, (a, b) => a > b ? a : b);
  return (prestige, crowns, maxMono);
}

String? _effectiveBonus(
    AppStore store, Map<String, Object?> board, String cardId) {
  final defs = store.assets?.sd;
  final c = defs?.cards[cardId];
  if (c == null) return null;
  if (c.isJoker) {
    final host = _m(board['joker_on'])[cardId] as String?;
    final hc = host == null ? null : defs?.cards[host];
    return hc?.bonus?.name;
  }
  return c.bonus?.name;
}

Map<String, int> _bonuses(AppStore store, Map<String, Object?> board) {
  final defs = store.assets?.sd;
  final out = <String, int>{};
  if (defs == null) return out;
  for (final id in _ls(board['cards'])) {
    final c = defs.cards[id];
    if (c == null) continue;
    final col = _effectiveBonus(store, board, id);
    if (col != null) out[col] = (out[col] ?? 0) + c.bonusCount;
  }
  return out;
}

TokenColor? _tokenColorOf(Object? v) {
  for (final c in TokenColor.values) {
    if (c.name == v) return c;
  }
  return null;
}

List<TokenColor?> _tokenBoard(List<Object?> board) =>
    [for (final e in board) _tokenColorOf(e)];

Map<TokenColor, int> _tokenMap(Map<String, Object?> tokens) => {
      for (final c in TokenColor.values) c: _i(tokens[c.name]),
    };

class _SdMarketPage extends StatelessWidget {
  const _SdMarketPage({
    required this.store,
    required this.market,
    required this.myBoard,
    required this.oppBoard,
    required this.enabled,
    required this.showDefs,
    required this.lastLog,
    required this.onOpenCard,
    required this.onOpenLog,
  });
  final AppStore store;
  final Map<String, Object?> market;
  final Map<String, Object?> myBoard;
  final Map<String, Object?> oppBoard;
  final bool enabled;
  final bool showDefs;
  final String lastLog;
  final void Function(String cardId, String from, int level, int index)
      onOpenCard;
  final VoidCallback onOpenLog;

  @override
  Widget build(BuildContext context) {
    final decks = _l(market['deck_remaining']).map((e) => '$e').join('/');
    return SingleChildScrollView(
      key: const ValueKey('sd-market-page'),
      physics: const ClampingScrollPhysics(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Text('宝石市场',
              style: TextStyle(
                  fontFamily: PosterText.titleFamily,
                  fontSize: 16,
                  height: 1,
                  color: Poster.ink)),
          const SizedBox(width: 5),
          Text('MARKET',
              style: PosterText.data
                  .copyWith(fontSize: 9, letterSpacing: 0.3, height: 1)),
          const Spacer(),
          if (decks.isNotEmpty)
            Text('牌堆 $decks',
                style: PosterText.caption.copyWith(
                    fontSize: 10,
                    letterSpacing: 0,
                    fontWeight: FontWeight.w800,
                    height: 1)),
        ]),
        const SizedBox(height: 5),
        _MarketPyramid(
            store: store, market: market, enabled: enabled, onOpen: onOpenCard),
        const SizedBox(height: 6),
        _ReserveStrip(
          store: store,
          myBoard: myBoard,
          oppBoard: oppBoard,
          onOpenReserved: (id) => onOpenCard(
              id, 'reserved', store.assets?.sd.cards[id]?.level ?? 1, 0),
        ),
        const SizedBox(height: 4),
        _LogStrip(lastLog: lastLog, onTap: onOpenLog),
        if (!showDefs)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Center(child: EmptyHint('数据未加载')),
          ),
      ]),
    );
  }
}

class _MarketPyramid extends StatelessWidget {
  const _MarketPyramid(
      {required this.store,
      required this.market,
      required this.enabled,
      required this.onOpen});
  final AppStore store;
  final Map<String, Object?> market;
  final bool enabled;
  final void Function(String cardId, String from, int level, int index) onOpen;

  @override
  Widget build(BuildContext context) {
    final rows = _l(market['rows']).map(_l).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    var maxCols = 0;
    for (final r in rows) {
      if (r.length > maxCols) maxCols = r.length;
    }
    return LayoutBuilder(builder: (context, constraints) {
      const gap = 4.0;
      final w = ((constraints.maxWidth - gap * (maxCols - 1)) / maxCols)
          .clamp(44.0, 72.0)
          .toDouble();
      final h = w * 101 / 72;
      return Column(children: [
        for (var lv = 0; lv < rows.length; lv++)
          Padding(
            padding: EdgeInsets.only(bottom: lv == rows.length - 1 ? 0 : 3),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var idx = 0; idx < rows[lv].length; idx++) ...[
                if (idx > 0) const SizedBox(width: gap),
                rows[lv][idx] == null
                    ? _emptySlot(w, h)
                    : _CardTile(
                        key: ValueKey('sd-market-card-${rows[lv][idx]}'),
                        store: store,
                        cardId: '${rows[lv][idx]}',
                        enabled: enabled,
                        width: w,
                        height: h,
                        compact: w < 68,
                        onTap: enabled
                            ? () =>
                                onOpen('${rows[lv][idx]}', 'row', lv + 1, idx)
                            : null,
                      ),
              ],
            ]),
          ),
      ]);
    });
  }

  Widget _emptySlot(double w, double h) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: Poster.paper,
          borderRadius: BorderRadius.circular(8),
          border:
              Border.all(color: Poster.ink.withValues(alpha: 0.35), width: 1.6),
        ),
        child: const PosterIcon(
            icon: Icons.hourglass_empty,
            name: 'wait',
            color: Poster.cap,
            size: 20),
      );
}

class _ReserveStrip extends StatelessWidget {
  const _ReserveStrip(
      {required this.store,
      required this.myBoard,
      required this.oppBoard,
      required this.onOpenReserved});
  final AppStore store;
  final Map<String, Object?> myBoard;
  final Map<String, Object?> oppBoard;
  final ValueChanged<String> onOpenReserved;

  @override
  Widget build(BuildContext context) {
    final cfg = store.assets?.sd.config;
    final limit = cfg?.reserveLimit ?? 3;
    final myReserved = _ls(myBoard['reserved']);
    final oppCount = _ls(oppBoard['reserved']).length;
    final labelStyle = PosterText.caption.copyWith(
        fontSize: 9.2,
        letterSpacing: 0,
        height: 1,
        fontWeight: FontWeight.w800);
    Widget holder(Widget child) => Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: Poster.cream,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Poster.ink, width: 1.5),
          ),
          child: child,
        );
    return Row(children: [
      Expanded(
        child: holder(Row(children: [
          Expanded(
            flex: 5,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child:
                  Text('我的预留 ${myReserved.length}/$limit', style: labelStyle),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            flex: 4,
            child: myReserved.isEmpty
                ? Text('无', style: labelStyle.copyWith(fontSize: 9))
                : Row(children: [
                    for (final id in myReserved.take(3))
                      Padding(
                        padding: const EdgeInsets.only(right: 2),
                        child: GestureDetector(
                          key: ValueKey('sd-reserved-$id'),
                          onTap: () => onOpenReserved(id),
                          child: SdCardArt(
                            cardId: id,
                            level: store.assets?.sd.cards[id]?.level ?? 1,
                            width: 18,
                            height: 25,
                          ),
                        ),
                      ),
                  ]),
          ),
        ])),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: holder(Row(children: [
          Expanded(
            flex: 5,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text('对手预留 $oppCount/$limit', style: labelStyle),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            flex: 4,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(oppCount == 0 ? '无' : '隐藏',
                  style: labelStyle.copyWith(fontSize: 9)),
            ),
          ),
        ])),
      ),
    ]);
  }
}

class _LogStrip extends StatelessWidget {
  const _LogStrip({required this.lastLog, required this.onTap});
  final String lastLog;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = PosterText.caption
        .copyWith(fontSize: 10, letterSpacing: 0, height: 1.2);
    return GestureDetector(
      onTap: lastLog.isEmpty ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        key: const ValueKey('sd-log-strip'),
        height: 25,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: Poster.cream,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Poster.ink, width: 1.4),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
                color: Poster.ink, borderRadius: BorderRadius.circular(5)),
            child: Text('上一步',
                style: style.copyWith(
                    fontSize: 9,
                    height: 1,
                    color: Poster.cream,
                    fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(lastLog.isEmpty ? '暂无记录' : lastLog,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
          ),
        ]),
      ),
    );
  }
}

class _CardTile extends StatelessWidget {
  const _CardTile({
    super.key,
    required this.store,
    required this.cardId,
    this.enabled = false,
    this.onTap,
    this.compact = false,
    this.width,
    this.height,
  });
  final AppStore store;
  final String cardId;
  final bool enabled, compact;
  final double? width, height;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = store.assets?.sd.cards[cardId];
    if (c == null) return SizedBox(width: width ?? 72, height: height ?? 101);
    final w = width ?? (compact ? 60.0 : 72.0);
    final h = height ?? (compact ? 84.0 : 101.0);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: w,
        height: h,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Poster.cream,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: enabled ? Poster.accent : Poster.ink,
              width: enabled ? 3 : 2),
          boxShadow: compact
              ? null
              : const [
                  BoxShadow(
                      color: Poster.ink, offset: Offset(2, 2), blurRadius: 0),
                ],
        ),
        child: Stack(fit: StackFit.expand, children: [
          SdCardArt(
            cardId: cardId,
            level: c.level,
            bonusColor: c.bonus?.name,
            width: w,
            height: h,
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Container(
              color: Poster.cream.withValues(alpha: 0.92),
              padding: EdgeInsets.symmetric(
                  horizontal: compact ? 2.5 : 3.5, vertical: compact ? 2 : 2.5),
              child: Row(children: [
                if (c.ability != SdAbility.none) ...[
                  Container(
                    key: ValueKey('sd-card-ability-$cardId'),
                    width: compact ? 12 : 14,
                    height: compact ? 12 : 14,
                    decoration: BoxDecoration(
                      color: Poster.cream,
                      shape: BoxShape.circle,
                      border: Border.all(color: Poster.ink, width: 1),
                    ),
                    child: PosterIcon(
                      icon: _abilityIcon(c.ability),
                      name: 'sd_${_abilityAsset(c.ability)}',
                      size: compact ? 8 : 10,
                      color: Poster.blueDeep,
                    ),
                  ),
                  const SizedBox(width: 2),
                ],
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        key: ValueKey('sd-card-badges-$cardId'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (c.bonus != null)
                            for (var k = 0; k < c.bonusCount; k++)
                              Padding(
                                padding: const EdgeInsets.only(right: 1),
                                child: KeyedSubtree(
                                  key: ValueKey('sd-bonus-$cardId-$k'),
                                  child: GemSprite(
                                      color: c.bonus!.name,
                                      size: compact ? 8 : 10),
                                ),
                              ),
                          if (c.prestige > 0) ...[
                            PosterIcon(
                                icon: Icons.star_rounded,
                                name: 'status_prestige',
                                size: compact ? 9 : 11,
                                color: Poster.ink),
                            Text('${c.prestige}',
                                style: PosterText.data.copyWith(
                                    fontSize: compact ? 8.5 : 9.5,
                                    letterSpacing: 0,
                                    height: 1)),
                          ],
                          if (c.crowns > 0) ...[
                            if (c.prestige > 0) const SizedBox(width: 1),
                            PosterIcon(
                                icon: Icons.workspace_premium,
                                name: 'status_crown',
                                size: compact ? 9 : 11,
                                color: Poster.ink),
                            Text('${c.crowns}',
                                style: PosterText.data.copyWith(
                                    fontSize: compact ? 8.5 : 9.5,
                                    letterSpacing: 0,
                                    height: 1)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              color: Poster.cream.withValues(alpha: 0.9),
              padding: EdgeInsets.all(compact ? 2 : 3),
              child: Wrap(spacing: 1.5, runSpacing: 1.5, children: [
                for (final e in c.cost.entries)
                  if (e.value > 0)
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: compact ? 1.5 : 2.5),
                      decoration: BoxDecoration(
                        color: Color.alphaBlend(
                            _gemColor(e.key.name).withValues(alpha: 0.28),
                            Poster.cream),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Poster.ink, width: 0.5),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        GemSprite(color: e.key.name, size: compact ? 9 : 10),
                        Text('${e.value}',
                            style: PosterText.caption.copyWith(
                                fontSize: compact ? 10 : 11,
                                letterSpacing: 0,
                                height: 1)),
                      ]),
                    ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

String _abilityAsset(SdAbility a) => switch (a) {
      SdAbility.extraTurn => 'extra_turn',
      SdAbility.joker => 'joker',
      SdAbility.gainToken => 'gain_token',
      SdAbility.gainPrivilege => 'gain_privilege',
      SdAbility.stealToken => 'steal_token',
      SdAbility.none => 'none',
    };

IconData _abilityIcon(SdAbility a) => switch (a) {
      SdAbility.extraTurn => Icons.refresh,
      SdAbility.joker => Icons.auto_awesome,
      SdAbility.gainToken => Icons.add_circle,
      SdAbility.gainPrivilege => Icons.workspace_premium,
      SdAbility.stealToken => Icons.front_hand,
      SdAbility.none => Icons.circle,
    };

void _showCard(
  BuildContext context,
  AppStore store,
  String cardId,
  String from,
  int level,
  int index,
  bool canAct,
) {
  final c = store.assets?.sd.cards[cardId];
  if (c == null) return;
  final v = store.view ?? {};
  final boards = _l(v['boards']).map(_m).toList();
  final me = boards[store.mySeat];
  final tokens = _m(me['tokens']);
  final bonuses = _bonuses(store, me);
  final hostIds = _ls(me['cards']).where((id) {
    final hc = store.assets?.sd.cards[id];
    return hc != null && !hc.isJoker && hc.bonus != null;
  }).toList();
  final buyCheck = SdActionRules.checkPurchase(
    def: c,
    tokens: _tokenMap(tokens),
    bonuses: _tokenMap(bonuses),
    hasBonusHost: hostIds.isNotEmpty,
  );
  final reserveBlock = SdActionRules.checkReserve(
    reservedCount: _ls(me['reserved']).length,
    goldOnBoard: _l(_m(v['market'])['board']).contains('gold'),
    limit: store.assets?.sd.config.reserveLimit ?? 3,
  );
  final isReserved = from == 'reserved';
  final buyBlock = !canAct
      ? '当前不能行动'
      : buyCheck.allowed
          ? null
          : buyCheck.needsJokerHost
              ? '没有带折扣的卡可叠放'
              : '缺少 ${buyCheck.goldShort} 颗黄金';
  final reserveBlockText = isReserved
      ? '已在我的预留区'
      : !canAct
          ? '当前不能行动'
          : switch (reserveBlock) {
              SdReserveBlock.limit => '预留区已满',
              SdReserveBlock.noGold => '场上没有黄金，不能预留',
              SdReserveBlock.none => null,
            };
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final mq = MediaQuery.of(ctx);
      final reasons = [
        if (buyBlock != null) '购买：$buyBlock',
        if (reserveBlockText != null) '预留：$reserveBlockText',
      ];
      return Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          16 + mq.viewInsets.bottom + mq.padding.bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: mq.size.height * 0.88),
          child: PosterCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: SdCardArt(
                            cardId: cardId,
                            level: c.level,
                            bonusColor: c.bonus?.name,
                            width: 168,
                            height: 235,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(c.nameZh.isEmpty ? cardId : c.nameZh,
                            style: PosterText.cardTitle.copyWith(fontSize: 20)),
                        const SizedBox(height: 2),
                        Text('L${c.level} · 声望 ${c.prestige} · 王冠 ${c.crowns}',
                            style: PosterText.body.copyWith(color: Poster.cap)),
                        const SizedBox(height: 8),
                        if (c.bonus != null) ...[
                          Row(children: [
                            Text(
                                '折扣：${_gemName(c.bonus!.name)}×${c.bonusCount}',
                                style: PosterText.body),
                            const SizedBox(width: 6),
                            GemSprite(color: c.bonus!.name, size: 18),
                          ]),
                          const SizedBox(height: 4),
                        ],
                        if (c.isJoker) ...[
                          const Text('百搭：购买后叠放在一张带奖励的卡上，视作该色奖励；这张牌本身没有折扣。',
                              style: PosterText.body),
                          const SizedBox(height: 4),
                        ],
                        Text(
                            '费用：${c.cost.entries.map((e) => '${_gemName(e.key.name)}×${e.value}').join('，')}',
                            style: PosterText.body),
                        const SizedBox(height: 6),
                        Wrap(spacing: 8, runSpacing: 4, children: [
                          for (final e in c.cost.entries)
                            if (e.value > 0)
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                GemSprite(color: e.key.name, size: 18),
                                const SizedBox(width: 2),
                                Text('×${e.value}', style: PosterText.body),
                              ]),
                        ]),
                        if (c.ability != SdAbility.none) ...[
                          const SizedBox(height: 6),
                          Text('能力：${_abilityIconLabel(c.ability)}',
                              style: PosterText.body),
                        ],
                      ],
                    ),
                  ),
                ),
                if (reasons.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    reasons.join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PosterText.caption.copyWith(
                      fontSize: 10.5,
                      letterSpacing: 0,
                      height: 1.25,
                      color: Poster.accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: PosterButton(
                      label: '购买',
                      background: Poster.accent,
                      foreground: Poster.cream,
                      height: 50,
                      enabled: buyBlock == null,
                      onTap: buyBlock == null
                          ? () {
                              Navigator.pop(ctx);
                              _doBuy(context, store, me, c, from);
                            }
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PosterButton(
                      label: '预留',
                      background: Poster.yellow,
                      foreground: Poster.ink,
                      height: 50,
                      enabled: reserveBlockText == null,
                      onTap: reserveBlockText == null
                          ? () {
                              Navigator.pop(ctx);
                              if (from == 'row') {
                                store.act('reserve', {
                                  'source': 'row',
                                  'level': level,
                                  'index': index
                                });
                              } else {
                                store.act('reserve',
                                    {'source': 'deck', 'level': level});
                              }
                            }
                          : null,
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      );
    },
  );
}

void _showLogSheet(BuildContext context, List<String> logs) {
  if (logs.isEmpty) return;
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: PosterCard(
          padding: const EdgeInsets.all(14),
          child: ConstrainedBox(
            constraints:
                BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.6),
            child: SingleChildScrollView(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('完整日志',
                        style: PosterText.cardTitle.copyWith(fontSize: 17)),
                    const SizedBox(height: 8),
                    for (final line in logs.reversed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text('· $line',
                            style: PosterText.caption.copyWith(
                                fontSize: 12, letterSpacing: 0.2, height: 1.5)),
                      ),
                  ]),
            ),
          ),
        ),
      ),
    ),
  );
}

String _abilityIconLabel(SdAbility a) => switch (a) {
      SdAbility.extraTurn => '额外回合',
      SdAbility.joker => '百搭',
      SdAbility.gainToken => '获得筹码',
      SdAbility.gainPrivilege => '获得特权',
      SdAbility.stealToken => '偷取筹码',
      SdAbility.none => '无',
    };

String _royalPickLabel(AppStore store, String id) {
  final r = store.assets?.sd.royals[id];
  if (r == null) return id;
  return '声望 +${r.prestige} · ${_abilityIconLabel(r.ability)}';
}

void _doBuy(BuildContext context, AppStore store, Map<String, Object?> me,
    SdCardDef c, String from) {
  final tokens = _m(me['tokens']);
  final bonuses = _bonuses(store, me);
  final payment = <String, int>{};
  var goldNeed = 0;
  for (final e in c.cost.entries) {
    final disc = e.key.isDiscountable ? (bonuses[e.key.name] ?? 0) : 0;
    final need = (e.value - disc).clamp(0, e.value);
    final have = _i(tokens[e.key.name]);
    final paid = need < have ? need : have;
    if (paid > 0) payment[e.key.name] = paid;
    goldNeed += need - paid;
  }
  final hosts = _ls(me['cards']).where((id) {
    final hc = store.assets?.sd.cards[id];
    return hc != null && !hc.isJoker && hc.bonus != null;
  }).toList();
  final check = SdActionRules.checkPurchase(
    def: c,
    tokens: _tokenMap(tokens),
    bonuses: _tokenMap(bonuses),
    hasBonusHost: hosts.isNotEmpty,
  );
  if (!check.allowed) {
    store.toast(check.needsJokerHost ? '没有带折扣的卡，不能购买百搭' : '筹码不足，无法购买');
    return;
  }
  if (goldNeed > 0) payment['gold'] = goldNeed;
  if (c.isJoker) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: PosterCard(
          padding: const EdgeInsets.all(16),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('选择百搭叠放卡',
                    style: PosterText.cardTitle.copyWith(fontSize: 18)),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(children: [
                      for (final h in hosts)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: PosterButton(
                            label: store.assets?.sd.cards[h]?.nameZh ?? h,
                            height: 44,
                            fontSize: 14,
                            background: Poster.cream,
                            foreground: Poster.ink,
                            onTap: () {
                              Navigator.pop(ctx);
                              store.act('buy', {
                                'card_id': c.id,
                                'from': from,
                                'payment': payment,
                                'joker_host': h
                              });
                            },
                          ),
                        ),
                    ]),
                  ),
                ),
              ]),
        ),
      ),
    );
  } else {
    store.act('buy', {'card_id': c.id, 'from': from, 'payment': payment});
  }
}

class _SdTokensPage extends StatelessWidget {
  const _SdTokensPage({
    required this.market,
    required this.selPos,
    required this.enabled,
    required this.onToggle,
    this.privilegeMode = false,
    this.privSelected = const {},
    this.onPrivAdd,
    this.onPrivRemove,
    this.gainPickColor,
    this.onGainPick,
  });
  final Map<String, Object?> market;
  final Set<int> selPos;
  final bool enabled;
  final void Function(int) onToggle;
  final bool privilegeMode;
  final Map<String, int> privSelected;
  final void Function(String color)? onPrivAdd;
  final void Function(String color)? onPrivRemove;
  final String? gainPickColor;
  final void Function(int)? onGainPick;

  @override
  Widget build(BuildContext context) {
    final board = _l(market['board']);
    final filled = board.where((e) => e != null).length;
    return LayoutBuilder(builder: (context, cons) {
      const pad = 10.0, gap = 5.0;
      final maxWidth = cons.maxWidth - pad * 2;
      final maxHeight = cons.maxHeight - 22 - 4 - 20 - 8 - 40 - 6;
      final side = [maxWidth, maxHeight].reduce((a, b) => a < b ? a : b);
      final cell = ((side - gap * 4) / 5).clamp(34.0, 58.0).toDouble();
      return SingleChildScrollView(
        key: const ValueKey('sd-tokens-page'),
        physics: const ClampingScrollPhysics(),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Text('公共筹码 5×5',
                style: TextStyle(
                    fontFamily: PosterText.titleFamily,
                    fontSize: 16,
                    height: 1,
                    color: Poster.ink)),
            const Spacer(),
            Text('盘面 $filled / 共 25 枚',
                style: PosterText.caption.copyWith(
                    fontSize: 10,
                    letterSpacing: 0,
                    fontWeight: FontWeight.w800,
                    height: 1)),
          ]),
          const SizedBox(height: 4),
          PosterCard(
            key: const ValueKey('sd-token-board-card'),
            color: Poster.cream,
            padding: const EdgeInsets.all(pad),
            child: Column(children: [
              Center(
                child: _TokenBoard(
                  market: market,
                  selPos: selPos,
                  enabled: enabled,
                  privilegeMode: privilegeMode,
                  privSelected: privSelected,
                  onPrivTap: onPrivAdd,
                  gainPickColor: gainPickColor,
                  onGainPick: onGainPick,
                  onTap: onToggle,
                  cell: cell,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                gainPickColor != null
                    ? '能力拿取：点棋盘上一枚${_gemName(gainPickColor!)}位置（该能力只拿 1 颗）'
                    : privilegeMode
                        ? '特权拿取：点棋盘或下方图标增加，图标右下 − 减少；每张特权卷拿 1 颗非黄金筹码'
                        : '拿 1–3 颗连续直线（横 / 竖 / 斜，可混色）\n空格或黄金打断；3 同色或 2 珍珠 → 对手 +1 特权',
                key: const ValueKey('sd-token-rules'),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: PosterText.caption
                    .copyWith(fontSize: 9.5, letterSpacing: 0.1, height: 1.35),
              ),
            ]),
          ),
        ]),
      );
    });
  }
}

class _TokenBoard extends StatelessWidget {
  const _TokenBoard({
    required this.market,
    required this.selPos,
    required this.enabled,
    required this.onTap,
    required this.cell,
    this.privilegeMode = false,
    this.privSelected = const {},
    this.onPrivTap,
    this.gainPickColor,
    this.onGainPick,
  });
  final Map<String, Object?> market;
  final Set<int> selPos;
  final bool enabled;
  final void Function(int) onTap;
  final double cell;
  final bool privilegeMode;
  final Map<String, int> privSelected;
  final void Function(String color)? onPrivTap;
  final String? gainPickColor;
  final void Function(int)? onGainPick;

  @override
  Widget build(BuildContext context) {
    final board = _l(market['board']);
    final order = <int, int>{};
    var n = 0;
    for (final i in selPos) {
      order[i] = ++n;
    }
    const gap = 5.0;
    final side = cell * 5 + gap * 4;
    return SizedBox(
      width: side,
      height: side,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 5,
          mainAxisSpacing: gap,
          crossAxisSpacing: gap,
        ),
        itemCount: 25,
        itemBuilder: (_, i) {
          final color = i < board.length && board[i] is String
              ? board[i] as String
              : null;
          final gainPick = gainPickColor != null;
          final selectable = color != null &&
              color != 'gold' &&
              (!gainPick || color == gainPickColor);
          final privSel =
              privilegeMode && color != null && (privSelected[color] ?? 0) > 0;
          final sel = privilegeMode
              ? privSel
              : (gainPick ? color == gainPickColor : order.containsKey(i));
          final gem = color == null ? null : _gemColor(color);
          return GestureDetector(
            key: ValueKey('sd-token-$i'),
            behavior: HitTestBehavior.opaque,
            onTap: enabled && selectable
                ? () {
                    if (privilegeMode) {
                      onPrivTap?.call(color);
                    } else if (gainPick) {
                      onGainPick?.call(i);
                    } else {
                      onTap(i);
                    }
                  }
                : null,
            child: Opacity(
              opacity: enabled ? 1 : 0.7,
              child: Container(
                decoration: BoxDecoration(
                  color: gem == null
                      ? Poster.paper
                      : Color.alphaBlend(
                          gem.withValues(alpha: 0.26), Poster.cream),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: sel
                        ? Poster.accent
                        : Poster.ink.withValues(alpha: selectable ? 0.9 : 0.35),
                    width: sel ? 2.5 : 1.4,
                  ),
                ),
                child: Stack(children: [
                  if (color != null)
                    Center(
                      child: Opacity(
                        opacity: selectable || color == 'gold' ? 1 : 0.45,
                        child: GemSprite(color: color, size: cell * 0.62),
                      ),
                    ),
                  if (sel)
                    Positioned(
                      left: 2,
                      top: 2,
                      child: Container(
                        width: 15,
                        height: 15,
                        decoration: BoxDecoration(
                          color: Poster.accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: Poster.cream, width: 1),
                        ),
                        child: Center(
                          child: privilegeMode || gainPick
                              ? const Icon(Icons.check,
                                  size: 10, color: Poster.cream)
                              : Text(
                                  '${order[i]}',
                                  style: PosterText.data.copyWith(
                                      fontSize: 9,
                                      height: 1,
                                      color: Poster.cream,
                                      letterSpacing: 0),
                                ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SdNormalTray extends StatelessWidget {
  const _SdNormalTray({
    required this.page,
    required this.myTurn,
    required this.canAct,
    required this.selectedColors,
    required this.takeAllowed,
    required this.takeReason,
    required this.onClear,
    required this.onTake,
  });
  final _SdPage page;
  final bool myTurn;
  final bool canAct;
  final List<String> selectedColors;
  final bool takeAllowed;
  final String takeReason;
  final VoidCallback onClear;
  final VoidCallback onTake;

  @override
  Widget build(BuildContext context) {
    Widget holder(Widget child) => PosterCard(
          color: Poster.cream,
          padding: const EdgeInsets.all(10),
          radius: 12,
          shadow: false,
          child: child,
        );
    final hintStyle = PosterText.caption.copyWith(
        fontSize: 10,
        letterSpacing: 0,
        height: 1.25,
        fontWeight: FontWeight.w700);
    if (!myTurn) {
      return holder(Row(children: [
        const Icon(Icons.hourglass_top_rounded, size: 16, color: Poster.cap),
        const SizedBox(width: 6),
        Expanded(
            child: Text('等待对手行动…',
                style: hintStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis)),
      ]));
    }
    if (page == _SdPage.market) {
      return holder(Row(children: [
        const Icon(Icons.touch_app_outlined, size: 16, color: Poster.cap),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            canAct ? '点市场卡购买/预留，或切页拿筹码' : '等待当前步骤完成…',
            style: hintStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ]));
    }
    if (!canAct) {
      return holder(Row(children: [
        const Icon(Icons.hourglass_top_rounded, size: 16, color: Poster.cap),
        const SizedBox(width: 6),
        Expanded(
            child: Text('等待当前步骤完成…',
                style: hintStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis)),
      ]));
    }
    return holder(Row(children: [
      Expanded(
        child: selectedColors.isEmpty
            ? Text('点选公共筹码盘，最多 3 颗',
                style: hintStyle, maxLines: 1, overflow: TextOverflow.ellipsis)
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text('已选 ${selectedColors.length} 颗',
                        style: hintStyle.copyWith(
                            fontSize: 11, fontWeight: FontWeight.w900)),
                    const SizedBox(width: 5),
                    for (final c in selectedColors.take(3))
                      Padding(
                        padding: const EdgeInsets.only(right: 2),
                        child: GemSprite(color: c, size: 15),
                      ),
                  ]),
                  if (!takeAllowed)
                    Text(
                      takeReason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: hintStyle.copyWith(
                          fontSize: 9.5, color: Poster.accent),
                    ),
                ],
              ),
      ),
      if (selectedColors.isNotEmpty) ...[
        PosterMiniButton(label: '清空', onTap: onClear),
        const SizedBox(width: 6),
      ],
      SizedBox(
        width: 106,
        child: PosterButton(
          label: '拿取 ${selectedColors.length} 颗',
          background: Poster.yellow,
          foreground: Poster.ink,
          height: 44,
          fontSize: 14,
          enabled: selectedColors.isNotEmpty && takeAllowed,
          onTap: selectedColors.isEmpty || !takeAllowed ? null : onTake,
        ),
      ),
    ]));
  }
}

class _PrivilegeStep extends StatelessWidget {
  const _PrivilegeStep({
    required this.priv,
    required this.available,
    required this.selected,
    required this.onAdd,
    required this.onRemove,
    required this.onConfirm,
    required this.onSkip,
  });
  final int priv;
  final Map<String, int> available;
  final Map<String, int> selected;
  final ValueChanged<String> onAdd;
  final ValueChanged<String> onRemove;
  final VoidCallback onConfirm;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final total = selected.values.fold<int>(0, (a, b) => a + b);
    return PosterCard(
      color: Poster.blue.withValues(alpha: 0.12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const PosterIcon(
              icon: Icons.receipt_long_outlined,
              name: 'status_scroll',
              size: 18,
              color: Poster.ink),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              priv > 0
                  ? '特权卷：$priv（可多次选择同一颜色；每张拿 1 颗非黄金筹码）'
                  : '特权卷：0（没有可用特权，请跳过）',
              style: PosterText.body.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final col in [...gemColors, TokenColor.pearl])
            _PrivilegeGemButton(
              color: col.name,
              count: selected[col.name] ?? 0,
              available: available[col.name] ?? 0,
              enabled: priv > 0 && (available[col.name] ?? 0) > 0,
              onTap: () => onAdd(col.name),
              onRemove: (selected[col.name] ?? 0) > 0
                  ? () => onRemove(col.name)
                  : null,
            ),
        ]),
        if (priv > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              total == 0
                  ? '点棋盘或下方图标增加（同色可多次，最多 $priv 张）；图标右下 − 可减少。'
                  : '已选 $total/$priv 张特权卷；图标右下 − 可减少同色数量。',
              style: PosterText.caption.copyWith(
                fontSize: 10,
                letterSpacing: 0,
                height: 1.3,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: PosterButton(
              label: total == 0 ? '拿取筹码' : '拿取 $total 颗',
              background: Poster.yellow,
              foreground: Poster.ink,
              height: 46,
              fontSize: 15,
              enabled: priv > 0 && total > 0,
              onTap: priv > 0 && total > 0 ? onConfirm : null,
            ),
          ),
          const SizedBox(width: 10),
          PosterMiniButton(label: '跳过', onTap: onSkip),
        ]),
      ]),
    );
  }
}

class _PrivilegeGemButton extends StatelessWidget {
  const _PrivilegeGemButton({
    required this.color,
    required this.count,
    required this.available,
    required this.enabled,
    required this.onTap,
    required this.onRemove,
  });
  final String color;
  final int count;
  final int available;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: count > 0,
      label: '选择${_gemName(color)}，已选 $count 颗，盘面 $available 枚',
      child: SizedBox(
        width: 50,
        height: 54,
        child: Stack(children: [
          Positioned(
            left: 0,
            top: 0,
            child: Tooltip(
              message: _gemName(color),
              child: GestureDetector(
                key: ValueKey('sd-priv-$color'),
                behavior: HitTestBehavior.opaque,
                onTap: enabled ? onTap : null,
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: count > 0 ? Poster.yellow : Poster.cream,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: Poster.ink, width: count > 0 ? 2.6 : 1.6),
                    boxShadow: enabled
                        ? const [
                            BoxShadow(
                                color: Poster.ink,
                                offset: Offset(1.5, 2),
                                blurRadius: 0)
                          ]
                        : null,
                  ),
                  child: Center(
                    child: Opacity(
                      opacity: enabled || count > 0 ? 1 : 0.32,
                      child: GemSprite(color: color, size: 28),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (count > 0)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                key: ValueKey('sd-priv-count-$color'),
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: Poster.ink,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: Poster.cream, width: 1),
                ),
                child: Text(
                  '$count',
                  textAlign: TextAlign.center,
                  style: PosterText.data.copyWith(
                      fontSize: 10,
                      height: 1,
                      letterSpacing: 0,
                      color: Poster.cream),
                ),
              ),
            ),
          if (onRemove != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: GestureDetector(
                key: ValueKey('sd-priv-minus-$color'),
                behavior: HitTestBehavior.opaque,
                onTap: onRemove,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: Poster.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Poster.ink, width: 1.4),
                  ),
                  child:
                      const Icon(Icons.remove, size: 12, color: Poster.cream),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _RefillStep extends StatelessWidget {
  const _RefillStep(
      {required this.store,
      required this.bagRemaining,
      required this.canRefill});
  final AppStore store;
  final int bagRemaining;
  final bool canRefill;
  @override
  Widget build(BuildContext context) => PosterCard(
        color: Poster.blue.withValues(alpha: 0.10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(
              child: PosterButton(
                label: bagRemaining > 0 ? '补充市场（余 $bagRemaining）' : '补充市场（袋空）',
                background: Poster.yellow,
                foreground: Poster.ink,
                height: 46,
                fontSize: 15,
                enabled: canRefill,
                onTap: canRefill ? () => store.act('refill') : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PosterButton(
                label: '跳过',
                background: Poster.cream,
                foreground: Poster.ink,
                height: 46,
                fontSize: 15,
                onTap: () => store.act('skip_refill'),
              ),
            ),
          ]),
          if (!canRefill)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '布袋已空，无法补盘；请直接跳过。',
                style: PosterText.caption.copyWith(
                  fontSize: 10,
                  letterSpacing: 0,
                  color: Poster.accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ]),
      );
}

class _PendingPanel extends StatelessWidget {
  const _PendingPanel(
      {required this.store,
      required this.pending,
      required this.me,
      required this.opp,
      required this.v,
      required this.discard,
      required this.onDiscardChange});
  final AppStore store;
  final Map<String, Object?> pending, me, opp, v;
  final Map<String, int> discard;
  final VoidCallback onDiscardChange;
  @override
  Widget build(BuildContext context) {
    final type = pending['type'] as String? ?? '';
    switch (type) {
      case 'gain_token_pick':
        final color = '${_m(pending['data'])['color'] ?? ''}';
        final board = _l(_m(v['market'])['board']);
        final positions = <int>[
          for (var i = 0; i < board.length; i++)
            if (board[i] == color) i,
        ];
        final myTurn = _i(v['turn_seat']) == store.mySeat;
        final colorName = _gemName(color);
        return PosterCard(
          color: Poster.blue.withValues(alpha: 0.12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('能力：拿取 1 枚$colorName',
                style: PosterText.cardTitle.copyWith(fontSize: 16)),
            const SizedBox(height: 6),
            Text(
              myTurn
                  ? '请在棋盘上点选一枚$colorName位置，或点下方按钮（该能力只拿 1 颗）。'
                  : '等待对手选择要拿取的$colorName位置…',
              style: PosterText.caption.copyWith(
                  fontSize: 11,
                  letterSpacing: 0,
                  height: 1.35,
                  fontWeight: FontWeight.w800),
            ),
            if (myTurn && positions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final i in positions)
                  PosterMiniButton(
                    key: ValueKey('sd-gain-pick-$i'),
                    label: '第${i ~/ 5 + 1}行 第${i % 5 + 1}列',
                    onTap: () => store.act('gain_token_pick', {'pos': i}),
                  ),
              ]),
            ],
          ]),
        );
      case 'steal_pick':
        final oppTokens = _m(opp['tokens']);
        final cols = TokenColor.values
            .where((c) => c != TokenColor.gold && _i(oppTokens[c.name]) > 0)
            .toList();
        return PosterCard(
          color: Poster.accent.withValues(alpha: 0.10),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('偷取对手 1 颗筹码',
                style: PosterText.cardTitle.copyWith(fontSize: 16)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in cols)
                PosterMiniButton(
                  label: _gemName(c.name),
                  onTap: () => store.act('steal_pick', {'color': c.name}),
                ),
            ]),
          ]),
        );
      case 'royal_pick':
        final avail = _ls(v['royal_available']);
        return PosterCard(
          color: Poster.yellow.withValues(alpha: 0.25),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('选择皇室卡', style: PosterText.cardTitle.copyWith(fontSize: 16)),
            const SizedBox(height: 10),
            for (final id in avail)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  SdCardArt(cardId: id, level: 0, width: 40, height: 56),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PosterButton(
                      label: _royalPickLabel(store, id),
                      height: 44,
                      fontSize: 14,
                      background: Poster.cream,
                      foreground: Poster.ink,
                      onTap: () => store.act('royal_pick', {'royal_id': id}),
                    ),
                  ),
                ]),
              ),
          ]),
        );
      case 'discard':
        final tokens = _m(me['tokens']);
        final total =
            TokenColor.values.fold<int>(0, (a, c) => a + _i(tokens[c.name]));
        final excess = total - (store.assets?.sd.config.handLimit ?? 10);
        final chosen = discard.values.fold<int>(0, (a, b) => a + b);
        return PosterCard(
          color: Poster.yellow.withValues(alpha: 0.20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('弃筹码至 10 颗（需弃 $excess，已选 $chosen）',
                style: PosterText.body.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            for (final c in TokenColor.values)
              if (_i(tokens[c.name]) > 0)
                Row(children: [
                  Expanded(
                    child: Text('${_gemName(c.name)}（有 ${_i(tokens[c.name])}）',
                        style: PosterText.body.copyWith(fontSize: 13)),
                  ),
                  IconButton(
                    icon: const PosterIcon(
                        icon: Icons.remove_circle_outline, color: Poster.ink),
                    onPressed: () {
                      final cur = discard[c.name] ?? 0;
                      if (cur > 0) discard[c.name] = cur - 1;
                      onDiscardChange();
                    },
                  ),
                  SizedBox(
                    width: 22,
                    child: Text('${discard[c.name] ?? 0}',
                        textAlign: TextAlign.center,
                        style: PosterText.data.copyWith(letterSpacing: 0)),
                  ),
                  IconButton(
                    icon: const PosterIcon(
                        icon: Icons.add_circle_outline, color: Poster.ink),
                    onPressed: () {
                      final cur = discard[c.name] ?? 0;
                      if (cur < _i(tokens[c.name])) discard[c.name] = cur + 1;
                      onDiscardChange();
                    },
                  ),
                ]),
            const SizedBox(height: 8),
            PosterButton(
              label: '确认弃牌',
              background: Poster.yellow,
              foreground: Poster.ink,
              enabled: chosen == excess,
              onTap: chosen == excess
                  ? () {
                      store.act('discard', {
                        'tokens': {
                          for (final e in discard.entries)
                            if (e.value > 0) e.key: e.value
                        }
                      });
                      discard.clear();
                    }
                  : null,
            ),
          ]),
        );
      default:
        return PosterCard(
            child: EmptyHint('待决：$type', icon: Icons.help_outline));
    }
  }
}

// ================= P10 结算 =================
class SdResultPage extends StatelessWidget {
  const SdResultPage({super.key});
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final result = store.gameOverResult ?? {};
    final win = result['win'] as String? ?? '';
    final winnerSeat = _i(result['winner_seat']);
    final winZh = switch (win) {
      'prestige_total' => '总声望 ≥ 20',
      'crowns' => '王冠 ≥ 10',
      'mono_color_prestige' => '单色声望 ≥ 10',
      _ => win,
    };
    String nick(int seat) {
      for (final p in store.players) {
        if (_i(p['seat']) == seat) return p['nickname'] as String? ?? '?';
      }
      return '座位$seat';
    }

    final state = _m(result['state']);
    final boards = _l(state['boards']).map(_m).toList();
    return GameScaffold(
      title: '终局 · 璀璨宝石对决',
      backgroundAsset: 'result',
      body: ListView(padding: _listPad(context), children: [
        PosterCard(
          color: Poster.yellow.withValues(alpha: 0.35),
          child: Column(children: [
            const ArtSlot(
              assetId: 'icons/chip_gold',
              size: 52,
              label: '冠军奖杯',
              icon: Icons.emoji_events_outlined,
            ),
            const SizedBox(height: 8),
            Text(nick(winnerSeat),
                textAlign: TextAlign.center,
                style: PosterText.cardTitle.copyWith(fontSize: 24)),
            const SizedBox(height: 2),
            Text('获胜！',
                style: PosterText.body.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            PosterPill(text: winZh, dotColor: Poster.red),
          ]),
        ),
        const SizedBox(height: 16),
        const PosterSection(
            label: '终局统计', en: 'FINAL', icon: Icons.leaderboard_outlined),
        const SizedBox(height: 10),
        for (var s = 0; s < boards.length; s++)
          Builder(builder: (_) {
            final st = _stats(store, boards[s]);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PosterCard(
                color: s == winnerSeat
                    ? Poster.yellow.withValues(alpha: 0.25)
                    : Poster.paper,
                child: Row(children: [
                  Expanded(
                      child: Text(nick(s),
                          style: PosterText.cardTitle.copyWith(fontSize: 16))),
                  Text('声望 ${st.$1}',
                      style: PosterText.caption
                          .copyWith(fontSize: 12, letterSpacing: 0)),
                  const SizedBox(width: 6),
                  Text('王冠 ${st.$2}',
                      style: PosterText.caption
                          .copyWith(fontSize: 12, letterSpacing: 0)),
                  const SizedBox(width: 6),
                  Text('卡 ${_ls(boards[s]['cards']).length}',
                      style: PosterText.caption
                          .copyWith(fontSize: 12, letterSpacing: 0)),
                ]),
              ),
            );
          }),
        const SizedBox(height: 10),
        if (store.isHost) ...[
          PosterButton(
            label: '再来一局',
            icon: Icons.replay_rounded,
            background: Poster.yellow,
            foreground: Poster.ink,
            onTap: () => store.rematch(),
          ),
          const SizedBox(height: 10),
          PosterButton(
            label: '回大厅',
            icon: Icons.home_outlined,
            background: Poster.cream,
            foreground: Poster.ink,
            height: 44,
            fontSize: 15,
            onTap: () => store.backToLobby(),
          ),
        ] else
          const PosterCard(
              child: EmptyHint('等待房主操作…', icon: Icons.hourglass_top)),
        const SizedBox(height: 20),
      ]),
    );
  }
}
