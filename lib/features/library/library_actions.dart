import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/library_browse.dart';
import '../../models/library_item.dart';
import '../auth/state/session_controller.dart';
import '../auth/state/session_state.dart';
import '../auth/state/permission_providers.dart';
import '../downloads/state/download_controller.dart';
import 'series_detail_screen.dart';
import '../player/discard_progress_dialog.dart';
import '../player/now_playing_navigation.dart';
import '../player/start_over_dialog.dart';
import '../player/state/playback_controller.dart';
import 'state/library_providers.dart';
import 'state/to_be_read.dart';
import 'to_be_read_screen.dart';
import '../../l10n/l10n.dart';

/// Whether the signed-in account may change shared server data
/// (collections). Playlists are per-user and always allowed.
bool canEditCollections(WidgetRef ref) {
  final s = ref.read(sessionControllerProvider);
  if (s is! SessionAuthenticated) return false;
  final t = s.user.type;
  return t == 'root' || t == 'admin' || s.user.canUpdate;
}

void _snack(BuildContext context, String text) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

Future<String?> promptForName(
  BuildContext context, {
  required String title,
  String initial = '',
  String? action,
}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(labelText: context.l10n.name),
        onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(controller.text.trim()),
          child: Text(action ?? context.l10n.save),
        ),
      ],
    ),
  ).then((v) => (v == null || v.isEmpty) ? null : v);
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String? action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(action ?? context.l10n.delete),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// LIBRARY_PLAN.md L3: choose an existing playlist (or create one) to add a
/// book to. Tapping a playlist that already has the book removes it.
Future<void> showAddToPlaylistSheet(
  BuildContext context,
  WidgetRef ref, {
  required String libraryId,
  required String libraryItemId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => Consumer(
      builder: (sheetContext, ref, _) {
        final async = ref.watch(playlistsProvider(libraryId));
        final repo = ref.read(libraryRepositoryProvider);
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.6,
            ),
            child: async.when(
              loading: () => const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text(context.l10n.couldNotLoadPlaylists(e)),
              ),
              data: (playlists) => ListView(
                shrinkWrap: true,
                children: [
                  ListTile(title: Text(context.l10n.addToPlaylist)),
                  ListTile(
                    leading: const Icon(Icons.add),
                    title: Text(context.l10n.newPlaylistEllipsis),
                    onTap: () async {
                      final name = await promptForName(
                        sheetContext,
                        title: sheetContext.l10n.newPlaylistEllipsis,
                        action: sheetContext.l10n.create,
                      );
                      if (name == null) return;
                      try {
                        await repo.createPlaylist(
                          libraryId: libraryId,
                          name: name,
                          items: [
                            (libraryItemId: libraryItemId, episodeId: null),
                          ],
                        );
                        ref.invalidate(playlistsProvider(libraryId));
                        if (sheetContext.mounted)
                          Navigator.of(sheetContext).pop();
                        _snack(context, context.l10n.addedTo(name));
                      } catch (e) {
                        _snack(context, context.l10n.couldNotCreatePlaylist(e));
                      }
                    },
                  ),
                  for (final p in playlists)
                    ListTile(
                      leading: Icon(
                        p.contains(libraryItemId)
                            ? Icons.check_circle
                            : Icons.playlist_add,
                      ),
                      title: Text(p.name),
                      subtitle: Text(context.l10n.itemCount(p.items.length)),
                      onTap: () async {
                        try {
                          if (p.contains(libraryItemId)) {
                            await repo.removeFromPlaylist(p.id, libraryItemId);
                          } else {
                            await repo.addToPlaylist(p.id, libraryItemId);
                          }
                          ref.invalidate(playlistsProvider(libraryId));
                          ref.invalidate(playlistDetailProvider(p.id));
                        } catch (e) {
                          _snack(context, context.l10n.playlistUpdateFailed(e));
                        }
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Same idea for server collections; only offered when permitted.
Future<void> showAddToCollectionSheet(
  BuildContext context,
  WidgetRef ref, {
  required String libraryId,
  required String bookId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => Consumer(
      builder: (sheetContext, ref, _) {
        final async = ref.watch(collectionsProvider(libraryId));
        final repo = ref.read(libraryRepositoryProvider);
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.6,
            ),
            child: async.when(
              loading: () => const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text(context.l10n.couldNotLoadCollections(e)),
              ),
              data: (collections) => ListView(
                shrinkWrap: true,
                children: [
                  ListTile(title: Text(context.l10n.addToCollection)),
                  ListTile(
                    leading: const Icon(Icons.add),
                    title: Text(context.l10n.newCollectionEllipsis),
                    onTap: () async {
                      final name = await promptForName(
                        sheetContext,
                        title: sheetContext.l10n.newCollectionEllipsis,
                        action: sheetContext.l10n.create,
                      );
                      if (name == null) return;
                      try {
                        await repo.createCollection(
                          libraryId: libraryId,
                          name: name,
                          bookIds: [bookId],
                        );
                        ref.invalidate(collectionsProvider(libraryId));
                        if (sheetContext.mounted)
                          Navigator.of(sheetContext).pop();
                        _snack(context, context.l10n.addedTo(name));
                      } catch (e) {
                        _snack(
                          context,
                          context.l10n.couldNotCreateCollection(e),
                        );
                      }
                    },
                  ),
                  for (final c in collections)
                    ListTile(
                      leading: Icon(
                        c.books.any((b) => b.id == bookId)
                            ? Icons.check_circle
                            : Icons.collections_bookmark_outlined,
                      ),
                      title: Text(c.name),
                      subtitle: Text(context.l10n.books(c.books.length)),
                      onTap: () async {
                        try {
                          if (c.books.any((b) => b.id == bookId)) {
                            await repo.removeBookFromCollection(c.id, bookId);
                          } else {
                            await repo.addBookToCollection(c.id, bookId);
                          }
                          ref.invalidate(collectionsProvider(libraryId));
                          ref.invalidate(collectionDetailProvider(c.id));
                        } catch (e) {
                          _snack(
                            context,
                            context.l10n.collectionUpdateFailed(e),
                          );
                        }
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// LIBRARY_PLAN.md L6: the long-press sheet shared by grids, shelves and
/// search results.
///
/// [canDiscardProgress] adds "Discard progress" (with its confirmation); the
/// item page passes it when the item has progress to discard.
Future<void> showItemQuickActions(
  BuildContext context,
  WidgetRef ref,
  LibraryItem item, {
  bool canDiscardProgress = false,
}) {
  final libraryId = item.libraryId ?? ref.read(selectedLibraryIdProvider);
  final isBook = item.mediaType == 'book';
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        child: Wrap(
          children: [
            ListTile(
              title: Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: item.authorOrPublisherName == null
                  ? null
                  : Text(item.authorOrPublisherName!),
            ),
            if (isBook && item.hasAudio)
              ListTile(
                leading: const Icon(Icons.play_arrow),
                title: Text(context.l10n.play),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  await ref
                      .read(playbackControllerProvider.notifier)
                      .playItem(item.id);
                  if (context.mounted &&
                      ref.read(currentPlaybackItemProvider)?.id == item.id) {
                    openNowPlaying(context, ref);
                  }
                },
              ),
            if (isBook && item.hasAudio && _canPlayNext(ref, item))
              ListTile(
                leading: const Icon(Icons.queue_play_next),
                title: Text(context.l10n.playNext),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  playNext(ref, item);
                  _snack(context, context.l10n.playsNext(item.title));
                },
              ),
            if (isBook && item.authorOrPublisherName != null)
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(context.l10n.goToAuthor),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _goToAuthorOrSeries(context, ref, item.id, author: true);
                },
              ),
            if (isBook && item.seriesName != null)
              ListTile(
                leading: const Icon(Icons.collections_bookmark_outlined),
                title: Text(context.l10n.goToSeries),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _goToAuthorOrSeries(context, ref, item.id, author: false);
                },
              ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(context.l10n.details),
              onTap: () {
                Navigator.of(sheetContext).pop();
                context.push('/item/${item.id}');
              },
            ),
            if (isBook && ref.read(canDownloadProvider))
              ListTile(
                leading: const Icon(Icons.download_outlined),
                title: Text(context.l10n.download),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final s = ref.read(sessionControllerProvider);
                  if (s is! SessionAuthenticated) return;
                  try {
                    final detail = await ref
                        .read(libraryRepositoryProvider)
                        .fetchItemDetail(item.id);
                    await ref
                        .read(downloadControllerProvider.notifier)
                        .download(
                          item: detail,
                          serverUrl: s.serverUrl,
                          token: s.user.effectiveToken,
                        );
                    _snack(context, context.l10n.downloadStarted);
                  } catch (e) {
                    _snack(context, context.l10n.downloadFailed(e));
                  }
                },
              ),
            if (isBook && libraryId != null)
              Consumer(
                builder: (_, sheetRef, _) {
                  final list = sheetRef.watch(toBeReadListProvider(libraryId));
                  final at =
                      list.valueOrNull?.items.indexWhere(
                        (i) =>
                            i.libraryItemId == item.id && i.episodeId == null,
                      ) ??
                      -1;
                  return Column(
                    children: [
                      ListTile(
                        enabled: list.hasValue,
                        leading: Icon(
                          at >= 0
                              ? Icons.bookmark_remove_outlined
                              : Icons.bookmark_add_outlined,
                        ),
                        title: Text(
                          at >= 0
                              ? context.l10n.percolateToBeReadRemove
                              : context.l10n.percolateToBeReadAdd,
                        ),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          toggleToBeRead(
                            context,
                            ref,
                            libraryId: libraryId,
                            itemId: item.id,
                            on: at < 0,
                          );
                        },
                      ),
                      if (at > 0)
                        ListTile(
                          leading: const Icon(Icons.vertical_align_top),
                          title: Text(context.l10n.percolateToBeReadTop),
                          onTap: () async {
                            Navigator.of(sheetContext).pop();
                            try {
                              await ref
                                  .read(toBeReadProvider)
                                  .add(libraryId, [item.id], at: 0);
                            } catch (e) {
                              if (context.mounted) {
                                _snack(context, context.l10n.couldNotUpdate(e));
                              }
                            }
                          },
                        ),
                    ],
                  );
                },
              ),
            if (isBook && libraryId != null)
              ListTile(
                leading: const Icon(Icons.playlist_add),
                title: Text(context.l10n.addToPlaylist),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  showAddToPlaylistSheet(
                    context,
                    ref,
                    libraryId: libraryId,
                    libraryItemId: item.id,
                  );
                },
              ),
            if (isBook && libraryId != null && canEditCollections(ref))
              ListTile(
                leading: const Icon(Icons.collections_bookmark_outlined),
                title: Text(context.l10n.addToCollection),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  showAddToCollectionSheet(
                    context,
                    ref,
                    libraryId: libraryId,
                    bookId: item.id,
                  );
                },
              ),
            if (isBook && item.duration != null)
              // Book lists don't say whether a book is finished, so the item
              // itself is asked. Until it answers, "Mark finished" shows.
              Consumer(
                builder: (_, sheetRef, _) {
                  final finished =
                      sheetRef
                          .watch(itemDetailProvider(item.id))
                          .valueOrNull
                          ?.progress
                          ?.isFinished ??
                      false;
                  if (!finished) {
                    return ListTile(
                      leading: const Icon(Icons.check_circle_outline),
                      title: Text(context.l10n.markFinished),
                      onTap: () => _markFinished(context, sheetContext, ref, item),
                    );
                  }
                  return ListTile(
                    leading: const Icon(Icons.restart_alt),
                    title: Text(context.l10n.percolateStartOver),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      confirmAndStartOver(
                        context,
                        ref,
                        libraryItemId: item.id,
                        title: item.title,
                        duration: item.duration!,
                      );
                    },
                  );
                },
              ),
            if (canDiscardProgress)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(context.l10n.discardProgressButton),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  confirmAndDiscardProgress(
                    context,
                    ref,
                    libraryItemId: item.id,
                    title: item.title,
                  );
                },
              ),
          ],
        ),
      ),
    ),
  );
}

