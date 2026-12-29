import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/app_database.dart';
import '../../l10n/l10n.dart';
import '../linking/ebook_spans.dart';
import '../linking/link_providers.dart';
import '../linking/link_switch.dart';
import '../linking/sync_strategy.dart';
import '../settings/state/settings_providers.dart';
import 'percolate_api.dart';
import 'percolate_providers.dart';
import 'percolate_reader.dart';
import 'percolate_widgets.dart';

/// Chapter titles and starts as spans of seconds, for the book's [total].
List<ChapterSpan> percolateAudioSpans(
  List<(String, Duration)> chapters,
  Duration total,
) {
  double seconds(Duration d) => d.inMilliseconds / 1000;
  if (chapters.isEmpty) return [ChapterSpan('', 0, seconds(total))];
  return [
    for (final (i, c) in chapters.indexed)
      ChapterSpan(
        c.$1,
        seconds(c.$2),
        seconds(i + 1 < chapters.length ? chapters[i + 1].$2 : total),
      ),
  ];
}

/// Where in the audiobook the reading place [fraction] is, by chapter.
Duration? audioPlaceFor(
  double fraction,
  List<ChapterSpan> ebook,
  List<ChapterSpan> audio,
) {
  final result = const EstimatedSync().map(fraction, ebook, audio);
  if (result == null) return null;
  return Duration(milliseconds: (result.position * 1000).round());
}

Future<bool> _agreed(BuildContext context, String question) async =>
    await percolateSheet<bool>(
      context,
      (context) => PercolateSheet(
        title: question,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PercolateMainButton(
              label: context.l10n.percolateJumpThere,
              onPressed: () => Navigator.pop(context, true),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.percolateStayHere),
            ),
          ],
        ),
      ),
    ) ??
    false;

Duration _total(List<PercolateFile> audio) =>
    audio.fold(Duration.zero, (sum, f) => sum + f.duration);

/// Where to start listening when the book has been read further on since it
/// was last heard, and the listener wants that; otherwise null.
Future<Duration?> offerListenFrom(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book,
  List<PercolateFile> audio,
  PercolateFile ebook,
) async {
  final api = ref.read(percolateApiProvider);
  final total = _total(audio);
  if (total == Duration.zero) return null;
  try {
    final asked = api.savedPlace(book.id)..ignore();
    final read = await api.ebookPlace(book.id);
    if (read == null || read.percent <= 0) return null;
    final heard = await asked;
    if (heard != null && !read.at.isAfter(heard.$2)) return null;
    if (!context.mounted ||
        !await _agreed(
          context,
          context.l10n.percolateContinueFromReading(read.percent.round()),
        )) {
      return null;
    }
    var pages = const [ChapterSpan('', 0, 1)];
    if (ebook.ebookFormat == 'epub') {
      try {
        final file = await PercolateEbookRepository(
          api,
          ref.read(appDatabaseProvider),
        ).ensureLocalFile(percolateEbookItem(book, ebook));
        pages = await epubChapterSpans(file);
      } catch (_) {
        // the whole-book fraction is still a good guess
      }
    }
    return audioPlaceFor(
      read.percent / 100,
      pages,
      percolateAudioSpans(await api.chapters(book.id), total),
    );
  } on PercolateException {
    return null;
  }
}

/// Before opening the reader: when the book has been heard further on since it
/// was last read, offers to open there.
Future<void> offerReadFrom(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book,
  List<PercolateFile> audio,
  PercolateFile ebook,
) async {
  final api = ref.read(percolateApiProvider);
  final total = _total(audio);
  if (total == Duration.zero) return;
  try {
    final heard = await api.savedPlace(book.id);
    if (heard == null || heard.$1 == Duration.zero) return;
    final read = await api.ebookPlace(book.id);
    if (read != null && !heard.$2.isAfter(read.at)) return;
    final percent = (heard.$1.inMilliseconds * 100 / total.inMilliseconds)
        .clamp(0, 100)
        .round();
    if (!context.mounted ||
        !await _agreed(
          context,
          context.l10n.percolateContinueFromListening(percent),
        )) {
      return;
    }
    final chapters = await api.chapters(book.id);
    final settings = ref.read(appSettingsProvider).valueOrNull;
    final precise =
        syncModeFromName(settings?.linkSyncToEbook ?? '') == SyncMode.precise;
    final point = AudioPoint(
      seconds: heard.$1.inMilliseconds / 1000,
      spans: percolateAudioSpans(chapters, total),
      mode: precise ? SyncMode.precise : SyncMode.estimated,
      // what Precise listens to
      audio: percolateListeningItem(book, chapters, total),
    );
    if (ebook.ebookFormat == 'epub') {
      // the reader maps it onto the chapters once the book is open
      ref
          .read(pendingEbookSwitchProvider.notifier)
          .update((m) => {...m, book.id: point});
    } else {
      final f = point.fractionIn(const [ChapterSpan('', 0, 1)]);
      if (f != null) {
        ref
            .read(pendingEbookJumpProvider.notifier)
            .update((m) => {...m, book.id: f});
      }
    }
  } on PercolateException {
    // the reader opens at its own place
  }
}

/// Saves a copy of the ebook where the Kindle app or Amazon's upload page can
/// pick it up, when the server allows this book to go to a Kindle. Returns
/// false when the person cancels.
Future<bool> saveForKindle(
  WidgetRef ref,
  PercolateBook book,
  PercolateFile ebook,
) async {
  final api = ref.read(percolateApiProvider);
  await api.sendToKindle(ebook.id);
  final file = await PercolateEbookRepository(
    api,
    ref.read(appDatabaseProvider),
  ).ensureLocalFile(percolateEbookItem(book, ebook));
  final name = book.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ').trim();
  final saved = await FlutterFileDialog.saveFile(
    params: SaveFileDialogParams(
      sourceFilePath: file.path,
      fileName: '$name.${ebook.ebookFormat}',
    ),
  );
  return saved != null;
}
