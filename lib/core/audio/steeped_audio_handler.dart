import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

import '../../models/audio_track.dart';
import '../../models/library_item_detail.dart';
import 'car_content_tree.dart';
import 'live_position_tracker.dart';

/// PLAN.md Phase 5.1/5.3/5.4/5.12. Wraps a single `just_audio` [AudioPlayer]
/// with a gapless multi-source playlist (one child per [AudioTrack]) via
/// `setAudioSources` — multi-file books are NOT concatenated server-side
/// (confirmed against
/// `Book.getTracklist()`), so chapter seeking has to map a global (virtual,
/// continuous) timeline position onto `(trackIndex, offsetWithinTrack)`,
/// mirroring the reference app's `PlaybackSession.getCurrentTrackIndex` /
/// `seekPlayer`. `BaseAudioHandler` is what surfaces play/pause/seek to the
/// lock screen and notification (Phase 5.4) and keeps playback alive in the
/// background (5.3) via audio_service's Android foreground service.
///
/// Direct play only — no transcode negotiation (the `/play` session
/// endpoint and its format-compatibility check are deliberately skipped;
/// see PLAN.md Phase 5 notes).
class SteepedAudioHandler extends BaseAudioHandler with SeekHandler {
  SteepedAudioHandler() {
    _player.playbackEventStream.listen(_broadcastState);
    // Keeps [_livePosition] current even when nothing else is reading the
    // position (screen off, no sync tick due), so a source error always
    // finds a position at most a second old. See [LivePositionTracker].
    _player
        .createPositionStream(
          minPeriod: const Duration(seconds: 1),
          maxPeriod: const Duration(seconds: 1),
        )
        .listen((_) => globalPositionSeconds);
    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        // just_audio's `playing` flag only reflects explicit play()/pause()
        // calls — it never auto-flips to false on natural completion, so
        // without this the UI (Now Playing + mini-player, both driven by
        // `isPlayingProvider`) would show the pause icon forever after a
        // book finishes.
        _player.pause();
        onItemFinished?.call();
      }
    });
    // Debugging note (2026-08-03, investigating a "stuck playing" report):
    // just_audio delivers playback-time errors (dropped connection, a
    // rejected/expired stream token) via this dedicated `errorStream`, NOT
    // as a Dart Stream error on `playbackEventStream` (that pattern was
    // removed in just_audio 0.10.0 — see its changelog) — so a plain
    // `.listen(_broadcastState)` above never sees them. `_player.playing`
    // also never auto-flips to false on such an error; it only changes via
    // explicit play()/pause() calls. Without this subscription, an error
    // here is completely invisible: `_broadcastState` keeps re-emitting
    // whatever `playing`/`processingState` were before the error, forever.
    _player.errorStream.listen((e) => onPlayerError?.call(e));
  }

  /// Bug fix 2026-08-05 (evan: audible "staggering" during streamed playback,
  /// alongside a run of `receive timeout` / `Failed host lookup` progress-sync
  /// errors in Settings → Logs). Those two symptoms share one cause: a
  /// self-hosted server reached over WAN that intermittently goes slow or
  /// briefly unresolvable. `just_audio`'s defaults are tuned for short media
  /// on a good connection — 50s of buffer, and only 5s of re-buffer before
  /// resuming after an underrun — so every slow patch drains the buffer and
  /// resumes on a razor-thin margin, which is what "staggering" sounds like:
  /// repeated short stalls rather than one long one.
  ///
  /// An audiobook is low-bitrate and strictly linear, which makes a deep
  /// read-ahead almost free (2 minutes at 128kbps is under 2MB) and highly
  /// effective — it turns a 90-second server hiccup into something the
  /// listener never hears at all. [prioritizeTimeOverSizeThresholds] matters
  /// here: without it ExoPlayer stops filling once its byte target is hit,
  /// capping the read-ahead well below the durations below.
  static const _loadConfiguration = AudioLoadConfiguration(
    androidLoadControl: AndroidLoadControl(
      minBufferDuration: Duration(minutes: 2),
      maxBufferDuration: Duration(minutes: 5),
      // Left at just_audio's default: this one governs how long a *user*
      // waits after pressing play or seeking, so the Phase 5.14 loading
      // indicator shouldn't start lingering because of this fix.
      bufferForPlaybackDuration: Duration(milliseconds: 2500),
      // Deliberately much higher than the 5s default. After an underrun has
      // already happened the connection has proven itself unreliable, so
      // resuming on 5s of audio just queues up the next stall — waiting for
      // 15s trades one slightly longer pause for not stuttering repeatedly.
      bufferForPlaybackAfterRebufferDuration: Duration(seconds: 15),
      targetBufferBytes: 32 * 1024 * 1024,
      prioritizeTimeOverSizeThresholds: true,
      // Keeps recently-played audio around so the small backward jumps this
      // app encourages (the Phase 9.3 configurable back-jump, and
      // [PlaybackController]'s error recovery re-seek) usually resolve out of
      // the existing buffer instead of forcing a fresh range request to the
      // very server that was already struggling.
      backBufferDuration: Duration(seconds: 60),
    ),
    darwinLoadControl: DarwinLoadControl(
      preferredForwardBufferDuration: Duration(minutes: 5),
    ),
  );

  final AudioPlayer _player = AudioPlayer(
    audioLoadConfiguration: _loadConfiguration,
  );
  List<AudioTrack> _tracks = const [];
  final _livePosition = LivePositionTracker();

  /// Counts [loadItem] and [stop] calls, so a load can tell it was replaced.
  int _loadGeneration = 0;

  /// Set while [loadItem] resets a player that was set to play. Reported as
  /// still playing, because a pause means the listener paused.
  bool _playAfterReset = false;

  /// Fired when the loaded item finishes playing entirely — used by
  /// [PlaybackController] to mark-finished / do a final progress sync.
  void Function()? onItemFinished;

  /// Fired on a `just_audio` [PlayerException] during playback (see the
  /// constructor's `errorStream` subscription above). [PlaybackController]
  /// wires this to the log repository so a silent stream failure is at
  /// least visible in Settings → Logs instead of leaving `playing: true`
  /// broadcasting forever with a frozen position.
  void Function(PlayerException)? onPlayerError;

  /// PLAN.md Phase 10.1/10.4: set once from `main.dart` after a
  /// [ProviderContainer] exists — this handler is constructed before
  /// `runApp`/`ProviderScope`, so it can't reach Riverpod providers on its
  /// own at construction time.
  CarContentTree? contentTree;

  /// PLAN.md Phase 9.3's configurable jump interval, kept in sync by
  /// [PlaybackController] listening on `appSettingsProvider` -- without
  /// this, [fastForward]/[rewind] (the lock-screen, notification, and car
  /// skip buttons) always jumped a hardcoded 30s regardless of what the
  /// user configured, while the in-app buttons already respected it. Same
  /// "handler can't reach Riverpod on its own" reason as [contentTree].
  int jumpBackSeconds = 30;
  int jumpForwardSeconds = 30;

  /// Whether the lock-screen/notification expose a seek bar
  /// (`AppSettings.allowSeekOnMediaControls`).
  bool allowSeekOnMediaControls = true;

  /// The last speed the user picked, persisted via `AppSettings` and kept
  /// in sync by [PlaybackController] the same way as [jumpForwardSeconds]
  /// -- without this, every freshly loaded item started back at 1.0x
  /// because a new `AudioPlayer`/session has no memory of a prior choice.
  double playbackSpeed = 1.0;

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    return contentTree?.getChildren(parentMediaId) ?? const [];
  }

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    await contentTree?.play(mediaId);
  }

  @override
  Future<void> playFromSearch(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    await contentTree?.playFromSearch(query);
  }

  AudioPlayer get player => _player;
  List<AudioTrack> get tracks => _tracks;

  /// [sourceUris] must be the same length/order as `item.tracks` — the
  /// caller ([PlaybackController]) decides whether those point at remote
  /// streaming URLs or downloaded local files (PLAN.md Phase 6.6); this
  /// handler doesn't know or care which.
  Future<void> loadItem({
    required LibraryItemDetail item,
    required List<Uri> sourceUris,
    double startPosition = 0,
    Uri? artUri,
  }) async {
    _tracks = [...item.tracks]..sort((a, b) => a.index.compareTo(b.index));
    final generation = ++_loadGeneration;

    mediaItem.add(
      MediaItem(
        id: item.id,
        title: item.title,
        artist: item.authorNames.isEmpty ? null : item.authorNames,
        artUri: artUri,
        // Left null rather than the book's total duration -- the OS lock
        // screen/notification only ever shows one elapsed/remaining pair,
        // and `updatePosition` below (see `_broadcastState`) is
        // track-relative (`_player.position`, not the global book
        // position), so pairing it with the book's total duration produced
        // a nonsensical "remaining" time (book total minus chapter
        // elapsed). `_broadcastState` fills this in with the current
        // track's real duration on the first playback event and keeps it
        // in sync as tracks change.
      ),
    );

    // Bug fix 2026-09-24 (evan: resuming a book briefly flashed "Opening
    // Credits"/0:00 before snapping to the real position — reproduced on
    // video). `setAudioSources` with no initial-position args always
    // prepares at track 0 / position 0 first, and that state is real:
    // `just_audio` broadcasts it immediately, and the Now Playing UI (bound
    // to `globalPositionStream`/`playbackState`) showed it before the old
    // code's separate follow-up `seekToGlobalPosition` call corrected it a
    // moment later. Passing the target track/offset in as
    // `initialIndex`/`initialPosition` instead makes the native prepare
    // call start there directly, so track 0/position 0 is never reported at
    // all -- nothing to flash.
    final (
      initialIndex,
      initialPosition,
    ) = startPosition > 0 && _tracks.isNotEmpty
        ? _trackAndOffsetFor(startPosition)
        : (0, Duration.zero);
    // iOS reports 0 while loading regardless: see [LivePositionTracker].
    final load = _livePosition.beginLoad(startPosition);
    Future<void> setSources() => _player.setAudioSources(
      sourceUris.map(AudioSource.uri).toList(),
      initialIndex: initialIndex,
      initialPosition: initialPosition,
    );
    try {
      try {
        await setSources();
      } on PlayerInterruptedException {
        // A newer load or a stop interrupted this one, as it should.
        if (generation != _loadGeneration) rethrow;
        // Otherwise it met a play() still creating the native player.
        // just_audio 0.10.6 then holds on to that failed player and refuses
        // every later load the same way; only stopping it clears that.
        _playAfterReset = _player.playing;
        await _player.stop();
        if (generation != _loadGeneration) rethrow;
        await setSources();
      }
    } finally {
      _livePosition.endLoad(load);
      if (generation == _loadGeneration && _playAfterReset) {
        unawaited(_player.play());
        _playAfterReset = false;
      }
    }
    await _player.setSpeed(playbackSpeed);
  }

  /// Maps a global timeline position (what chapters are defined in terms
  /// of) onto the correct child track index + offset within it.
  (int, Duration) _trackAndOffsetFor(double seconds) {
    var targetIndex = _tracks.indexWhere((t) => seconds < t.endOffset);
    if (targetIndex == -1) targetIndex = _tracks.length - 1;
    final offsetWithin = (seconds - _tracks[targetIndex].startOffset).clamp(
      0,
      double.infinity,
    );
    return (targetIndex, Duration(milliseconds: (offsetWithin * 1000).round()));
  }

  Future<void> seekToGlobalPosition(double seconds) async {
    if (_tracks.isEmpty) return;
    final (index, offset) = _trackAndOffsetFor(seconds);
    _livePosition.set(seconds);
    await _player.seek(offset, index: index);
  }

  /// Current position across the whole concatenated playlist, in seconds.
  ///
  /// Goes through [LivePositionTracker]: after a stream error `just_audio`
  /// reports a stale position (often where play was pressed), and error
  /// recovery and progress sync both read this.
  double get globalPositionSeconds =>
      _livePosition.read(_player.processingState, _rawGlobalPositionSeconds);

  double get _currentTrackStart {
    if (_tracks.isEmpty) return 0;
    final index = _player.currentIndex ?? 0;
    return (index < _tracks.length ? _tracks[index] : _tracks.last).startOffset;
  }

  /// [globalPositionSeconds] within the current track, for the lock screen,
  /// so it doesn't show the 0 iOS reports during a load either.
  Duration get _trackPosition {
    final seconds = globalPositionSeconds - _currentTrackStart;
    return seconds <= 0
        ? Duration.zero
        : Duration(milliseconds: (seconds * 1000).round());
  }

  double _rawGlobalPositionSeconds() {
    return _currentTrackStart + _player.position.inMilliseconds / 1000;
  }

  Stream<double> get globalPositionStream =>
      _player.positionStream.map((_) => globalPositionSeconds);

  Future<void> jumpBy(double deltaSeconds) {
    return seekToGlobalPosition(
      (globalPositionSeconds + deltaSeconds).clamp(0, double.infinity),
    );
  }

  @override
  Future<void> play() async {
    // [loadItem] is about to do it, and doing it now would break its load.
    if (_playAfterReset) return;
    await _player.play();
  }

  @override
  Future<void> pause() async {
    if (_playAfterReset) {
      _playAfterReset = false;
      _broadcastState(_player.playbackEvent);
    }
    await _player.pause();
  }

  @override
  Future<void> stop() async {
    _loadGeneration++;
    _playAfterReset = false;
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) {
    // Track-relative, like the position the lock screen shows.
    _livePosition.set(
      _currentTrackStart + position.inMilliseconds / Duration.millisecondsPerSecond,
    );
    return _player.seek(position);
  }

  /// Player volume 0..1; used by the sleep timer's fade-out.
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> fastForward() => jumpBy(jumpForwardSeconds.toDouble());

  @override
  Future<void> rewind() => jumpBy(-jumpBackSeconds.toDouble());

  /// Replay-style icons (evan's request, 2026-09-24) in place of
  /// `audio_service`'s built-in `MediaControl.rewind`/`.fastForward`
  /// (double-triangle `audio_service_fast_rewind`/`_fast_forward`
  /// drawables) -- `ic_replay`/`ic_replay_forward` are rendered from the
  /// same Material Icons font Flutter uses in-app (`Icons.replay`, plain
  /// and horizontally mirrored), so the lock-screen/notification controls
  /// visually match the in-app jump buttons. Android-only: `androidIcon` is
  /// inert on iOS, which always renders its own system skip-interval icon
  /// via `MPRemoteCommandCenter` regardless of what's set here.
  static const _rewindControl = MediaControl(
    androidIcon: 'drawable/ic_replay',
    label: 'Rewind',
    action: MediaAction.rewind,
  );
  static const _fastForwardControl = MediaControl(
    androidIcon: 'drawable/ic_replay_forward',
    label: 'Fast Forward',
    action: MediaAction.fastForward,
  );

  void _broadcastState(PlaybackEvent event) {
    final playing = _player.playing || _playAfterReset;
    // Keeps the lock-screen/notification duration matched to whichever
    // track is currently playing (see the note in loadItem) -- tracks
    // don't map 1:1 onto `BookChapter`s necessarily, but they're the same
    // unit `updatePosition` below is already relative to, so this at least
    // keeps position and duration internally consistent rather than mixing
    // a track-relative position with the whole book's duration.
    final currentItem = mediaItem.value;
    if (currentItem != null &&
        event.duration != null &&
        currentItem.duration != event.duration) {
      mediaItem.add(currentItem.copyWith(duration: event.duration));
    }
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          _rewindControl,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.stop,
          _fastForwardControl,
        ],
        systemActions: allowSeekOnMediaControls
            ? const {MediaAction.seek}
            : const <MediaAction>{},
        androidCompactActionIndices: const [0, 1, 3],
        processingState:
            const {
              ProcessingState.idle: AudioProcessingState.idle,
              ProcessingState.loading: AudioProcessingState.loading,
              ProcessingState.buffering: AudioProcessingState.buffering,
              ProcessingState.ready: AudioProcessingState.ready,
              ProcessingState.completed: AudioProcessingState.completed,
            }[_player.processingState] ??
            AudioProcessingState.idle,
        playing: playing,
        updatePosition: _trackPosition,
        speed: _player.speed,
        queueIndex: event.currentIndex,
      ),
    );
  }
}
