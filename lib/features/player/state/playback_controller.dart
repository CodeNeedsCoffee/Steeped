import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart'
    show AudioPlayer, PlayerException, PlayerInterruptedException;

import '../../../core/audio/audio_handler_provider.dart';
import '../../../core/audio/steeped_audio_handler.dart';
import '../../../core/logging/log_repository.dart';
import '../../../core/network/audio_stream_url.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/network/cellular_gate.dart';
import '../../../core/network/cover_image_url.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/stream_readiness.dart';
import '../../../models/audio_track.dart';
import '../../../models/bookmark.dart';
import '../../../models/library_browse.dart';
import '../../../models/library_item_detail.dart';
import '../../../models/podcast_episode.dart';
import '../../auth/data/token_refresh_coordinator.dart';
import '../../auth/state/session_controller.dart';
import '../../auth/state/session_state.dart';
import '../../downloads/state/download_controller.dart';
import '../../library/state/library_providers.dart';
import '../../localmedia/state/local_media_providers.dart';
import '../../settings/data/app_settings.dart';
import '../../settings/state/settings_providers.dart';
import '../../stats/state/stats_providers.dart';
import '../data/bookmark_repository.dart';
import '../data/listening_session_repository.dart';
import '../data/progress_repository.dart';
import '../data/sleep_timer_logic.dart';
import 'listening_session_tracker.dart';
import 'pending_sync_controller.dart';

final progressRepositoryProvider = Provider<ProgressRepository>((ref) {
  return ProgressRepository(ref.watch(dioProvider));
});

final bookmarkRepositoryProvider = Provider<BookmarkRepository>((ref) {
  return BookmarkRepository(ref.watch(dioProvider));
});

/// PLAN.md Phase 5.8: bookmarks for one library item. Callers invalidate
/// `bookmarksProvider(libraryItemId)` after a create/delete to refetch —
/// cheap since the list is small and only fetched while the sheet is open.
final bookmarksProvider = FutureProvider.autoDispose
    .family<List<Bookmark>, String>((ref, libraryItemId) {
      return ref
          .watch(bookmarkRepositoryProvider)
          .fetchBookmarks(libraryItemId);
    });

/// The item currently loaded into the player, or null if nothing is
/// playing — drives whether the mini-player shows at all.
final currentPlaybackItemProvider = StateProvider<LibraryItemDetail?>(
  (ref) => null,
);

/// PLAN.md Phase 5.14: the id of whatever [PlaybackController.playItem] /
/// [PlaybackController.playEpisode] / [PlaybackController.playLocalMedia] is
/// currently fetching/loading, or null. Keyed the same way as
/// [LibraryItemDetail.downloadId] (plain item id, or `id::episodeId` for a
/// podcast episode) so a Play button anywhere can show its own loading state
/// instead of appearing to do nothing during the network-fetch-then-buffer
/// gap before audio actually starts.
final playbackLoadingIdProvider = StateProvider<String?>((ref) => null);

/// True while [PlaybackController._recoverFromPlayerError] is actively
/// retrying a dropped stream (stale token, network blip, server restart —
/// see that method's doc comment). Surfaced on Now Playing's play/pause
/// button via the same [PlaybackLoadingBadge] the Phase 5.14 loading spinner
/// uses, so an automatic reconnect shows visible feedback instead of
/// silently retrying with the button just sitting there.
final isReconnectingProvider = StateProvider<bool>((ref) => false);

/// What Now Playing should say about a stream that isn't coming back quickly.
enum ReconnectNotice {
  none,

  /// Waiting on the server for more than a few seconds, still trying.
  waiting,

  /// Automatic recovery gave up; only pressing play will try again.
  failed,
}

final reconnectNoticeProvider = StateProvider<ReconnectNotice>(
  (ref) => ReconnectNotice.none,
);

final playbackPositionProvider = StreamProvider<double>((ref) {
  return ref.watch(audioHandlerProvider).globalPositionStream;
});

final isPlayingProvider = StreamProvider<bool>((ref) {
  return ref.watch(audioHandlerProvider).playbackState.map((s) => s.playing);
});

/// PLAN.md Phase 9.3: backs the "scale elapsed time by speed" display
/// option — needs the live speed, not just the value the speed dropdown
/// last set locally.
final playbackSpeedProvider = StreamProvider<double>((ref) {
  return ref
      .watch(audioHandlerProvider)
      .playbackState
      .map((s) => s.speed == 0 ? 1.0 : s.speed);
});

/// PLAN.md Phase 5.7/9.3: time left on an active sleep timer, or null if
/// none is running. A real, working (if basic) timer — manual duration
/// only; end-of-chapter/shake-to-reset/fade-out are still deferred.
final sleepTimerRemainingProvider = StateProvider<Duration?>((ref) => null);

/// True while the running sleep timer stops at the end of the current
/// chapter rather than after a fixed duration.
final sleepTimerEndOfChapterProvider = StateProvider<bool>((ref) => false);

/// True after a sleep timer has fired and until it is restarted or
/// dismissed; Now Playing offers restart/extend while this is set.
final sleepTimerFiredProvider = StateProvider<bool>((ref) => false);

/// PLAN.md Phase 5.9: syncs progress every 15s while playing (no
/// metered/unmetered throttling like the reference app does — deferred,
/// not core to proving playback works) plus on every pause.
///
/// The sync timer is driven by [SteepedAudioHandler.playbackState]'s
/// `playing` flag rather than by explicit start/stop calls from [pause]/
/// [resume] — those only fire for in-app UI taps. A hardware media button,
/// the notification's pause action, or a headset button all call the
/// handler's `pause()`/`play()` directly (that's the whole point of
/// exposing a MediaSession), bypassing this class entirely. Tying the timer
/// to actual playback state means it stops the moment audio actually stops,
/// regardless of what stopped it — a previous version didn't, which let a
/// stale position keep syncing to the server after a hardware pause.
class PlaybackController extends Notifier<void> {
  Timer? _syncTimer;
  Timer? _sleepCountdown;
  StreamSubscription<PlaybackState>? _playbackStateSub;
  bool _wasPlaying = false;

  /// Debugging note (2026-08-03): tracks whether the periodic sync tick
  /// below is seeing real position progress. Reset every time
  /// [_startSyncTimer] (re)starts, so a fresh play always starts from a
  /// clean slate.
  double? _lastSyncedPosition;
  int _staleSyncTicks = 0;

  /// Bounds the auto-retry in [_recoverFromPlayerError].
  ///
  /// Bug fix 2026-08-05 (evan: playback "staggering"). This used to be reset
  /// inside [_startSyncTimer] — which [_recoverFromPlayerError] itself calls
  /// after a successful reload, so every recovery handed itself a fresh
  /// budget and the "bounded to 2 attempts" bound never actually bound
  /// anything. On a flaky connection (the state the log's `receive timeout` /
  /// `Failed host lookup` entries describe) the result was an unbounded
  /// error -> reload -> brief playback -> error loop, each iteration tearing
  /// down and re-preparing the whole ExoPlayer playlist and re-seeking. That
  /// loop *is* the staggering: not one clean failure, but a reload every few
  /// seconds. Now only a genuinely fresh start ([_resetPlaybackHealth], from
  /// the play* entry points and an explicit user [resume]) or a sustained
  /// stretch of healthy playback ([_healthyTicksSinceError]) restores it.
  int _playerErrorRetryCount = 0;

  /// Consecutive advancing sync ticks since the last player error. `just_audio`
  /// can emit several errors for one underlying failure, and a recovered
  /// stream that dies again 5s later is not "recovered" — requiring ~1 minute
  /// of real progress before clearing [_playerErrorRetryCount] is what stops a
  /// half-working stream from cycling forever.
  int _healthyTicksSinceError = 0;

  /// Guards against overlapping recoveries: `errorStream` frequently emits
  /// more than once for a single dropped connection, and each event used to
  /// start its own independent `loadItem` + seek + play sequence racing the
  /// others on the same player.
  bool _recoveryInFlight = false;

  /// Set when a pause is observed (from any source — lockscreen,
  /// notification, headset, in-app) while [_recoveryInFlight] is true.
  /// Consulted by [_runRecovery] right before it would resume playback,
  /// so a user pause issued mid-recovery sticks instead of being silently
  /// overridden once the reconnect finishes. Deliberately does not stop the
  /// recovery itself from running to completion — the reload/fresh-token/
  /// seek work still happens, so a later explicit resume doesn't have to
  /// repeat it.
  bool _recoveryPauseRequested = false;

