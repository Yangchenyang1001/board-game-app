/// P1 战绩：历史对局列表（全部/中断/已完成）、继续上局与只读结果详情。
library;

import 'package:flutter/material.dart';

import '../state/app_store.dart';
import '../state/match_history.dart';
import '../theme/poster_theme.dart';
import 'game_shell.dart';
import 'poster_icons.dart';
import 'poster_ui.dart';
import 'rules_page.dart';
import 'settings_page.dart';

enum _HistoryFilter { all, interrupted, completed }

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  _HistoryFilter _filter = _HistoryFilter.all;

  void _goTab(BuildContext context, PosterTab tab) {
    final nav = Navigator.of(context);
    switch (tab) {
      case PosterTab.home:
        nav.popUntil((r) => r.isFirst);
      case PosterTab.rules:
        if (nav.canPop()) {
          nav.pushReplacement(MaterialPageRoute(builder: (_) => const RulesPage()));
        } else {
          nav.push(MaterialPageRoute(builder: (_) => const RulesPage()));
        }
      case PosterTab.settings:
        if (nav.canPop()) {
          nav.pushReplacement(MaterialPageRoute(builder: (_) => const SettingsPage()));
        } else {
          nav.push(MaterialPageRoute(builder: (_) => const SettingsPage()));
        }
      case PosterTab.history:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final all = [...(store.history?.records ?? const <MatchRecord>[])]
      ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    final records = switch (_filter) {
      _HistoryFilter.all => all,
      _HistoryFilter.interrupted => all.where((r) => r.isInterrupted).toList(),
      _HistoryFilter.completed => all.where((r) => r.isCompleted).toList(),
    };
    final interrupted = all.where((r) => r.isInterrupted).length;
    final completed = all.length - interrupted;

    return PosterPageScaffold(
      title: '战绩',
      backgroundAsset: 'rules',
      showBack: store.inRoom && Navigator.of(context).canPop(),
      dockPanel: store.inRoom
          ? null
          : PosterDock(active: PosterTab.history, onSelect: (tab) => _goTab(context, tab)),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          PosterCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: PosterDecoration.tag(color: Poster.yellow),
                  child: const Center(child: PosterIcon(icon: Icons.history, size: 24, color: Poster.ink)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('对局档案', style: PosterText.cardTitle.copyWith(fontSize: 18)),
                      const SizedBox(height: 3),
                      Text(
                        '共 ${all.length} 场 · 中断 $interrupted · 已完成 $completed',
                        style: PosterText.caption.copyWith(letterSpacing: 0.2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PosterToggleChip(
                label: '全部 ${all.length}',
                selected: _filter == _HistoryFilter.all,
                onTap: () => setState(() => _filter = _HistoryFilter.all),
              ),
              PosterToggleChip(
                label: '中断 $interrupted',
                selected: _filter == _HistoryFilter.interrupted,
                onTap: () => setState(() => _filter = _HistoryFilter.interrupted),
              ),
              PosterToggleChip(
                label: '已完成 $completed',
                selected: _filter == _HistoryFilter.completed,
                onTap: () => setState(() => _filter = _HistoryFilter.completed),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (records.isEmpty)
            _EmptyHistory(filter: _filter)
          else
            for (final rec in records)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _HistoryCard(
                  key: ValueKey(rec.id),
                  record: rec,
                  onContinue: () {
                    // 恢复浮层在根路由（GameShell）上；先回到首页，避免被战绩路由盖住。
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    store.resumeFromRecord(rec);
                  },
                  onDelete: () => _confirmDelete(context, store, rec),
                  onDetail: () => _showDetail(context, rec),
                ),
              ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, AppStore store, MatchRecord rec) async {
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: Poster.ink.withValues(alpha: 0.55),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        child: PosterCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('删除中断对局？', style: PosterText.cardTitle),
              const SizedBox(height: 8),
              Text(
                '删除后无法再从这条记录继续上局；已完成记录不受影响。',
                style: PosterText.body,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: PosterButton(
                      label: '取消',
                      height: 44,
                      fontSize: 15,
                      background: Poster.cream,
                      foreground: Poster.ink,
                      onTap: () => Navigator.of(ctx).pop(false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PosterButton(
                      label: '删除',
                      height: 44,
                      fontSize: 15,
                      background: Poster.accent,
                      foreground: Poster.cream,
                      onTap: () => Navigator.of(ctx).pop(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true) {
      await store.history?.delete(rec.id);
    }
  }

  Future<void> _showDetail(BuildContext context, MatchRecord rec) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: PosterCard(
            padding: const EdgeInsets.all(18),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(gameNameOf(rec.gameId), style: PosterText.cardTitle),
                      ),
                      PosterPill(
                        text: rec.isInterrupted ? '中断' : '已完成',
                        dotColor: rec.isInterrupted ? Poster.red : Poster.blue,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${rec.progressLabel} · ${rec.isHost ? '本机为房主' : '本机为客机'}',
                    style: PosterText.body,
                  ),
                  if (rec.isCompleted && rec.winnerName != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${rec.winnerName} 获胜${rec.resultReason == null ? '' : ' · ${rec.resultReason}'}',
                      style: PosterText.body.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text('玩家', style: PosterText.label),
                  const SizedBox(height: 6),
                  for (final p in rec.players)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '${p.seat + 1}. ${p.name}${p.isHost ? '（房主）' : ''}',
                        style: PosterText.body,
                      ),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    '开始 ${fmtHistoryTime(rec.startedAtMs)}',
                    style: PosterText.caption.copyWith(letterSpacing: 0.2),
                  ),
                  if (rec.finishedAtMs != null)
                    Text(
                      '结束 ${fmtHistoryTime(rec.finishedAtMs!)}',
                      style: PosterText.caption.copyWith(letterSpacing: 0.2),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    '已完成对局只保留结果摘要，不保留完整对局数据。',
                    style: PosterText.caption.copyWith(letterSpacing: 0.2),
                  ),
                  const SizedBox(height: 16),
                  PosterButton(
                    label: '关闭',
                    height: 44,
                    fontSize: 15,
                    background: Poster.ink,
                    foreground: Poster.cream,
                    onTap: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.filter});
  final _HistoryFilter filter;

  @override
  Widget build(BuildContext context) {
    final text = switch (filter) {
      _HistoryFilter.all => '还没有对局记录',
      _HistoryFilter.interrupted => '没有中断的对局',
      _HistoryFilter.completed => '还没有已完成的对局',
    };
    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: PosterCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 28),
        child: Column(
          children: [
            const PosterIcon(icon: Icons.history, size: 42, color: Poster.cap),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: PosterText.cardTitle.copyWith(fontSize: 18)),
            const SizedBox(height: 6),
            Text(
              '完成或中断一局后，会出现在这里。',
              textAlign: TextAlign.center,
              style: PosterText.body.copyWith(color: Poster.cap),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    super.key,
    required this.record,
    required this.onContinue,
    required this.onDelete,
    required this.onDetail,
  });

  final MatchRecord record;
  final VoidCallback onContinue;
  final VoidCallback onDelete;
  final VoidCallback onDetail;

  @override
  Widget build(BuildContext context) {
    final rec = record;
    final players = rec.players.isEmpty
        ? '玩家信息不可用'
        : rec.players.map((p) => p.name).join(' · ');
    final resultLine = rec.isCompleted && rec.winnerName != null
        ? '${rec.winnerName} 获胜${rec.resultReason == null ? '' : ' · ${rec.resultReason}'}'
        : null;

    return PosterCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: PosterDecoration.tag(color: Poster.yellow),
                child: Text(
                  gameTagOf(rec.gameId),
                  style: PosterText.data.copyWith(letterSpacing: 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  gameNameOf(rec.gameId),
                  style: PosterText.cardTitle.copyWith(fontSize: 18),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              PosterPill(
                text: rec.isInterrupted ? '中断' : '已完成',
                dotColor: rec.isInterrupted ? Poster.red : Poster.blue,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(rec.progressLabel, style: PosterText.body.copyWith(fontWeight: FontWeight.w800)),
          if (resultLine != null) ...[
            const SizedBox(height: 3),
            Text(resultLine, style: PosterText.body),
          ],
          const SizedBox(height: 4),
          Text(players, style: PosterText.caption.copyWith(letterSpacing: 0.2)),
          const SizedBox(height: 3),
          Text(
            '${fmtHistoryTime(rec.updatedAtMs)} · ${rec.isHost ? '本机为房主' : '本机为客机'}',
            style: PosterText.caption.copyWith(letterSpacing: 0.2),
          ),
          const SizedBox(height: 12),
          if (rec.isInterrupted)
            Row(
              children: [
                Expanded(
                  child: PosterButton(
                    label: '继续上局',
                    icon: Icons.play_arrow_rounded,
                    background: Poster.yellow,
                    foreground: Poster.ink,
                    height: 44,
                    fontSize: 15,
                    onTap: onContinue,
                  ),
                ),
                const SizedBox(width: 10),
                PosterMiniButton(
                  label: '删除',
                  icon: Icons.delete_outline,
                  onTap: onDelete,
                ),
              ],
            )
          else
            Align(
              alignment: Alignment.centerRight,
              child: PosterMiniButton(
                label: '查看详情',
                icon: Icons.info_outline,
                onTap: onDetail,
              ),
            ),
        ],
      ),
    );
  }
}

String gameNameOf(String gameId) => gameId == 'magical_athlete' ? '胡闹运动会' : '璀璨宝石对决';

String gameTagOf(String gameId) => gameId == 'magical_athlete' ? 'MA' : 'SD';

String fmtHistoryTime(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}
