import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/app_database.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_desk.dart';
import 'percolate_list.dart';
import 'percolate_shelf_icons.dart';
import 'percolate_titles.dart';
import 'percolate_widgets.dart';

/// My lists: what I mean to read, then the shelves I named myself.
class PercolateShelvesScreen extends StatelessWidget {
  const PercolateShelvesScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<
      (List<PercolateShelf>, List<PercolateReading>, String?)
    >(
      title: l10n.percolateShelves,
      load: () async =>
          (await api.lists(), await api.myReading(), await api.readScope()),
      builder: (context, data, act) {
        final (lists, reading, readScope) = data;
        final read = reading.where((r) => r.finished).length;
        final shelves = [
          for (final s in lists)
            if (!s.toBeRead) s,
        ];
        final next = lists.where((s) => s.toBeRead).firstOrNull;
        Future<void> open(Widget page) async {
          await percolateOpen(context, page);
          await act(() async {});
        }

        return [
          PercolateRows(
            children: [
              if (api.hasToBeRead ?? false)
                PercolateRow(
                  leading: const Icon(Icons.bookmark_outline),
                  title: l10n.percolateToBeRead,
                  subtitle: l10n.percolateBookCount(next?.books.length ?? 0),
                  trailing: PercolateScopeButton(
                    next?.scope ?? 'private',
                    onPicked: (scope) =>
                        act(() => api.setToBeReadScope(next, scope)),
                  ),
                  onTap: () => open(PercolateListScreen.toBeRead(api: api)),
                ),
              // filled by finishing books, so there is nothing to set up
              PercolateRow(
                leading: const Icon(Icons.check),
                title: l10n.percolateReadShelf,
                subtitle: l10n.percolateBookCount(read),
                trailing: readScope == null
                    ? null
                    : PercolateScopeButton(
                        readScope,
                        onPicked: (scope) => act(
                          () => api.setSharingChoice('read_scope', scope),
                        ),
                      ),
                onTap: () => open(PercolateReadScreen(api: api)),
              ),
              for (final s in shelves)
                PercolateRow(
                  leading: percolateShelfIcon(s.icon),
                  title: s.name,
                  subtitle: l10n.percolateBookCount(s.books.length),
                  trailing: PercolateScopeButton(
                    s.scope,
                    onPicked: (scope) =>
                        act(() => api.setShelfScope(s.id, scope)),
                  ),
                  onTap: () =>
                      open(PercolateListScreen.shelf(api: api, id: s.id)),
                ),
              PercolateRow(
                leading: const Icon(Icons.add),
                title: l10n.percolateNewShelf,
                bold: false,
                onTap: () async {
                  final name = await percolateAsk(context, l10n.percolateName);
                  if (name == null) return;
                  // closing this leaves the shelf with the plain one
                  final icon = api.hasShelfIcons ?? false
                      ? await percolatePickShelfIcon(context)
                      : null;
                  var id = '';
                  await act(() async {
                    id = await api.addShelf(name);
                    if (icon != null) await api.setShelfIcon(id, icon);
                  });
                  if (id.isNotEmpty && context.mounted) {
                    await open(PercolateListScreen.shelf(api: api, id: id));
                  }
                },
              ),
            ],
          ),
          const _ShelvesHint(),
        ];
      },
    );
  }
}

/// What shelves are for, until it has been read once.
class _ShelvesHint extends ConsumerStatefulWidget {
  const _ShelvesHint();

  @override
  ConsumerState<_ShelvesHint> createState() => _ShelvesHintState();
}

class _ShelvesHintState extends ConsumerState<_ShelvesHint> {
  static const _key = 'percolate_shelves_hint';

  /// Hidden until it is known not to have been dismissed.
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final db = ref.read(appDatabaseProvider);
    final row = await (db.select(
      db.keyValueEntries,
    )..where((t) => t.key.equals(_key))).getSingleOrNull();
    if (row == null && mounted) setState(() => _shown = true);
  }

  Future<void> _dismiss() async {
    setState(() => _shown = false);
    final db = ref.read(appDatabaseProvider);
    await db
        .into(db.keyValueEntries)
        .insertOnConflictUpdate(
          KeyValueEntriesCompanion.insert(key: _key, value: 'seen'),
        );
  }

  @override
  Widget build(BuildContext context) {
    if (!_shown) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        PercolateNote(
          l10n.percolateShelvesHint,
          margin: const EdgeInsets.symmetric(horizontal: 16),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextButton(
              onPressed: _dismiss,
              child: Text(l10n.percolateDismiss),
            ),
          ),
        ),
      ],
    );
  }
}

/// The books I have finished, latest first.
class PercolateReadScreen extends StatelessWidget {
  const PercolateReadScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<List<PercolateBook>>(
      title: l10n.percolateReadShelf,
      load: () async {
        final books = await api.books();
        final mine = {for (final b in books) b.id: b};
        // a title I finished in two formats was still one book
        return PercolateTitles(books).once([
          for (final r in await api.myReading())
            if (r.finished) ?mine[r.book],
        ]);
      },
      builder: (context, books, act) => [
        if (books.isEmpty) PercolateNote(l10n.percolateReadShelfEmpty),
        if (books.isNotEmpty)
          PercolateRows(
            children: [
              for (final b in books)
                PercolateRow(
                  leading: PercolateThumb(
                    child: PercolateCover(api: api, book: b, label: false),
                  ),
                  title: b.title,
                  subtitle: b.authors,
                  onTap: percolateOpensBook(context, api, id: b.id),
                ),
            ],
          ),
      ],
    );
  }
}