  /// The loaded stream has failed and must be reloaded before it can play.
  /// The platform player ignores a plain play() in that state, so a play from
  /// anywhere (in-app, lock screen, headset) starts a recovery while this is
  /// set. See [_onPlaybackStateChanged].
  bool _streamBroken = false;

  /// Identifies the current recovery. Starting an item bumps it, so a
  /// recovery still waiting on the previous one stops instead of loading over
  /// the new playback.
  int _recoveryRun = 0;

  /// Whether the current item has loaded at least once. One that never has
  /// gets fewer reloads: see [_maxOpeningRetries].
  bool _hasLoaded = false;

  /// Guards against overlapping progress syncs. The 15s [Timer.periodic]
  /// fires regardless of whether the previous tick's request finished, so a
  /// slow server used to accumulate concurrent in-flight PATCHes — extra load
  /// aimed at the one server the audio stream also needs.
  bool _syncInFlight = false;

  /// Consecutive failed syncs, and how many 15s ticks to skip before trying
  /// again. Retrying a down server every 15s forever accomplishes nothing the
  /// durable queue (PLAN.md Phase 6.7) doesn't already cover, so failures back
  /// off exponentially (15s -> 30s -> 60s -> 120s, capped) instead.
  int _consecutiveSyncFailures = 0;
  int _syncBackoffTicks = 0;

  /// De-noises the log during an outage: without this, one 20-minute bad patch
  /// wrote ~80 near-identical "Sync failed" rows, evicting everything else
  /// from the 500-entry cap and burying whatever actually needed reading.
  String? _lastSyncErrorKind;

  /// When playback last actually stopped (any cause — an explicit [pause],
  /// a hardware/lock-screen button, a sleep timer). See [resume]'s doc
  /// comment for what this guards against.
  DateTime? _pausedAt;

  /// How long a pause has to last before [resume] treats the stream's
  /// baked-in token as possibly stale and proactively refreshes it. Well
  /// under the ~1 hour JWT lifetime the Logs screen's socket-reauth cadence
  /// suggests, so it fires with room to spare — an unnecessary reload here
  /// just costs one brief re-buffer, while missing a genuinely stale token
  /// costs a failed-attempt-and-retry cycle on the very first resume.
  static const _tokenStaleAfterPause = Duration(minutes: 10);

  /// Reports listening time as server listening sessions (History, daily
  /// totals, streak). The progress PATCH below only records the position.
  late final _sessions = ListeningSessionTracker(
    apiOf: () => ref.read(listeningSessionRepositoryProvider),
    pendingOf: () => ref.read(pendingListeningSessionRepositoryProvider),
    hasNetwork: _hasNetwork,
    activeProfileId: () => _activeProfile,
    onSessionEnded: _refreshStats,
    onLiveKeyChanged: (key) =>
        ref.read(liveSessionKeyProvider.notifier).state = key,
  );

  void _refreshStats() {
    ref.invalidate(listeningStatsProvider);
    ref.invalidate(finishedItemsCountProvider);
    ref.invalidate(historyControllerProvider);
  }

  Future<void> _attachSession(LibraryItemDetail item) async {
    if (item.isLocalOnly) return;
    final owner = await _ownerProfileOf(item);
    // Playback may have moved on while the owner was looked up.
    if (ref.read(currentPlaybackItemProvider)?.downloadId != item.downloadId) {
      return;
    }
    _sessions.attach(
      SessionItem(
        libraryItemId: item.id,
        episodeId: item.episodeId,
        title: item.title,
        author: item.authorNames,
        duration: item.duration ?? 0,
      ),
      itemKey: item.downloadId,
      ownerProfileId: owner,
    );
  }

  @override
  void build() {
    _playbackStateSub = _handler.playbackState.listen(_onPlaybackStateChanged);
    // Keeps the lock-screen/notification/car skip buttons, and the speed a
    // freshly loaded item starts at (SteepedAudioHandler can't watch
    // Riverpod providers itself), in sync with settings.
    ref.listen(appSettingsProvider, (_, next) {
      final v = next.valueOrNull ?? const AppSettings();
      _handler.jumpBackSeconds = v.jumpBackSeconds;
      _handler.jumpForwardSeconds = v.jumpForwardSeconds;
      _handler.allowSeekOnMediaControls = v.allowSeekOnMediaControls;
      _handler.playbackSpeed = next.valueOrNull?.playbackSpeed ?? 1.0;
    }, fireImmediately: true);
    ref.onDispose(() {
      _syncTimer?.cancel();
      _sleepCountdown?.cancel();
      _playbackStateSub?.cancel();
    });
  }

  // --- Sleep timer -------------------------------------------------------

  static const _sleepTick = Duration(milliseconds: 250);
  static const _chimeLead = Duration(seconds: 30);

  DateTime? _sleepDeadline;
  double? _sleepChapterEnd;
  Duration _lastSleepDuration = const Duration(minutes: 30);
  bool _chimePlayed = false;
  bool _fadeApplied = false;

  AppSettings get _settings =>
      ref.read(appSettingsProvider).valueOrNull ?? const AppSettings();

  /// The length the running (or last) sleep timer was started with.
  Duration get lastSleepDuration => _lastSleepDuration;

  void startSleepTimer(Duration duration) {
    _stopSleepEngine(restoreVolume: true);
    _lastSleepDuration = duration;
    _sleepDeadline = DateTime.now().add(duration);
    _beginSleepEngine(duration);
  }

  /// Pauses when the current chapter ends (a no-op without chapter data).
  /// Whole minutes (rounded up) of listening left in the current chapter at
  /// the current speed, or null without chapters. Fills the sleep sheet.
  int? chapterMinutesLeft() {
    final item = ref.read(currentPlaybackItemProvider);
    final end = item == null
        ? null
        : chapterEndAt(_handler.globalPositionSeconds, item.chapters);
    if (end == null) return null;
    final speed = _handler.player.speed;
    final left =
        (end - _handler.globalPositionSeconds) / (speed <= 0 ? 1.0 : speed);
    return (left / 60).ceil().clamp(1, 1 << 20);
  }

  void startSleepTimerAtChapterEnd() {
    final item = ref.read(currentPlaybackItemProvider);
    final end = item == null
        ? null
        : chapterEndAt(_handler.globalPositionSeconds, item.chapters);
    if (end == null) return;
    _stopSleepEngine(restoreVolume: true);
    _sleepChapterEnd = end;
    ref.read(sleepTimerEndOfChapterProvider.notifier).state = true;
    _beginSleepEngine(_chapterRemaining() ?? Duration.zero);
  }

  /// Adds [by] (default: the "extend" setting) to the running timer, or
  /// restarts the last duration if the timer has already fired. An
  /// end-of-chapter timer becomes a plain duration timer.
  void extendSleepTimer([Duration? by]) {
    final extra = by ?? Duration(minutes: _settings.sleepExtendMinutes);
    final current = ref.read(sleepTimerRemainingProvider);
    if (current == null) {
      startSleepTimer(extra);
      return;
    }
    startSleepTimer(current + extra);
  }

  /// After a fire: run the previous duration again.
  void restartSleepTimer() => startSleepTimer(_lastSleepDuration);

  void cancelSleepTimer() {
    _stopSleepEngine(restoreVolume: true);
    ref.read(sleepTimerFiredProvider.notifier).state = false;
  }

  void _beginSleepEngine(Duration initialRemaining) {
    ref.read(sleepTimerFiredProvider.notifier).state = false;
    ref.read(sleepTimerRemainingProvider.notifier).state = initialRemaining;
    _chimePlayed = initialRemaining <= _chimeLead;
    _sleepCountdown = Timer.periodic(_sleepTick, (_) => _sleepTickFired());
  }

  void _stopSleepEngine({required bool restoreVolume}) {
    _sleepCountdown?.cancel();
    _sleepCountdown = null;
    _sleepDeadline = null;
    _sleepChapterEnd = null;
    ref.read(sleepTimerRemainingProvider.notifier).state = null;
    ref.read(sleepTimerEndOfChapterProvider.notifier).state = false;
    if (restoreVolume && _fadeApplied) {
      _fadeApplied = false;
      unawaited(_handler.setVolume(1.0));
    }
  }