/// Something has to be playing for a book to come after it, and it can't be
/// the same book. Files opened from the device don't take part in a queue.
bool _canPlayNext(WidgetRef ref, LibraryItem item) {
  final current = ref.read(currentPlaybackItemProvider);
  return current != null && !current.isLocalOnly && current.id != item.id;
}

/// Puts [item] right after what is playing, in the queue that is running or
/// in a new one.
void playNext(WidgetRef ref, LibraryItem item) {
  final current = ref.read(currentPlaybackItemProvider);
  if (current == null) return;
  final next = PlaylistItem(
    libraryItemId: item.id,
    episodeId: null,
    item: item,
    episodeTitle: null,
    duration: item.duration,
  );
  final queue = ref.read(playQueueProvider);
  final running = queue != null && queue.indexOf(current.downloadId) >= 0;
  final items = running
      ? [...queue.items.where((i) => i.downloadId != next.downloadId)]
      : [
          PlaylistItem(
            libraryItemId: current.id,
            episodeId: current.episodeId,
            item: current.toLibraryItem(),
            episodeTitle: current.isEpisode ? current.title : null,
            duration: current.duration,
          ),
        ];
  items.insert(
    items.indexWhere((i) => i.downloadId == current.downloadId) + 1,
    next,
  );
  ref.read(playQueueProvider.notifier).state = running
      ? queue.copyWith(items: items)
      : PlayQueue(name: ref.context.l10n.upNext, items: items);
}

