/// 合成音效：Android 侧用原生 AudioTrack 生成短提示音（无外部音频资产），
/// 桌面/测试/无原生通道时回退为系统点击音与轻触反馈。
library;

import 'package:flutter/services.dart';

enum SfxKind { tap, join, error, win, dice, card }

class Sfx {
  static const MethodChannel _channel = MethodChannel('boardgame/sfx');

  bool muted = false;

  Future<void> play(SfxKind kind) async {
    if (muted) return;
    // 触觉反馈保留；音色由原生通道播放。
    switch (kind) {
      case SfxKind.tap:
      case SfxKind.join:
      case SfxKind.card:
        break;
      case SfxKind.dice:
        HapticFeedback.mediumImpact();
      case SfxKind.win:
        HapticFeedback.heavyImpact();
      case SfxKind.error:
        HapticFeedback.vibrate();
    }
    await _native(kind);
  }

  Future<void> _native(SfxKind kind) async {
    try {
      await _channel.invokeMethod<void>('play', {'kind': kind.name});
    } catch (_) {
      // 无原生通道（测试/桌面）或原生不可用时的兜底。
      switch (kind) {
        case SfxKind.tap:
        case SfxKind.join:
        case SfxKind.card:
          SystemSound.play(SystemSoundType.click);
        case SfxKind.dice:
        case SfxKind.win:
        case SfxKind.error:
          SystemSound.play(SystemSoundType.alert);
      }
    }
  }

  void dispose() {}
}