  Duration? _chapterRemaining() {
    final end = _sleepChapterEnd;
    if (end == null) return null;
    final speed = _handler.player.speed;
    final left = end - _handler.globalPositionSeconds;
    if (left <= 0) return Duration.zero;
    return Duration(
      milliseconds: (left / (speed <= 0 ? 1.0 : speed) * 1000).round(),
    );
  }

  void _sleepTickFired() {
    final Duration remaining;
    if (_sleepChapterEnd != null) {
      remaining = _chapterRemaining() ?? Duration.zero;
    } else {
      final deadline = _sleepDeadline;
      if (deadline == null) return;
      final left = deadline.difference(DateTime.now());
      remaining = left < Duration.zero ? Duration.zero : left;
    }

    final settings = _settings;
    if (remaining <= Duration.zero) {
      unawaited(_fireSleepTimer());
      return;
    }
    if (settings.sleepChime && !_chimePlayed && remaining <= _chimeLead) {
      _chimePlayed = true;
      unawaited(_playChime());
    }
    if (settings.sleepFadeOut && _handler.player.playing) {
      final volume = fadeVolume(
        remaining,
        Duration(seconds: settings.sleepFadeSeconds),
      );
      if (volume < 1.0 || _fadeApplied) {
        _fadeApplied = true;
        unawaited(_handler.setVolume(volume));
      }
    }
    final shown = Duration(seconds: (remaining.inMilliseconds / 1000).ceil());
    final notifier = ref.read(sleepTimerRemainingProvider.notifier);
    if (notifier.state != shown) notifier.state = shown;
  }

  Future<void> _fireSleepTimer() async {
    _stopSleepEngine(restoreVolume: false);
    await pause();
    if (_fadeApplied) {
      _fadeApplied = false;
      await _handler.setVolume(1.0);
    }
    ref.read(sleepTimerFiredProvider.notifier).state = true;
  }

  Future<void> _playChime() async {
    final player = AudioPlayer(
      handleInterruptions: false,
      handleAudioSessionActivation: false,
    );
    try {
      await player.setAsset('assets/audio/sleep_chime.wav');
      await player.play();
    } catch (_) {
      // No audio device (Linux/CI) or asset trouble: the chime is a nicety.
    } finally {
      await player.dispose();
    }
  }

  /// Starts the default-length timer when playback begins inside the
  /// configured daily window and nothing is already running.
  void _maybeAutoStartSleepTimer() {
    final settings = _settings;
    if (!settings.sleepAutoWindow) return;
    if (ref.read(sleepTimerRemainingProvider) != null) return;
    final now = DateTime.now();
    if (!isInAutoSleepWindow(
      now.hour * 60 + now.minute,
      settings.sleepWindowStartMinutes,
      settings.sleepWindowEndMinutes,
    )) {
      return;
    }
    startSleepTimer(Duration(minutes: settings.sleepTimerDefaultMinutes));
  }

  // --- Auto-rewind -------------------------------------------------------

  DateTime? _rewindPausedAt;
  String? _rewindItemId;

  Future<void> _applyAutoRewind() async {
    final pausedAt = _rewindPausedAt;
    _rewindPausedAt = null;
    if (pausedAt == null || _recoveryInFlight) return;
    // A different book was loaded since the pause: this is a fresh start.
    if (ref.read(currentPlaybackItemProvider)?.downloadId != _rewindItemId) {
      return;
    }
    final settings = _settings;
    final rewind = autoRewindFor(
      pausedFor: DateTime.now().difference(pausedAt),
      baseSeconds: settings.autoRewindSeconds,
      scaleUp: settings.autoRewindScale,
    );
    if (rewind == Duration.zero) return;
    await _handler.seekToGlobalPosition(
      rewoundPosition(_handler.globalPositionSeconds, rewind),
    );
  }

  SteepedAudioHandler get _handler => ref.read(audioHandlerProvider);

  void _onPlaybackStateChanged(PlaybackState state) {
    if (state.playing == _wasPlaying) return;
    _wasPlaying = state.playing;
    _sessions.setPlaying(state.playing);
    final item = ref.read(currentPlaybackItemProvider);
    if (item == null) return;
    if (state.playing) {
      if (_recoveryInFlight) {
        _recoveryPauseRequested = false;
        ref.read(isReconnectingProvider.notifier).state = true;
      } else if (_streamBroken) {
        _playerErrorRetryCount = 0;
        unawaited(_recoverFromPlayerError(item));
      }
      _startSyncTimer(item);
      unawaited(_applyAutoRewind());
      _maybeAutoStartSleepTimer();
    } else {
      _pausedAt = DateTime.now();
      if (!_recoveryInFlight) {
        _rewindPausedAt = _pausedAt;
        _rewindItemId = item.downloadId;
      }
      if (_recoveryInFlight) {
        _recoveryPauseRequested = true;
        // Not trying any more, so stop saying so and offer play again.
        ref.read(isReconnectingProvider.notifier).state = false;
        ref.read(reconnectNoticeProvider.notifier).state = ReconnectNotice.none;
      }
      _syncTimer?.cancel();
      _syncTimer = null;
      _sync(item);
      unawaited(_sessions.tick(_handler.globalPositionSeconds));
    }
  }

  /// PLAN.md Phase 6.6: a downloaded copy is preferred over streaming
  /// whenever one exists — not just as an offline fallback, but always,
  /// since it's faster and uses no data. This is also what makes offline
  /// playback genuinely work with zero connectivity: [downloadRepo]
  /// rebuilds the whole playable item from local rows, no network call.
  Future<void> playItem(String itemId, {double? startAt}) async {
    ref.read(playbackLoadingIdProvider.notifier).state = itemId;
    _abandonRecovery();
    _resetPlaybackHealth();
    try {
      final downloadRepo = ref.read(downloadRepositoryProvider);
      final LibraryItemDetail item;
      final List<Uri> sourceUris;
      SessionAuthenticated? session;

      if (await downloadRepo.isDownloaded(itemId)) {
        try {
          await downloadRepo.repairFiles(itemId);
        } catch (e) {
          // The files may well play as they are.
          _log('warning', 'Could not update the files of $itemId: $e');
        }
        final offlineItem = await downloadRepo.buildOfflineItemDetail(itemId);
        final localTracks = await downloadRepo.localTracksFor(itemId);
        if (offlineItem == null ||
            localTracks.isEmpty ||
            localTracks.any((t) => t.localPath == null)) {
          return;
        }
        item = offlineItem;
        sourceUris = localTracks.map((t) => Uri.file(t.localPath!)).toList();
      } else {
        final s = ref.read(sessionControllerProvider);
        if (s is! SessionAuthenticated) return;
        session = s;
        if (await _blockedByCellularSetting()) return;
        final fetched = await ref
            .read(libraryRepositoryProvider)
            .fetchItemDetail(itemId);
        if (fetched.isPodcast || fetched.tracks.isEmpty) return;
        item = fetched;
        sourceUris = _streamSourceUris(fetched.tracks, session);
      }

      ref.read(currentPlaybackItemProvider.notifier).state = item;
      await _loadOrRecover(
        item: item,
        sourceUris: sourceUris,
        // A switch from the linked ebook picks the spot; otherwise resume.
        startPosition: startAt ?? await _resolveStartPosition(item),
        artUri: _artUriFor(item, session),
        streamed: session != null,
      );
      // Not awaited: `AudioPlayer.play()`'s Future only completes once
      // playback pauses/stops/completes (see just_audio's doc comment) — the
      // `player.playing` flag it sets flips synchronously, well before that,
      // which is what `playbackState`'s listener above and
      // [playbackLoadingIdProvider]'s consumers actually care about.
      // Awaiting it here would keep this whole method (and the loading
      // indicator tied to it) pending for the entire playback session.
      unawaited(_handler.play());
      _startSyncTimer(item);
    } catch (e) {
      unawaited(
        ref
            .read(logRepositoryProvider)
            .log(
              'error',
              'playback',
              'Failed to start playback for $itemId: $e',
            ),
      );
      rethrow;
    } finally {
      if (ref.read(playbackLoadingIdProvider) == itemId) {
        ref.read(playbackLoadingIdProvider.notifier).state = null;
      }
    }
  }

