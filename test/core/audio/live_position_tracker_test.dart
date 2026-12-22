import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:steeped/core/audio/live_position_tracker.dart';

void main() {
  test('keeps the live position when the player errors to idle', () {
    final tracker = LivePositionTracker();
    // Playing from 100s (where play was pressed) up to 400s.
    expect(tracker.read(ProcessingState.ready, () => 100), 100);
    expect(tracker.read(ProcessingState.ready, () => 400), 400);
    // Source error: just_audio now reports the stale event position, 100s.
    expect(tracker.read(ProcessingState.idle, () => 100), 400);
    expect(tracker.read(ProcessingState.loading, () => 0), 400);
  });

  test('buffering positions are trusted', () {
    final tracker = LivePositionTracker();
    tracker.read(ProcessingState.ready, () => 50);
    expect(tracker.read(ProcessingState.buffering, () => 75), 75);
    expect(tracker.read(ProcessingState.idle, () => 0), 75);
  });

  test('a load or seek target wins until the player catches up', () {
    final tracker = LivePositionTracker()..set(900);
    expect(tracker.read(ProcessingState.loading, () => 0), 900);
    expect(tracker.read(ProcessingState.ready, () => 901), 901);
  });

  test('with nothing recorded yet it falls back to the player', () {
    expect(LivePositionTracker().read(ProcessingState.idle, () => 12), 12);
  });

  group('iOS load at 900s', () {
    test('already playing: 0 reported as buffering is not shown', () {
      final tracker = LivePositionTracker();
      final load = tracker.beginLoad(900);
      expect(tracker.read(ProcessingState.loading, () => 0), 900);
      expect(tracker.read(ProcessingState.buffering, () => 0), 900);
      tracker.endLoad(load);
      expect(tracker.read(ProcessingState.buffering, () => 0), 900);
      expect(tracker.read(ProcessingState.ready, () => 0), 900);
      expect(tracker.read(ProcessingState.ready, () => 900.4), 900.4);
      // Arrived: from here on the player is believed again.
      expect(tracker.read(ProcessingState.ready, () => 950), 950);
    });

    test('reloading in place: the old source does not end the hold', () {
      final tracker = LivePositionTracker()
        ..read(ProcessingState.ready, () => 900);
      final load = tracker.beginLoad(900);
      // Still the old source, paused at exactly the requested position.
      expect(tracker.read(ProcessingState.ready, () => 900), 900);
      expect(tracker.read(ProcessingState.buffering, () => 0), 900);
      tracker.endLoad(load);
      expect(tracker.read(ProcessingState.buffering, () => 0), 900);
    });

    test('an error before arriving still resumes from 900', () {
      final tracker = LivePositionTracker();
      tracker.endLoad(tracker.beginLoad(900));
      tracker.read(ProcessingState.buffering, () => 0);
      expect(tracker.read(ProcessingState.idle, () => 0), 900);
    });

    test('a superseded load does not end the newer one', () {
      final tracker = LivePositionTracker();
      final first = tracker.beginLoad(100);
      tracker.beginLoad(900);
      tracker.endLoad(first);
      expect(tracker.read(ProcessingState.ready, () => 100), 900);
    });
  });

  test('a player that really is elsewhere is believed after 5 seconds', () {
    var now = DateTime(2026);
    final tracker = LivePositionTracker(now: () => now)..set(900);
    // Buffering, however long, proves nothing.
    tracker.read(ProcessingState.buffering, () => 0);
    now = now.add(const Duration(minutes: 2));
    expect(tracker.read(ProcessingState.ready, () => 1), 900);
    now = now.add(const Duration(seconds: 4));
    expect(tracker.read(ProcessingState.ready, () => 5), 900);
    now = now.add(const Duration(seconds: 2));
    expect(tracker.read(ProcessingState.ready, () => 7), 7);
  });

  test('skipping back and starting over are shown at once', () {
    final tracker = LivePositionTracker()..set(900);
    tracker.read(ProcessingState.ready, () => 900);
    tracker.set(870);
    expect(tracker.read(ProcessingState.ready, () => 870), 870);
    tracker.set(0);
    expect(tracker.read(ProcessingState.ready, () => 0), 0);
  });
}
