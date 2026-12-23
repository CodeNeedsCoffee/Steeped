import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart' show PlayerException;

import '../../core/audio/audio_handler_provider.dart';
import '../../core/audio/steeped_audio_handler.dart';
import '../../models/audio_track.dart';
import '../../models/library_item_detail.dart';
import '../player/state/playback_controller.dart';
import 'percolate_api.dart';
import 'percolate_downloads.dart';
import 'percolate_jam.dart';
import 'percolate_providers.dart';
import 'percolate_stats.dart';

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

  /// Minutes the sleep timer was set for, or null when it is off.
  final sleepMinutes = ValueNotifier<int?>(null);

  /// Kept while the app runs, so the next book plays at the same speed.
  double speed = 1;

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

  Timer? _sleeper;
  final _clock = ListeningClock();
  List<Duration> _lengths = const [];
  Timer? _saver;
  StreamSubscription<bool>? _playing;

  SteepedAudioHandler get _handler => _ref.read(audioHandlerProvider);
  PercolateApi get _api => _ref.read(percolateApiProvider);
  PercolateDownloads get _downloads => _ref.read(percolateDownloadsProvider);

  /// Whether the background player still holds our book: something else may
  /// have been played since.
  bool get isLoaded =>
      book.value != null &&
      _ref.read(currentPlaybackItemProvider) == null &&
      _handler.mediaItem.value?.id == book.value!.id;

  /// The whole book's length, or null while any file's length is unknown.
  Duration? get total => _lengths.isEmpty || _lengths.contains(Duration.zero)
      ? null
      : _lengths.fold<Duration>(Duration.zero, (a, b) => a + b);

  /// Where playback is in the whole book.
  Duration get position => bookPosition(
    _lengths,
    _handler.player.currentIndex ?? 0,
    _handler.player.position,
  );

  Future<void> seek(Duration to) async {
    final at = trackAt(_lengths, to);
    await _handler.player.seek(at.offset, index: at.index);
    await save();
  }

  Future<void> setSpeed(double value) async {
    speed = value;
    await _handler.setSpeed(value);
  }

  /// Pauses after [minutes]; null turns the timer off.
  void sleep(int? minutes) {
    _sleeper?.cancel();
    sleepMinutes.value = minutes;
    if (minutes == null) return;
    _sleeper = Timer(Duration(minutes: minutes), () {
      sleepMinutes.value = null;
      if (isLoaded) unawaited(_handler.pause());
    });
  }

  /// Marks the place playing now.
  Future<void> addBookmark() => _api.addNote('bookmarks', book.value!.id, {
    'position_ms': position.inMilliseconds,
  });

  /// [from] starts there instead of where listening stopped.
  Future<void> play(
    PercolateBook next,
    List<PercolateFile> files, {
    Duration? from,
  }) async {
    await save();
    // Ends any Audiobookshelf playback first, so nothing of ours is ever
    // reported to that server.
    await _ref.read(playbackControllerProvider.notifier).closePlayer();
    _handler.onItemFinished = save;
    _handler.onPlayerError = (PlayerException e) {
      // the server answers 503 while as many people listen as it allows
      trouble.value = '${e.message}'.contains('503')
          ? PercolateTrouble.full
          : PercolateTrouble.stopped;
    };
    trouble.value = null;
    offline = false;
    lent = files.any((f) => f.lent);
    _files = files;

    final local = await _downloads.find(next.id);
    final sources = local != null
        ? [for (final p in local.paths) Uri.file(p)]
        : [for (final f in files) Uri.parse(await _api.streamUrl(f.id))];
    _lengths = [for (final f in files) f.duration];
    final at = trackAt(_lengths, from ?? await _place(next.id, local));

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
      artUri: local != null ? null : Uri.parse(_api.coverUrl(next.id)),
      artHeaders: _api.authHeaders,
    );
    await _handler.player.seek(at.offset, index: at.index);
    await _handler.setSpeed(speed);
    try {
      chapters = await _api.chapters(next.id);
    } on PercolateException {
      chapters = local?.chapters ?? const [];
    }
    book.value = next;

    _playing ??= _handler.playbackState.map((s) => s.playing).distinct().listen(
      (playing) {
        if (playing && isLoaded) {
          _clock.start(book.value!.id, DateTime.now());
        } else {
          unawaited(_saveSitting(stop: true));
          unawaited(save());
          unawaited(_quiet(_api.listeningStop));
        }
      },
    );
    _saver ??= Timer.periodic(const Duration(seconds: 15), (_) {
      if (_handler.player.playing) {
        unawaited(save());
        unawaited(_saveSitting());
        unawaited(_quiet(_beat));
      }
    });
    unawaited(_handler.play());
    unawaited(_quiet(_beat));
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
    } on PercolateException {
      // nothing to do
    }
  }

  /// Where to resume: whichever of the server and this device was later.
  /// Offline, the device's own note is used.
  Future<Duration> _place(String bookId, PercolateDownload? local) async {
    try {
      final server = await _api.savedPlace(bookId);
      final here = local?.positionAt;
      if (server != null && (here == null || server.$2.isAfter(here))) {
        return server.$1;
      }
    } catch (_) {
      if (local == null) rethrow;
      offline = true;
    }
    return local?.position ?? Duration.zero;
  }

  /// Sends the time listened in this sitting. Each send replaces the last, so
  /// a failed one is made up by the next.
  Future<void> _saveSitting({bool stop = false}) async {
    final sitting = _clock.read(DateTime.now(), stop: stop);
    if (sitting == null || _api.session == null) return;
    if (sitting.listened < const Duration(seconds: 10)) return;
    try {
      await _api.saveSitting(
        sitting.id,
        sitting.book,
        sitting.started,
        sitting.listened,
      );
    } catch (_) {
      // the next save will try again
    }
  }

  /// Saves the place in the whole book; skipped while lengths are unknown.
  Future<void> save() async {
    if (!isLoaded || _api.session == null) return;
    final player = _handler.player;
    final index = player.currentIndex ?? 0;
    if (_lengths.take(index).any((d) => d == Duration.zero)) return;
    final id = book.value!.id;
    final position = bookPosition(_lengths, index, player.position);
    try {
      await _downloads.savePosition(id, position);
      await _api.saveProgress(
        id,
        position,
        _lengths.fold(Duration.zero, (a, b) => a + b),
      );
    } catch (_) {
      // the next save will try again
    }
  }

  Future<void> stop() async {
    sleep(null);
    // sent now, while the connection is still this account's
    await _saveSitting(stop: true);
    await save();
    if (isLoaded) {
      await _quiet(_api.listeningStop);
      await _handler.stop();
    }
    book.value = null;
  }

  void dispose() {
    _saver?.cancel();
    _sleeper?.cancel();
    sleepMinutes.dispose();
    trouble.dispose();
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
