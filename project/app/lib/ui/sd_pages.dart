/// P9–P10 璀璨宝石对决：对局 / 结算。
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:rules_core/rules_core.dart';

import '../sfx/sfx.dart';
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

const _tokenGap = 5.0;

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
  Map<String, Object?>? _autoSkippedView;
  final _boardAnchor = GlobalKey();
  final _inventoryAnchors = {
    for (final c in TokenColor.values) c.name: GlobalKey()
  };
  final _flightLayer = GlobalKey();

  List<_GemFlight> _awaitingFlight = const [];
  List<_GemFlight> _activeFlight = const [];
  Map<String, Object?>? _submittedView;
  int? _submittedError;
  List<String>? _owned;
  String? _receipt;

  void _togglePosition(AppStore store, int pos, {bool sliding = false}) {
    if (_selPos.contains(pos)) {
      if (sliding) return;
      final cut = _selPos.skipWhile((i) => i != pos).toList();
      setState(() => _selPos.removeAll(cut));
      store.sfx.play(SfxKind.tap);
      return;
    }
    final market = _m(store.view?['market']);
    final check = SdTokenRules.validateTake(
      board: _tokenBoard(_l(market['board'])),
      positions: [..._selPos, pos],
    );
    if (!check.allowed) {
      if (!sliding) store.toast(check.reason ?? '请沿连续直线选择筹码');
      return;
    }
    setState(() => _selPos.add(pos));
    store.sfx.play(SfxKind.card);
  }

  // 先记录棋子中心，收到房主更新的盘面后才播放收入动画。
  void _prepareFlight(List<Object?> board) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    final from = _boardAnchor.currentContext?.findRenderObject() as RenderBox?;
    final layer = _flightLayer.currentContext?.findRenderObject() as RenderBox?;
    if (from == null || layer == null) return;
    final stride = (from.size.width + _tokenGap) / 5;
    _awaitingFlight = [
      for (final i in _selPos)
        if (_inventoryAnchors[board[i]]?.currentContext?.findRenderObject()
            case final RenderBox target)
          _GemFlight(
            position: i,
            color: board[i] as String,
            start: from.localToGlobal(
              Offset((i % 5 + .5) * stride - _tokenGap / 2,
                  (i ~/ 5 + .5) * stride - _tokenGap / 2),
              ancestor: layer,
            ),
            end: target.localToGlobal(target.size.center(Offset.zero),
                ancestor: layer),
          ),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = StoreScope.of(context);
    final view = store.view;
    if (view == null) return;
    final v = view;
    if (_submittedView != null) {
      final rejected = store.errorTick != _submittedError;
      if (rejected || !identical(view, _submittedView)) {
        final nextBoard = _l(_m(v['market'])['board']);
        if (!rejected &&
            _awaitingFlight.isNotEmpty &&
            _awaitingFlight.every((piece) =>
                piece.position < nextBoard.length &&
                nextBoard[piece.position] == null)) {
          _activeFlight = _awaitingFlight;
          _selPos.clear();
          _page = _SdPage.market;
        }
        _awaitingFlight = const [];
        _submittedView = null;
      }
    }

    final boards = _l(v['boards']);
    if (boards.length <= store.mySeat) return;
    final market = _m(v['market']);
    final me = _m(boards[store.mySeat]);
    final owned = _ls(me['cards']);
    final oldOwned = _owned;
    _owned = owned;
    if (oldOwned != null && owned.length == oldOwned.length + 1) {
      final gained = owned.where((id) => !oldOwned.contains(id)).firstOrNull;
      final card = store.assets?.sd.cards[gained];
      if (card != null) {
        _receipt = card.prestige == 0 ? '购入成功' : '购入成功  +${card.prestige} 声望';
      }
    }
    final canUsePrivilege = _i(me['privileges']) > 0 &&
        _l(market['board']).any((c) => c != null && c != 'gold');
    final key = '${v['turn_seat']}|${v['turn_step']}|${v['pending']}';
    if (_turnKey != key) {
      _selPos.clear();
      _privPicked.clear();
      _discard.clear();
      final step = v['turn_step'] as String? ?? '';
      final pendingType = _m(v['pending'])['type'];
      if (v['turn_seat'] == store.mySeat) {
        if (pendingType == 'gain_token_pick' ||
            (step == 'optional_privilege' && canUsePrivilege)) {
          _page = _SdPage.tokens;
        } else if (step == 'mandatory') {
          _page = store.assets != null &&
                  _affordableCardIds(store, market, me).isEmpty
              ? _SdPage.tokens
              : _SdPage.market;
        }
      }
    }
    _turnKey = key;
    if (identical(_autoSkippedView, view) ||
        store.roomState != 'playing' ||
        v['turn_seat'] != store.mySeat ||
        _m(v['pending']).isNotEmpty) {
      return;
    }
    final action = switch (v['turn_step']) {
      'optional_privilege' when !canUsePrivilege => 'skip_privilege',
      'optional_refill' when !_canRefillMarket(market) => 'skip_refill',
      _ => null,
    };
    if (action == null) return;
    _autoSkippedView = view;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (store.roomState == 'playing' && identical(store.view, view)) {
        store.act(action);
      } else if (identical(_autoSkippedView, view)) {
        _autoSkippedView = null;
      }
    });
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
    if (identical(_submittedView, v)) return;
    if (_selPos.any((i) => i >= board.length || board[i] is! String)) return;
    _prepareFlight(board);
    _submittedView = v;
    _submittedError = store.errorTick;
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
    final takeAllowed =
        canAct && takeCheck.allowed && !identical(_submittedView, v);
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
                        canRefill: _canRefillMarket(market),
                      )
                    : _SdNormalTray(
                        page: _page,
                        myTurn: myTurn,
                        canAct: canAct,
                        selectedColors: selectedColors,
                        held: _tokenMap(_m(me['tokens']))
                            .values
                            .fold(0, (a, b) => a + b),
                        limit: defs?.config.handLimit ?? 10,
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
        return Stack(key: _flightLayer, children: [
          Column(children: [
            _PlayerSummaryPair(
              inventoryAnchors: _inventoryAnchors,
              store: store,
              me: me,
              opp: opp,
              myTurn: myTurn,
              extraTurn: v['extra_turn_active'] == true,
            ),
            const SizedBox(height: 6),
            _SdTabs(
              page: _page,
              onSelect: (p) {
                if (p == _page) return;
                store.sfx.play(SfxKind.tap);
                setState(() => _page = p);
              },
              reserved: _ReservedCardsButton(
                store: store,
                myBoard: me,
                opponentCount: _ls(opp['reserved']).length,
                onOpenReserved: (id) =>
                    _showCard(context, store, id, 'reserved', 0, 0, canAct),
              ),
            ),
            const SizedBox(height: 4),
            Row(children: [
              Flexible(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _PrivilegePool(
                      total: defs?.config.privileges ?? 3,
                      available: market['privilege_pool'] as int? ??
                          (defs?.config.privileges ?? 3) -
                              priv -
                              _i(opp['privileges']),
                      mine: priv,
                      opponent: _i(opp['privileges']),
                    ),
                  ),
                ),
              ),
              if (_page == _SdPage.market &&
                  _l(market['deck_remaining']).isNotEmpty) ...[
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Semantics(
                      label: '各级牌堆余量',
                      child: Text(_l(market['deck_remaining']).join(' / '),
                          style:
                              PosterText.caption.copyWith(color: Poster.cream)),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _SdUtilityButton(
                  label: '牌堆预留',
                  icon: Icons.layers_outlined,
                  onTap: () =>
                      _showDeckReserve(context, store, market, me, canAct),
                ),
              ] else if (_page == _SdPage.tokens)
                Text('盘面 ${board.where((token) => token != null).length}/25',
                    style: PosterText.caption.copyWith(color: Poster.cream)),
            ]),
            const SizedBox(height: 5),
            Expanded(
              child: _page == _SdPage.market
                  ? _SdMarketPage(
                      store: store,
                      market: market,
                      myBoard: me,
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
                      enabled: (canAct && !identical(_submittedView, v)) ||
                          canPrivPick ||
                          canGainPick,
                      privilegeMode: canPrivPick,
                      privSelected: _privPicked,
                      onPrivAdd: (c) =>
                          _togglePrivate(store, c, priv, privAvailable),
                      onPrivRemove: _removePrivate,
                      gainPickColor: gainColor,
                      onGainPick: gainColor == null
                          ? null
                          : (i) => _gainPick(store, gainColor, i),
                      boardAnchor: _boardAnchor,
                      onToggle: (i) => _togglePosition(store, i),
                      onSlide: canAct &&
                              !identical(_submittedView, v) &&
                              cons.maxHeight > 540
                          ? (i) => _togglePosition(store, i, sliding: true)
                          : null,
                    ),
            ),
            const SizedBox(height: 10),
            dockWidget,
            SizedBox(height: safeBottom),
          ]),
          if (_receipt case final String receipt)
            Positioned(
              left: 0,
              right: 0,
              top: cons.maxHeight * .4,
              child: IgnorePointer(
                child: Center(
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(receipt),
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 1000),
                    onEnd: () => setState(() => _receipt = null),
                    child: PosterCard(
                      color: Poster.yellow,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 10),
                      child: Text(receipt, style: PosterText.cardTitle),
                    ),
                    builder: (context, t, child) => Opacity(
                      opacity: ((1 - t) * 5).clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: MediaQuery.disableAnimationsOf(context)
                            ? 1
                            : 1.4 -
                                .4 *
                                    Curves.easeOutBack
                                        .transform((t * 5).clamp(0.0, 1.0)),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (_activeFlight.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                  child: _GemFlights(
                key: ObjectKey(_activeFlight),
                gems: _activeFlight,
                onEnd: () => setState(() => _activeFlight = const []),
              )),
            ),
        ]);
      }),
    );
  }
}

