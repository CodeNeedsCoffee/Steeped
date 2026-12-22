import 'dart:io';

import 'package:dio/dio.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/storage/app_database.dart';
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
import '../library/state/library_providers.dart';
import '../player/data/progress_repository.dart';
import '../player/state/playback_controller.dart';
import 'percolate_api.dart';
import 'percolate_notes.dart';
import 'percolate_providers.dart';

/// Opens a Percolate ebook or comic in Steeped's own readers. The services the
/// readers use are swapped for Percolate ones underneath them, so nothing
/// about the book reaches an Audiobookshelf server.
Future<void> openPercolateReader(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book,
  PercolateFile file,
) {
  final api = ref.read(percolateApiProvider);
  final db = ref.read(appDatabaseProvider);
  final format = file.ebookFormat!;
  final item = percolateEbookItem(book, file);
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ProviderScope(
        overrides: [
          itemDetailProvider.overrideWith((ref, id) async => item),
          ebookRepositoryProvider.overrideWithValue(
            PercolateEbookRepository(api, db),
          ),
          progressRepositoryProvider.overrideWithValue(
            PercolateProgressRepository(api),
          ),
          // its own key, so the Audiobookshelf retry queue never sees these
          pendingEbookProgressStoreProvider.overrideWithValue(
            PendingEbookProgressStore(db, profileId: 'percolate'),
          ),
        ],
        child: switch (format) {
          'epub' => EpubReaderScreen(itemId: book.id),
          'pdf' => PdfReaderScreen(itemId: book.id),
          _ => ComicReaderScreen(itemId: book.id),
        },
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

class PercolateEbookRepository extends EbookRepository {
  PercolateEbookRepository(this._api, AppDatabase db) : super(Dio(), db) {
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
      return file;
    }
    final part = '${file.path}.part';
    await _api.download(
      await _api.streamUrl(item.ebookFile!.ino),
      part,
      onProgress: onProgress,
    );
    return File(part).rename(file.path);
  }

  @override
  Future<void> evict(LibraryItemDetail item) async {
    final file = await _file(item);
    if (await file.exists()) await file.delete();
  }
}

class PercolateProgressRepository implements ProgressRepository {
  PercolateProgressRepository(this._api);

  final PercolateApi _api;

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
  }) => _api.saveEbookPlace(libraryItemId, ebookLocation, ebookProgress * 100);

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