  /// PLAN.md Phase 7.5: play a single podcast episode. A downloaded copy is
  /// preferred (same rule as [playItem]) — [playItem] with the episode's
  /// [downloadId] reconstructs it from local rows with no network. Otherwise
  /// the episode's own `audioTrack` is streamed as a one-track item whose id
  /// stays the parent podcast's (so cover + progress endpoints resolve), with
  /// [episodeId] set so progress routes to the per-episode sync path.
  Future<void> playEpisode(
    LibraryItemDetail podcast,
    PodcastEpisode episode,
  ) async {
    final downloadId = '${podcast.id}::${episode.id}';
    ref.read(playbackLoadingIdProvider.notifier).state = downloadId;
    _abandonRecovery();
    _resetPlaybackHealth();
    try {
      final downloadRepo = ref.read(downloadRepositoryProvider);
      if (await downloadRepo.isDownloaded(downloadId)) {
        await playItem(downloadId);
        return;
      }

      final session = ref.read(sessionControllerProvider);
      if (session is! SessionAuthenticated) return;
      if (await _blockedByCellularSetting()) return;
      final track = episode.audioTrack;
      if (track == null) return;

      final item = LibraryItemDetail(
        id: podcast.id,
        mediaType: 'podcast',
        coverPath: podcast.coverPath,
        updatedAt: podcast.updatedAt,
        title: episode.title,
        subtitle: podcast.title,
        authors: podcast.authors,
        narrators: const [],
        series: const [],
        genres: const [],
        description: episode.description,
        publishedYear: null,
        duration: episode.duration ?? track.duration,
        chapters: const [],
        hasEbook: false,
        progress: episode.progress,
        tracks: [track],
        episodeId: episode.id,
      );

      ref.read(currentPlaybackItemProvider.notifier).state = item;
      await _loadOrRecover(
        item: item,
        sourceUris: _streamSourceUris([track], session),
        startPosition: await _resolveStartPosition(item),
        artUri: _artUriFor(item, session),
        streamed: true,
      );
      // Not awaited: `AudioPlayer.play()`'s Future only completes once
      // playback pauses/stops/completes (see just_audio's doc comment) — the
      // `player.playing` flag it sets flips synchronously, well before that,
      // which is what `playbackState`'s listener above and
      // [playbackLoadingIdProvider]'s consumers actually care about.
      // Awaiting it here would keep this whole method (and the loading
      // indicator tied to it) pending for the entire playback session.
      unawaited(_handler.play());
      _startSyncTimer(item);
    } catch (e) {
      unawaited(
        ref
            .read(logRepositoryProvider)
            .log(
              'error',
              'playback',
              'Failed to start playback for $downloadId: $e',
            ),
      );
      rethrow;
    } finally {
      if (ref.read(playbackLoadingIdProvider) == downloadId) {
        ref.read(playbackLoadingIdProvider.notifier).state = null;
      }
    }
  }

  /// PLAN.md Phase 6.8: play an on-device file that never came from the
  /// server. No network involved at all — not even a cellular check, since
  /// there's nothing to fetch.
  Future<void> playLocalMedia(String id) async {
    ref.read(playbackLoadingIdProvider.notifier).state = id;
    _abandonRecovery();
    _resetPlaybackHealth();
    try {
      final item = await ref
          .read(localMediaRepositoryProvider)
          .buildPlayableItem(id);
      if (item == null || item.tracks.isEmpty) return;
      final sourceUri = Uri.file(item.tracks.first.contentUrl);

      ref.read(currentPlaybackItemProvider.notifier).state = item;
      await _handler.loadItem(
        item: item,
        sourceUris: [sourceUri],
        startPosition: item.progress?.currentTime ?? 0,
      );
      _handler.onItemFinished = () => _onFinished(item);
      _handler.onPlayerError = (e) => _onPlayerError(item, e);
      // Not awaited: `AudioPlayer.play()`'s Future only completes once
      // playback pauses/stops/completes (see just_audio's doc comment) — the
      // `player.playing` flag it sets flips synchronously, well before that,
      // which is what `playbackState`'s listener above and
      // [playbackLoadingIdProvider]'s consumers actually care about.
      // Awaiting it here would keep this whole method (and the loading
      // indicator tied to it) pending for the entire playback session.
      unawaited(_handler.play());
      _startSyncTimer(item);
    } catch (e) {
      unawaited(
        ref
            .read(logRepositoryProvider)
            .log('error', 'playback', 'Failed to start playback for $id: $e'),
      );
      rethrow;
    } finally {
      if (ref.read(playbackLoadingIdProvider) == id) {
        ref.read(playbackLoadingIdProvider.notifier).state = null;
      }
    }
  }

  /// Loads [item]. If a stream fails to open, hands over to the same recovery
  /// a stream that breaks mid-book gets, rather than failing the tap: starting
  /// a large m4b takes several requests, any of which a slow server can miss.
  Future<void> _loadOrRecover({
    required LibraryItemDetail item,
    required List<Uri> sourceUris,
    required double startPosition,
    required Uri? artUri,
    required bool streamed,
  }) async {
    // Before the load, so an error during it belongs to this item.
    _handler.onItemFinished = () => _onFinished(item);
    _handler.onPlayerError = (e) => _onPlayerError(item, e);
    _hasLoaded = false;
    try {
      final load = _handler.loadItem(
        item: item,
        sourceUris: sourceUris,
        startPosition: startPosition,
        artUri: artUri,
      );
      await (streamed ? load.timeout(_reloadTimeout) : load);
      _hasLoaded = true;
    } on PlayerInterruptedException {
      rethrow; // Something else was started; not a failure.
    } catch (e) {
      if (!streamed) rethrow;
      _log('warning', 'Could not open ${item.id}, will keep trying: $e');
      unawaited(_recoverFromPlayerError(item));
    }
  }

  void _log(String level, String message) => unawaited(
    ref.read(logRepositoryProvider).log(level, 'playback', message),
  );

  /// Stops any recovery that belongs to what was playing before.
  void _abandonRecovery() {
    _recoveryRun++;
    _recoveryInFlight = false;
    _recoveryPauseRequested = false;
    _streamBroken = false;
    ref.read(isReconnectingProvider.notifier).state = false;
    ref.read(reconnectNoticeProvider.notifier).state = ReconnectNotice.none;
  }

  /// PLAN.md Phase 9.3 (Data/cellular controls). Only gates *streaming* —
  /// downloaded/offline playback never touches the network regardless.
  Future<bool> _blockedByCellularSetting() =>
      cellularBlocks(ref, CellularAction.stream);

  /// Bug fix 2026-08-05 (evan: streamed playback resumed ~15 minutes behind
  /// after the app died mid-outage). `fetchItemDetail`'s `progress` only
  /// reflects what the server has actually received — a periodic sync that
  /// fails while offline is durably queued (see [PendingSyncRepository],
  /// PLAN.md Phase 6.7) so it survives a restart, but nothing previously
  /// consulted that queue when picking a *new* session's start position, so
  /// unflushed local progress was silently discarded in favor of the
  /// server's older number. Takes whichever position is later rather than
  /// always preferring the local queue — another device may have advanced
  /// the server's copy further than anything queued here ever recorded.
  Future<double> _resolveStartPosition(LibraryItemDetail item) async {
    final serverPosition = item.progress?.currentTime ?? 0;
    final pending = await ref
        .read(pendingSyncRepositoryProvider)
        .find(item.id, item.episodeId);
    if (pending == null || pending.currentTime <= serverPosition) {
      return serverPosition;
    }
    return pending.currentTime;
  }

