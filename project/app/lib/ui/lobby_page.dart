/// P3 大厅：房间信息、玩家列表、准备、开局、离开。
library;

import 'package:flutter/material.dart';

import '../config.dart';
import '../state/app_store.dart';
import '../theme/cuphead_theme.dart';
import 'game_shell.dart';
import 'widgets.dart';

class LobbyPage extends StatelessWidget {
  const LobbyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final lobby = store.lobby ?? {};
    final players = store.players;
    final me = store.me ?? {};
    final myReady = me['ready'] == true;
    final isHost = store.isHost;
    final gameId = store.gameId;
    final gameName = gameId == 'magical_athlete' ? '胡闹运动会' : '璀璨宝石对决';
    final minP = (lobby['min_players'] as num?)?.toInt() ?? 2;
    final maxP = (lobby['max_players'] as num?)?.toInt() ?? 6;
    final allReady = players.isNotEmpty && players.every((p) => p['ready'] == true);
    final countOk = players.length >= minP && players.length <= maxP;
    String? disabledReason;
    if (!countOk) {
      disabledReason = gameId == 'splendor_duel'
          ? '需要恰好 2 名玩家'
          : '需要 $minP–$maxP 名玩家';
    } else if (!allReady) {
      disabledReason = '尚有玩家未准备';
    }

    return GameScaffold(
      title: '房间大厅',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InkPanel(
            color: Cup.mustard.withValues(alpha: 0.3),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(lobby['room_name'] as String? ?? '房间', style: CupText.title),
              const SizedBox(height: 6),
              Row(children: [
                StatusPill(gameName, color: Cup.sky),
                const SizedBox(width: 8),
                StatusPill('端口 ${lobby['ws_port'] ?? AppConfig.wsBasePort}', color: Cup.teal),
                const SizedBox(width: 8),
                StatusPill('${players.length}/$maxP', color: Cup.cherry),
              ]),
              if (isHost) ...[
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: CartoonButton(
                      label: '胡闹运动会',
                      small: true,
                      color: gameId == 'magical_athlete' ? Cup.cherry : Cup.cream,
                      onPressed: () => store.setGame('magical_athlete'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: CartoonButton(
                      label: '璀璨宝石对决',
                      small: true,
                      color: gameId == 'splendor_duel' ? Cup.cherry : Cup.cream,
                      onPressed: () => store.setGame('splendor_duel'),
                    ),
                  ),
                ]),
              ],
            ]),
          ),
          const SizedBox(height: 16),
          const SectionTitle('玩家', icon: Icons.people),
          const SizedBox(height: 8),
          for (final p in players)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PlayerBadge(
                nick: p['nickname'] as String? ?? '?',
                isHost: p['is_host'] == true,
                ready: p['ready'] == true,
                online: (p['conn'] as String?) != 'offline',
              ),
            ),
          const SizedBox(height: 16),
          const SectionTitle('我的信息', icon: Icons.person),
          const SizedBox(height: 8),
          InkPanel(
            child: Column(children: [
              _NickEditor(store: store),
              const SizedBox(height: 12),
              CartoonButton(
                label: myReady ? '取消准备' : '准备',
                icon: myReady ? Icons.cancel : Icons.check_circle,
                color: myReady ? Cup.cream : Cup.teal,
                expand: true,
                onPressed: () => store.ready(!myReady),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          if (isHost)
            Column(children: [
              CartoonButton(
                label: '开始游戏',
                icon: Icons.play_arrow,
                color: disabledReason == null ? Cup.cherry : Cup.cream,
                expand: true,
                onPressed: disabledReason == null ? () => store.startGame() : null,
              ),
              if (disabledReason != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(disabledReason, style: CupText.tiny.copyWith(color: Cup.cherry)),
                ),
              const SizedBox(height: 8),
              CartoonButton(
                label: '解散房间',
                icon: Icons.delete,
                color: Cup.cream,
                small: true,
                expand: true,
                onPressed: () => store.dissolveRoom(),
              ),
            ]),
          const SizedBox(height: 8),
          CartoonButton(
            label: '离开房间',
            icon: Icons.logout,
            color: Cup.cream,
            small: true,
            expand: true,
            onPressed: () => store.leaveRoom(),
          ),
        ],
      ),
    );
  }
}

class _NickEditor extends StatefulWidget {
  const _NickEditor({required this.store});
  final AppStore store;
  @override
  State<_NickEditor> createState() => _NickEditorState();
}

class _NickEditorState extends State<_NickEditor> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.store.nick);
  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: TextField(
            controller: _ctrl,
            maxLength: AppConfig.nicknameMaxChars,
            decoration: const InputDecoration(labelText: '昵称', counterText: ''),
          ),
        ),
        const SizedBox(width: 8),
        CartoonButton(
          label: '保存',
          small: true,
          color: Cup.teal,
          onPressed: () => widget.store.setNick(_ctrl.text),
        ),
      ]);
}
