/// P1 首页：主操作（创建/加入）+ 游戏库 + 底导航。
library;

import 'package:flutter/material.dart';

import '../config.dart';
import '../state/app_store.dart';
import '../theme/cuphead_theme.dart';
import 'game_shell.dart';
import 'join_page.dart';
import 'rules_page.dart';
import 'settings_page.dart';
import 'widgets.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return GameScaffold(
      title: AppConfig.appWorkName,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('和好友在同一 Wi-Fi 下开局', style: CupText.body),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: CartoonButton(
                label: '创建房间',
                icon: Icons.add_home,
                color: Cup.cherry,
                expand: true,
                onPressed: () => _createDialog(context, store),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CartoonButton(
                label: '加入房间',
                icon: Icons.login,
                color: Cup.teal,
                expand: true,
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const JoinPage())),
              ),
            ),
          ]),
          const SizedBox(height: 24),
          const SectionTitle('游戏库', icon: Icons.casino),
          const SizedBox(height: 12),
          _GameCard(
            name: '胡闹运动会',
            en: 'Magical Athlete',
            players: '2–6 人',
            duration: '约 30 分钟',
            color: Cup.mustard,
            icon: Icons.directions_run,
            desc: '轮抽运动员、暗选派员、掷骰竞速，四场争夺金银铜。',
            onRules: () => _openRules(context, 'magical_athlete'),
            onCreate: () => store.hostRoom('magical_athlete'),
          ),
          const SizedBox(height: 12),
          _GameCard(
            name: '璀璨宝石对决',
            en: 'Splendor Duel',
            players: '2 人',
            duration: '约 30 分钟',
            color: Cup.sky,
            icon: Icons.diamond,
            desc: '拿筹码、购珠宝卡、攒声望与王冠，三条胜利路线。',
            onRules: () => _openRules(context, 'splendor_duel'),
            onCreate: () => store.hostRoom('splendor_duel'),
          ),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(
              child: CartoonButton(
                label: '设置',
                icon: Icons.settings,
                color: Cup.cream,
                small: true,
                expand: true,
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SettingsPage())),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CartoonButton(
                label: '规则库',
                icon: Icons.menu_book,
                color: Cup.cream,
                small: true,
                expand: true,
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RulesPage())),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  void _createDialog(BuildContext context, AppStore store) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Cup.cream,
        title: const Text('选择游戏', style: CupText.head),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.directions_run, color: Cup.cherry),
            title: const Text('胡闹运动会（2–6 人）', style: CupText.body),
            onTap: () {
              Navigator.pop(ctx);
              store.hostRoom('magical_athlete');
            },
          ),
          ListTile(
            leading: const Icon(Icons.diamond, color: Cup.sky),
            title: const Text('璀璨宝石对决（2 人）', style: CupText.body),
            onTap: () {
              Navigator.pop(ctx);
              store.hostRoom('splendor_duel');
            },
          ),
        ]),
      ),
    );
  }

  void _openRules(BuildContext context, String gameId) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => RulesPage(initialGame: gameId)));
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.name,
    required this.en,
    required this.players,
    required this.duration,
    required this.color,
    required this.icon,
    required this.desc,
    required this.onRules,
    required this.onCreate,
  });
  final String name, en, players, duration, desc;
  final Color color;
  final IconData icon;
  final VoidCallback onRules, onCreate;

  @override
  Widget build(BuildContext context) => InkPanel(
        color: color.withValues(alpha: 0.25),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 32, color: Cup.ink),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: CupText.head),
                    Text(en, style: CupText.tiny),
                  ]),
            ),
          ]),
          const SizedBox(height: 8),
          Text(desc, style: CupText.body),
          const SizedBox(height: 8),
          Row(children: [
            StatusPill(players, color: Cup.teal),
            const SizedBox(width: 8),
            StatusPill(duration, color: Cup.mustard),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            CartoonButton(
                label: '规则', icon: Icons.menu_book, small: true,
                color: Cup.cream, onPressed: onRules),
            const SizedBox(width: 8),
            CartoonButton(
                label: '创建', icon: Icons.add, small: true,
                color: Cup.cherry, onPressed: onCreate),
          ]),
        ]),
      );
}