  void _startSyncTimer(LibraryItemDetail item) {
    unawaited(_attachSession(item));
    _syncTimer?.cancel();
    _lastSyncedPosition = null;
    _staleSyncTicks = 0;
    _syncTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _periodicSync(item),
    );
  }

  /// Clears the error/backoff budgets that [_startSyncTimer] deliberately no
  /// longer touches — see [_playerErrorRetryCount]. Called only where a fresh
  /// start is genuinely implied: loading a new item, or the user explicitly
  /// pressing play again after a stream gave up.
  void _resetPlaybackHealth() {
    _playerErrorRetryCount = 0;
    _healthyTicksSinceError = 0;
    _consecutiveSyncFailures = 0;
    _syncBackoffTicks = 0;
    _lastSyncErrorKind = null;
  }

  /// Shared by [playItem]/[playEpisode]'s initial load and
  /// [_recoverFromPlayerError]'s retry — always reads the session fresh
  /// rather than closing over a token, so a retry after
  /// [SessionController.updateTokens] has run picks up the corrected token
  /// automatically instead of repeating the same stale one.
  /// Lock screen/notification art (PLAN.md "album art" ask): a downloaded
  /// item already has its cover on disk ([LibraryItemDetail.localCoverPath])
  /// so no network fetch is needed there; a streamed item resolves the same
  /// `/api/items/:id/cover` endpoint every other cover in the app uses.
  Uri? _artUriFor(LibraryItemDetail item, SessionAuthenticated? session) {
    final localCoverPath = item.localCoverPath;
    if (localCoverPath != null) return Uri.file(localCoverPath);
    if (session == null) return null;
    return Uri.parse(
      coverImageUrl(
        serverUrl: session.serverUrl,
        itemId: item.id,
        token: session.user.effectiveToken,
        updatedAt: item.updatedAt,
      ),
    );
  }

  List<Uri> _streamSourceUris(
    List<AudioTrack> tracks,
    SessionAuthenticated session,
  ) {
    return tracks
        .map(
          (t) => Uri.parse(
            audioStreamUrl(
              serverUrl: session.serverUrl,
              relativeContentUrl: t.contentUrl,
              token: session.user.effectiveToken,
            ),
          ),
        )
        .toList();
  }

  /// Debugging note (2026-08-03, investigating a "stuck playing" report):
  /// `playbackState.playing` never auto-flips to false on a `just_audio`
  /// player error (see [SteepedAudioHandler]'s `errorStream` note) — so if
  /// the underlying stream stalls (e.g. a stale/expired token after a long
  /// idle period, or a dropped connection) with no error surfaced at all,
  /// this timer would otherwise keep ticking and re-syncing the same frozen
  /// position forever with zero visible signal. This wraps the ordinary
  /// [_sync] call with a watchdog: only the periodic (still-marked-playing)
  /// tick feeds the counter — the one-off sync triggered by a genuine pause
  /// in [_onPlaybackStateChanged] does not, so a deliberate pause is never
  /// mistaken for a stall.
  Future<void> _periodicSync(LibraryItemDetail item) async {
    final position = _handler.globalPositionSeconds;
    unawaited(_sessions.tick(position));
    if (_recoveryInFlight) {
      // Nothing is playing, so there is no progress to send, and the server
      // is most likely the thing that is struggling.
      await _updateLocalProgressCache(item.downloadId, position, false);
      return;
    }
    if (_lastSyncedPosition != null &&
        (position - _lastSyncedPosition!).abs() < 0.5) {
      _staleSyncTicks++;
      _healthyTicksSinceError = 0;
      if (_staleSyncTicks == 2) {
        unawaited(
          ref
              .read(logRepositoryProvider)
              .log(
                'warning',
                'playback',
                'Position frozen at ${position.toStringAsFixed(1)}s for '
                    '${item.id} across 2 sync ticks (~30s) while '
                    'playing=true — possible stuck stream (stale token or '
                    'dropped connection).',
              ),
        );
        // Bug fix 2026-09-22 (evan: "stops playing" on lock, reproduces on
        // both Android and iOS, with no player-error log entry at all).
        // `just_audio`'s `errorStream` — the only other trigger for
        // [_recoverFromPlayerError] — never fires for a plain rebuffering
        // stall (no bytes arriving, no exception thrown either), which is
        // exactly what a network drop during a locked screen looks like on
        // either platform. Without this, the only thing that ever gets the
        // stream moving again is the user unlocking the phone and the OS
        // handing the network back — this proactively attempts the same
        // reload-with-fresh-token recovery [_onPlayerError] uses, so a
        // lock-driven stall is treated as the reconnect problem it actually
        // is instead of silently waiting on the user to notice.
        unawaited(_recoverFromPlayerError(item));
      }
    } else {
      _staleSyncTicks = 0;
      // The stream is genuinely delivering audio. Once it has done so for
      // ~1 minute straight, whatever error we last recovered from is behind
      // us and [_recoverFromPlayerError] may have its full budget back — see
      // [_playerErrorRetryCount] for why that can't just happen on reload.
      if (_playerErrorRetryCount > 0 && ++_healthyTicksSinceError >= 4) {
        _playerErrorRetryCount = 0;
        _healthyTicksSinceError = 0;
      }
    }
    _lastSyncedPosition = position;

    // Two reasons to skip the network half of this tick and only refresh the
    // local cache. Either way progress is safe: the cache below is what
    // offline resume reads, and a later tick (or the durable Phase 6.7 queue)
    // still carries the position to the server.
    //
    //  - A previous sync is still in flight. This timer doesn't wait for its
    //    own previous tick, so against a slow server the old code accumulated
    //    concurrent PATCHes, all aimed at the one host the audio stream also
    //    depends on. Dropping the tick is free — the next one carries a newer
    //    position anyway.
    //  - We're backing off after consecutive failures. Re-hammering a server
    //    that is already failing to answer every 15s achieves nothing the
    //    queue doesn't, and adds load exactly when the stream can least
    //    afford it.
    //
    // Deliberately checked here rather than inside [_sync]: the one-shot syncs
    // (pause, finish, close player) are user-driven, rare, and carry the
    // position that actually matters, so they must never be dropped.
    if (!item.isLocalOnly && (_syncInFlight || _syncBackoffTicks > 0)) {
      if (!_syncInFlight) _syncBackoffTicks--;
      await _updateLocalProgressCache(item.downloadId, position, false);
      return;
    }
    await _sync(item);
  }

  /// Logs a `just_audio` player error (see
  /// [SteepedAudioHandler.onPlayerError]) so a silent stream failure shows
  /// up in Settings → Logs instead of leaving no trace at all, then attempts
  /// automatic recovery — see [_recoverFromPlayerError].
  void _onPlayerError(LibraryItemDetail item, PlayerException e) {
    unawaited(
      ref
          .read(logRepositoryProvider)
          .log(
            'error',
            'playback',
            'Player error for ${item.id} (code ${e.code}): ${e.message}',
          ),
    );
    unawaited(_recoverFromPlayerError(item));
  }

  /// How many reloads one failure may take before giving up. Only a reload
  /// the player actually attempted counts; time spent waiting for the server
  /// is bounded separately, by [waitForStream]'s limit.
  static const _maxPlayerErrorRetries = 10;

  /// Lower for an item that never started: if the server is answering and the
  /// player still can't open the file, trying ten times won't help.
  static const _maxOpeningRetries = 3;

  /// Longest pause between two reloads.
  static const _maxRetryBackoff = Duration(seconds: 30);

  /// Bounds one reload. Generous because opening a large m4b takes three
  /// requests in a row (start of file, index at the end, resume position).
  static const _reloadTimeout = Duration(seconds: 45);

  /// Gets a failed stream playing again from where it stopped.
  ///
  /// Two parts: wait until the server answers promptly ([waitForStream]), then
  /// reload the player. Waiting separately is what survives a long
  /// interruption. The player drops any request after 8 seconds, so reloading
  /// blindly against a slow server fails every time and spends the retries
  /// (evan, 2026-12-21: stuck for minutes while the server's disk was busy);
  /// likewise a locked phone can lose the network for minutes (2026-09-22).
  ///
  /// Kept from earlier fixes:
  ///  - Retries are bounded, and only sustained playback restores them (see
  ///    [_playerErrorRetryCount]); concurrent errors share one recovery.
  ///  - The resume position comes from `globalPositionSeconds`, which holds
  ///    the last real one while the player itself reports a stale value. It is
  ///    read right before each reload, so a skip made meanwhile counts.
  ///  - Every step has a timeout, because `setAudioSources` can hang forever.
  ///
  /// The token is refreshed only when the server refuses the current one.
  /// Refreshing on every try added writes to a struggling server, and a
  /// refresh whose reply is lost can end the login.
  Future<void> _recoverFromPlayerError(LibraryItemDetail item) async {
    if (_recoveryInFlight) return;
    final run = ++_recoveryRun;
    _recoveryInFlight = true;
    _recoveryPauseRequested = false;
    _streamBroken = true;
    ref.read(isReconnectingProvider.notifier).state = true;
    ref.read(reconnectNoticeProvider.notifier).state = ReconnectNotice.none;
    // Most reconnects take a moment and need no explanation.
    final notice = Timer(const Duration(seconds: 5), () {
      if (run == _recoveryRun && ref.read(isReconnectingProvider)) {
        ref.read(reconnectNoticeProvider.notifier).state =
            ReconnectNotice.waiting;
      }
    });
    try {
      final recovered = await _runRecovery(item, run);
      if (run == _recoveryRun) {
        ref.read(reconnectNoticeProvider.notifier).state = recovered == false
            ? ReconnectNotice.failed
            : ReconnectNotice.none;
      }
    } finally {
      notice.cancel();
      if (run == _recoveryRun) {
        _recoveryInFlight = false;
        ref.read(isReconnectingProvider.notifier).state = false;
      }
    }
  }

  /// True when the stream is back, false after giving up, null when the
  /// recovery was no longer wanted.
  Future<bool?> _runRecovery(LibraryItemDetail item, int run) async {
    bool superseded() =>
        run != _recoveryRun ||
        ref.read(currentPlaybackItemProvider)?.downloadId != item.downloadId;
    // A pause ends the wait but leaves the stream marked broken, so the next
    // play picks the recovery up again.
    bool cancelled() => superseded() || _recoveryPauseRequested;
    // A stall, unlike an error, can end by itself: the player keeps asking in
    // the background. Reloading then would interrupt audio that is playing.
    final stalledAt = _handler.globalPositionSeconds;
    bool playingAgain() {
      final state = _handler.playbackState.value;
      return state.playing &&
          state.processingState == AudioProcessingState.ready &&
          (_handler.globalPositionSeconds - stalledAt).abs() > 0.5;
    }

    if (superseded()) return null;
    final isDownloaded = await ref
        .read(downloadRepositoryProvider)
        .isDownloaded(item.downloadId);
    if (superseded()) return null;
    if (item.isLocalOnly || isDownloaded) {
      // A file on this device that won't play isn't a network problem.
      _streamBroken = false;
      unawaited(_handler.pause());
      return null;
    }

    final maxRetries = _hasLoaded ? _maxPlayerErrorRetries : _maxOpeningRetries;
    var refreshes = 0;
    while (true) {
      final session = ref.read(sessionControllerProvider);
      if (session is! SessionAuthenticated) {
        return _giveUp(item, 'signed out');
      }
      if (_playerErrorRetryCount >= maxRetries) {
        return _giveUp(item, '$maxRetries reloads failed');
      }

      final waited = Stopwatch()..start();
      final outcome = await waitForStream(
        uri: _streamUriAt(item, _handler.globalPositionSeconds, session),
        probe: ref.read(streamProbeProvider),
        isCancelled: () => cancelled() || playingAgain(),
        networkChanges: ref.read(connectivityProvider).onConnectivityChanged,
      );
      switch (outcome) {
        case StreamWaitOutcome.cancelled:
          if (cancelled()) return null;
          _streamBroken = false;
          _log('info', 'Playback of ${item.id} resumed by itself');
          return true;
        case StreamWaitOutcome.timedOut:
          return _giveUp(item, 'the server did not answer in time');
        case StreamWaitOutcome.unavailable:
          return _giveUp(item, 'the server no longer has this file');
        case StreamWaitOutcome.unauthorized:
          if (++refreshes > 3) return _giveUp(item, 'the login was refused');
          // Not cut short: abandoning a refresh loses the new token.
          await _refreshSessionToken(session);
          if (cancelled()) return null;
          if (refreshes > 1) await Future<void>.delayed(_backoff(refreshes));
          continue;
        case StreamWaitOutcome.ready:
          break;
      }
      if (waited.elapsed > const Duration(seconds: 5)) {
        _log(
          'info',
          'Server answering again after ${waited.elapsed.inSeconds}s',
        );
      }

      final position = _handler.globalPositionSeconds;
      final attempt = ++_playerErrorRetryCount;
      _healthyTicksSinceError = 0;
      _log(
        'warning',
        'Reloading ${item.id} at ${position.toStringAsFixed(1)}s '
            '(attempt $attempt/$maxRetries)',
      );
      try {
        final current = ref.read(sessionControllerProvider);
        final fresh = current is SessionAuthenticated ? current : session;
        await _handler
            .loadItem(
              item: item,
              sourceUris: _streamSourceUris(item.tracks, fresh),
              startPosition: position,
              artUri: _artUriFor(item, fresh),
            )
            .timeout(_reloadTimeout);
      } catch (e) {
        if (superseded()) return null;
        _log('error', 'Reload failed for ${item.id}: $e');
        await Future<void>.delayed(_backoff(attempt));
        continue;
      }
      if (superseded()) return null;

      _streamBroken = false;
      _hasLoaded = true;
      _staleSyncTicks = 0;
      _lastSyncedPosition = null;
      _handler.onItemFinished = () => _onFinished(item);
      _handler.onPlayerError = (e) => _onPlayerError(item, e);
      if (_recoveryPauseRequested) {
        _log('info', 'Reconnected ${item.id}, left paused as asked');
        return null;
      }
      _log('info', 'Reconnected ${item.id}');
      unawaited(_handler.play());
      _startSyncTimer(item);
      return true;
    }
  }

  static Duration _backoff(int attempt) {
    final d = Duration(seconds: (1 << attempt) * 2 - 2);
    return d > _maxRetryBackoff ? _maxRetryBackoff : d;
  }

  /// Leaves the stream marked broken so pressing play starts over. The retry
  /// count stays spent until then (see [_playerErrorRetryCount]).
  bool _giveUp(LibraryItemDetail item, String reason) {
    unawaited(_handler.pause());
    _log('error', 'Giving up on ${item.id}: $reason. Press play to retry.');
    return false;
  }

  /// The file [position] falls in, which is the one the player needs next.
  Uri _streamUriAt(
    LibraryItemDetail item,
    double position,
    SessionAuthenticated session,
  ) {
    final uris = _streamSourceUris(item.tracks, session);
    final i = item.tracks.indexWhere(
      (t) => position >= t.startOffset && position < t.endOffset,
    );
    return uris[i < 0 ? 0 : i];
  }

  /// Forces a token refresh before a stream retry, rather than trusting
  /// whatever's already in [SessionController]'s in-memory state — see the
  /// 2026-09-22 note in [_runRecovery] for why. Returns null (falling
  /// back to the caller's existing session) on failure: a revoked refresh
  /// token, no connectivity, or a legacy pre-2.26.0 server with no refresh
  /// endpoint at all are all cases where retrying with the existing token
  /// is still worth a shot rather than aborting outright.
  Future<SessionAuthenticated?> _refreshSessionToken(
    SessionAuthenticated session,
  ) async {
    try {
      final user = await ref
          .read(tokenRefreshCoordinatorProvider)
          .refresh(serverUrl: session.serverUrl);
      // Same reasoning as SocketService._retryAfterAuthFailure: push the
      // refreshed tokens into the in-memory session too, not just storage,
      // so anything else reading session.user.effectiveToken picks them up.
      ref
          .read(sessionControllerProvider.notifier)
          .updateTokens(
            accessToken: user.accessToken,
            refreshToken: user.refreshToken,
          );
      final refreshed = ref.read(sessionControllerProvider);
      return refreshed is SessionAuthenticated ? refreshed : null;
    } catch (_) {
      return null;
    }
  }

  /// Updates the local downloaded-item progress cache (a no-op if this item
  /// was never downloaded) independently of whether the server sync below
  /// succeeds — this is what lets a downloaded item resume correctly even
  /// across multiple fully-offline play sessions, not just the first one.
  Future<void> _updateLocalProgressCache(
    String itemId,
    double currentTime,
    bool isFinished,
  ) {
    return ref
        .read(downloadRepositoryProvider)
        .updateLocalProgress(
          itemId: itemId,
          currentTime: currentTime,
          isFinished: isFinished,
        );
  }

  String get _activeProfile => ref.read(activeProfileIdProvider) ?? '';

  /// QOL_PLAN E2: which server profile owns [item]'s progress. A downloaded
  /// copy belongs to the profile it was downloaded under (it can be playing
  /// offline while a different account is active); anything streamed
  /// belongs to the active profile.
  Future<String> _ownerProfileOf(LibraryItemDetail item) async {
    final downloaded = await ref
        .read(downloadRepositoryProvider)
        .profileIdOf(item.downloadId);
    return downloaded ?? _activeProfile;
  }

  Future<void> _sync(LibraryItemDetail item) async {
    final currentTime = _handler.globalPositionSeconds;
    if (item.isLocalOnly) {
      await ref
          .read(localMediaRepositoryProvider)
          .updateProgress(item.id, currentTime);
      return;
    }
    await _updateLocalProgressCache(item.downloadId, currentTime, false);

    // A download from another account: the active server isn't where this
    // progress goes, so park it against its own profile until that account
    // is active again.
    final owner = await _ownerProfileOf(item);
    if (owner != _activeProfile) {
      await _enqueueFailedSync(item, currentTime, owner);
      return;
    }

    // Nothing to gain from a DNS lookup and a connect timeout we already know
    // will fail; queue it and move on. This is the `Failed host lookup` case
    // in the log — the phone had genuinely dropped off the network.
    if (!await _hasNetwork()) {
      await _enqueueFailedSync(item, currentTime);
      _noteSyncFailure(item, 'offline');
      return;
    }

    _syncInFlight = true;
    try {
      await ref
          .read(progressRepositoryProvider)
          .updateProgress(
            libraryItemId: item.id,
            episodeId: item.episodeId,
            currentTime: currentTime,
            duration: item.duration ?? 0,
          );
      await _clearPendingSync(item);
      _consecutiveSyncFailures = 0;
      _syncBackoffTicks = 0;
      _lastSyncErrorKind = null;
    } catch (e) {
      // Best-effort in the moment (a dedicated "sync failed" UI is deferred,
      // 5.9 note), but PLAN.md Phase 6.7: also durably queue it so a
      // reconnect *after the app restarts* still uploads it, not just a
      // reconnect within the same still-open session (the old behavior).
      await _enqueueFailedSync(item, currentTime);
      _noteSyncFailure(item, _describeSyncError(e));
    } finally {
      _syncInFlight = false;
    }
  }

  Future<void> _enqueueFailedSync(
    LibraryItemDetail item,
    double currentTime, [
    String? ownerProfile,
  ]) async {
    final owner = ownerProfile ?? await _ownerProfileOf(item);
    await ref
        .read(pendingSyncRepositoryProvider)
        .enqueue(
          libraryItemId: item.id,
          episodeId: item.episodeId,
          currentTime: currentTime,
          duration: item.duration ?? 0,
          profileId: owner,
        );
  }

  /// Retires any queued row for this item once the server has accepted a
  /// newer position directly.
  ///
  /// Without this the queue kept a row from the last *failed* attempt even
  /// after later attempts succeeded, and [PendingSyncController] would
  /// eventually upload that stale position — rewinding the server behind
  /// where the live sync had already put it. Previously masked by the fact
  /// that the flush ran against the playing item too, so the next 15s tick
  /// immediately corrected it; now that the flush correctly leaves the
  /// playing item alone, the stale row has to actually be cleared.
  Future<void> _clearPendingSync(LibraryItemDetail item) {
    return ref
        .read(pendingSyncRepositoryProvider)
        .remove(item.id, item.episodeId);
  }

  Future<bool> _hasNetwork() async {
    try {
      final results = await ref.read(connectivityProvider).checkConnectivity();
      return results.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      // Never let a connectivity-plugin hiccup be the reason a sync doesn't
      // even get attempted — assume online and let the request decide.
      return true;
    }
  }

  /// A short, stable label per failure *kind* rather than the full exception
  /// text — `DioException`'s message embeds the exact timeout duration and a
  /// paragraph of remediation advice, which is what made every entry in the
  /// log look different enough to keep writing but identical to read.
  String _describeSyncError(Object e) {
    if (e is DioException) {
      return switch (e.type) {
        DioExceptionType.badResponse =>
          'server returned ${e.response?.statusCode}',
        DioExceptionType.cancel => 'timed out (10s deadline)',
        DioExceptionType.connectionError => 'server unreachable',
        _ => e.type.name,
      };
    }
    return e.runtimeType.toString();
  }

  /// Records a failed sync: schedules the exponential backoff and writes at
  /// most one log entry per run of same-kind failures, with a running count,
  /// instead of one per 15s tick.
  void _noteSyncFailure(LibraryItemDetail item, String kind) {
    _consecutiveSyncFailures++;
    // 15s -> 30s -> 60s -> 120s -> 120s..., counted in skipped 15s ticks.
    _syncBackoffTicks = switch (_consecutiveSyncFailures) {
      1 => 1,
      2 => 3,
      _ => 7,
    };

    final isNewKind = kind != _lastSyncErrorKind;
    _lastSyncErrorKind = kind;
    // First failure of a run, a change in cause, and then only every 8th
    // repeat — enough to show an outage is ongoing without flooding the
    // 500-entry cap and evicting every other tag.
    if (!isNewKind && _consecutiveSyncFailures % 8 != 0) return;

    final suffix = _consecutiveSyncFailures > 1
        ? ' (failure #$_consecutiveSyncFailures in a row; progress is queued '
              'locally and will upload when the server responds)'
        : ' (progress queued locally)';
    unawaited(
      ref
          .read(logRepositoryProvider)
          .log(
            'warning',
            'progress-sync',
            'Sync failed for ${item.id}: $kind$suffix',
          ),
    );
  }

  Future<void> _onFinished(LibraryItemDetail item) async {
    _syncTimer?.cancel();
    _syncTimer = null;
    final currentTime = item.duration ?? _handler.globalPositionSeconds;
    unawaited(_sessions.end(currentTime));
    if (item.isLocalOnly) {
      await ref
          .read(localMediaRepositoryProvider)
          .updateProgress(item.id, currentTime);
      return;
    }
    await _updateLocalProgressCache(item.downloadId, currentTime, true);
    final owner = await _ownerProfileOf(item);
    if (owner != _activeProfile) {
      await ref
          .read(pendingSyncRepositoryProvider)
          .enqueue(
            libraryItemId: item.id,
            episodeId: item.episodeId,
            currentTime: currentTime,
            duration: item.duration ?? 0,
            isFinished: true,
            profileId: owner,
          );
      await _advanceQueue(item);
      return;
    }
    try {
      await ref
          .read(progressRepositoryProvider)
          .updateProgress(
            libraryItemId: item.id,
            episodeId: item.episodeId,
            currentTime: currentTime,
            duration: item.duration ?? 0,
            isFinished: true,
          );
      await _clearPendingSync(item);
    } catch (_) {
      await ref
          .read(pendingSyncRepositoryProvider)
          .enqueue(
            libraryItemId: item.id,
            episodeId: item.episodeId,
            currentTime: currentTime,
            duration: item.duration ?? 0,
            isFinished: true,
            profileId: owner,
          );
    }
    await _advanceQueue(item);
  }

  /// Starts [queue] at [startIndex] (books only; an episode entry ends the
  /// queue because episodes need their podcast loaded first).
  Future<void> startQueue(PlayQueue queue, int startIndex) async {
    ref.read(playQueueProvider.notifier).state = queue;
    await playItem(queue.items[startIndex].libraryItemId);
  }

  /// When a queued item finishes, play the next one (LIBRARY_PLAN.md L7).
  Future<void> _advanceQueue(LibraryItemDetail finished) async {
    final queue = ref.read(playQueueProvider);
    if (queue == null) return;
    final index = queue.indexOf(finished.downloadId);
    if (index < 0 || index + 1 >= queue.items.length) {
      ref.read(playQueueProvider.notifier).state = null;
      return;
    }
    final next = queue.items[index + 1];
    if (next.episodeId != null) {
      ref.read(playQueueProvider.notifier).state = null;
      return;
    }
    try {
      await playItem(next.libraryItemId);
    } catch (_) {
      ref.read(playQueueProvider.notifier).state = null;
    }
  }

  /// No explicit sync here — the `playbackState` listener above reacts to
  /// the resulting `playing: false` regardless of who paused it.
  Future<void> pause() => _handler.pause();

  /// An explicit user press is the one unambiguous signal that they want us to
  /// try again, so it restores the reconnect/backoff budgets that a failed run
  /// deliberately leaves spent (see [_playerErrorRetryCount]).
  ///
  /// Bug fix 2026-09-22 (evan: resuming after a long pause sometimes took a
  /// visible failed-attempt-and-retry cycle before audio actually came
  /// back). A paused player's loaded tracks still carry whatever token was
  /// baked into their URLs at the last [loadItem]/[_runRecovery] call —
  /// if the pause outlasted that token's TTL, the first buffer refill after
  /// `play()` used to 401 and only recover once [_onPlayerError] /
  /// [_runRecovery] forced a refresh on retry. Past [_tokenStaleAfterPause]
  /// this refreshes and reloads proactively instead, so that guaranteed-to-fail
  /// first attempt never happens. Skipped for a short pause (the overwhelming
  /// common case) to avoid an unnecessary reload/re-buffer on every ordinary
  /// play/pause, and for downloaded/local-only items, which have no streamed
  /// token to go stale.
  Future<void> resume() async {
    _resetPlaybackHealth();
    final pausedAt = _pausedAt;
    // A broken stream is reloaded by the recovery that play() sets off.
    if (!_streamBroken &&
        pausedAt != null &&
        DateTime.now().difference(pausedAt) >= _tokenStaleAfterPause) {
      // Bug fix 2026-09-24: this reload involves a real network round-trip
      // (token refresh + re-preparing the stream) with nothing previously
      // signaling that to the user — surfacing the same reconnect spinner
      // [_runRecovery] already uses (see now_playing_screen.dart's
      // `isConnecting`) rather than leaving the play/pause button showing
      // nothing while it works.
      ref.read(isReconnectingProvider.notifier).state = true;
      final run = _recoveryRun;
      try {
        await _reloadCurrentStreamWithFreshToken().timeout(_reloadTimeout);
      } on PlayerInterruptedException {
        return; // Something else was started meanwhile.
      } catch (e) {
        if (run != _recoveryRun) return; // Closed, or another item started.
        _streamBroken = true;
        _log('warning', 'Reload on resume failed, will keep trying: $e');
      } finally {
        ref.read(isReconnectingProvider.notifier).state = false;
      }
    }
    await _handler.play();
  }

  Future<void> _reloadCurrentStreamWithFreshToken() async {
    final item = ref.read(currentPlaybackItemProvider);
    if (item == null || item.isLocalOnly) return;
    final session = ref.read(sessionControllerProvider);
    if (session is! SessionAuthenticated) return;
    if (await ref
        .read(downloadRepositoryProvider)
        .isDownloaded(item.downloadId)) {
      return;
    }

    final refreshed = await _refreshSessionToken(session) ?? session;
    await _handler.loadItem(
      item: item,
      sourceUris: _streamSourceUris(item.tracks, refreshed),
      startPosition: _handler.globalPositionSeconds,
      artUri: _artUriFor(item, refreshed),
    );
    _handler.onItemFinished = () => _onFinished(item);
    _handler.onPlayerError = (e) => _onPlayerError(item, e);
  }

  /// PLAN.md Phase 9.3: jump interval is now configurable in Settings →
  /// Playback (was fixed at 30s per the PLAN.md 5.5 note).
  Future<void> jumpForward() => _handler.jumpBy(
    (ref.read(appSettingsProvider).valueOrNull?.jumpForwardSeconds ?? 30)
        .toDouble(),
  );

  Future<void> jumpBackward() => _handler.jumpBy(
    -(ref.read(appSettingsProvider).valueOrNull?.jumpBackSeconds ?? 30)
        .toDouble(),
  );

  Future<void> seekToGlobalPosition(double seconds) =>
      _handler.seekToGlobalPosition(seconds);

  /// Persists the choice to `AppSettings` so it survives closing and
  /// reopening the app -- `_handler`'s own `playbackSpeed` field then gets
  /// kept in sync by the `ref.listen(appSettingsProvider, ...)` in [build],
  /// the same round-trip the jump lengths already uses.
  Future<void> setSpeed(double speed) async {
    await _handler.setSpeed(speed);
    final current = ref.read(appSettingsProvider).valueOrNull;
    if (current != null) {
      await ref
          .read(appSettingsProvider.notifier)
          .save(current.copyWith(playbackSpeed: speed));
    }
  }

  Future<void> markFinished(bool finished) async {
    final item = ref.read(currentPlaybackItemProvider);
    if (item == null) return;
    final currentTime = finished ? (item.duration ?? 0) : 0.0;
    if (item.isLocalOnly) {
      await ref
          .read(localMediaRepositoryProvider)
          .updateProgress(item.id, currentTime);
      return;
    }
    await _updateLocalProgressCache(item.downloadId, currentTime, finished);
    final owner = await _ownerProfileOf(item);
    if (owner != _activeProfile) {
      await ref
          .read(pendingSyncRepositoryProvider)
          .enqueue(
            libraryItemId: item.id,
            episodeId: item.episodeId,
            currentTime: currentTime,
            duration: item.duration ?? 0,
            isFinished: finished,
            profileId: owner,
          );
      return;
    }
    try {
      await ref
          .read(progressRepositoryProvider)
          .updateProgress(
            libraryItemId: item.id,
            episodeId: item.episodeId,
            currentTime: currentTime,
            duration: item.duration ?? 0,
            isFinished: finished,
          );
      await _clearPendingSync(item);
    } catch (_) {
      await ref
          .read(pendingSyncRepositoryProvider)
          .enqueue(
            libraryItemId: item.id,
            episodeId: item.episodeId,
            currentTime: currentTime,
            duration: item.duration ?? 0,
            isFinished: finished,
            profileId: owner,
          );
    }
  }

  /// QOL_PLAN C1. Throws if the server can't be reached (a delete can't be
  /// queued like a progress write, so the caller reports it).
  Future<void> discardProgress({
    required String libraryItemId,
    String? episodeId,
  }) async {
    final downloadId = episodeId == null
        ? libraryItemId
        : '$libraryItemId::$episodeId';
    final current = ref.read(currentPlaybackItemProvider);
    if (current != null && current.downloadId == downloadId) {
      // Drop the loaded item first so the pause listener can't sync the old
      // position back to the server right after it's deleted.
      _syncTimer?.cancel();
      _syncTimer = null;
      ref.read(currentPlaybackItemProvider.notifier).state = null;
      await _handler.stop();
    }
    if (current != null && current.isLocalOnly && current.id == libraryItemId) {
      await ref
          .read(localMediaRepositoryProvider)
          .updateProgress(libraryItemId, 0);
      return;
    }
    await ref
        .read(progressRepositoryProvider)
        .discardProgress(libraryItemId: libraryItemId, episodeId: episodeId);
    await ref
        .read(pendingSyncRepositoryProvider)
        .remove(libraryItemId, episodeId);
    await _updateLocalProgressCache(downloadId, 0, false);
  }

  Future<void> closePlayer() async {
    final item = ref.read(currentPlaybackItemProvider);
    _abandonRecovery();
    _syncTimer?.cancel();
    _syncTimer = null;
    if (item != null) await _sync(item);
    await _sessions.end(_handler.globalPositionSeconds);
    // Clear before stopping: `stop()` resets the player's position, and if
    // the playbackState listener above saw the item still set, it would
    // fire a second, wrong sync at position 0 right after the correct one.
    ref.read(currentPlaybackItemProvider.notifier).state = null;
    await _handler.stop();
  }
}

/// LIBRARY_PLAN.md L7: an ordered list (a playlist or collection) being
/// played through. The current position is derived from whichever item is
/// loaded, so reordering/removing entries never desyncs an index.
class PlayQueue {
  const PlayQueue({required this.name, required this.items});

  final String name;
  final List<PlaylistItem> items;

  PlayQueue copyWith({List<PlaylistItem>? items}) =>
      PlayQueue(name: name, items: items ?? this.items);

  int indexOf(String downloadId) =>
      items.indexWhere((i) => i.downloadId == downloadId);
}

final playQueueProvider = StateProvider<PlayQueue?>((ref) => null);

final playbackControllerProvider = NotifierProvider<PlaybackController, void>(
  PlaybackController.new,
);
