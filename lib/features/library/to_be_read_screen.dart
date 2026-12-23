import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/cover_image_url.dart';
import '../../l10n/l10n.dart';
import '../../models/library_browse.dart';
import '../../widgets/cover_image.dart';
import '../player/mini_player.dart';
import '../player/now_playing_navigation.dart';
import '../player/state/playback_controller.dart';
import 'library_browse_widgets.dart';
import 'state/library_providers.dart';
import 'state/to_be_read.dart';

void _say(
  ScaffoldMessengerState messenger,
  String text, {
  String? action,
  VoidCallback? onAction,
}) => messenger
  ..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(
      content: Text(text),
      persist: false,
      action: action == null
          ? null
          : SnackBarAction(label: action, onPressed: onAction!),
    ),
  );

/// Puts a book on the list or takes it off, with a way to undo it. False when
/// nothing changed.
Future<bool> toggleToBeRead(
  BuildContext context,
  WidgetRef ref, {
  required String libraryId,
  required String itemId,
  required bool on,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  final list = ref.read(toBeReadProvider);
  void undo(Future<Object?> Function() work) => work().then<void>(
    (_) {},
    onError: (Object e) => _say(messenger, l10n.couldNotUpdate(e)),
  );
  try {
    if (on) {
      await list.add(libraryId, [itemId]);
      _say(
        messenger,
        l10n.percolateToBeReadAdded,
        action: l10n.percolateUndo,
        onAction: () => undo(() => list.remove(libraryId, itemId)),
      );
    } else {
      final at = await list.remove(libraryId, itemId);
      if (at == null) return false;
      _say(
        messenger,
        l10n.percolateToBeReadRemoved,
        action: l10n.percolateUndo,
        onAction: () => undo(() => list.add(libraryId, [itemId], at: at)),
      );
    }
    return true;
  } catch (e) {
    _say(messenger, l10n.couldNotUpdate(e));
    return false;
  }
}

/// After a book was marked finished: it left the list, and can go back on.
void sayFinished(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  ToBeRead list,
  String itemId,
  ({String? libraryId, int? at, PlaylistItem? next}) left,
) {
  final (:libraryId, :at, next: _) = left;
  if (libraryId == null || at == null) {
    _say(messenger, l10n.markedFinished);
    return;
  }
  _say(
    messenger,
    l10n.finishedAndOffList,
    action: l10n.putBack,
    onAction: () => list
        .add(libraryId, [itemId], at: at)
        .then<void>(
          (_) {},
          onError: (Object e) => _say(messenger, l10n.couldNotUpdate(e)),
        ),
  );
}

/// The button on a book's page.
class ToBeReadButton extends ConsumerStatefulWidget {
  const ToBeReadButton({
    required this.libraryId,
    required this.itemId,
    super.key,
  });

  final String libraryId;
  final String itemId;

  @override
  ConsumerState<ToBeReadButton> createState() => _ToBeReadButtonState();
}

class _ToBeReadButtonState extends ConsumerState<ToBeReadButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(toBeReadListProvider(widget.libraryId));
    // Without an answer from the server there's nothing sure to show.
    if (!list.hasValue) return const SizedBox.shrink();
    final on = list.value?.contains(widget.itemId) ?? false;
    return Semantics(
      toggled: on,
      child: TextButton.icon(
        onPressed: _busy
            ? null
            : () async {
                setState(() => _busy = true);
                await toggleToBeRead(
                  context,
                  ref,
                  libraryId: widget.libraryId,
                  itemId: widget.itemId,
                  on: !on,
                );
                if (mounted) setState(() => _busy = false);
              },
        icon: Icon(on ? Icons.bookmark_added : Icons.bookmark_add_outlined),
        label: Text(
          on
              ? context.l10n.percolateToBeReadAdded
              : context.l10n.percolateToBeRead,
        ),
      ),
    );
  }
}

/// One library's list: drag to reorder, swipe to take off.
class ToBeReadScreen extends ConsumerStatefulWidget {
  const ToBeReadScreen({required this.libraryId, super.key});

  final String libraryId;

  @override
  ConsumerState<ToBeReadScreen> createState() => _ToBeReadScreenState();
}

class _ToBeReadScreenState extends ConsumerState<ToBeReadScreen> {
  /// What the person just did, shown until the server's copy arrives.
  List<PlaylistItem>? _local;

  Future<void> _reorder(Playlist list, int from, int to) async {
    final items = [...(_local ?? list.items)];
    if (to > from) to -= 1;
    items.insert(to, items.removeAt(from));
    setState(() => _local = items);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    try {
      await ref
          .read(toBeReadProvider)
          .reorder(widget.libraryId, list.id, items);
    } catch (e) {
      if (mounted) setState(() => _local = null);
      _say(messenger, l10n.couldNotReorder(e));
    }
  }

