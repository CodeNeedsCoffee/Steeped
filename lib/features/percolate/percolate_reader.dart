import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/storage/app_database.dart';
import '../../models/audio_track.dart';
import '../../models/ebook_file.dart';
import '../../models/library_item_detail.dart';
import '../../models/media_progress.dart';
import '../ebook/comic_reader_screen.dart';
import '../ebook/data/ebook_repository.dart';
import '../ebook/data/pending_ebook_progress_store.dart';
import '../ebook/data/reading_position.dart';
import '../ebook/epub_reader_screen.dart';
import '../ebook/pdf_reader_screen.dart';
import '../ebook/state/ebook_providers.dart';
import '../linking/link_providers.dart';
import '../linking/link_switch.dart';
import '../linking/precise_service.dart';
import '../linking/read_along.dart';
import '../linking/reader_dock.dart';
import '../library/state/library_providers.dart';
import '../player/data/progress_repository.dart';
import '../player/state/playback_controller.dart';
import '../../l10n/l10n.dart';
import '../ebook/reader_sharing.dart';
import 'percolate_reader_sharing.dart';
import 'percolate_widgets.dart';
import 'percolate_actions.dart';
import '../settings/state/settings_providers.dart';
import 'percolate_api.dart';
import 'percolate_checkpoints.dart';
import 'percolate_downloads.dart';
import 'percolate_notes.dart';
import 'percolate_outbox.dart';
import 'percolate_player.dart';
import 'percolate_providers.dart';
import 'percolate_reading.dart';
import 'percolate_switch.dart';

/// Opens a Percolate ebook or comic in Steeped's own readers. The services the
/// readers use are swapped for Percolate ones underneath them, so nothing
/// about the book reaches an Audiobookshelf server.
Future<void> openPercolateReader(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book,
  PercolateFile file,
) async {
  final api = ref.read(percolateApiProvider);
  final db = ref.read(appDatabaseProvider);
  final format = file.ebookFormat!;
  final item = percolateEbookItem(book, file);
  final player = ref.read(percolatePlayerProvider);
  // This book's audiobook while it is the one playing: what turns on the
  // reader's player strip, following and "Play from here".
  LibraryItemDetail? listening() {
    final total = player.total;
    if (total == null || !player.isLoaded || player.book.value!.id != book.id) {
      return null;
    }
    return percolateListeningItem(book, player.chapters, total);
  }

  final downloads = ref.read(percolateDownloadsProvider);
  final outbox = ref.read(percolateOutboxProvider);
  // Starts the audio where the page is, without leaving it. Holds on to what
  // it needs, since the screen that opened the reader may be gone by then.
  Future<void> listen(BuildContext context, EbookPoint? point) {
    final nothing = context.l10n.percolateNothingToOpen;
    return percolateTry(context, () async {
      final kept = await downloads.find(book.id);
      final audio = PercolateParts(
        kept?.files ?? await api.files(book.id),
      ).audio;
      if (audio.isEmpty) throw PercolateException(nothing);
      Duration? from;
      if (point != null) {
        try {
          from = audioPlaceFor(
            point.fraction,
            point.spans,
            percolateAudioSpans(
              await api.chapters(book.id),
              audio.fold(Duration.zero, (sum, f) => sum + f.duration),
            ),
          );
        } on PercolateException {
          // offline: carry on from where it was last heard
        }
      }
      await player.play(book, audio, from: from);
    });
  }

  final stops = CheckpointStops();
  // KOReader saves only how far in it got: open there by that.
  try {
    final place = await api
        .ebookPlace(book.id)
        .timeout(const Duration(seconds: 4));
    stops.reach(place?.percent ?? 0, step: 0, rearm: 0);
    // a switch from listening has already picked the spot
    if (place != null &&
        place.locator.isEmpty &&
        place.percent > 0 &&
        !ref.read(pendingEbookSwitchProvider).containsKey(book.id) &&
        !ref.read(pendingEbookJumpProvider).containsKey(book.id)) {
      ref
          .read(pendingEbookJumpProvider.notifier)
          .update(
            (m) => {...m, book.id: (place.percent / 100).clamp(0.0, 1.0)},
          );
    }
  } catch (_) {
    // offline: the reader opens at its own place
  }
  if (book.workId case final work?) {
    try {
      stops.marks = await api
          .checkpointsIn(work)
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      // offline: read on without them
    }
  }
  if (!context.mounted) return;
  final navigator = Navigator.of(context, rootNavigator: true);
  // says so when a page turns past a circle's checkpoint; while the audiobook
  // plays, the player does the stopping
  void turned(double percent) {
    final label = stops.reach(percent, step: 10, rearm: 1);
    final on =
        ref.read(appSettingsProvider).valueOrNull?.stopAtCheckpoints ?? false;
    if (label == null || !on || player.playing || !navigator.mounted) return;
    unawaited(percolateAtCheckpoint(navigator.context, label));
  }

  // over the tabs: reading takes the whole screen
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => ProviderScope(
        overrides: [
          itemDetailProvider.overrideWith((ref, id) async => item),
          ebookRepositoryProvider.overrideWithValue(
            PercolateEbookRepository(
              api,
              db,
              downloads: ref.read(percolateDownloadsProvider),
            ),
          ),
          progressRepositoryProvider.overrideWithValue(
            PercolateProgressRepository(api, onPlace: turned),
          ),
          // its own key, so the Audiobookshelf retry queue never sees these
          pendingEbookProgressStoreProvider.overrideWithValue(
            PendingEbookProgressStore(
              db,
              profileId:
                  ref.read(percolateAccountProvider)?.profileId ?? 'percolate',
            ),
          ),
          ...percolateReadAlong(player.book, listening),
          readerSharingProvider.overrideWithValue(
            PercolateReaderSharing(api, book.id),
          ),
          if (book.hasAudio) readerListenProvider.overrideWithValue(listen),
          preciseAudioProvider.overrideWithValue(
            (_) => percolatePreciseAudio(
              api,
              ref.read(percolateDownloadsProvider),
              book.id,
              onIos: Platform.isIOS,
            ),
          ),
          readerShowsCoverProvider.overrideWithValue(false),
        ],
        child: PercolateReadingTimer(
          api: api,
          outbox: outbox,
          book: book.id,
          // the player counts its own time, read along or not
          elsewhere: () => player.playing,
          child: switch (format) {
            'epub' => EpubReaderScreen(itemId: book.id),
            'pdf' => PdfReaderScreen(itemId: book.id),
            _ => ComicReaderScreen(itemId: book.id),
          },
        ),
      ),
    ),
  );
}

