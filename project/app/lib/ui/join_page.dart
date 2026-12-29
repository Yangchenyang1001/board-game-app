/// P2 加入房间：发现列表 + 手动 IP:port 加入。
/// 加入反馈：按钮即时进入「正在加入…」禁用态；成功后自动返回根路由（此时已切到大厅）
/// 并提示「已加入房间」；失败在按钮旁红字提示 + 顶部吐司。
library;

import 'package:flutter/material.dart';
import 'package:session_core/session_core.dart' show supportedContent;

import '../config.dart';
import '../net/discovery.dart';
import '../state/app_store.dart';
import '../theme/poster_theme.dart';
import 'game_shell.dart';
import 'poster_icons.dart';
import 'poster_ui.dart';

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
      posterToast(context, err, error: true);
    }
  }

  void _popToLobby() {
    posterToast(context, '已加入房间');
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
    return PosterPageScaffold(
      title: '加入房间',
      backgroundAsset: 'lobby',
      showBack: true,
      body: ListView(
        padding: EdgeInsets.only(top: 12, bottom: 24 + MediaQuery.of(context).padding.bottom),
        children: [
          PosterSection(
            label: '发现的房间',
            en: 'DISCOVERED',
            icon: Icons.wifi_tethering,
            count: rooms.length.toString().padLeft(2, '0'),
            countSuffix: '间',
          ),
          const SizedBox(height: 8),
          if (rooms.isEmpty && !store.connecting)
            PosterCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
              child: Row(
                children: [
                  const PosterIcon(icon: Icons.search_off, size: 20, color: Poster.cap),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '未发现房间，请确认在同一 Wi-Fi，或手动输入地址',
                      style: PosterText.body.copyWith(color: Poster.cap),
                    ),
                  ),
                ],
              ),
            )
          else
            for (final b in rooms) _RoomTile(beacon: b, busy: busy),
          const SizedBox(height: 20),
          const PosterSection(label: '手动加入', en: 'MANUAL JOIN', icon: Icons.dialpad),
          const SizedBox(height: 8),
          PosterCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PosterInput(
                  controller: _hostCtrl,
                  label: '房主 IP',
                  hint: '192.168.1.10',
                  enabled: !busy,
                  keyboardType: TextInputType.url,
                ),
                const SizedBox(height: 10),
                PosterInput(
                  controller: _portCtrl,
                  label: '端口',
                  enabled: !busy,
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
                PosterButton(
                  label: store.connecting ? '正在加入…' : '加入',
                  icon: store.connecting ? null : Icons.login,
                  background: Poster.yellow,
                  foreground: Poster.ink,
                  enabled: !busy,
                  onTap: () {
                    final host = _hostCtrl.text.trim();
                    final port = int.tryParse(_portCtrl.text.trim()) ?? AppConfig.wsBasePort;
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
                          child: CircularProgressIndicator(strokeWidth: 2, color: Poster.accent),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '正在连接 ${_hostCtrl.text.trim()}:${_portCtrl.text.trim()}…',
                            style: PosterText.caption.copyWith(color: Poster.ink),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (!store.connecting && store.connectError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      store.connectError!,
                      style: PosterText.caption.copyWith(color: Poster.accent, fontSize: 13),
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

class _RoomTile extends StatelessWidget {
  const _RoomTile({required this.beacon, this.busy = false});
  final Beacon beacon;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final compatible = beacon.protocolV == AppConfig.protocolVersion &&
        supportedContent.contains(beacon.gameId);
    final gameName = switch (beacon.gameId) {
      'magical_athlete' => '胡闹运动会',
      'splendor_duel' => '璀璨宝石对决',
      _ => '新版内容',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PosterCard(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                const ArtSlot(
                  assetId: 'ui/avatar_player',
                  size: 42,
                  circle: true,
                  label: '房主头像',
                  icon: Icons.person_outline,
                ),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: ArtSlot(
                    assetId: 'ui/role_host',
                    size: 22,
                    label: '房主',
                    icon: Icons.star_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    beacon.roomName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosterText.body.copyWith(fontWeight: FontWeight.w900, fontSize: 15),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '房主 ${beacon.hostNick} · $gameName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosterText.caption.copyWith(color: Poster.cap),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            PosterPill(
              text: '${beacon.playerCount}/${beacon.maxPlayers}',
              dotColor: Poster.blue,
            ),
            const SizedBox(width: 6),
            PosterMiniButton(
              label: compatible ? '加入' : '需更新',
              primary: true,
              enabled: !busy && compatible,
              onTap: busy || !compatible ? null : () => store.joinBeacon(beacon),
            ),
          ],
        ),
      ),
    );
  }
}
