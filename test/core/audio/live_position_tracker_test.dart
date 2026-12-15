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
}
