import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart' show PlayerException;

import '../../core/audio/audio_handler_provider.dart';
import '../../core/audio/steeped_audio_handler.dart';
import '../../core/network/cellular_gate.dart';
import '../../models/audio_track.dart';
import '../../models/library_item_detail.dart';
import '../player/data/sleep_timer_logic.dart';
import '../player/state/playback_controller.dart';
import '../settings/data/app_settings.dart';
import '../settings/state/settings_providers.dart';
import 'percolate_ahead.dart';
import 'percolate_api.dart';
import 'percolate_checkpoints.dart';
import 'percolate_downloads.dart';
import 'percolate_jam.dart';
import 'percolate_outbox.dart';
import 'percolate_providers.dart';
import 'percolate_stats.dart';
import 'percolate_words.dart';

/// Why a book stopped playing by itself.
enum PercolateTrouble { full, stopped }

/// Plays a Percolate book through the app's background player, so it has the
/// lock-screen and notification controls. Progress is saved to Percolate only.
class PercolatePlayer {
  PercolatePlayer(this._ref);

  final Ref _ref;

  /// The book loaded now, for the screen to watch.
  final book = ValueNotifier<PercolateBook?>(null);

  /// Set when the sound stopped because of a problem, until it plays again.
  final trouble = ValueNotifier<PercolateTrouble?>(null);

  /// Whether this book is lent for a session, or playing from its download
  /// with the server out of reach.
  bool lent = false;
  bool offline = false;

  List<PercolateFile> _files = const [];

  /// Set to the checkpoint just stopped at, until the screen has said so.
  final stopped = ValueNotifier<String?>(null);
  var _stops = CheckpointStops();
  Timer? _ticking;

  /// Set to a book played to its end, until the screen has taken it up.
  final finished = ValueNotifier<PercolateBook?>(null);

  AppSettings get _settings =>
      _ref.read(appSettingsProvider).valueOrNull ?? const AppSettings();

  /// The speed of a listen-together session, which isn't my own choice.
  double? _sharedSpeed;

  /// The speed chosen last, remembered between books and app starts.
  double get speed => _sharedSpeed ?? _settings.playbackSpeed;

  /// The loaded book's chapters. Empty offline or when the server has none.
  List<(String, Duration)> chapters = const [];

  /// The chapter playing now, or -1.
  int get chapter {
    final at = position;
    return chapters.lastIndexWhere((c) => c.$2 <= at);
  }

  /// The chapter playing now, or the whole book without chapters: where it
  /// starts and ends. Null while the length is unknown.
  (Duration, Duration)? get stretch {
    final end = total, i = chapter;
    if (end == null) return null;
    if (i < 0) return (Duration.zero, end);
    final from = chapters[i].$2;
    final to = i + 1 < chapters.length ? chapters[i + 1].$2 : end;
    return to > from ? (from, to) : (Duration.zero, end);
  }

  /// Loads the book again where it stopped.
  Future<void> retry() async {
    final again = book.value;
    if (again != null) await play(again, _files, from: position);
  }

  final _clock = ListeningClock();
  List<Duration> _lengths = const [];
  Timer? _saver;
  StreamSubscription<bool>? _playing;

  SteepedAudioHandler get _handler => _ref.read(audioHandlerProvider);
  PercolateApi get _api => _ref.read(percolateApiProvider);
  PercolateDownloads get _downloads => _ref.read(percolateDownloadsProvider);

  /// Whether the background player still holds our book: something else may
  /// have been played since.
  bool get playing => _handler.playbackState.value.playing;

  bool get isLoaded =>
      book.value != null &&
      _ref.read(currentPlaybackItemProvider) == null &&
      _handler.mediaItem.value?.id == book.value!.id;

  /// The whole book's length, or null while any file's length is unknown.
  Duration? get total => _lengths.isEmpty || _lengths.contains(Duration.zero)
      ? null
      : _lengths.fold<Duration>(Duration.zero, (a, b) => a + b);

