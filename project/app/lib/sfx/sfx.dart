/// 极简合成音效（无外部音频资产）：用系统提示音占位 + 静音开关。
/// 真实音频资产为 TBD（发布前替换）；此处保证静音开关与调用点就绪。
library;

import 'package:flutter/services.dart';

enum SfxKind { tap, join, error, win, dice, card }

class Sfx {
  bool muted = false;

  void play(SfxKind kind) {
    if (muted) return;
    // 轻量触觉/系统反馈占位；不同事件用不同系统音。
    switch (kind) {
      case SfxKind.tap:
        SystemSound.play(SystemSoundType.click);
      case SfxKind.join:
      case SfxKind.card:
        SystemSound.play(SystemSoundType.click);
      case SfxKind.dice:
        HapticFeedback.mediumImpact();
      case SfxKind.win:
        HapticFeedback.heavyImpact();
      case SfxKind.error:
        HapticFeedback.vibrate();
    }
  }

  void dispose() {}
}