  Future<void> _play(List<PlaylistItem> items) async {
    final playable = items.where((i) => i.isPlayable).toList();
    await ref
        .read(playbackControllerProvider.notifier)
        .startQueue(
          PlayQueue(name: ToBeRead.playlistName, items: playable),
          0,
        );
    if (mounted) openNowPlaying(context, ref);
  }

  Future<void> _pickOne(List<PlaylistItem> items) async {
    final random = Random();
    var at = random.nextInt(items.length);
    final open = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(ctx.l10n.percolateHowAbout),
          content: Text(
            [
              items[at].title,
              ?items[at].item?.authorOrPublisherName,
            ].join('\n'),
          ),
          actions: [
            if (items.length > 1)
              TextButton(
                onPressed: () => set(
                  () => at =
                      (at + 1 + random.nextInt(items.length - 1)) %
                      items.length,
                ),
                child: Text(ctx.l10n.percolateAnotherOne),
              ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.l10n.details),
            ),
          ],
        ),
      ),
    );
    if (open == true && mounted) {
      context.push('/item/${items[at].libraryItemId}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = toBeReadListProvider(widget.libraryId);
    ref.listen(provider, (_, next) {
      if (!next.isLoading && _local != null) setState(() => _local = null);
    });
    final l10n = context.l10n;
    final auth = sessionAuth(ref);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.percolateToBeRead)),
      body: auth == null
          ? const SizedBox.shrink()
          : ref
                .watch(provider)
                .when(
                  skipLoadingOnReload: true,
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.failedToLoadPlaylists(e),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton.tonal(
                          onPressed: () => ref.invalidate(
                            playlistsProvider(widget.libraryId),
                          ),
                          child: Text(l10n.retry),
                        ),
                      ],
                    ),
                  ),
                  data: (list) {
                    final items = _local ?? list?.items ?? const [];
                    return list == null || items.isEmpty
                        ? const _Empty()
                        : _list(list, items, auth);
                  },
                ),
      bottomNavigationBar: const MiniPlayer(),
    );
  }

  Widget _list(
    Playlist list,
    List<PlaylistItem> items,
    ({String serverUrl, String? token}) auth,
  ) {
    final l10n = context.l10n;
    final length = items.fold(0.0, (sum, i) => sum + (i.duration ?? 0));
    return ReorderableListView.builder(
      header: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              l10n.itemCountDuration(
                items.length,
                formatDuration(context, length),
              ),
            ),
            if (items.any((i) => i.isPlayable))
              FilledButton.icon(
                onPressed: () => _play(items),
                icon: const Icon(Icons.play_arrow),
                label: Text(l10n.play),
              ),
            if (items.length > 1)
              TextButton(
                onPressed: () => _pickOne(items),
                child: Text(l10n.percolatePickForMe),
              ),
          ],
        ),
      ),
      itemCount: items.length,
      onReorder: (a, b) => _reorder(list, a, b),
      itemBuilder: (context, i) {
        final it = items[i];
        return Dismissible(
          key: ValueKey(it.downloadId),
          background: ColoredBox(
            color: Theme.of(context).colorScheme.errorContainer,
          ),
          onDismissed: (_) {
            setState(() => _local = [...items]..removeAt(i));
            toggleToBeRead(
              this.context,
              ref,
              libraryId: widget.libraryId,
              itemId: it.libraryItemId,
              on: false,
            ).then((done) {
              if (!done && mounted) setState(() => _local = null);
            });
          },
          child: ListTile(
            leading: it.item == null
                ? const Icon(Icons.audiotrack)
                : CoverImage(
                    url: coverImageUrl(
                      serverUrl: auth.serverUrl,
                      itemId: it.item!.id,
                      token: auth.token,
                      updatedAt: it.item!.updatedAt,
                    ),
                    width: 48,
                    height: 48,
                  ),
            title: Text(
              it.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                if (i == 0) l10n.percolateNextUp,
                ?it.item?.authorOrPublisherName,
                if ((it.duration ?? 0) > 0)
                  formatDuration(context, it.duration!)
                else if (it.item?.hasEbook ?? false)
                  l10n.percolateEbook,
              ].join(' · '),
            ),
            // The drag handle sits at the end on a computer; on a phone the
            // row is held and dragged.
            trailing: Padding(
              padding: const EdgeInsets.only(right: 32),
              child: IconButton(
                tooltip: l10n.percolateToBeReadRemove,
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: () => toggleToBeRead(
                  context,
                  ref,
                  libraryId: widget.libraryId,
                  itemId: it.libraryItemId,
                  on: false,
                ),
              ),
            ),
            onTap: () => context.push('/item/${it.libraryItemId}'),
          ),
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Text(
            context.l10n.percolateToBeReadEmpty,
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            '${context.l10n.percolateToBeReadEmptyBody} '
            '${context.l10n.toBeReadHow}',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