Future<void> _markFinished(
  BuildContext context,
  BuildContext sheetContext,
  WidgetRef ref,
  LibraryItem item,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  final list = ref.read(toBeReadProvider);
  Navigator.of(sheetContext).pop();
  try {
    await ref
        .read(progressRepositoryProvider)
        .updateProgress(
          libraryItemId: item.id,
          currentTime: item.duration!,
          duration: item.duration!,
          isFinished: true,
        );
    if (context.mounted) {
      ref.invalidate(itemDetailProvider(item.id));
      ref.invalidate(personalizedShelvesProvider);
    }
    final left = await list.finished(item.id, libraryId: item.libraryId);
    sayFinished(messenger, l10n, list, item.id, left);
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.couldNotUpdate(e))));
  }
}

/// Queue a download for every book in [items] not already on the device.
Future<int> downloadBooks(
  BuildContext context,
  WidgetRef ref,
  Iterable<String> itemIds,
) async {
  final s = ref.read(sessionControllerProvider);
  if (s is! SessionAuthenticated) return 0;
  var queued = 0;
  for (final id in itemIds) {
    try {
      final detail = await ref
          .read(libraryRepositoryProvider)
          .fetchItemDetail(id);
      if (detail.tracks.isEmpty) continue;
      await ref
          .read(downloadControllerProvider.notifier)
          .download(
            item: detail,
            serverUrl: s.serverUrl,
            token: s.user.effectiveToken,
          );
      queued++;
    } catch (_) {}
  }
  return queued;
}

