/// 海报风功能图标：优先加载 assets/art/icons/<name>.png，缺图回退 Material Icons。
/// 30 个语义由图鉴 inventory §1.2 固定；公共组件统一经 [PosterIcon] 输出。
library;

import 'package:flutter/material.dart';

final Map<IconData, String> kPosterIconNames = {
  Icons.arrow_back_rounded: 'back',
  Icons.arrow_back: 'back',
  Icons.arrow_back_outlined: 'back',
  Icons.close: 'close',
  Icons.close_rounded: 'close',
  Icons.home: 'home',
  Icons.home_rounded: 'home',
  Icons.home_outlined: 'home',
  Icons.menu_book_outlined: 'rules',
  Icons.menu_book: 'rules',
  Icons.menu_book_rounded: 'rules',
  Icons.settings: 'settings',
  Icons.settings_outlined: 'settings',
  Icons.settings_rounded: 'settings',
  Icons.logout: 'leave',
  Icons.logout_rounded: 'leave',
  Icons.exit_to_app: 'leave',
  Icons.exit_to_app_rounded: 'leave',
  Icons.add: 'create',
  Icons.add_rounded: 'create',
  Icons.add_circle_outline: 'create',
  Icons.login: 'join',
  Icons.login_rounded: 'join',
  Icons.door_front_door_outlined: 'join',
  Icons.check_circle_outline: 'ready',
  Icons.how_to_reg: 'ready',
  Icons.thumb_up: 'ready',
  Icons.play_arrow: 'start',
  Icons.play_arrow_rounded: 'start',
  Icons.play_circle: 'start',
  Icons.play_circle_fill: 'start',
  Icons.search: 'search',
  Icons.wifi_tethering: 'network',
  Icons.wifi: 'network',
  Icons.sensors: 'network',
  Icons.casino: 'dice',
  Icons.casino_outlined: 'dice',
  Icons.casino_rounded: 'dice',
  Icons.check: 'confirm',
  Icons.check_rounded: 'confirm',
  Icons.check_circle: 'confirm',
  Icons.cancel: 'cancel',
  Icons.cancel_outlined: 'cancel',
  Icons.hourglass_empty: 'wait',
  Icons.hourglass_top: 'wait',
  Icons.hourglass_top_rounded: 'wait',
  Icons.hourglass_bottom: 'wait',
  Icons.sync: 'reconnect',
  Icons.sync_rounded: 'reconnect',
  Icons.autorenew: 'reconnect',
  Icons.volume_up: 'volume',
  Icons.volume_off: 'volume',
  Icons.info_outline: 'info',
  Icons.info: 'info',
  Icons.legend_toggle: 'legend',
  Icons.list_alt: 'legend',
  Icons.format_list_bulleted: 'legend',
  Icons.expand_more: 'expand',
  Icons.expand_less: 'expand',
  Icons.keyboard_arrow_down: 'expand',
  Icons.keyboard_arrow_up: 'expand',
  Icons.sort: 'sort',
  Icons.swap_vert: 'sort',
  Icons.copy: 'copy',
  Icons.refresh: 'refresh',
  Icons.refresh_rounded: 'refresh',
  Icons.replay: 'again',
  Icons.replay_rounded: 'again',
  Icons.meeting_room_outlined: 'lobby',
  Icons.groups_outlined: 'lobby',
  Icons.help_outline: 'help',
  Icons.help: 'help',
  Icons.menu: 'menu',
  Icons.menu_rounded: 'menu',
  Icons.done: 'done',
  Icons.done_all: 'done',
  Icons.task_alt: 'done',
  Icons.block: 'block',
  Icons.do_not_disturb: 'block',
  Icons.remove_circle_outline: 'cancel',
  Icons.search_off: 'search',
  Icons.directions_run_rounded: 'start',
  Icons.terrain_rounded: 'legend',
  Icons.route_outlined: 'legend',
  Icons.campaign_outlined: 'info',
  Icons.arrow_forward_rounded: 'again',
  Icons.warning_amber_rounded: 'block',
  Icons.flag_rounded: 'done',
};

String? posterIconName(IconData? icon) => icon == null ? null : kPosterIconNames[icon];

/// 海报风图标。`name` 为 assets/art/icons/<name>.png 的语义名；未指定时按
/// [icon] 查 [kPosterIconNames]。找不到资源时回退为 Material Icon，保证不崩。
class PosterIcon extends StatelessWidget {
  const PosterIcon({
    super.key,
    this.icon,
    this.name,
    this.size = 20,
    this.color,
    this.semanticLabel,
  });

  final IconData? icon;
  final String? name;
  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final key = name ?? posterIconName(icon);
    if (key == null) {
      return Icon(icon ?? Icons.help_outline, size: size, color: color, semanticLabel: semanticLabel);
    }
    return Image.asset(
      'assets/art/icons/$key.png',
      width: size,
      height: size,
      color: color,
      colorBlendMode: color == null ? null : BlendMode.srcIn,
      filterQuality: FilterQuality.medium,
      semanticLabel: semanticLabel,
      errorBuilder: (_, __, ___) => Icon(icon ?? Icons.help_outline, size: size, color: color, semanticLabel: semanticLabel),
    );
  }
}
