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
///
/// Bug fix 2026-12-22 (evan: on iOS a book "goes back to the beginning for a
/// brief second and then resumes where it was"). Loading at a position is not
/// the same as being there: just_audio's iOS side reports 0 until its first
/// seek lands, and when it is already set to play it does so as `buffering`,
/// not `loading`. So a position asked for ([set], [beginLoad]) is returned
/// until the player reports one near it.
class LivePositionTracker {
  LivePositionTracker({DateTime Function() now = DateTime.now}) : _now = now;

  final DateTime Function() _now;

  /// How far around the requested position counts as having arrived. Wider
  /// after it, since playback moves on between reads.
  static const _before = 5.0;
  static const _after = 15.0;

  /// How long the player may be `ready` somewhere else before it is believed:
  /// the seek was then really ignored, and it plays from where it says.
  static const _grace = Duration(seconds: 5);

  double? _last;
  bool _awaitingTarget = false;
  DateTime? _readyElsewhereSince;
  int _loadId = 0;
  bool _loading = false;

  /// The last trusted position, if any.
  double? get last => _last;

  /// Returns the position to use for [state], given a reader for the
  /// player's own (possibly stale) position.
  double read(ProcessingState state, double Function() raw) {
    final last = _last;
    // Mid-load the state can still be the previous source's.
    if (_loading && last != null) return last;
    switch (state) {
      case ProcessingState.idle:
      case ProcessingState.loading:
        return last ?? raw();
      case ProcessingState.completed:
        _arrived();
        return _last = raw();
      case ProcessingState.ready:
      case ProcessingState.buffering:
        final position = raw();
        if (_awaitingTarget && last != null) {
          final near =
              position >= last - _before && position <= last + _after;
          if (!near && !_graceOver(state)) return last;
          _arrived();
        }
        return _last = position;
    }
  }

  /// Only `ready` counts: a slow server can keep it buffering for minutes.
  bool _graceOver(ProcessingState state) {
    if (state != ProcessingState.ready) return false;
    final since = _readyElsewhereSince ??= _now();
    return _now().difference(since) >= _grace;
  }

  void _arrived() {
    _awaitingTarget = false;
    _readyElsewhereSince = null;
  }

  /// Records a position set on purpose (a load or a seek), which is right
  /// even before the player reports it.
  void set(double seconds) {
    _last = seconds;
    _awaitingTarget = true;
    _readyElsewhereSince = null;
  }

  /// Starts a load at [seconds]. Pass the returned id to [endLoad] when it
  /// finishes or fails; a newer load makes it a no-op.
  int beginLoad(double seconds) {
    set(seconds);
    _loading = true;
    return ++_loadId;
  }

  void endLoad(int id) {
    if (id == _loadId) _loading = false;
  }
}