/// Minified list items carry names but not ids, so the author/series ids come
/// from the item's detail. With several authors/series, asks which one.
Future<void> _goToAuthorOrSeries(
  BuildContext context,
  WidgetRef ref,
  String itemId, {
  required bool author,
}) async {
  try {
    final detail = await ref
        .read(libraryRepositoryProvider)
        .fetchItemDetail(itemId);
    final targets = author
        ? [for (final a in detail.authors) (id: a.id, name: a.name)]
        : [for (final s in detail.series) (id: s.id, name: s.name)];
    if (targets.isEmpty) {
      if (context.mounted)
        _snack(context, context.l10n.notAvailableForThisItem);
      return;
    }
    if (!context.mounted) return;
    String? id = targets.first.id;
    if (targets.length > 1) {
      id = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Wrap(
            children: [
              for (final t in targets)
                ListTile(
                  title: Text(t.name),
                  onTap: () => Navigator.pop(ctx, t.id),
                ),
            ],
          ),
        ),
      );
    }
    if (id == null || !context.mounted) return;
    if (author) {
      context.push('/author/$id');
    } else {
      final s = detail.series.firstWhere((s) => s.id == id);
      context.push(
        seriesLocation(id, libraryId: detail.libraryId, name: s.name),
      );
    }
  } catch (e) {
    if (context.mounted) _snack(context, context.l10n.couldNotOpen(e));
  }
}