  /// Where playback is in the whole book.
  Duration get position =>
      _held ??
      bookPosition(
        _lengths,
        _handler.player.currentIndex ?? 0,
        _handler.player.position,
      );

  /// Where the sound broke off. The player forgets its own place after an
  /// error, so this stands in for it until the book is loaded again.
  Duration? _held;

  Future<void> seek(Duration to) async {
    if (_held != null) _held = to;
    _stops.moved();
    final at = trackAt(_lengths, to);
    await _handler.player.seek(at.offset, index: at.index);
    await save();
  }

  /// [shared] when a listen-together session set it, which isn't remembered.
  Future<void> setSpeed(double value, {bool shared = false}) async {
    if (shared || _sharedSpeed != null) _sharedSpeed = value;
    await _handler.setSpeed(value);
    if (_sharedSpeed != null) return;
    try {
      final now = await _ref.read(appSettingsProvider.future);
      await _ref
          .read(appSettingsProvider.notifier)
          .save(now.copyWith(playbackSpeed: value));
    } catch (_) {
      // it still plays at that speed
    }
  }

  /// The sleep timer, shared with the rest of the app.
  PlaybackController get sleep =>
      _ref.read(playbackControllerProvider.notifier);

  /// Pauses when the chapter playing now ends.
  void sleepAtChapterEnd() {
    if (chapter < 0) return;
    if (stretch case (_, final end)?) {
      sleep.startSleepTimerAtChapterEnd(at: end.inMilliseconds / 1000);
    }
  }

  /// When playing stopped, to step back a little on carrying on.
  DateTime? _pausedAt;

  /// Steps back after a pause, if that is what the settings say.
  Future<void> _stepBack() async {
    final since = _pausedAt;
    _pausedAt = null;
    if (since == null ||
        _busyMending ||
        _ref.read(percolateJamProvider).id.value != null) {
      return;
    }
    final by = autoRewindFor(
      pausedFor: DateTime.now().difference(since),
      baseSeconds: _settings.autoRewindSeconds,
      scaleUp: _settings.autoRewindScale,
    );
    if (by == Duration.zero) return;
    final to = position - by;
    await seek(to.isNegative ? Duration.zero : to);
  }

  /// Reads the checkpoints afresh: a circle may have added one.
  Future<void> _readCheckpoints() => _quiet(() async {
    final now = book.value, stops = _stops;
    if (now?.workId case final work?) {
      stops.marks = await _api.checkpointsIn(work);
    }
  });

  /// Pauses on playing into a checkpoint, if the settings ask. Not in a
  /// listen-together session, where the others would carry on.
  void _checkpoint() {
    final length = total?.inMilliseconds;
    if (length == null ||
        length == 0 ||
        !_settings.stopAtCheckpoints ||
        !playing ||
        _held != null ||
        !isLoaded ||
        _ref.read(percolateJamProvider).id.value != null) {
      _stops.moved();
      return;
    }
    double percent(int ms) => ms * 100 / length;
    final label = _stops.reach(
      percent(position.inMilliseconds),
      step: percent(10000),
      rearm: percent(120000),
    );
    if (label == null) return;
    unawaited(_handler.pause());
    stopped.value = label;
  }

  /// The book played to its end.
  Future<void> _ended() async {
    final done = book.value;
    if (done == null || !isLoaded) return;
    await save();
    // without every length the server can't tell by itself
    if (total == null) await _quiet(() => _api.setFinished(done.id, true));
    // it would count as listening otherwise
    await _handler.pause();
    if (_ref.read(percolateJamProvider).id.value == null) finished.value = done;
  }

  /// Goes up with each bookmark made, for a book page to read them again.
  final marked = ValueNotifier(0);

  /// Marks the place playing now.
  Future<void> addBookmark() async {
    await _api.addNote('bookmarks', book.value!.id, {
      'position_ms': position.inMilliseconds,
    });
    marked.value++;
  }

  /// The id of a book on its way to playing, for its button to show.
  final starting = ValueNotifier<String?>(null);

