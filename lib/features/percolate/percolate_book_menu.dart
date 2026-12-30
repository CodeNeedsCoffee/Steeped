import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import 'percolate_actions.dart';
import 'percolate_api.dart';
import 'percolate_desk.dart';
import 'percolate_outbox.dart';
import 'percolate_paper.dart';
import 'percolate_player.dart';
import 'percolate_providers.dart';
import 'percolate_upload.dart' show percolateSize;
import 'percolate_widgets.dart';

typedef PercolateChanged = Future<void> Function();

Future<void> _nothing() async {}

/// Notes a change, and shows it wherever books are listed.
Future<void> percolateNoteChange(
  WidgetRef ref, [
  PercolateChanged? after,
]) async {
  final desk = ref.read(percolateDeskProvider);
  final api = ref.read(percolateApiProvider);
  await Future.wait([
    for (final read in [desk.readPlaces, desk.readList])
      () async {
        try {
          await read(api);
        } catch (_) {
          // read again with the library
        }
      }(),
  ]);
  desk.touch();
  await after?.call();
}

/// Puts a book on my to-be-read list or takes it off, and offers to undo it.
Future<void> percolateSetToBeRead(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book, {
  required bool on,
  bool top = false,
  PercolateChanged after = _nothing,
}) => percolateTry(context, () async {
  final l10n = context.l10n;
  final api = ref.read(percolateApiProvider);
  final desk = ref.read(percolateDeskProvider);
  final before = desk.toBeRead.value ?? const [];
  await api.setToBeRead(book.id, on, top: top);
  await percolateNoteChange(ref, after);
  if (!context.mounted) return;
  percolateSay(
    context,
    on ? l10n.percolateToBeReadAdded : l10n.percolateToBeReadRemoved,
    undo: () async {
      await api.setToBeRead(book.id, !on);
      if (!on) {
        // back where it was
        if (await api.toBeRead() case final list?) {
          await api.reorderList(list.id, before);
        }
      }
      if (context.mounted) await percolateNoteChange(ref, after);
    },
  );
});

/// Says a book is finished, or that it isn't after all.
Future<void> percolateSetFinished(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book, {
  required bool on,
  PercolateChanged after = _nothing,
}) => percolateTry(context, () async {
  final l10n = context.l10n;
  final api = ref.read(percolateApiProvider);
  await api.setFinished(book.id, on);
  await percolateNoteChange(ref, after);
  if (!context.mounted) return;
  percolateSay(
    context,
    on ? l10n.percolateMarkedFinished : l10n.percolateMarkedUnfinished,
    undo: () async {
      await api.setFinished(book.id, !on);
      if (context.mounted) await percolateNoteChange(ref, after);
    },
  );
});

/// Asks, then puts a book back to its start.
Future<void> percolateStartOver(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book, {
  PercolateChanged after = _nothing,
}) async {
  final l10n = context.l10n;
  if (!await percolateConfirm(
        context,
        title: l10n.percolateStartOverTitle,
        body: l10n.percolateStartOverBody(book.title),
        action: l10n.percolateStartOver,
      ) ||
      !context.mounted) {
    return;
  }
  final downloads = ref.read(percolateDownloadsProvider);
  final outbox = ref.read(percolateOutboxProvider);
  final player = ref.read(percolatePlayerProvider);
  await percolateTry(context, () async {
    await ref.read(percolateApiProvider).startOver(book.id);
    try {
      // what this device remembers would win otherwise
      await outbox.placeSent(book.id, DateTime.now());
      await downloads.savePosition(book.id, Duration.zero);
    } catch (_) {
      // nothing is kept here
    }
    if (player.isLoaded && player.book.value?.id == book.id) {
      await player.seek(Duration.zero);
    }
    await percolateNoteChange(ref, after);
    if (context.mounted) percolateSay(context, l10n.percolateStartedOver);
  });
}

/// My shelves, with a tick on those that have the book, and a new one on top.
Future<void> percolateShelve(
  BuildContext context,
  PercolateApi api,
  PercolateBook book,
) => percolateSheet<void>(context, (_) => _Shelve(api: api, book: book));

class _Shelve extends StatefulWidget {
  const _Shelve({required this.api, required this.book});

