/// P12 设置：昵称、静音、关于。
library;

import 'package:flutter/material.dart';

import '../config.dart';
import '../theme/cuphead_theme.dart';
import 'game_shell.dart';
import 'widgets.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _nick =
      TextEditingController(text: StoreScope.of(context).nick);

  @override
  void dispose() {
    _nick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return GameScaffold(
      title: '设置',
      showBack: true,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionTitle('昵称', icon: Icons.badge),
          const SizedBox(height: 8),
          InkPanel(
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _nick,
                  maxLength: AppConfig.nicknameMaxChars,
                  decoration: const InputDecoration(labelText: '昵称', counterText: ''),
                ),
              ),
              const SizedBox(width: 8),
              CartoonButton(
                label: '保存',
                small: true,
                color: Cup.teal,
                onPressed: () => store.setNick(_nick.text),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          const SectionTitle('声音', icon: Icons.volume_up),
          const SizedBox(height: 8),
          InkPanel(
            child: SwitchListTile(
              title: const Text('静音', style: CupText.body),
              subtitle: const Text('关闭音效与触觉反馈', style: CupText.tiny),
              value: store.muted,
              activeThumbColor: Cup.cherry,
              onChanged: (v) => store.setMuted(v),
            ),
          ),
          const SizedBox(height: 16),
          const SectionTitle('关于', icon: Icons.info),
          const SizedBox(height: 8),
          const InkPanel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('App 版本：${AppConfig.appVersion}', style: CupText.body),
              SizedBox(height: 4),
              Text('协议版本：v${AppConfig.protocolVersion}', style: CupText.body),
              SizedBox(height: 4),
              Text('规则数据：胡闹运动会 36 运动员 / 璀璨宝石对决 67 卡 + 4 皇室',
                  style: CupText.tiny),
              SizedBox(height: 8),
              Text('UI 风格借鉴茶杯头 / 复古迪士尼漫画（原创绘制，无版权素材）。',
                  style: CupText.tiny),
            ]),
          ),
        ],
      ),
    );
  }
}
