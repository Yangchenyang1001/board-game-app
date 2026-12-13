/// P2 加入房间：发现列表 + 手动 IP:port 加入。
library;

import 'package:flutter/material.dart';

import '../config.dart';
import '../net/discovery.dart';
import '../theme/cuphead_theme.dart';
import 'game_shell.dart';
import 'widgets.dart';

class JoinPage extends StatefulWidget {
  const JoinPage({super.key});
  @override
  State<JoinPage> createState() => _JoinPageState();
}

class _JoinPageState extends State<JoinPage> {
  final _hostCtrl = TextEditingController();
  final _portCtrl = TextEditingController(text: '${AppConfig.wsBasePort}');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      StoreScope.of(context).startDiscovery();
    });
  }

  @override
  void dispose() {
    StoreScope.of(context).stopDiscovery();
    _hostCtrl.dispose();
    _portCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final rooms = store.discovered.values.toList()
      ..sort((a, b) => a.roomName.compareTo(b.roomName));
    return GameScaffold(
      title: '加入房间',
      showBack: true,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionTitle('发现的房间', icon: Icons.wifi_tethering),
          const SizedBox(height: 8),
          if (store.connecting)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Center(child: CircularProgressIndicator(color: Cup.cherry)),
            ),
          if (store.connectError != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(store.connectError!, style: CupText.body.copyWith(color: Cup.cherry)),
            ),
          if (rooms.isEmpty && !store.connecting)
            const EmptyHint('未发现房间，请确认在同一 Wi-Fi，或手动输入地址', icon: Icons.search_off),
          for (final b in rooms) _RoomTile(beacon: b),
          const SizedBox(height: 24),
          const SectionTitle('手动加入', icon: Icons.dialpad),
          const SizedBox(height: 8),
          InkPanel(
            child: Column(children: [
              TextField(
                controller: _hostCtrl,
                decoration: const InputDecoration(
                    labelText: '房主 IP', hintText: '192.168.1.10'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _portCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '端口'),
              ),
              const SizedBox(height: 12),
              CartoonButton(
                label: '加入',
                icon: Icons.login,
                color: Cup.teal,
                expand: true,
                onPressed: () {
                  final host = _hostCtrl.text.trim();
                  final port = int.tryParse(_portCtrl.text.trim()) ??
                      AppConfig.wsBasePort;
                  if (host.isEmpty) {
                    store.toast('请输入房主 IP');
                    return;
                  }
                  store.joinManual(host, port);
                },
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _RoomTile extends StatelessWidget {
  const _RoomTile({required this.beacon});
  final Beacon beacon;
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final gameName =
        beacon.gameId == 'magical_athlete' ? '胡闹运动会' : '璀璨宝石对决';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkPanel(
        color: Cup.cream,
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(beacon.roomName, style: CupText.head),
              Text('房主 ${beacon.hostNick} · $gameName', style: CupText.tiny),
            ]),
          ),
          StatusPill('${beacon.playerCount}/${beacon.maxPlayers}', color: Cup.teal),
          const SizedBox(width: 8),
          CartoonButton(
            label: '加入',
            small: true,
            color: Cup.cherry,
            onPressed: () => store.joinBeacon(beacon),
          ),
        ]),
      ),
    );
  }
}
