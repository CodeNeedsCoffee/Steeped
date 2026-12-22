import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_handler_provider.dart';
import '../../core/audio/steeped_audio_handler.dart';
import '../../models/audio_track.dart';
import '../../models/library_item_detail.dart';
import '../player/state/playback_controller.dart';
import 'percolate_api.dart';
import 'percolate_downloads.dart';
import 'percolate_providers.dart';

/// Plays a Percolate book through the app's background player, so it has the
/// lock-screen and notification controls. Progress is saved to Percolate only.
class PercolatePlayer {
  PercolatePlayer(this._ref);

  final Ref _ref;

  /// The book loaded now, for the screen to watch.
  final book = ValueNotifier<PercolateBook?>(null);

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

  Future<void> play(PercolateBook next, List<PercolateFile> files) async {
    await save();
    // Ends any Audiobookshelf playback first, so nothing of ours is ever
    // reported to that server.
    await _ref.read(playbackControllerProvider.notifier).closePlayer();
    _handler.onItemFinished = save;
    _handler.onPlayerError = (_) {};

    final local = await _downloads.find(next.id);
    final sources = local != null
        ? [for (final p in local.paths) Uri.file(p)]
        : [for (final f in files) Uri.parse(await _api.streamUrl(f.id))];
    _lengths = [for (final f in files) f.duration];
    final at = trackAt(_lengths, await _place(next.id, local));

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
    book.value = next;

    _playing ??= _handler.playbackState.map((s) => s.playing).distinct().listen(
      (playing) {
        if (!playing) unawaited(save());
      },
    );
    _saver ??= Timer.periodic(const Duration(seconds: 15), (_) {
      if (_handler.player.playing) unawaited(save());
    });
    unawaited(_handler.play());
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
    }
    return local?.position ?? Duration.zero;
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
    await save();
    if (isLoaded) await _handler.stop();
    book.value = null;
  }

  void dispose() {
    _saver?.cancel();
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
