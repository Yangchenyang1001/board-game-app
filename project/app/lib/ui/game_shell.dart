/// 根路由：按 store 派生状态切换页面；暂停遮罩、错误吐司、加载/错误屏。
library;

import 'package:flutter/material.dart';

import '../state/app_store.dart';
import '../theme/cuphead_theme.dart';
import '../ui/widgets.dart';
import 'home_page.dart';
import 'lobby_page.dart';
import 'rules_page.dart';
import 'settings_page.dart';
import 'ma_pages.dart';
import 'sd_pages.dart';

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

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    // 错误吐司
    if (store.errorTick != _lastErrorTick) {
      _lastErrorTick = store.errorTick;
      final msg = store.lastError;
      if (msg != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _messengerKey.currentState?.showSnackBar(SnackBar(
            content: Text(msg, style: CupText.body.copyWith(color: Cup.cream)),
            backgroundColor: Cup.ink,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ));
        });
      }
    }
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        body: Stack(
          children: [
            Halftone(child: _page(store)),
            if (store.inRoom &&
                store.pauseReason != null &&
                (store.roomState == 'playing' || store.roomState == 'paused'))
              _PauseOverlay(store: store),
          ],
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
  Widget build(BuildContext context) => const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('局域网桌游派对', style: CupText.display),
          SizedBox(height: 16),
          CircularProgressIndicator(color: Cup.cherry),
          SizedBox(height: 12),
          Text('正在加载规则数据…', style: CupText.body),
        ]),
      );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.store});
  final AppStore store;
  @override
  Widget build(BuildContext context) => Center(
        child: InkPanel(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('规则数据加载失败', style: CupText.head),
            const SizedBox(height: 8),
            Text(store.loadError ?? '', style: CupText.body),
            const SizedBox(height: 12),
            CartoonButton(label: '重试', onPressed: () {}),
          ]),
        ),
      );
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({required this.store});
  final AppStore store;
  @override
  Widget build(BuildContext context) {
    final reason = store.pauseReason;
    final isHostLost = reason == 'host_lost';
    final waitHost = reason == 'wait_host_resume';
    return Container(
      color: Cup.ink.withValues(alpha: 0.72),
      child: Center(
        child: InkPanel(
          color: Cup.cream,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(isHostLost ? '与房主失联' : '游戏暂停', style: CupText.title),
            const SizedBox(height: 8),
            Text(
              isHostLost
                  ? '正在尝试重连…'
                  : waitHost
                      ? '等待房主继续游戏'
                      : '有玩家离线，等待重连',
              style: CupText.body,
            ),
            const SizedBox(height: 16),
            if (store.isHost && !isHostLost && !waitHost)
              CartoonButton(
                label: '继续游戏',
                color: Cup.teal,
                onPressed: () => store.resumeGame(),
              ),
            if (store.isHost && waitHost)
              CartoonButton(
                label: '继续游戏',
                color: Cup.teal,
                onPressed: () => store.resumeGame(),
              ),
            const SizedBox(height: 8),
            CartoonButton(
              label: '离开房间',
              color: Cup.cherry,
              small: true,
              onPressed: () => store.leaveRoom(),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 通用页面脚手架：顶栏标题 + 返回 + 规则/设置入口。
class GameScaffold extends StatelessWidget {
  const GameScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.showBack = false,
  });
  final String title;
  final Widget body;
  final List<Widget> actions;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Cup.mustard,
        foregroundColor: Cup.ink,
        title: Text(title, style: CupText.title),
        leading: showBack
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null,
        actions: [
          ...actions,
          IconButton(
            tooltip: '规则',
            icon: const Icon(Icons.menu_book),
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RulesPage())),
          ),
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsPage())),
          ),
          if (store.inRoom)
            IconButton(
              tooltip: '离开',
              icon: const Icon(Icons.logout),
              onPressed: () => store.leaveRoom(),
            ),
        ],
      ),
      body: body,
    );
  }
}
