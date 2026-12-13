/// P2 加入房间：发现列表 + 手动 IP:port 加入。
/// 加入反馈：按钮即时进入「正在加入…」禁用态；成功后自动返回根路由（此时已切到大厅）
/// 并提示「已加入房间」；失败在按钮旁红字提示 + 顶部吐司。
library;

import 'package:flutter/material.dart';

import '../config.dart';
import '../net/discovery.dart';
import '../state/app_store.dart';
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
  AppStore? _store;
  bool _joined = false;
  String? _lastConnectError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = StoreScope.of(context);
      // 打开本页时若已在房间（例如重连成功），直接返回大厅。
      if (s.inRoom) {
        _popToLobby();
        return;
      }
      s.startDiscovery();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = StoreScope.of(context);
    if (!identical(_store, s)) {
      _store?.removeListener(_onStore);
      _store = s;
      s.addListener(_onStore);
    }
  }

  void _onStore() {
    final s = _store;
    if (s == null || !mounted) return;
    // 成功：inRoom 由 false→true，根路由已切到大厅，弹出本页露出大厅。
    if (s.inRoom && !_joined) {
      _joined = true;
      _popToLobby();
      return;
    }
    // 失败：connectError 出现/变化时，在本页可见处提示（根路由吐司会被本页盖住）。
    final err = s.connectError;
    if (err != null && err != _lastConnectError) {
      _lastConnectError = err;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(err, style: CupText.body.copyWith(color: Cup.cream)),
        backgroundColor: Cup.cherry,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ));
    }
  }

  void _popToLobby() {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('已加入房间', style: TextStyle(color: Cup.cream)),
      backgroundColor: Cup.teal,
      behavior: SnackBarBehavior.floating,
      duration: Duration(seconds: 1),
    ));
    Navigator.of(context).maybePop();
  }

  @override
  void dispose() {
    _store?.removeListener(_onStore);
    _store?.stopDiscovery();
    _hostCtrl.dispose();
    _portCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final busy = store.connecting || store.inRoom;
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
          if (rooms.isEmpty && !store.connecting)
            const EmptyHint('未发现房间，请确认在同一 Wi-Fi，或手动输入地址', icon: Icons.search_off),
          for (final b in rooms) _RoomTile(beacon: b, busy: busy),
          const SizedBox(height: 24),
          const SectionTitle('手动加入', icon: Icons.dialpad),
          const SizedBox(height: 8),
          InkPanel(
            child: Column(children: [
              TextField(
                controller: _hostCtrl,
                enabled: !busy,
                decoration: const InputDecoration(
                    labelText: '房主 IP', hintText: '192.168.1.10'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _portCtrl,
                enabled: !busy,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '端口'),
              ),
              const SizedBox(height: 12),
              CartoonButton(
                label: store.connecting ? '正在加入…' : '加入',
                icon: store.connecting ? null : Icons.login,
                color: Cup.teal,
                expand: true,
                onPressed: busy
                    ? null
                    : () {
                        final host = _hostCtrl.text.trim();
                        final port = int.tryParse(_portCtrl.text.trim()) ??
                            AppConfig.wsBasePort;
                        if (host.isEmpty) {
                          store.toast('请输入房主 IP');
                          return;
                        }
                        _lastConnectError = null;
                        store.joinManual(host, port);
                      },
              ),
              // 即时反馈：连接进度 / 失败原因，紧贴按钮。
              if (store.connecting)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Cup.cherry)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '正在连接 ${_hostCtrl.text.trim()}:${_portCtrl.text.trim()}…',
                          style: CupText.tiny,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              if (!store.connecting && store.connectError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(store.connectError!,
                      style: CupText.body.copyWith(color: Cup.cherry)),
                ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _RoomTile extends StatelessWidget {
  const _RoomTile({required this.beacon, this.busy = false});
  final Beacon beacon;
  final bool busy;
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
            onPressed: busy ? null : () => store.joinBeacon(beacon),
          ),
        ]),
      ),
    );
  }
}
