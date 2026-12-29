/// 合成音效：Android 侧用原生 AudioTrack 生成短提示音（无外部音频资产），
/// 桌面/测试/无原生通道时回退为系统点击音与轻触反馈。
library;

import 'dart:async';

import 'package:flutter/services.dart';

enum SfxKind { tap, join, error, win, dice, card }

class Sfx {
  static const MethodChannel _channel = MethodChannel('boardgame/sfx');

  bool muted = false;
  bool haptics = true;
  double volume = .45;
  double musicVolume = .2;
  (String, double)? _playing;
  final _clock = Stopwatch()..start();
  int _lastMs = -1000;
  SfxKind? _last;

  void scene(String name) {
    final next = (name, muted ? 0.0 : musicVolume);
    if (_playing == next) return;
    _playing = next;
    unawaited(_music(next));
  }

  Future<void> _music((String, double) state) async {
    try {
      await _channel
          .invokeMethod<void>('music', {'scene': state.$1, 'volume': state.$2});
    } on MissingPluginException {
      // The preview runner and non-Android platforms have no music channel.
    } on PlatformException {
      // Playback failures must not interrupt an active match.
    }
  }

  Future<void> play(SfxKind kind) async {
    if (muted) return;
    final now = _clock.elapsedMilliseconds;
    final elapsed = now - _lastMs;
    if (kind == _last && elapsed < (kind == SfxKind.dice ? 300 : 60)) return;
    if (elapsed < 65 && kind == SfxKind.tap) return;
    _lastMs = now;
    _last = kind;
    if (haptics) {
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
    }
    if (volume > 0) await _native(kind);
  }

  Future<void> _native(SfxKind kind) async {
    try {
      await _channel
          .invokeMethod<void>('play', {'kind': kind.name, 'volume': volume});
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

  void dispose() {
    if (_playing != null) unawaited(_music(('off', 0)));
    _clock.stop();
  }
}
