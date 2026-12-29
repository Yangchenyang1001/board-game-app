/// 应用入口：初始化绑定 → 加载规则资产/设置 → 编辑海报风界面主题 MaterialApp（动效与贴图沿用茶杯头风）。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'state/app_store.dart';
import 'theme/poster_theme.dart';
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
        title: '摆局 TableUp',
        debugShowCheckedModeBanner: false,
        navigatorObservers: [appRouteObserver],
        theme: posterTheme(),
        builder: (context, child) {
          final media = MediaQuery.of(context);
          final reduce = StoreScope.of(context).reduceMotion;
          if (!reduce || media.disableAnimations) return child!;
          return MediaQuery(
              data: media.copyWith(disableAnimations: true), child: child!);
        },
        home: const RootRouter(),
      ),
    );
  }
}

/// 全局主题：编辑海报风（界面）——橙底、纸面板圆角 14、墨边 2.5、深色墨线文字。
/// 具体的对局贴图/动效沿用茶杯头风格（见 docs/05-design/ui-style-spec.md §1 注）。
ThemeData posterTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: Poster.ink,
    onPrimary: Poster.cream,
    secondary: Poster.orange,
    onSecondary: Poster.ink,
    error: Poster.accent,
    onError: Poster.cream,
    surface: Poster.orange,
    onSurface: Poster.ink,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Poster.orange,
    fontFamily: PosterText.bodyFamily,
    fontFamilyFallback: PosterText.bodyFallback,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: Poster.ink,
      displayColor: Poster.ink,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Poster.paper,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Poster.radiusPanel),
        side: const BorderSide(color: Poster.ink, width: Poster.border),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Poster.paper,
      elevation: 0,
      showDragHandle: false,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Poster.ink,
      contentTextStyle: TextStyle(
        fontFamily: PosterText.bodyFamily,
        fontFamilyFallback: PosterText.bodyFallback,
        fontSize: 13,
        height: 1.4,
        fontWeight: FontWeight.w700,
        color: Poster.cream,
      ),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dividerColor: Poster.ink.withValues(alpha: 0.18),
  );
}