bool _canRefillMarket(Map<String, Object?> market) =>
    market['can_refill'] == true && _i(market['bag_remaining']) > 0;

class _PrivilegePool extends StatelessWidget {
  const _PrivilegePool({
    required this.total,
    required this.available,
    required this.mine,
    required this.opponent,
  });

  final int total, available, mine, opponent;

  @override
  Widget build(BuildContext context) {
    final count = available.clamp(0, total);
    return Tooltip(
      message: '场上特权 $count/$total，我方 $mine 张，对手 $opponent 张',
      triggerMode: TooltipTriggerMode.tap,
      child: SizedBox(
        height: 36,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('特权', style: PosterText.caption.copyWith(color: Poster.cream)),
          const SizedBox(width: 5),
          for (var i = 0; i < total; i++)
            Container(
              key: ValueKey('sd-privilege-slot-$i'),
              width: 32,
              height: 22,
              margin: const EdgeInsets.only(right: 3),
              decoration: BoxDecoration(
                color: i < count ? Poster.yellow : Poster.cream,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: Poster.ink, width: 1.5),
              ),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const PosterIcon(
                  name: 'status_scroll',
                  size: 12,
                  color: Poster.ink,
                ),
                Text(
                    i < count
                        ? '池'
                        : i < count + mine
                            ? '我'
                            : '对',
                    style: PosterText.caption
                        .copyWith(fontSize: 10, letterSpacing: 0)),
              ]),
            ),
        ]),
      ),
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
    required this.inventoryAnchors,
  });

  final AppStore store;
  final Map<String, Object?> me;
  final Map<String, Object?> opp;
  final bool myTurn;
  final bool extraTurn;
  final Map<String, GlobalKey> inventoryAnchors;

  @override
  Widget build(BuildContext context) {
    final myCards = _ls(me['cards']);
    return PosterCard(
      padding: const EdgeInsets.all(1.5),
      color: Poster.cream,
      radius: 11,
      shadow: false,
      child: Column(children: [
        _score('我', me, myTurn),
        Padding(
          key: const ValueKey('sd-player-me'),
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
          child: Column(children: [
            _SdGemLine(
              anchors: inventoryAnchors,
              label: '筹码',
              amounts: _tokenMap(_m(me['tokens'])),
              showZero: true,
              iconSize: 15,
            ),
            Row(children: [
              Expanded(
                child: _SdGemLine(
                  label: '折扣',
                  amounts: _tokenMap(_bonuses(store, me)),
                  showZero: true,
                  discounts: true,
                  iconSize: 14,
                ),
              ),
              _SdUtilityButton(
                key: const ValueKey('sd-owned-cards'),
                label: '已购牌 ${myCards.length}',
                icon: Icons.style_outlined,
                dark: true,
                onTap: () => _showOwnedCards(context, store, myCards),
              ),
            ]),
          ]),
        ),
        const Divider(height: 1, color: Poster.ink, thickness: 1.5),
        _score('对手', opp, !myTurn),
        Padding(
          key: const ValueKey('sd-player-opp'),
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 7),
          child: Row(children: [
            Expanded(
              flex: 7,
              child: _SdGemLine(amounts: _tokenMap(_m(opp['tokens']))),
            ),
            Container(height: 14, width: 1, color: Poster.cap),
            const SizedBox(width: 5),
            Expanded(
              flex: 6,
              child: _SdGemLine(
                label: '折扣',
                amounts: _tokenMap(_bonuses(store, opp)),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _score(String title, Map<String, Object?> board, bool active) {
    final (prestige, crowns, _) = _stats(store, board);
    final cfg = store.assets?.sd.config;
    final status = active && extraTurn
        ? (myTurn ? '你的回合 · 额外' : '对手回合 · 额外')
        : active
            ? (myTurn ? '我的回合' : '对手回合')
            : title;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: active ? Poster.yellow : Poster.cream,
        borderRadius: BorderRadius.circular(6),
        border: active ? const Border(bottom: BorderSide(width: 1.5)) : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (active) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                          color: Poster.ink,
                          borderRadius: BorderRadius.circular(5)),
                      child: Text(title,
                          style: PosterText.sectionTag
                              .copyWith(fontSize: 12, color: Poster.yellow)),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(status,
                      style: PosterText.sectionTag.copyWith(fontSize: 14)),
                ]),
              ),
            ),
          ),
          Flexible(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const PosterIcon(
                    icon: Icons.star_rounded,
                    name: 'status_prestige',
                    size: 15,
                    color: Poster.ink),
                const SizedBox(width: 3),
                Text('声望 $prestige/${cfg?.winPrestige ?? 20}',
                    style: PosterText.caption
                        .copyWith(fontSize: 12, fontWeight: FontWeight.w900)),
                const SizedBox(width: 12),
                const PosterIcon(
                    icon: Icons.workspace_premium,
                    name: 'status_crown',
                    size: 15,
                    color: Poster.ink),
                const SizedBox(width: 3),
                Text('王冠 $crowns/${cfg?.winCrowns ?? 10}',
                    style: PosterText.caption
                        .copyWith(fontSize: 12, fontWeight: FontWeight.w900)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _SdGemLine extends StatelessWidget {
  const _SdGemLine({
    this.anchors,
    required this.amounts,
    this.label,
    this.showZero = false,
    this.discounts = false,
    this.iconSize = 11,
  });

  final Map<TokenColor, int> amounts;
  final Map<String, GlobalKey>? anchors;
  final String? label;
  final bool showZero, discounts;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = TokenColor.values.where((c) =>
        (!discounts || c.isDiscountable) &&
        (showZero || (amounts[c] ?? 0) > 0));
    return Row(children: [
      if (label != null) ...[
        Text(label!, style: PosterText.caption),
        const SizedBox(width: 4),
      ],
      Expanded(
        child: colors.isEmpty
            ? const Text('—', style: PosterText.caption)
            : FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (final color in colors)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Semantics(
                        key: anchors?[color.name],
                        label:
                            '${_gemName(color.name)} ${amounts[color] ?? 0} 枚',
                        excludeSemantics: true,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          GemSprite(color: color.name, size: iconSize),
                          Text('${amounts[color] ?? 0}',
                              style: PosterText.caption),
                        ]),
                      ),
                    ),
                ]),
              ),
      ),
    ]);
  }
}