  /// [from] starts there instead of where listening stopped.
  Future<void> play(
    PercolateBook next,
    List<PercolateFile> files, {
    Duration? from,
  }) async {
    starting.value = next.id;
    try {
      await _start(next, files, from);
    } finally {
      if (starting.value == next.id) starting.value = null;
    }
  }

  Future<void> _start(
    PercolateBook next,
    List<PercolateFile> files,
    Duration? from,
  ) async {
    final local = await _downloads.find(next.id);
    if (local == null && await cellularBlocks(_ref, CellularAction.stream)) {
      // said here, not later by the other kind of server's player
      _ref.read(cellularBlockNoticeProvider.notifier).state = null;
      throw PercolateException(percolateWords().cellularStreamBlocked);
    }
    await save();
    // Ends any Audiobookshelf playback first, so nothing of ours is ever
    // reported to that server.
    await _ref.read(playbackControllerProvider.notifier).closePlayer();
    _handler.onItemFinished = () => unawaited(_ended());
    _handler.onPlayerError = _broke;
    _held = null;
    _mending++;
    _mends = 0;
    trouble.value = null;
    offline = false;
    lent = files.any((f) => f.lent);
    _files = files;

    _sharedSpeed = null;
    finished.value = null;
    stopped.value = null;
    _stops = CheckpointStops();
    _streamed = local == null;
    _lengths = [for (final f in files) f.duration];
    // asked while the sound loads, not after it
    final read = _api.chapters(next.id)..ignore();
    await _load(next, files, local, from ?? await _place(next.id, local));
    chapters = local?.chapters ?? const [];
    try {
      chapters = await (chapters.isEmpty ? read : read.timeout(_patience));
    } catch (_) {
      // the downloaded ones, or none
    }
    book.value = next;

    _playing ??= _handler.playbackState.map((s) => s.playing).distinct().listen(
      (playing) {
        if (playing && isLoaded) {
          _clock.start(book.value!.id, DateTime.now());
          unawaited(_stepBack());
          sleep.autoStartSleepTimer();
          unawaited(_readCheckpoints());
          _ticking ??= Timer.periodic(
            const Duration(milliseconds: 500),
            (_) => _checkpoint(),
          );
        } else {
          _pausedAt = DateTime.now();
          _ticking?.cancel();
          _ticking = null;
          unawaited(_saveSitting(stop: true));
          unawaited(save());
          unawaited(_quiet(_api.listeningStop));
        }
      },
    );
    _saver ??= Timer.periodic(const Duration(seconds: 15), (_) {
      if (_handler.player.playing && _held == null) {
        _mends = 0;
        unawaited(save());
        unawaited(_saveSitting());
        unawaited(_quiet(_beat));
      }
    });
    _pausedAt = null;
    unawaited(_handler.play());
    unawaited(_quiet(_beat));
  }

  /// How long a downloaded book waits for the server before playing without.
  static const _patience = Duration(seconds: 4);

  /// Hands the book's sound to the player, at [from].
  Future<void> _load(
    PercolateBook next,
    List<PercolateFile> files,
    PercolateDownload? local,
    Duration from,
  ) async {
    // streamed audio is fetched ahead and played from the device, where the
    // files' sizes are known; otherwise straight from its address
    final ahead = local == null && PercolateAhead.can(files)
        ? _aheadFor(next, files)
        : null;
    if (ahead == null) unawaited(_dropAhead());
    final sources = local != null
        ? [for (final p in local.paths) Uri.file(p)]
        : ahead != null
        ? [for (final f in files) Uri(scheme: 'percolate', path: f.id)]
        : [for (final f in files) Uri.parse(await _api.streamUrl(f.id))];
    var start = 0.0;
    final tracks = <AudioTrack>[];
    for (final (i, f) in files.indexed) {
      final seconds = f.duration.inMilliseconds / 1000;
      tracks.add(
        AudioTrack(
          index: i,
          contentUrl: '',
          duration: seconds,
          startOffset: start,
        ),
      );
      start += seconds;
    }
    await _handler.loadItem(
      item: _item(next, tracks, start),
      sourceUris: sources,
      // loaded at the place, not at the start and then moved there
      startPosition: from.inMilliseconds / 1000,
      sources: ahead == null
          ? null
          : [for (var i = 0; i < files.length; i++) ahead.source(i)],
      artUri: local != null ? null : Uri.parse(_api.coverUrl(next.id)),
      artHeaders: _api.authHeaders,
    );
    await _handler.setSpeed(speed);
  }

