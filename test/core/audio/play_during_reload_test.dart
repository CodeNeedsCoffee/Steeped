import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart' // ignore: depend_on_referenced_packages
    show ProcessingStateMessage;
import 'package:steeped/core/audio/steeped_audio_handler.dart';

import '../../support/fake_audio_platform.dart';

/// Found on a Pixel 8 Pro, 2026-12-22: pausing while reconnecting and then
/// pressing play left every later reload failing with "Loading interrupted".
/// Play makes just_audio create a new native player, and a load that arrives
/// while it does breaks the player for good.
void main() {
  late FakeIosPlatform platform;
  late SteepedAudioHandler handler;
  late List<bool> playing;
  late StreamSubscription<void> sub;

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 300));
  Future<void> load(double position) => handler.loadItem(
    item: fakeBook,
    sourceUris: [Uri.parse('https://example.test/f')],
    startPosition: position,
  );

  /// Play, then the reload while the native player is still being created.
  Future<void> playThenLoad() async {
    platform.initTime = const Duration(milliseconds: 100);
    unawaited(handler.play());
    await Future<void>.delayed(const Duration(milliseconds: 30));
    await load(700);
  }

  setUp(() async {
    platform = installFakeIosPlatform();
    handler = SteepedAudioHandler();
    await load(600);
    unawaited(handler.play());
    await settle();
    // The stream breaks, and the listener pauses.
    platform.player.send(ProcessingStateMessage.idle, Duration.zero);
    await settle();
    await handler.pause();
    playing = [];
    sub = handler.playbackState
        .map((s) => s.playing)
        .distinct()
        .listen(playing.add);
  });
  tearDown(() => sub.cancel());

  test('play followed at once by a reload plays', () async {
    await playThenLoad();
    await settle();

    expect(handler.player.playing, isTrue);
    expect(platform.player.plays, greaterThan(0));
    expect(handler.globalPositionSeconds, closeTo(700, 5));
    // Never a pause in between: recovery would take it for the listener's.
    expect(playing, [false, true]);
  });

  test('a pause during that reload is kept', () async {
    final reload = playThenLoad();
    await Future<void>.delayed(const Duration(milliseconds: 160));
    await handler.pause();
    await reload;
    await settle();

    expect(handler.player.playing, isFalse);
    expect(playing.last, isFalse);
  });

  test('stop during that reload is kept', () async {
    final reload = playThenLoad().then((_) {}, onError: (_) {});
    await Future<void>.delayed(const Duration(milliseconds: 160));
    await handler.stop();
    await reload;
    await settle();

    expect(handler.player.playing, isFalse);
    expect(playing.last, isFalse);
  });
}
