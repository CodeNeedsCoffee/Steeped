import 'package:just_audio/just_audio.dart';

/// Remembers the last playback position that can be trusted, for the moments
/// when `just_audio` itself reports a stale one.
///
/// Bug fix 2026-12-14 (evan: after a stream error the book "pauses for a
/// couple of seconds and then starts playing from wherever I was when I hit
/// play"). `AudioPlayer.position` only extrapolates from the last playback
/// event while the player is playing and `ready`. Once a source error drops
/// it to `idle`, it returns that event's raw position instead, and during
/// steady playback the last event is usually the one sent when play was
/// pressed, minutes earlier. Error recovery read that value as its resume
/// point, and the progress sync could save it to the server too.
///
/// Positions read while `ready` or `buffering` are accurate, so they are
/// recorded; while `idle` or `loading` the recorded one is returned instead.
class LivePositionTracker {
  double? _last;

  /// The last trusted position, if any.
  double? get last => _last;

  /// Returns the position to use for [state], given a reader for the
  /// player's own (possibly stale) position.
  double read(ProcessingState state, double Function() raw) {
    switch (state) {
      case ProcessingState.ready:
      case ProcessingState.buffering:
      case ProcessingState.completed:
        return _last = raw();
      case ProcessingState.idle:
      case ProcessingState.loading:
        return _last ?? raw();
    }
  }

  /// Records a position set on purpose (a load or a seek), which is right
  /// even before the player reports it.
  void set(double seconds) => _last = seconds;
}