  final PercolateApi api;
  final PercolateBook book;

  @override
  State<_Shelve> createState() => _ShelveState();
}

class _ShelveState extends State<_Shelve> {
  List<PercolateShelf>? _shelves;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_run(null));
  }

  Future<void> _run(Future<void> Function()? change) async {
    if (_busy) return;
    _busy = true;
    try {
      await change?.call();
      final shelves = await widget.api.shelves();
      if (mounted) {
        setState(() {
          _shelves = shelves;
          _error = null;
        });
      }
    } on PercolateException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      _busy = false;
    }
  }

  Future<void> _new() async {
    final name = await percolateAsk(context, context.l10n.percolateName);
    if (name == null) return;
    await _run(() async {
      final id = await widget.api.addShelf(name);
      if (id.isNotEmpty) await widget.api.putOnShelf(id, widget.book.id, 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shelves = _shelves;
    return PercolateSheet(
      title: l10n.percolateAddToShelf,
      body: shelves != null && shelves.isEmpty
          ? l10n.percolateShelvesExplained
          : null,
      child: Column(
        children: [
          PercolateRow(
            leading: const Icon(Icons.add),
            title: l10n.percolateNewShelf,
            onTap: _new,
          ),
          if (_error != null)
            PercolateNote(_error!, error: true, margin: EdgeInsets.zero)
          else if (shelves == null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: CircularProgressIndicator(
                semanticsLabel: l10n.percolateLoading,
              ),
            ),
          for (final s in shelves ?? const <PercolateShelf>[])
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.name),
              value: s.books.contains(widget.book.id),
              onChanged: (on) => _run(
                () => widget.api.setOnShelf(s, widget.book.id, on ?? false),
              ),
            ),
        ],
      ),
    );
  }
}

/// What can be done with a book without opening its page: held down on its
/// cover or row.
Future<void> percolateBookMenu(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book, {
  VoidCallback? onOpen,
  PercolateChanged after = _nothing,
}) async {
  final l10n = context.l10n;
  final desk = ref.read(percolateDeskProvider);
  final percent = desk.percents.value[book.id] ?? 0;
  final list = desk.toBeRead.value;
  // whichever copy of it is on the list
  final onList = list == null ? null : desk.listed(book);
  final listed = onList != null;
  final downloads = ref.read(percolateDownloadsProvider);
  final kept = await downloads.find(book.id) != null;
  if (!context.mounted) return;
  final fetching = percolateDownloading.value.containsKey(book.id);
  await percolateGroups(context, book.title, [
    (
      null,
      [
        if (book.hasAudio)
          (
            percent > 0 && percent < 100
                ? l10n.percolateResume
                : l10n.percolateListen,
            () => percolateListen(context, ref, book),
          ),
        if (book.hasEbook || book.isComic)
          (l10n.percolateRead, () => percolateRead(context, ref, book)),
        if (book.isPaper)
          (
            l10n.percolateLogPages,
            () => percolateLogPages(context, ref, book, after: after),
          ),
        if (onOpen != null) (l10n.percolateAboutBook, onOpen),
      ],
    ),
    (
      null,
      [
        if (list != null && !listed)
          (
            l10n.percolateToBeReadAdd,
            () => percolateSetToBeRead(
              context,
              ref,
              book,
              on: true,
              after: after,
            ),
          ),
        if (list != null && list.firstOrNull != (onList ?? book).id)
          (
            l10n.percolateToBeReadTop,
            () => percolateSetToBeRead(
              context,
              ref,
              onList ?? book,
              on: true,
              top: true,
              after: after,
            ),
          ),
        if (listed)
          (
            l10n.percolateToBeReadRemove,
            () => percolateSetToBeRead(
              context,
              ref,
              onList,
              on: false,
              after: after,
            ),
          ),
        (
          l10n.percolateAddToShelf,
          () => percolateShelve(context, ref.read(percolateApiProvider), book),
        ),
        if (fetching)
          (
            l10n.percolateCancelDownload,
            () => ref.read(percolateFetchingProvider).cancel(book.id),
          )
        else if (kept)
          (
            l10n.percolateRemoveDownload,
            () async {
              if (await percolateRemoveDownload(context, ref, book)) {
                await after();
              }
            },
          )
        else if (book.hasAudio || book.hasEbook || book.isComic)
          (l10n.percolateDownload, () => _download(context, ref, book, after)),
      ],
    ),
    (
      null,
      [
        if (percent < 100)
          (
            l10n.percolateMarkFinished,
            () => percolateSetFinished(
              context,
              ref,
              book,
              on: true,
              after: after,
            ),
          )
        else
          (
            l10n.percolateMarkUnfinished,
            () => percolateSetFinished(
              context,
              ref,
              book,
              on: false,
              after: after,
            ),
          ),
        if (percent > 0)
          (
            l10n.percolateStartOver,
            () => percolateStartOver(context, ref, book, after: after),
          ),
      ],
    ),
  ]);
}