void _showOwnedCards(
  BuildContext context,
  AppStore store,
  List<String> ids,
) {
  final defs = store.assets?.sd.cards;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Poster.paper,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.7),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            const Text('我的已购牌', style: PosterText.cardTitle),
            const SizedBox(height: 8),
            if (ids.isEmpty)
              const Text('还没有已购牌', style: PosterText.body)
            else
              Wrap(spacing: 8, runSpacing: 12, children: [
                for (final id in ids)
                  if (defs?[id] case final SdCardDef card)
                    SizedBox(
                      width: 86,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        _CardTile(
                          key: ValueKey('sd-owned-card-$id'),
                          store: store,
                          cardId: id,
                          affordable: null,
                          width: 76,
                          height: 106,
                        ),
                        Text(card.nameZh,
                            textAlign: TextAlign.center,
                            style: PosterText.caption),
                      ]),
                    ),
              ]),
          ],
        ),
      ),
    ),
  );
}

class _SdTabs extends StatelessWidget {
  const _SdTabs(
      {required this.page, required this.reserved, required this.onSelect});
  final _SdPage page;
  final Widget reserved;
  final ValueChanged<_SdPage> onSelect;

  @override
  Widget build(BuildContext context) {
    return PosterCard(
      color: Poster.cream,
      padding: const EdgeInsets.all(3),
      radius: 10,
      shadow: false,
      child: Row(children: [
        Expanded(
          child: _SdTab(
            key: const ValueKey('sd-tab-market'),
            label: '市场',
            gem: 'blue',
            selected: page == _SdPage.market,
            onTap: () => onSelect(_SdPage.market),
          ),
        ),
        Expanded(
          child: _SdTab(
            key: const ValueKey('sd-tab-tokens'),
            label: '公共筹码',
            gem: 'red',
            selected: page == _SdPage.tokens,
            onTap: () => onSelect(_SdPage.tokens),
          ),
        ),
        Container(height: 21, width: 1.5, color: Poster.ink),
        reserved,
      ]),
    );
  }
}

