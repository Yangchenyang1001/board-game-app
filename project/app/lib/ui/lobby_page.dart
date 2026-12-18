/// P3 大厅：房间信息、玩家列表、准备、开局、离开。
library;

import 'package:flutter/material.dart';

import '../config.dart';
import '../state/app_store.dart';
import '../state/match_history.dart';
import '../theme/poster_theme.dart';
import 'character_avatar.dart';
import 'game_shell.dart';
import 'poster_icons.dart';
import 'poster_ui.dart';
import 'profile_options.dart';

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
    final resumeRecord = store.lobbyResumeRecord;
    final resumeMore = store.lobbyResumeMoreCount;
    final bottomPad = 24 + MediaQuery.of(context).padding.bottom;

    return GameScaffold(
      title: '房间大厅',
      backgroundAsset: 'lobby',
      showBack: true,
      onBack: () => store.leaveRoom(),
      body: ListView(
        padding: EdgeInsets.only(top: 12, bottom: bottomPad),
        children: [
          // 房间票据卡
          PosterCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        lobby['room_name'] as String? ?? '房间',
                        style: PosterText.cardTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: PosterDecoration.tag(color: Poster.yellow),
                      child: Text(
                        gameId == 'magical_athlete' ? 'MA' : 'SD',
                        style: PosterText.data.copyWith(letterSpacing: 0),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(gameId == 'magical_athlete' ? 'MAGICAL ATHLETE' : 'SPLENDOR DUEL',
                    style: PosterText.cardEn),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    PosterPill(text: gameName, dotColor: Poster.blue),
                    PosterPill(text: '端口 ${lobby['ws_port'] ?? AppConfig.wsBasePort}', dotColor: Poster.accent),
                    PosterPill(text: '${players.length}/$maxP 人', dotColor: Poster.red),
                  ],
                ),
                if (isHost) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: PosterToggleChip(
                            label: '胡闹运动会',
                            selected: gameId == 'magical_athlete',
                            onTap: () => store.setGame('magical_athlete'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: PosterToggleChip(
                            label: '璀璨宝石对决',
                            selected: gameId == 'splendor_duel',
                            onTap: () => store.setGame('splendor_duel'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          PosterSection(
            label: '玩家',
            en: 'PLAYERS',
            icon: Icons.people_outline,
            count: '${players.length}/$maxP',
          ),
          const SizedBox(height: 10),
          for (final p in players)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _PlayerCard(
                nick: p['nickname'] as String? ?? '?',
                isHost: p['is_host'] == true,
                ready: p['ready'] == true,
                online: (p['conn'] as String?) != 'offline',
                avatarId: (p['avatar_id'] as String?) ?? kProfileDefaultAvatar,
                colorId: (p['color_id'] as String?) ?? kProfileDefaultColor,
              ),
            ),
          const SizedBox(height: 8),
          if (resumeRecord != null) ...[
            _LobbyResumeCard(
              record: resumeRecord,
              isHost: isHost,
              moreCount: resumeMore,
              onContinue: () => store.resumeFromRecord(resumeRecord),
            ),
            const SizedBox(height: 14),
          ],
          const PosterSection(label: '我的信息', en: 'ME', icon: Icons.person_outline),
          const SizedBox(height: 10),
          PosterCard(
            child: Column(
              children: [
                _NickEditor(store: store),
                const SizedBox(height: 12),
                PosterButton(
                  label: myReady ? '取消准备' : '准备',
                  icon: myReady ? Icons.cancel_outlined : Icons.check_circle_outline,
                  background: myReady ? Poster.cream : Poster.ink,
                  foreground: myReady ? Poster.ink : Poster.cream,
                  onTap: () => store.ready(!myReady),
                ),
              ],
            ),
          ),
          if (isHost) ...[
            const SizedBox(height: 18),
            const PosterSection(label: '房主操作', en: 'HOST', icon: Icons.settings_suggest_outlined),
            const SizedBox(height: 10),
            PosterCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PosterButton(
                    label: '开始游戏',
                    icon: Icons.play_arrow_rounded,
                    background: Poster.yellow,
                    foreground: Poster.ink,
                    enabled: disabledReason == null,
                    onTap: disabledReason == null ? () => store.startGame() : null,
                  ),
                  if (disabledReason != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Align(
                        alignment: Alignment.center,
                        child: PosterPill(
                          text: disabledReason,
                          dotColor: Poster.red,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  PosterButton(
                    label: '解散房间',
                    icon: Icons.delete_outline,
                    background: Poster.cream,
                    foreground: Poster.ink,
                    height: 44,
                    fontSize: 15,
                    onTap: () => store.dissolveRoom(),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          PosterButton(
            label: '离开房间',
            icon: Icons.logout_rounded,
            background: Poster.cream,
            foreground: Poster.ink,
            height: 44,
            fontSize: 15,
            onTap: () => store.leaveRoom(),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

/// 大厅“上局未完成”卡：房主黑卡+黄按钮“继续对局”，客机只读等待。
class _LobbyResumeCard extends StatelessWidget {
  const _LobbyResumeCard({
    required this.record,
    required this.isHost,
    required this.onContinue,
    this.moreCount = 0,
  });

  final MatchRecord record;
  final bool isHost;
  final int moreCount;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final gameName = record.gameId == 'magical_athlete' ? '胡闹运动会' : '璀璨宝石对决';
    final players = record.players.map((p) => p.name).join(' · ');
    final fg = isHost ? Poster.cream : Poster.ink;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isHost ? Poster.ink : Poster.paper,
        borderRadius: BorderRadius.circular(Poster.radiusPanel),
        border: Border.all(color: Poster.ink, width: Poster.border),
        boxShadow: isHost
            ? const [BoxShadow(color: Poster.yellow, offset: Offset(4, 5))]
            : Poster.shadowHard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: PosterDecoration.tag(color: Poster.yellow),
                child: Text('上局未完成', style: PosterText.data.copyWith(color: Poster.ink, letterSpacing: 0)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  gameName,
                  style: PosterText.cardTitle.copyWith(fontSize: 17, color: fg),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            record.progressLabel,
            style: PosterText.body.copyWith(color: fg, fontWeight: FontWeight.w800),
          ),
          if (players.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              players,
              style: PosterText.caption.copyWith(
                color: isHost ? Poster.cream.withValues(alpha: 0.75) : Poster.cap,
                letterSpacing: 0.1,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (moreCount > 0) ...[
            const SizedBox(height: 6),
            Text(
              '还有 $moreCount 条可继续',
              style: PosterText.caption.copyWith(
                color: isHost ? Poster.yellow : Poster.cap,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (isHost)
            PosterButton(
              label: '继续对局',
              icon: Icons.play_arrow_rounded,
              background: Poster.yellow,
              foreground: Poster.ink,
              height: 44,
              fontSize: 15,
              onTap: onContinue,
            )
          else
            Container(
              height: 44,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Poster.cream,
                borderRadius: BorderRadius.circular(Poster.radiusMini),
                border: Border.all(color: Poster.ink, width: 1.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PosterIcon(icon: Icons.hourglass_top_rounded, size: 16, color: Poster.cap),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '等待房主继续上局',
                      style: PosterText.body.copyWith(color: Poster.cap, fontWeight: FontWeight.w800),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({
    required this.nick,
    required this.isHost,
    required this.ready,
    required this.online,
    this.avatarId = kProfileDefaultAvatar,
    this.colorId = kProfileDefaultColor,
  });
  final String nick;
  final bool isHost;
  final bool ready;
  final bool online;
  final String avatarId;
  final String colorId;

  @override
  Widget build(BuildContext context) {
    final status = !online
        ? '离线'
        : ready
            ? '已准备'
            : '在线';
    final dotColor = !online
        ? Poster.cap
        : ready
            ? Poster.blue
            : Poster.accent;
    return Opacity(
      opacity: online ? 1 : 0.55,
      child: PosterCard(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: profileColor(colorId),
                    shape: BoxShape.circle,
                    border: Border.all(color: Poster.ink, width: 2.4),
                  ),
                  child: CharacterAvatar(id: avatarId, size: 42),
                ),
                if (isHost)
                  const Positioned(
                    right: -6,
                    bottom: -6,
                    child: ArtSlot(
                      assetId: 'ui/role_host',
                      size: 22,
                      label: '房主',
                      icon: Icons.star_rounded,
                    ),
                  ),
                if (!isHost && ready)
                  const Positioned(
                    right: -6,
                    bottom: -6,
                    child: ArtSlot(
                      assetId: 'ui/role_ready',
                      size: 22,
                      label: '已准备',
                      icon: Icons.check_rounded,
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nick,
                    style: PosterText.body.copyWith(fontSize: 15, fontWeight: FontWeight.w900),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isHost ? '$status · 房主' : status,
                        style: PosterText.caption,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (isHost) const PosterPill(text: '房主', dotColor: Poster.yellow),
          ],
        ),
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
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: PosterInput(
              controller: _ctrl,
              label: '昵称',
              maxLength: AppConfig.nicknameMaxChars,
            ),
          ),
          const SizedBox(width: 8),
          PosterButton(
            label: '保存',
            height: AppConfig.nicknameMaxChars > 0 ? 44 : 44,
            expand: false,
            fontSize: 13,
            background: Poster.yellow,
            foreground: Poster.ink,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            onTap: () => widget.store.setNick(_ctrl.text),
          ),
        ],
      );
}