/// Says how large it is first: from a list there is nowhere else to see it.
Future<void> _download(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book,
  PercolateChanged after,
) => percolateTry(context, () async {
  final l10n = context.l10n;
  final parts = await percolateParts(ref, book);
  if (!context.mounted) return;
  if (!await percolateConfirm(
        context,
        title: l10n.percolateDownload,
        body: l10n.percolateDownloadSize(
          book.title,
          percolateSize(parts.bytes),
        ),
        action: l10n.percolateDownload,
        danger: false,
      ) ||
      !context.mounted) {
    return;
  }
  await percolateDownload(context, ref, book, parts);
  ref.read(percolateDeskProvider).touch();
  await after();
});

/// Says how large several books are together, then fetches them.
Future<void> percolateKeepAll(
  BuildContext context,
  WidgetRef ref,
  PercolateApi api,
  List<PercolateBook> books,
) => percolateTry(context, () async {
  final l10n = context.l10n;
  final downloads = ref.read(percolateDownloadsProvider);
  final desk = ref.read(percolateDeskProvider);
  final wanted = <(PercolateBook, PercolateParts)>[];
  for (final b in books) {
    if (b.isPaper) continue;
    if (await downloads.find(b.id) != null) continue;
    final parts = PercolateParts(await api.files(b.id));
    if (!parts.lent && parts.toKeep.isNotEmpty) wanted.add((b, parts));
  }
  if (!context.mounted) return;
  if (wanted.isEmpty) return percolateSay(context, l10n.percolateAllDownloaded);
  final size = wanted.fold(0, (sum, w) => sum + w.$2.bytes);
  if (!await percolateConfirm(
        context,
        title: l10n.percolateDownloadAll,
        body: l10n.percolateDownloadCount(wanted.length, percolateSize(size)),
        action: l10n.percolateDownload,
        danger: false,
      ) ||
      !context.mounted) {
    return;
  }
  percolateSay(context, l10n.percolateDownloadStarted);
  // the page needn't wait for it
  unawaited(
    percolateDownloadAll(context, ref, wanted).then((_) => desk.touch()),
  );
});

/// Asks, then takes a book off this device. Returns whether it went.
Future<bool> percolateRemoveDownload(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book,
) async {
  final l10n = context.l10n;
  final downloads = ref.read(percolateDownloadsProvider);
  if (!await percolateConfirm(
        context,
        title: l10n.percolateRemoveDownload,
        body: l10n.percolateRemoveDownloadBody(book.title),
        action: l10n.percolateRemoveDownload,
      ) ||
      !context.mounted) {
    return false;
  }
  final desk = ref.read(percolateDeskProvider);
  return percolateTry(context, () async {
    await downloads.remove(book.id);
    desk.touch();
  });
}

/// Opens [percolateBookMenu] when the cover or row inside is held down.
class PercolateHold extends ConsumerWidget {
  const PercolateHold({
    required this.book,
    required this.child,
    this.onOpen,
    this.after = _nothing,
    super.key,
  });

  final PercolateBook book;
  final Widget child;
  final VoidCallback? onOpen;
  final PercolateChanged after;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void menu() {
      unawaited(Feedback.forLongPress(context));
      unawaited(
        percolateBookMenu(context, ref, book, onOpen: onOpen, after: after),
      );
    }

    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: context.l10n.percolateMore): menu,
      },
      child: GestureDetector(
        onLongPress: menu,
        // a mouse's other button
        onSecondaryTap: menu,
        child: child,
      ),
    );
  }
}
