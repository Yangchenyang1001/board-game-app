import 'dart:math';
import 'package:boardgame_app/state/app_store.dart';
import 'package:boardgame_app/state/scene_deck.dart';
import 'package:boardgame_app/sfx/sfx.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Match extends AppStore {
  _Match(super.prefs);
  int id = 0;
  @override
  Map<String, Object?> get lobby => {'match_id': 'game-$id'};
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Every picture appears once per shuffle and the boundary never repeats',
      () {
    for (final n in [3, 5]) {
      final bag = SceneDeck(n, random: Random(9));
      int? prev;
      for (var cycle = 0; cycle < 100; cycle++) {
        final batch = List.generate(n, (_) => bag.draw());
        expect(batch.first, isNot(prev));
        expect(batch.toSet(), {for (var i = 1; i <= n; i++) i});
        prev = batch.last;
      }
    }
  });

  test('Scenes survive reconnect and audio preferences survive restart',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = _Match(prefs);
    final art = store.gamePicture('M');
    expect(store.gamePicture('M'), art);
    expect(store.gamePicture('S'), startsWith('assets/compact/S'));
    store.id++;
    expect(store.gamePicture('M'), isNot(art));
    store.setAudio(sound: .3, music: .1, haptic: false, reduce: true);
    await store.setMuted(true);
    final next = _Match(prefs);
    expect(next.gamePicture('M'), art);
    expect(next.sfx.muted, isTrue);
    expect(next.sfx.musicVolume, .1);
    expect(next.sfx.volume, .3);
    expect(next.sfx.haptics, isFalse);
    expect(next.reduceMotion, isTrue);
    store.dispose();
    next.dispose();
  });

  test('Repeated state updates do not restart music, mute stops all playback',
      () async {
    const channel = MethodChannel('boardgame/sfx');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final audio = Sfx()..haptics = false;
    audio.scene('home');
    audio.scene('home');
    audio.scene('race');
    await audio.play(SfxKind.card);
    audio.muted = true;
    audio.scene('race');
    await audio.play(SfxKind.dice);
    expect(calls.map((e) => e.method), ['music', 'music', 'play', 'music']);
    expect(calls.last.arguments['volume'], 0);
    audio.dispose();
  });
}
