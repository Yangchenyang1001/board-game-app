/// 应用入口：初始化绑定 → 加载规则资产/设置 → 茶杯头主题 MaterialApp。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'state/app_store.dart';
import 'theme/cuphead_theme.dart';
import 'ui/game_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  final store = await AppStore.create();
  runApp(BoardGameApp(store: store));
}

class BoardGameApp extends StatelessWidget {
  const BoardGameApp({super.key, required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return StoreScope(
      store: store,
      child: MaterialApp(
        title: '局域网桌游派对',
        debugShowCheckedModeBanner: false,
        theme: cupheadTheme(),
        home: const RootRouter(),
      ),
    );
  }
}