/// A Percolate ebook as Steeped's readers and caches describe one.
LibraryItemDetail percolateEbookItem(PercolateBook book, PercolateFile file) {
  final format = file.ebookFormat!;
  return LibraryItemDetail(
    id: book.id,
    mediaType: 'book',
    coverPath: null,
    updatedAt: 0,
    title: book.title,
    subtitle: null,
    authors: [
      if (book.authors.isNotEmpty) AuthorRef(id: '', name: book.authors),
    ],
    narrators: const [],
    series: const [],
    genres: const [],
    description: null,
    publishedYear: null,
    duration: null,
    chapters: const [],
    hasEbook: true,
    progress: null,
    tracks: const [],
    ebookFile: EbookFile(
      ino: file.id,
      filename: '${file.id}.$format',
      format: format,
      size: file.size,
    ),
  );
}

/// The book's audio for Precise to listen to: the downloaded files, or else
/// the server's (not on iOS, which only hears files).
Future<PreciseAudio?> percolatePreciseAudio(
  PercolateApi api,
  PercolateDownloads downloads,
  String book, {
  required bool onIos,
}) async {
  final local = await downloads.find(book);
  if (local == null && onIos) return null;
  final List<PercolateFile> files;
  try {
    files =
        local?.files ??
        [
          for (final f in await api.files(book))
            if (f.kind == 'audio') f,
        ];
  } on PercolateException {
    return null;
  }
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
  return (
    tracks: tracks,
    source: (AudioTrack t) async {
      if (local != null) {
        final path = local.paths[t.index];
        // Android takes a file's path where it takes a link
        return {onIos ? 'path' : 'url': path};
      }
      try {
        return {'url': await api.streamUrl(files[t.index].id)};
      } on PercolateException {
        return null;
      }
    },
  );
}

/// Tells the reader what is [listening], again whenever [changed] does.
List<Override> percolateReadAlong(
  Listenable changed,
  LibraryItemDetail? Function() listening,
) => [
  linkedAudioProvider.overrideWith((ref, id) => listening()),
  linkedPlayingProvider.overrideWith((ref, id) {
    var gone = false;
    void update() {
      if (!gone) ref.state = listening();
    }

    changed.addListener(update);
    ref.onDispose(() {
      gone = true;
      changed.removeListener(update);
    });
    // Set a moment later: the reader acts on seeing it change.
    Future.microtask(update);
    return null;
  }),
];