class _SdTab extends StatelessWidget {
  const _SdTab(
      {super.key,
      required this.label,
      required this.gem,
      required this.selected,
      required this.onTap});
  final String label, gem;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 140),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? Poster.yellow : Poster.cream,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: Poster.ink,
                width: selected ? 2 : 0,
                style: selected ? BorderStyle.solid : BorderStyle.none),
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
              GemSprite(color: gem, size: 17),
              const SizedBox(width: 5),
              Text(label,
                  style: const TextStyle(
                      fontFamily: PosterText.titleFamily,
                      fontSize: 13.5,
                      height: 1,
                      color: Poster.ink))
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
    required this.enabled,
    required this.showDefs,
    required this.lastLog,
    required this.onOpenCard,
    required this.onOpenLog,
  });
  final AppStore store;
  final Map<String, Object?> market;
  final Map<String, Object?> myBoard;
  final bool enabled;
  final bool showDefs;
  final String lastLog;
  final void Function(String cardId, String from, int level, int index)
      onOpenCard;
  final VoidCallback onOpenLog;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: LayoutBuilder(builder: (context, constraints) {
        return SingleChildScrollView(
          key: const ValueKey('sd-market-page'),
          physics: const ClampingScrollPhysics(),
          child: _MarketPyramid(
            store: store,
            market: market,
            myBoard: myBoard,
            enabled: enabled,
            onOpen: onOpenCard,
            availableHeight: constraints.maxHeight,
          ),
        );
      })),
      const SizedBox(height: 6),
      _LogStrip(lastLog: lastLog, onTap: onOpenLog),
      if (!showDefs)
        const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Center(child: EmptyHint('数据未加载'))),
    ]);
  }
}

class _MarketPyramid extends StatelessWidget {
  const _MarketPyramid(
      {required this.store,
      required this.market,
      required this.myBoard,
      required this.enabled,
      required this.onOpen,
      required this.availableHeight});
  final double availableHeight;
  final AppStore store;
  final Map<String, Object?> market;
  final Map<String, Object?> myBoard;
  final bool enabled;
  final void Function(String cardId, String from, int level, int index) onOpen;