  PercolateAhead? _ahead;

  PercolateAhead _aheadFor(PercolateBook next, List<PercolateFile> files) {
    final now = _ahead;
    if (now != null && now.book == next.id && !lent) return now..forgetLinks();
    unawaited(_dropAhead());
    final api = _api;
    return _ahead = PercolateAhead(
      book: next.id,
      files: files,
      root: _ref.read(percolateAheadRootProvider),
      link: api.streamUrl,
      fetch: api.streamPiece,
      // a loan ends when its session does, so none of it is fetched early
      window: lent ? 1 : 64 * 1024 * 1024,
    );
  }

  Future<void> _dropAhead() async {
    final old = _ahead;
    _ahead = null;
    await old?.close();
  }

  /// Whether the book is streamed rather than played from the device.
  bool _streamed = false;

  /// Counts books loaded, so mending one stops when another is opened.
  int _mending = 0;
  int _mends = 0;
  bool _busyMending = false;

  /// About two hours of trying.
  static const _maxMends = 240;

  void _broke(PlayerException e) {
    if (_busyMending || book.value == null) return;
    _held ??= position;
    unawaited(_saveSitting(stop: true));
    // the server answers 503 while as many people listen as it allows
    if ((_ahead?.full ?? false) || '${e.message}'.contains('503')) {
      trouble.value = PercolateTrouble.full;
      return;
    }
    if (!_streamed) {
      trouble.value = PercolateTrouble.stopped;
      return;
    }
    unawaited(_mend());
  }

  /// Carries on by itself after a stream breaks off: loads it again with new
  /// addresses, keeping what was fetched ahead. Waits longer each time.
  Future<void> _mend() async {
    _busyMending = true;
    final run = _mending;
    // a pause while mending is meant
    var paused = !_handler.playbackState.value.playing;
    final watch = _handler.playbackState
        .map((s) => s.playing)
        .distinct()
        .skip(1)
        .listen((playing) => paused = !playing);
    try {
      while (_mends < _maxMends) {
        _mends++;
        await Future<void>.delayed(
          Duration(seconds: (1 << _mends).clamp(2, 30)),
        );
        final now = book.value;
        if (run != _mending || now == null || !isLoaded) return;
        try {
          await _load(
            now,
            _files,
            null,
            _held ?? position,
          ).timeout(const Duration(seconds: 20));
          if (run != _mending) return;
          _held = null;
          trouble.value = null;
          if (!paused) {
            _clock.start(now.id, DateTime.now());
            unawaited(_handler.play());
          }
          return;
        } on PercolateException catch (e) {
          if (!percolateWorthRetrying(e)) break;
        } catch (_) {
          // the next try may do better
        }
      }
      if (run == _mending) trouble.value = PercolateTrouble.stopped;
    } finally {
      unawaited(watch.cancel());
      _busyMending = false;
    }
  }

  /// Tells friends what is playing, if I share that, and leads a session one
  /// of them has just joined me in.
  Future<void> _beat() async {
    if (!isLoaded || _api.session == null) return;
    final jam = await _api.listeningBeat(book.value!.id, position, speed);
    final together = _ref.read(percolateJamProvider);
    if (jam != null && together.id.value == null) await together.adopt(jam);
  }

  /// For what may fail without anyone needing to know: offline, or a server
  /// too old to have it. The next one tries again.
  Future<void> _quiet(Future<void> Function() send) async {
    try {
      await send();
    } catch (_) {
      // nothing to do
    }
  }

