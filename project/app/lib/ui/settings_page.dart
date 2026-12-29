/// P12 设置：昵称、静音、关于。
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../sfx/sfx.dart';
import '../theme/poster_theme.dart';
import 'character_avatar.dart';
import 'game_shell.dart';
import 'history_page.dart';
import 'poster_ui.dart';
import 'profile_options.dart';
import 'rules_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _nick =
      TextEditingController(text: StoreScope.of(context).nick);
  late String _avatarId = StoreScope.of(context).avatarId;
  late String _colorId = StoreScope.of(context).colorId;

  @override
  void dispose() {
    _nick.dispose();
    super.dispose();
  }

  Widget _level(String label, double value, ValueChanged<double> change,
          {ValueChanged<double>? onEnd}) =>
      Row(children: [
        Text(label, style: PosterText.body),
        Expanded(
            child: Slider(
          activeColor: Poster.ink,
          inactiveColor: Poster.yellow,
          value: value,
          divisions: 20,
          onChanged: change,
          onChangeEnd: onEnd,
          semanticFormatterCallback: (v) => '${(v * 100).round()}%',
        )),
        SizedBox(
            width: 44,
            child: Text('${(value * 100).round()}%',
                textAlign: TextAlign.end, style: PosterText.caption)),
      ]);

  Widget _option(String name, bool value, ValueChanged<bool> change) =>
      SizedBox(
          height: 46,
          child: Row(children: [
            Expanded(child: Text(name, style: PosterText.body)),
            PosterSwitch(value: value, onChanged: change, label: name)
          ]));

  void _goTab(BuildContext context, PosterTab tab) {
    final nav = Navigator.of(context);
    switch (tab) {
      case PosterTab.home:
        nav.popUntil((r) => r.isFirst);
      case PosterTab.rules:
        if (nav.canPop()) {
          nav.pushReplacement(
              MaterialPageRoute(builder: (_) => const RulesPage()));
        } else {
          nav.push(MaterialPageRoute(builder: (_) => const RulesPage()));
        }
      case PosterTab.history:
        if (nav.canPop()) {
          nav.pushReplacement(
              MaterialPageRoute(builder: (_) => const HistoryPage()));
        } else {
          nav.push(MaterialPageRoute(builder: (_) => const HistoryPage()));
        }
      case PosterTab.settings:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final debugPort = store.debugApiPort ?? AppConfig.debugApiPort;
    return PosterPageScaffold(
      title: '设置',
      backgroundAsset: 'rules',
      showBack: store.inRoom && Navigator.of(context).canPop(),
      dockPanel: store.inRoom
          ? null
          : PosterDock(
              active: PosterTab.settings,
              onSelect: (tab) => _goTab(context, tab)),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Hero 纸面板
          Container(
            decoration: PosterDecoration.panel(shadow: Poster.shadowHero),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('LOCAL PREFERENCES · 本机设置', style: PosterText.caption),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: PosterText.hero.copyWith(
                              fontSize: 30, height: 1.1, letterSpacing: -0.5),
                          children: const [
                            TextSpan(text: '玩家'),
                            TextSpan(
                                text: '设置',
                                style: TextStyle(color: Poster.accent)),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: profileColor(_colorId),
                        shape: BoxShape.circle,
                        border: Border.all(color: Poster.ink, width: 2.4),
                      ),
                      child: CharacterAvatar(id: _avatarId, size: 66),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration:
                      PosterDecoration.sticker(color: Poster.yellow, radius: 4),
                  child: Text('身份 · 声音 · 关于', style: PosterText.sticker),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const PosterSection(
              label: '玩家形象', en: 'IDENTITY', icon: Icons.palette_outlined),
          const SizedBox(height: 10),
          PosterCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('头像',
                        style: PosterText.body.copyWith(
                            fontWeight: FontWeight.w900, fontSize: 15)),
                    const SizedBox(width: 6),
                    Expanded(
                        child: Text('选择后会随下方「保存」一起生效',
                            style: PosterText.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis)),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final id in kProfileAvatarIds)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _avatarId = id),
                        child: SizedBox(
                          width: 46,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CharacterAvatar(
                                  id: id, size: 42, selected: _avatarId == id),
                              const SizedBox(height: 2),
                              Text(
                                store.assets?.ma.athletes[id]?.nameZh ?? id,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: PosterText.caption.copyWith(
                                    fontSize: 8.5,
                                    height: 1.1,
                                    letterSpacing: 0),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const PosterDashed(
                    color: Poster.ink, thickness: 1.2, dash: 4, gap: 4),
                const SizedBox(height: 12),
                Text('配色',
                    style: PosterText.body
                        .copyWith(fontWeight: FontWeight.w900, fontSize: 15)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    for (final c in kProfileColors)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _colorId = c.id),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: c.color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: Poster.ink,
                                    width: _colorId == c.id ? 3.2 : 1.4),
                              ),
                              child: _colorId == c.id
                                  ? Icon(Icons.check_rounded,
                                      size: 18,
                                      color: c.id == 'amber' || c.id == 'peach'
                                          ? Poster.ink
                                          : Colors.white)
                                  : null,
                            ),
                            const SizedBox(height: 2),
                            Text(c.label,
                                style: PosterText.caption.copyWith(
                                    fontSize: 8.5,
                                    height: 1.1,
                                    letterSpacing: 0)),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const PosterSection(
              label: '昵称', en: 'PROFILE', icon: Icons.badge_outlined),
          const SizedBox(height: 10),
          PosterCard(
            child: Row(
              children: [
                Expanded(
                  child: PosterInput(
                    controller: _nick,
                    label: '昵称',
                    maxLength: AppConfig.nicknameMaxChars,
                  ),
                ),
                const SizedBox(width: 10),
                PosterButton(
                  label: '保存',
                  onTap: () => store.setProfile(
                      nick: _nick.text, avatarId: _avatarId, colorId: _colorId),
                  background: Poster.yellow,
                  foreground: Poster.ink,
                  height: 48,
                  expand: false,
                  fontSize: 15,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const PosterSection(
              label: '声音', en: 'SOUND', icon: Icons.volume_up_outlined),
          const SizedBox(height: 10),
          PosterCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('静音',
                          style: PosterText.body.copyWith(
                              fontWeight: FontWeight.w900, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text('音乐、音效和触感', style: PosterText.caption),
                    ],
                  ),
                ),
                PosterMiniButton(
                  label: '试听',
                  icon: Icons.play_arrow_rounded,
                  onTap: () async {
                    if (store.muted) {
                      posterToast(context, '当前已静音，先打开声音');
                      return;
                    }
                    await store.sfx.play(SfxKind.join);
                    if (!context.mounted) return;
                    posterToast(context, '音效试听');
                  },
                ),
                const SizedBox(width: 6),
                PosterSwitch(
                  value: store.muted,
                  onChanged: (v) => setMutedWithFeedback(context, store, v),
                  label: '静音',
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          PosterCard(
              child: Column(children: [
            _level(
                '配乐', store.sfx.musicVolume, (v) => store.setAudio(music: v)),
            _level('音效', store.sfx.volume, (v) => store.setAudio(sound: v),
                onEnd: (_) => store.sfx.play(SfxKind.card)),
            _option(
                '触感反馈', store.sfx.haptics, (v) => store.setAudio(haptic: v)),
            _option(
                '减少动态', store.reduceMotion, (v) => store.setAudio(reduce: v)),
          ])),
          const SizedBox(height: 18),
          const PosterSection(
              label: '关于', en: 'ABOUT', icon: Icons.info_outline),
          const SizedBox(height: 10),
          PosterCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('App 版本：${AppConfig.appVersion}', style: PosterText.body),
                const SizedBox(height: 4),
                Text('协议版本：v${AppConfig.protocolVersion}',
                    style: PosterText.body),
                const SizedBox(height: 4),
                Text('规则数据：胡闹运动会 36 运动员 / 璀璨宝石对决 67 卡 + 4 皇室',
                    style: PosterText.caption),
                const SizedBox(height: 10),
                const PosterDashed(
                    color: Poster.ink, thickness: 1.5, dash: 4, gap: 4),
                const SizedBox(height: 10),
                Text(
                  '界面为编辑海报风（复古怪诞海报）；对局骰子与动效贴图沿用茶杯头（Cuphead）手绘卡通风格；所有素材均手写/自绘，无版权素材。',
                  style: PosterText.caption,
                ),
              ],
            ),
          ),
          if (kDebugMode) ...[
            const SizedBox(height: 18),
            const PosterSection(
                label: '调试接口',
                en: 'DEBUG API',
                icon: Icons.bug_report_outlined),
            const SizedBox(height: 10),
            PosterCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'http://127.0.0.1:$debugPort',
                    style: PosterText.body
                        .copyWith(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    store.debugApiPort != null
                        ? '主机调试接口运行中（仅 debug 构建、仅房主、仅本机回环；离开房间自动停止）。'
                        : '仅 debug 构建、仅房主可用；创建房间或恢复主机对局后自动在 127.0.0.1:$debugPort 启动。',
                    style: PosterText.caption,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'GET  /api/matches\n'
                    'GET  /api/snapshot?match_id=<id>\n'
                    'PATCH /api/snapshot  body: {"match_id":"<id>","patch":{...}}\n'
                    'patch 按 JSON Merge Patch 修改主机存档中的上局数据；随后回大厅/战绩页恢复即可复现。',
                    style: PosterText.caption,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '从电脑访问模拟器时先执行：adb forward tcp:$debugPort tcp:$debugPort',
                    style: PosterText.caption,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