  @override
  Widget build(BuildContext context) {
    final rows = _l(market['rows']).map(_l).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    final affordableCards = _affordableCardIds(store, market, myBoard);
    var maxCols = 0;
    for (final r in rows) {
      if (r.length > maxCols) maxCols = r.length;
    }
    return LayoutBuilder(builder: (context, constraints) {
      final gap = (constraints.maxWidth / 70).clamp(3.0, 7.0);
      final w = ((constraints.maxWidth - gap * (maxCols - 1)) / maxCols)
          .clamp(38.0, 92.0);
      final room = availableHeight / rows.length;
      final h = (room - 10).clamp(w * 1.4, w * 1.86);
      final spacing = (room - h).clamp(4.0, 23.0);
      return Column(children: [
        for (var lv = 0; lv < rows.length; lv++)
          Padding(
            padding:
                EdgeInsets.only(bottom: lv == rows.length - 1 ? 0 : spacing),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var idx = 0; idx < rows[lv].length; idx++) ...[
                if (idx > 0) SizedBox(width: gap),
                rows[lv][idx] == null
                    ? _emptySlot(w, h)
                    : _CardTile(
                        key: ValueKey('sd-market-card-${rows[lv][idx]}'),
                        store: store,
                        cardId: '${rows[lv][idx]}',
                        affordable: affordableCards.contains(rows[lv][idx]),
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

class _SdUtilityButton extends StatelessWidget {
  const _SdUtilityButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.dark = false,
    this.inline = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool dark, inline;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Poster.cream : Poster.ink;
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            height: dark ? 32 : 36,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: dark ? Poster.ink : Poster.cream,
              borderRadius: BorderRadius.circular(inline ? 6 : 9),
              border: inline ? null : Border.all(color: Poster.ink, width: 1.5),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 14, color: dark ? Poster.yellow : fg),
              const SizedBox(width: 4),
              Text(label,
                  style: PosterText.caption.copyWith(
                      color: fg, fontSize: 11, fontWeight: FontWeight.w900)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _ReservedCardsButton extends StatelessWidget {
  const _ReservedCardsButton(
      {required this.store,
      required this.myBoard,
      required this.opponentCount,
      required this.onOpenReserved});
  final AppStore store;
  final Map<String, Object?> myBoard;
  final int opponentCount;
  final ValueChanged<String> onOpenReserved;

  @override
  Widget build(BuildContext context) {
    final cfg = store.assets?.sd.config;
    final cards = store.assets?.sd.cards;
    final hasJokerHost = _eligibleJokerHosts(store, myBoard).isNotEmpty;
    final limit = cfg?.reserveLimit ?? 3;
    final myReserved = _ls(myBoard['reserved']);
    return _SdUtilityButton(
      inline: true,
      label: '预留 ${myReserved.length}/$limit',
      icon: Icons.bookmark_border_rounded,
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: Poster.paper,
        builder: (sheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: const Text('我的预留', style: PosterText.cardTitle),
                subtitle: Text('对手预留 $opponentCount/$limit'),
              ),
              if (myReserved.isEmpty) const ListTile(title: Text('还没有预留牌')),
              for (final id in myReserved)
                if (cards?[id] case final SdCardDef card)
                  ListTile(
                    key: ValueKey('sd-reserved-$id'),
                    title: Text(card.nameZh, style: PosterText.body),
                    subtitle: Text(
                      _purchaseCheck(store, myBoard, card, hasJokerHost).allowed
                          ? '可支付'
                          : '支付条件未满足',
                      style: PosterText.caption,
                    ),
                    leading: SdCardArt(
                      cardId: id,
                      level: card.level,
                      width: 30,
                      height: 42,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.pop(sheet);
                      onOpenReserved(id);
                    },
                  ),
            ],
          ),
        ),
      ),
    );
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
        height: 28,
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
    required this.affordable,
    this.onTap,
    this.compact = false,
    this.width,
    this.height,
  });
  final AppStore store;
  final String cardId;
  final bool? affordable;
  final bool compact;
  final double? width, height;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = store.assets?.sd.cards[cardId];
    if (c == null) return SizedBox(width: width ?? 72, height: height ?? 101);
    final w = width ?? (compact ? 60.0 : 72.0);
    final h = height ?? (compact ? 84.0 : 101.0);
    return Semantics(
        button: onTap != null,
        label: [
          c.nameZh,
          if (affordable != null) affordable == true ? '可购买' : '暂时无法购买'
        ].join('，'),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: w,
            height: h,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Poster.cream,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: switch (affordable) {
                  true => Colors.white,
                  false => Poster.accent,
                  null => Poster.ink,
                },
                width: affordable == null ? 2 : 3,
              ),
              boxShadow: compact
                  ? null
                  : const [
                      BoxShadow(
                          color: Poster.ink,
                          offset: Offset(2, 2),
                          blurRadius: 0),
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
                      horizontal: compact ? 2.5 : 3.5,
                      vertical: compact ? 2 : 2.5),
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
                          padding: EdgeInsets.symmetric(
                              horizontal: compact ? 1.5 : 2.5),
                          decoration: BoxDecoration(
                            color: Color.alphaBlend(
                                _gemColor(e.key.name).withValues(alpha: 0.28),
                                Poster.cream),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Poster.ink, width: 0.5),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            GemSprite(
                                color: e.key.name, size: compact ? 9 : 10),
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
        ));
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

void _showDeckReserve(
  BuildContext context,
  AppStore store,
  Map<String, Object?> market,
  Map<String, Object?> me,
  bool canAct,
) {
  final decks = _l(market['deck_remaining']);
  final block = SdActionRules.checkReserve(
    reservedCount: _ls(me['reserved']).length,
    goldOnBoard: _l(market['board']).contains('gold'),
    limit: store.assets?.sd.config.reserveLimit ?? 3,
  );
  final hint = !canAct
      ? '当前不能预留'
      : switch (block) {
          SdReserveBlock.limit => '预留区已满',
          SdReserveBlock.noGold => '盘面没有黄金',
          SdReserveBlock.none => '拿取 1 枚黄金，预留该牌堆的顶牌。',
        };
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Poster.paper,
    builder: (sheet) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          const Text('牌堆预留', style: PosterText.cardTitle),
          Text(hint, style: PosterText.body),
          for (var i = 0; i < decks.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: PosterButton(
                label: '预留 ${i + 1} 级顶牌 · 剩余 ${_i(decks[i])} 张',
                enabled:
                    canAct && block == SdReserveBlock.none && _i(decks[i]) > 0,
                onTap: () {
                  Navigator.pop(sheet);
                  store.act('reserve', {'source': 'deck', 'level': i + 1});
                },
              ),
            ),
        ],
      ),
    ),
  );
}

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
  final buyCheck =
      _purchaseCheck(store, me, c, _eligibleJokerHosts(store, me).isNotEmpty);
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
  store.sfx.play(SfxKind.card);
  bool submitted = false;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      bool claim() {
        if (submitted || ModalRoute.of(ctx)?.isCurrent != true) return false;
        if (ModalRoute.of(ctx)?.animation?.status == AnimationStatus.forward) {
          return false;
        }
        submitted = true;
        Navigator.pop(ctx);
        if (!identical(store.view, v)) {
          store.toast('局面已更新，请重新选牌');
          return false;
        }
        return true;
      }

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
                                '购入后折扣：${_gemName(c.bonus!.name)}×${c.bonusCount}',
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
                        const Text('按我的折扣结算', style: PosterText.cardTitle),
                        const SizedBox(height: 4),
                        const Text('原价 − 折扣 = 折后费用', style: PosterText.caption),
                        for (final e in c.cost.entries)
                          if (e.value > 0)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(children: [
                                GemSprite(color: e.key.name, size: 18),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${_gemName(e.key.name)} ${e.value} − ${e.value - buyCheck.discountedCost[e.key]!} = ${buyCheck.discountedCost[e.key]}'
                                    ' · 持有 ${_i(tokens[e.key.name])}'
                                    '${buyCheck.gemShortfall.containsKey(e.key) ? ' · 缺 ${buyCheck.gemShortfall[e.key]}' : ''}',
                                    style: PosterText.body,
                                  ),
                                ),
                              ]),
                            ),
                        Text(
                          '黄金补差 ${buyCheck.goldNeeded} 枚 · 持有 ${buyCheck.goldAvailable} 枚',
                          style: PosterText.body,
                        ),
                        if (c.ability != SdAbility.none) ...[
                          const SizedBox(height: 6),
                          Text('能力：${_abilityIconLabel(c.ability)}',
                              style: PosterText.body),
                        ],
                      ],
                    ),
                  ),
                ),
                if (buyCheck.allowed) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Poster.yellow,
                      border: Border.all(color: Poster.ink, width: 1.5),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '实付 ${[
                              for (final e in buyCheck.tokenPayment.entries)
                                '${_gemName(e.key.name)} ×${e.value}',
                              if (buyCheck.goldNeeded > 0)
                                '黄金 ×${buyCheck.goldNeeded}',
                              if (buyCheck.tokenPayment.isEmpty &&
                                  buyCheck.goldNeeded == 0)
                                '0 枚筹码',
                            ].join(' · ')}',
                            style: PosterText.body.copyWith(
                                fontWeight: FontWeight.w900, fontSize: 13),
                          ),
                          if (buyCheck.goldNeeded > 0)
                            Text(
                                '黄金代付  ${[
                                  for (final e in buyCheck.gemShortfall.entries)
                                    '${_gemName(e.key.name)} ×${e.value}'
                                ].join(' · ')}',
                                style: PosterText.caption),
                        ]),
                  ),
                ],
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
                      background: Poster.yellow,
                      foreground: Poster.ink,
                      height: 50,
                      enabled: buyBlock == null,
                      onTap: buyBlock == null
                          ? () {
                              if (!claim()) return;
                              _doBuy(context, store, me, c, from);
                            }
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PosterButton(
                      label: '预留',
                      background: Poster.cream,
                      foreground: Poster.ink,
                      height: 50,
                      enabled: reserveBlockText == null,
                      onTap: reserveBlockText == null
                          ? () {
                              if (!claim()) return;
                              store.act('reserve', {
                                'source': 'row',
                                'level': level,
                                'index': index,
                              });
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

List<String> _eligibleJokerHosts(AppStore store, Map<String, Object?> board) {
  return _ls(board['cards']).where((id) {
    final hc = store.assets?.sd.cards[id];
    return hc != null && !hc.isJoker && hc.bonus != null;
  }).toList();
}

SdPurchaseCheck _purchaseCheck(AppStore store, Map<String, Object?> board,
    SdCardDef card, bool hasBonusHost) {
  return SdActionRules.checkPurchase(
    def: card,
    tokens: _tokenMap(_m(board['tokens'])),
    bonuses: _tokenMap(_bonuses(store, board)),
    hasBonusHost: hasBonusHost,
  );
}

Set<String> _affordableCardIds(
    AppStore store, Map<String, Object?> market, Map<String, Object?> board) {
  final cards = store.assets?.sd.cards;
  if (cards == null) return {};
  final tokens = _tokenMap(_m(board['tokens']));
  final bonuses = _tokenMap(_bonuses(store, board));
  final hasBonusHost = _eligibleJokerHosts(store, board).isNotEmpty;
  final ids = {
    for (final row in _l(market['rows'])) ..._l(row).whereType<String>(),
    ..._ls(board['reserved']),
  };
  return {
    for (final id in ids)
      if (cards[id] case final SdCardDef card)
        if (SdActionRules.checkPurchase(
          def: card,
          tokens: tokens,
          bonuses: bonuses,
          hasBonusHost: hasBonusHost,
        ).allowed)
          id,
  };
}

void _doBuy(BuildContext context, AppStore store, Map<String, Object?> me,
    SdCardDef c, String from) {
  final hosts = _eligibleJokerHosts(store, me);
  final check = _purchaseCheck(store, me, c, hosts.isNotEmpty);
  if (!check.allowed) {
    store.toast(check.needsJokerHost ? '没有带折扣的卡，不能购买百搭' : '筹码不足，无法购买');
    return;
  }
  final payment = {
    for (final e in check.tokenPayment.entries) e.key.name: e.value,
    if (check.goldNeeded > 0) 'gold': check.goldNeeded,
  };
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

class _GemFlight {
  const _GemFlight(
      {required this.color,
      required this.position,
      required this.start,
      required this.end});
  final String color;
  final int position;
  final Offset start, end;
}

class _GemFlights extends StatelessWidget {
  const _GemFlights({super.key, required this.gems, required this.onEnd});
  final List<_GemFlight> gems;
  final VoidCallback onEnd;
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 440),
      onEnd: onEnd,
      builder: (context, t, _) => Stack(children: [
        for (final (index, gem) in gems.indexed)
          _piece(gem, ((t * 440 - index * 60) / 320).clamp(0.0, 1.0)),
      ]),
    );
  }

  Widget _piece(_GemFlight gem, double t) {
    final progress = Curves.easeInOutCubic.transform(t);
    final center = Offset.lerp(gem.start, gem.end, progress)!;
    final size = 29 - progress * 13;
    return Positioned(
      left: center.dx - size / 2,
      top: center.dy - size / 2,
      child: GemSprite(color: gem.color, size: size),
    );
  }
}