  /// Where to resume: whichever of the server and this device was later.
  /// Offline, the device's own note is used.
  Future<Duration> _place(String bookId, PercolateDownload? local) async {
    var here = local?.position ?? Duration.zero;
    var hereAt = local?.positionAt;
    // reached on this device, but not sent yet
    final unsent = await _outbox.place(bookId);
    if (unsent != null && (hereAt == null || unsent.at.isAfter(hereAt))) {
      (here, hereAt) = (unsent.position, unsent.at);
    }
    try {
      final asked = _api.savedPlace(bookId);
      final server = await (local == null ? asked : asked.timeout(_patience));
      if (server != null && (hereAt == null || server.$2.isAfter(hereAt))) {
        return server.$1;
      }
    } catch (_) {
      if (local == null) rethrow;
      offline = true;
    }
    return here;
  }

  PercolateOutbox get _outbox => _ref.read(percolateOutboxProvider);

  /// Sends the time listened in this sitting. Each send replaces the last;
  /// one that fails is kept, and sent when the server is back.
  Future<void> _saveSitting({bool stop = false}) async {
    final sitting = _clock.read(DateTime.now(), stop: stop);
    if (sitting == null || _api.session == null) return;
    if (sitting.listened < const Duration(seconds: 10)) return;
    final outbox = _outbox;
    try {
      await _api.saveSitting(
        sitting.id,
        sitting.book,
        sitting.started,
        sitting.listened,
      );
      await outbox.sittingSent(sitting.id, sitting.listened);
    } on PercolateException catch (e) {
      if (!percolateWorthRetrying(e)) return;
      await outbox.keepSitting(
        sitting.id,
        sitting.book,
        sitting.started,
        sitting.listened,
      );
    }
  }

  /// Saves the place in the whole book; skipped while lengths are unknown.
  Future<void> save() async {
    if (!isLoaded || _api.session == null) return;
    final index = _handler.player.currentIndex ?? 0;
    if (_lengths.take(index).any((d) => d == Duration.zero)) return;
    final id = book.value!.id;
    final place = position, at = DateTime.now(), outbox = _outbox;
    final whole = _lengths.fold(Duration.zero, (a, b) => a + b);
    try {
      await _downloads.savePosition(id, place);
    } catch (_) {
      // no room, perhaps: the server may still take it
    }
    try {
      await _api.saveProgress(id, place, whole, at: at);
      await outbox.placeSent(id, at);
    } on PercolateException catch (e) {
      if (percolateWorthRetrying(e)) {
        await outbox.keepPlace((
          book: id,
          position: place,
          total: whole,
          at: at,
        ));
      }
    }
  }

  Future<void> stop() async {
    sleep.cancelSleepTimer();
    // sent now, while the connection is still this account's
    await _saveSitting(stop: true);
    await save();
    if (isLoaded) {
      await _quiet(_api.listeningStop);
      await _handler.stop();
    }
    book.value = null;
    unawaited(_dropAhead());
    _mending++;
    _held = null;
  }

  void dispose() {
    _saver?.cancel();
    finished.dispose();
    trouble.dispose();
    stopped.dispose();
    _ticking?.cancel();
    _playing?.cancel();
    book.dispose();
  }

  LibraryItemDetail _item(
    PercolateBook b,
    List<AudioTrack> tracks,
    double duration,
  ) => LibraryItemDetail(
    id: b.id,
    mediaType: 'book',
    coverPath: null,
    updatedAt: 0,
    title: b.title,
    subtitle: null,
    authors: [if (b.authors.isNotEmpty) AuthorRef(id: '', name: b.authors)],
    narrators: const [],
    series: const [],
    genres: const [],
    description: null,
    publishedYear: null,
    duration: duration,
    chapters: const [],
    hasEbook: false,
    progress: null,
    tracks: tracks,
  );
}

final percolatePlayerProvider = Provider<PercolatePlayer>((ref) {
  final player = PercolatePlayer(ref);
  ref.onDispose(player.dispose);
  return player;
});