/// The playing audiobook as the reader's player strip describes one. It has no
/// tracks, so nothing tries to fetch its audio from anywhere else.
LibraryItemDetail percolateListeningItem(
  PercolateBook book,
  List<(String, Duration)> chapters,
  Duration total,
) => LibraryItemDetail(
  id: book.id,
  mediaType: 'book',
  coverPath: null,
  updatedAt: 0,
  title: book.title,
  subtitle: null,
  authors: [if (book.authors.isNotEmpty) AuthorRef(id: '', name: book.authors)],
  narrators: const [],
  series: const [],
  genres: const [],
  description: null,
  publishedYear: null,
  duration: total.inMilliseconds / 1000,
  chapters: [
    for (final s in percolateAudioSpans(chapters, total))
      BookChapter(title: s.title, start: s.start, end: s.end),
  ],
  hasEbook: false,
  progress: null,
  tracks: const [],
);

class PercolateEbookRepository extends EbookRepository {
  PercolateEbookRepository(
    this._api,
    AppDatabase db, {
    PercolateDownloads? downloads,
  }) : _downloads = downloads,
       super(Dio(), db) {
    _notes = PercolateNotes(
      _api,
      (key) async => (await (db.select(
        db.keyValueEntries,
      )..where((t) => t.key.equals(key))).getSingleOrNull())?.value,
      (key, value) => db
          .into(db.keyValueEntries)
          .insertOnConflictUpdate(
            KeyValueEntriesCompanion.insert(key: key, value: value),
          ),
    );
  }

  final PercolateApi _api;
  final PercolateDownloads? _downloads;
  late final PercolateNotes _notes;

  @override
  Future<List<EbookHighlight>> loadHighlights(String itemId) =>
      _notes.loadHighlights(itemId);

  @override
  Future<void> saveHighlights(String itemId, List<EbookHighlight> items) =>
      _notes.saveHighlights(itemId, items);

  @override
  Future<List<EbookBookmark>> loadBookmarks(String itemId) =>
      _notes.loadBookmarks(itemId);

  @override
  Future<void> saveBookmarks(String itemId, List<EbookBookmark> bookmarks) =>
      _notes.saveBookmarks(itemId, bookmarks);

  Future<File> _file(LibraryItemDetail item) async {
    try {
      final kept = await _downloads?.find(item.id);
      if (kept?.ebook?.id == item.ebookFile!.ino) return File(kept!.ebookPath!);
    } catch (_) {
      // fetched as usual
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/percolate_ebooks');
    await dir.create(recursive: true);
    return File('${dir.path}/${item.ebookFile!.filename}');
  }

  @override
  Future<File> ensureLocalFile(
    LibraryItemDetail item, {
    void Function(double)? onProgress,
  }) async {
    final file = await _file(item);
    final size = item.ebookFile!.size;
    if (size > 0 && await file.exists() && await file.length() == size) {
      _countPages(item, file);
      return file;
    }
    final part = '${file.path}.part';
    await _api.download(
      await _api.streamUrl(item.ebookFile!.ino),
      part,
      onProgress: onProgress,
    );
    final kept = await File(part).rename(file.path);
    _countPages(item, kept);
    return kept;
  }

  /// Once per opening, and never in the way of reading.
  void _countPages(LibraryItemDetail item, File file) => unawaited(
    percolateReportPages(_api, item.id, file.path, item.ebookFile!.format),
  );

  @override
  Future<void> evict(LibraryItemDetail item) async {
    final file = await _file(item);
    if (await file.exists()) await file.delete();
  }
}

class PercolateProgressRepository implements ProgressRepository {
  PercolateProgressRepository(this._api, {this.onPlace});

  final PercolateApi _api;

  /// Told the percentage reached, each time the place is saved.
  final void Function(double percent)? onPlace;

  @override
  Future<MediaProgress?> fetchProgress(String libraryItemId) async {
    final place = await _api.ebookPlace(libraryItemId);
    if (place == null) return null;
    return MediaProgress(
      progress: 0,
      currentTime: 0,
      isFinished: place.percent >= 99,
      ebookLocation: place.locator,
      ebookProgress: place.percent / 100,
      lastUpdate: place.at,
    );
  }

  @override
  Future<void> updateEbookProgress({
    required String libraryItemId,
    required String ebookLocation,
    required double ebookProgress,
    bool? isFinished,
  }) {
    onPlace?.call(ebookProgress * 100);
    return _api.saveEbookPlace(
      libraryItemId,
      ebookLocation,
      ebookProgress * 100,
    );
  }

  // The readers never do these.
  @override
  Future<void> updateProgress({
    required String libraryItemId,
    required double currentTime,
    required double duration,
    bool? isFinished,
    String? episodeId,
  }) async {}

  @override
  Future<void> discardProgress({
    required String libraryItemId,
    String? episodeId,
  }) async {}
}
