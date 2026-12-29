/// 根路由：按 store 派生状态切换页面；暂停遮罩、错误吐司、加载/错误屏。
/// 视觉统一为编辑海报风（见 docs/05-design/ui-style-spec.md §4.1）。
library;

import 'package:flutter/material.dart';

import '../state/app_store.dart';
import '../theme/poster_theme.dart';
import '../ui/poster_icons.dart';
import '../ui/poster_ui.dart';
import 'history_page.dart';
import 'home_page.dart';
import 'lobby_page.dart';
import 'rules_page.dart';
import 'settings_page.dart';
import 'ma_pages.dart';
import 'sd_pages.dart';

/// 根路由观察者：首页重新露出时轮换随机背景。
final RouteObserver<PageRoute<dynamic>> appRouteObserver =
    RouteObserver<PageRoute<dynamic>>();

class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child})
      : super(notifier: store);
  static AppStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

class RootRouter extends StatefulWidget {
  const RootRouter({super.key});
  @override
  State<RootRouter> createState() => _RootRouterState();
}

class _RootRouterState extends State<RootRouter> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  int _lastErrorTick = 0;
  bool _leaveDialogOpen = false;

  /// 系统返回键：房内/续局中先确认，避免误触直接离开对局或中断等待。
  Future<void> _confirmSystemBack(AppStore store) async {
    if (_leaveDialogOpen) return;
    _leaveDialogOpen = true;
    final resuming = store.resumePhase != ResumePhase.idle;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: PosterCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(resuming ? '停止继续上局？' : '离开当前房间？',
                  style: PosterText.cardTitle.copyWith(fontSize: 20)),
              const SizedBox(height: 8),
              Text(
                resuming
                    ? '对局记录会保留在本地战绩里，之后仍可从战绩页或首页继续上局。'
                    : '本局会保留在本地战绩里，之后仍可继续上局；房主离开会释放当前房间。',
                style:
                    PosterText.body.copyWith(color: Poster.cap, height: 1.45),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: PosterButton(
                      label: '留下',
                      background: Poster.cream,
                      foreground: Poster.ink,
                      height: 46,
                      fontSize: 15,
                      onTap: () => Navigator.pop(ctx, false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PosterButton(
                      label: resuming ? '返回' : '离开房间',
                      background: Poster.accent,
                      foreground: Poster.cream,
                      height: 46,
                      fontSize: 15,
                      onTap: () => Navigator.pop(ctx, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    _leaveDialogOpen = false;
    if (ok != true) return;
    if (store.resumePhase != ResumePhase.idle) {
      await store.cancelWaiting();
    } else {
      await store.leaveRoom();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final inMatch = store.inRoom && store.roomState != 'lobby';
    store.sfx.scene(store.loading || store.loadError != null
        ? 'off'
        : !inMatch ? 'home'
        : store.gameId == 'magical_athlete' ? 'race' : 'gems');
    // 错误吐司（与 posterToast 同款）
    if (store.errorTick != _lastErrorTick) {
      _lastErrorTick = store.errorTick;
      final msg = store.lastError;
      if (msg != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _messengerKey.currentState?.hideCurrentSnackBar();
          _messengerKey.currentState?.showSnackBar(SnackBar(
            content: Text(
              msg,
              style: const TextStyle(
                fontFamily: PosterText.bodyFamily,
                fontFamilyFallback: PosterText.bodyFallback,
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w700,
                color: Poster.cream,
              ),
            ),
            backgroundColor: Poster.ink,
            behavior: SnackBarBehavior.floating,
            elevation: 0,
            margin: const EdgeInsets.fromLTRB(
                Poster.pagePadding, 0, Poster.pagePadding, 96),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            duration: const Duration(seconds: 2),
          ));
        });
      }
    }
    return PopScope<Object?>(
      canPop: !store.inRoom && store.resumePhase == ResumePhase.idle,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmSystemBack(store);
      },
      child: ScaffoldMessenger(
        key: _messengerKey,
        child: Scaffold(
          backgroundColor: Poster.orange,
          body: Stack(
            children: [
              Positioned.fill(child: _page(store)),
              if (store.inRoom &&
                  store.pauseReason != null &&
                  store.resumePhase == ResumePhase.idle &&
                  (store.roomState == 'playing' || store.roomState == 'paused'))
                Positioned.fill(child: _PauseOverlay(store: store)),
              if (store.resumePhase != ResumePhase.idle)
                Positioned.fill(child: _ResumeOverlay(store: store)),
              if (store.resumeNotice != null)
                Positioned(
                  left: 0,
                  right: 0,
                  top: MediaQuery.of(context).padding.top + 12,
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Poster.yellow,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: Poster.ink, width: Poster.border),
                          boxShadow: Poster.shadowTag,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const PosterIcon(
                                icon: Icons.check_circle_rounded,
                                size: 18,
                                color: Poster.ink),
                            const SizedBox(width: 6),
                            Text(
                              store.resumeNotice!,
                              style: PosterText.body.copyWith(
                                  color: Poster.ink,
                                  fontWeight: FontWeight.w900),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _page(AppStore store) {
    if (store.loading) return const _Splash();
    if (store.loadError != null) return _LoadError(store: store);
    if (!store.inRoom) return const HomePage();
    switch (store.roomState) {
      case 'lobby':
        return const LobbyPage();
      case 'over':
        return store.gameId == 'magical_athlete'
            ? const MaFinalPage()
            : const SdResultPage();
      case 'playing':
      case 'paused':
        if (store.gameId == 'magical_athlete') return const MaGamePage();
        return const SdGamePage();
      default:
        return const HomePage();
    }
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child:
              IgnorePointer(child: ExcludeSemantics(child: PosterBackdrop())),
        ),
        SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('摆局 TableUp',
                    style: PosterText.hero.copyWith(fontSize: 36)),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Poster.cream,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Poster.ink, width: Poster.border),
                    boxShadow: Poster.shadowTag,
                  ),
                  child: const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                        strokeWidth: 4, color: Poster.ink),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  color: Poster.yellow,
                  child: Text(
                    '正在加载规则数据…',
                    style: PosterText.caption
                        .copyWith(color: Poster.ink, letterSpacing: 0.3),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return PosterPageScaffold(
      title: '无法加载',
      showBack: false,
      body: Center(
        child: PosterCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('规则数据加载失败', style: PosterText.cardTitle),
              const SizedBox(height: 8),
              Text(store.loadError ?? '', style: PosterText.body),
              const SizedBox(height: 16),
              PosterButton(
                label: '重试',
                icon: Icons.refresh_rounded,
                background: Poster.ink,
                foreground: Poster.cream,
                onTap: () => store.retryLoad(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final reason = store.pauseReason;
    final isHostLost = reason == 'host_lost';
    final waitHost = reason == 'wait_host_resume';
    final canResume = store.isHost && !isHostLost;
    return Container(
      color: Poster.ink.withValues(alpha: 0.72),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: Poster.pagePadding),
      child: PosterCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isHostLost ? '与房主失联' : '游戏暂停',
              textAlign: TextAlign.center,
              style: PosterText.cardTitle.copyWith(fontSize: 24),
            ),
            const SizedBox(height: 8),
            Text(
              isHostLost
                  ? '正在尝试重连…'
                  : waitHost
                      ? '等待房主继续游戏'
                      : '有玩家离线，等待重连',
              textAlign: TextAlign.center,
              style: PosterText.body,
            ),
            const SizedBox(height: 16),
            if (canResume) ...[
              PosterButton(
                label: '继续游戏',
                icon: Icons.play_arrow_rounded,
                background: Poster.yellow,
                foreground: Poster.ink,
                onTap: () => store.resumeGame(),
              ),
              const SizedBox(height: 12),
            ],
            PosterButton(
              label: '离开房间',
              icon: Icons.logout_rounded,
              background: Poster.accent,
              foreground: Poster.cream,
              height: 44,
              fontSize: 15,
              onTap: () => store.leaveRoom(),
            ),
          ],
        ),
      ),
    );
  }
}

/// 恢复流程浮层：探测 / 恢复中 / 主机等待原班玩家 / 60 秒超时 / 失败。
class _ResumeOverlay extends StatelessWidget {
  const _ResumeOverlay({required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final phase = store.resumePhase;
    final rec = store.activeResume;
    final inRoom = store.inRoom;
    final original = rec?.players ?? const [];
    // 以当前房间内实际在线的连接数计“已上线”，不能只按昵称匹配玩家列表：
    // 等待页里原班玩家已全部恢复进房间，但未到齐的玩家是离线状态。
    final onlinePlayers =
        store.players.where((p) => (p['conn'] as String?) == 'online');
    final loaded = onlinePlayers.length;
    final onlineNames =
        onlinePlayers.map((p) => (p['nickname'] as String?) ?? '').toSet();
    final total = original.length;

    final String title;
    final String subtitle;
    switch (phase) {
      case ResumePhase.probing:
        title = '正在探测上局…';
        subtitle = '查找可恢复的房主与对局';
      case ResumePhase.restoring:
        title = '正在恢复对局…';
        subtitle = '同步上局进度，请稍候';
      case ResumePhase.waitingPlayers:
        title = '等待玩家回到上局';
        subtitle = total > 0 ? '已上线 $loaded / $total 名原班玩家' : '等待原班玩家全部上线';
      case ResumePhase.timedOut:
        title = '玩家未到齐';
        subtitle = '60 秒内未等到全部原班玩家，历史记录仍会保留。';
      case ResumePhase.failed:
        title = '无法继续上局';
        subtitle = store.resumeFailure?.message ?? '恢复失败，请稍后重试。';
      case ResumePhase.idle:
        return const SizedBox.shrink();
    }

    final busy = phase == ResumePhase.probing || phase == ResumePhase.restoring;
    return Container(
      color: Poster.ink.withValues(alpha: 0.72),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: Poster.pagePadding),
      child: SingleChildScrollView(
        child: PosterCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (busy)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Center(
                    child: SizedBox(
                      width: 30,
                      height: 30,
                      child: CircularProgressIndicator(
                          strokeWidth: 4, color: Poster.ink),
                    ),
                  ),
                ),
              Text(title,
                  textAlign: TextAlign.center,
                  style: PosterText.cardTitle.copyWith(fontSize: 22)),
              const SizedBox(height: 8),
              Text(subtitle,
                  textAlign: TextAlign.center, style: PosterText.body),
              if (phase == ResumePhase.waitingPlayers) ...[
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Poster.cream,
                    borderRadius: BorderRadius.circular(Poster.radiusMini),
                    border: Border.all(
                        color: Poster.ink.withValues(alpha: 0.25), width: 1.5),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const PosterIcon(
                          icon: Icons.hourglass_top_rounded,
                          size: 16,
                          color: Poster.ink),
                      const SizedBox(width: 6),
                      Text(
                        '剩余 ${store.resumeSecondsLeft} 秒',
                        style: PosterText.body.copyWith(
                            fontWeight: FontWeight.w900, color: Poster.ink),
                      ),
                    ],
                  ),
                ),
                if (original.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final p in original)
                        PosterPill(
                          text: p.name,
                          dotColor: onlineNames.contains(p.name)
                              ? Poster.blue
                              : Poster.cap,
                        ),
                    ],
                  ),
                ],
              ],
              const SizedBox(height: 16),
              if (phase == ResumePhase.failed) ...[
                PosterButton(
                  label: '重试',
                  icon: Icons.refresh_rounded,
                  background: Poster.yellow,
                  foreground: Poster.ink,
                  onTap: () => store.retryResume(),
                ),
                const SizedBox(height: 10),
                PosterButton(
                  label: inRoom ? '返回大厅' : '返回战绩',
                  icon: inRoom ? Icons.home_outlined : Icons.history_rounded,
                  background: Poster.cream,
                  foreground: Poster.ink,
                  height: 44,
                  fontSize: 15,
                  onTap: () {
                    if (inRoom) {
                      store.dismissResumeFailure();
                      return;
                    }
                    store.dismissResumeFailure();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const HistoryPage()),
                    );
                  },
                ),
              ] else if (phase == ResumePhase.timedOut) ...[
                PosterButton(
                  label: '再等 60 秒',
                  icon: Icons.hourglass_top_rounded,
                  background: Poster.yellow,
                  foreground: Poster.ink,
                  height: 44,
                  fontSize: 15,
                  onTap: () => store.waitAgain(),
                ),
                const SizedBox(height: 10),
                PosterButton(
                  label: inRoom ? '返回大厅' : '返回首页',
                  icon: Icons.home_outlined,
                  background: Poster.cream,
                  foreground: Poster.ink,
                  height: 44,
                  fontSize: 15,
                  onTap: () => store.cancelWaiting(),
                ),
              ] else if (phase != ResumePhase.restoring) ...[
                PosterButton(
                  label: inRoom ? '返回大厅' : '取消',
                  icon: phase == ResumePhase.probing
                      ? Icons.close_rounded
                      : Icons.home_outlined,
                  background: Poster.cream,
                  foreground: Poster.ink,
                  height: 44,
                  fontSize: 15,
                  onTap: () => store.cancelWaiting(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 通用页面脚手架（对局页 / 子页面）：编辑海报风顶栏 + 统一返回/规则/设置按钮。
/// 一级页（规则库/设置）请直接用 PosterPageScaffold 并传 dockPanel。
class GameScaffold extends StatelessWidget {
  const GameScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.showBack = true,
    this.onBack,
    this.backgroundAsset,
  });
  final String title;
  final Widget body;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;
  final String? backgroundAsset;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return PosterPageScaffold(
      title: title,
      showBack: showBack,
      onBack: onBack ?? () => store.leaveRoom(),
      body: body,
      backgroundAsset: backgroundAsset,
      actions: [
        ...actions,
        PosterIconButton(
          icon: Icons.menu_book_outlined,
          label: '规则',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const RulesPage()),
          ),
        ),
        PosterIconButton(
          icon: Icons.settings_outlined,
          label: '设置',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SettingsPage()),
          ),
        ),
      ],
    );
  }
}