class _SdTokensPage extends StatelessWidget {
  const _SdTokensPage({
    required this.market,
    required this.selPos,
    required this.enabled,
    required this.onToggle,
    required this.boardAnchor,
    required this.onSlide,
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
  final GlobalKey boardAnchor;
  final ValueChanged<int>? onSlide;
  final bool privilegeMode;
  final Map<String, int> privSelected;
  final void Function(String color)? onPrivAdd;
  final void Function(String color)? onPrivRemove;
  final String? gainPickColor;
  final void Function(int)? onGainPick;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, cons) {
      const pad = 10.0, gap = _tokenGap;
      final maxWidth = cons.maxWidth - pad * 2;
      final maxHeight = cons.maxHeight - 20 - 8 - 40 - 6;
      final side = [maxWidth, maxHeight].reduce((a, b) => a < b ? a : b);
      final cell = ((side - gap * 4) / 5).clamp(34.0, 58.0).toDouble();
      return SingleChildScrollView(
        key: const ValueKey('sd-tokens-page'),
        physics: const ClampingScrollPhysics(),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PosterCard(
            key: const ValueKey('sd-token-board-card'),
            color: const Color(0xFF142667),
            padding: const EdgeInsets.all(pad),
            child: Column(children: [
              Center(
                child: _TokenBoard(
                  key: boardAnchor,
                  onSlide: onSlide,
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
                        ? '每张特权拿 1 颗非黄金筹码'
                        : '沿横、竖或斜线拿 1–3 颗',
                key: const ValueKey('sd-token-rules'),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: PosterText.caption.copyWith(
                    color: Poster.cream,
                    fontSize: 10.5,
                    letterSpacing: 0.1,
                    height: 1.35),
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
    super.key,
    required this.onSlide,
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
  final ValueChanged<int>? onSlide;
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
    const gap = _tokenGap;
    final side = cell * 5 + gap * 4;
    int? last;
    void sample(Offset point) {
      final row = (point.dy / (cell + gap)).floor();
      final column = (point.dx / (cell + gap)).floor();
      if (row < 0 || row >= 5 || column < 0 || column >= 5) return;
      final pos = row * 5 + column;
      if (pos == last) return;
      last = pos;
      if (pos < board.length && board[pos] != null && board[pos] != 'gold') {
        onSlide?.call(pos);
      }
    }

    return GestureDetector(
      dragStartBehavior: DragStartBehavior.down,
      onPanStart:
          onSlide == null ? null : (details) => sample(details.localPosition),
      onPanUpdate:
          onSlide == null ? null : (details) => sample(details.localPosition),
      child: SizedBox(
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
              final privSel = privilegeMode &&
                  color != null &&
                  (privSelected[color] ?? 0) > 0;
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
                  child: AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 120),
                    padding: EdgeInsets.all(sel ? 2.5 : 1.5),
                    decoration: BoxDecoration(
                      color: sel
                          ? Poster.yellow
                          : gem == null
                              ? const Color(0xFF14285D)
                              : Poster.cream,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color:
                            gem == null ? const Color(0xFF617BC0) : Poster.ink,
                        width: sel ? 2.5 : 1.4,
                      ),
                    ),
                    child: Stack(children: [
                      if (color != null)
                        Center(
                          child: Opacity(
                            opacity: selectable || color == 'gold' ? 1 : 0.45,
                            child: AnimatedScale(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 145),
                              curve: Curves.easeOutBack,
                              scale: sel ? 1.13 : 1,
                              child: GemSprite(color: color, size: cell * 0.62),
                            ),
                          ),
                        ),
                      if (sel)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 15,
                            height: 15,
                            decoration: BoxDecoration(
                              color: Poster.yellow,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: Poster.ink, width: 1.25),
                            ),
                            child: Center(
                              child: privilegeMode || gainPick
                                  ? const Icon(Icons.check,
                                      size: 10, color: Poster.ink)
                                  : Text(
                                      '${order[i]}',
                                      style: PosterText.data.copyWith(
                                          fontSize: 9,
                                          height: 1,
                                          color: Poster.ink,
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
          )),
    );
  }
}

class _SdNormalTray extends StatelessWidget {
  const _SdNormalTray({
    required this.page,
    required this.myTurn,
    required this.canAct,
    required this.selectedColors,
    required this.held,
    required this.limit,
    required this.takeAllowed,
    required this.takeReason,
    required this.onClear,
    required this.onTake,
  });
  final _SdPage page;
  final bool myTurn;
  final bool canAct;
  final List<String> selectedColors;
  final int held, limit;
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
        fontSize: 11,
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
            canAct ? '白框可购买 · 红框暂不可买 · 点牌查看实付' : '等待当前步骤完成…',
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
    final count = selectedColors.length;
    final after = held + count;
    return PosterCard(
      color: Poster.ink,
      radius: 12,
      shadow: false,
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 11),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(count == 0 ? '连选 1 至 3 颗' : '已选 $count 颗',
                    style: PosterText.sectionTag
                        .copyWith(color: Poster.cream, fontSize: 14)),
                const SizedBox(width: 6),
                for (final color in selectedColors)
                  Padding(
                      padding: const EdgeInsets.only(right: 3),
                      child: GemSprite(color: color, size: 17)),
              ]),
            ),
          ),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                  !takeAllowed && count > 0
                      ? takeReason
                      : after > limit
                          ? '需弃 ${after - limit} 颗'
                          : count == 0
                              ? '持有 $held/$limit'
                              : '拿取后 $after/$limit',
                  style: PosterText.caption.copyWith(
                      color: Poster.yellow, fontWeight: FontWeight.w900)),
            ),
          ),
        ]),
        const SizedBox(height: 9),
        Row(children: [
          Expanded(
              child: PosterButton(
            label: '清空',
            background: Poster.cream,
            foreground: Poster.ink,
            height: 43,
            fontSize: 14,
            enabled: count > 0,
            onTap: count == 0 ? null : onClear,
          )),
          const SizedBox(width: 10),
          Expanded(
              flex: 2,
              child: PosterButton(
                label: '拿取 $count 颗',
                background: Poster.yellow,
                foreground: Poster.ink,
                height: 43,
                fontSize: 16,
                enabled: count > 0 && takeAllowed,
                onTap: count == 0 || !takeAllowed ? null : onTake,
              )),
        ]),
      ]),
    );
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
      color: const Color(0xFFE4EBFF),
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
          color: const Color(0xFFE4EBFF),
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
          color: const Color(0xFFFFE4D9),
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
          color: const Color(0xFFFFEFB0),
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
          color: const Color(0xFFFFEFB0),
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
