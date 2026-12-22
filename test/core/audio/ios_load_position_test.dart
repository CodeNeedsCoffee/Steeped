import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/core/audio/steeped_audio_handler.dart';

import '../../support/fake_audio_platform.dart';

void main() {
  test('loading at 600s on iOS never shows the beginning', () async {
    installFakeIosPlatform();
    final handler = SteepedAudioHandler();
    final shown = <double>[];
    final lockScreen = <double>[];
    Future<void> load() => handler.loadItem(
      item: fakeBook,
      sourceUris: [Uri.parse('https://example.test/f')],
      startPosition: 600,
    );
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 300));

    // Opening the book, then reloading it while set to play, as a reconnect
    // does.
    final subs = [
      handler.globalPositionStream.listen(shown.add),
      handler.playbackState
          .skip(1)
          .listen((s) => lockScreen.add(s.updatePosition.inMilliseconds / 1000)),
    ];
    // Before any load the player really is at 0.
    await settle();
    shown.clear();
    lockScreen.clear();
    await load();
    unawaited(handler.play());
    await settle();
    await load();
    await settle();

    expect(shown, isNotEmpty);
    expect(shown, everyElement(greaterThan(590)));
    expect(lockScreen, isNotEmpty);
    expect(lockScreen, everyElement(greaterThan(590)));
    for (final s in subs) {
      await s.cancel();
    }
  });
}
