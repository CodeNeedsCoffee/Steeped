import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_widgets.dart';

/// Friends by id and name.
Future<Map<String, String>> _friendNames(PercolateApi api) async => {
  for (final f in await api.friends())
    if (f.accepted) f.id: f.name,
};

typedef _Sharing = (
  PercolatePermissions,
  List<PercolateSet>,
  List<PercolateCollection>,
  Map<String, String>,
);

/// Groups of people, collections of books, and who sees what.
class PercolateSharingScreen extends StatelessWidget {
  const PercolateSharingScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<_Sharing>(
      title: l10n.percolateSharing,
      load: () async => (
        await api.permissions(),
        await api.peopleGroups(),
        await api.collections(),
        await _friendNames(api),
      ),
      builder: (context, data, act) {
        final (may, groups, collections, friends) = data;
        return [
          if (!may.mayShare) PercolateNote(l10n.percolateNoSharing),
          PercolateHeading(l10n.percolateGroups),
          PercolateRows(
            children: [
              for (final g in groups)
                PercolateRow(
                  title: g.name,
                  subtitle: l10n.percolatePeopleCount(g.members.length),
                  onTap: () async {
                    await percolateOpen(
                      context,
                      _GroupScreen(api: api, id: g.id, name: g.name),
                    );
                    await act(() async {});
                  },
                ),
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(l10n.percolateNewGroup),
                onTap: () async {
                  final name = await percolateAsk(context, l10n.percolateName);
                  if (name != null) await act(() => api.addPeopleGroup(name));
                },
              ),
            ],
          ),
          PercolateHeading(l10n.percolateCollections),
          PercolateRows(
            children: [
              for (final c in collections)
                PercolateRow(
                  title: c.name,
                  subtitle: l10n.percolateBooksCount(c.books.length),
                  onTap: () async {
                    await percolateOpen(
                      context,
                      _CollectionScreen(api: api, id: c.id, name: c.name),
                    );
                    await act(() async {});
                  },
                ),
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(l10n.percolateNewCollection),
                onTap: () async {
                  final name = await percolateAsk(context, l10n.percolateName);
                  if (name != null) await act(() => api.addCollection(name));
                },
              ),
            ],
          ),
        ];
      },
    );
  }
}

/// Removes a whole set after asking, and leaves its page.
class _RemoveSet extends StatelessWidget {
  const _RemoveSet({
    required this.title,
    required this.body,
    required this.remove,
  });

  final String title;
  final String body;
  final Future<void> Function() remove;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: PercolateRows(
      children: [
        PercolateRow(
          leading: const Icon(Icons.delete_outline),
          title: title,
          bold: false,
          danger: true,
          onTap: () async {
            if (!await percolateConfirm(
                  context,
                  title: title,
                  body: body,
                  action: context.l10n.percolateRemove,
                ) ||
                !context.mounted) {
              return;
            }
            final gone = await percolateTry(context, remove);
            if (gone && context.mounted) Navigator.pop(context);
          },
        ),
      ],
    ),
  );
}

class _GroupScreen extends StatelessWidget {
  const _GroupScreen({required this.api, required this.id, required this.name});

  final PercolateApi api;
  final String id;
  final String name;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<(List<PercolateSet>, Map<String, String>)>(
      title: name,
      load: () async => (await api.peopleGroups(), await _friendNames(api)),
      builder: (context, data, act) {
        final (groups, friends) = data;
        final members =
            groups.where((g) => g.id == id).firstOrNull?.members ?? const {};
        return [
          if (friends.isEmpty)
            PercolateNote(l10n.percolateNoFriends)
          else
            PercolateRows(
              children: [
                for (final MapEntry(:key, :value) in friends.entries)
                  CheckboxListTile(
                    secondary: PercolateAvatar(value, size: 32),
                    title: Text(value),
                    value: members.contains(key),
                    onChanged: (v) =>
                        act(() => api.setGroupMember(id, key, v ?? false)),
                  ),
              ],
            ),
          _RemoveSet(
            title: l10n.percolateRemoveGroup,
            body: l10n.percolateRemoveGroupBody,
            remove: () => api.removePeopleGroup(id),
          ),
        ];
      },
    );
  }
}

typedef _Collection = (
  PercolateCollection?,
  List<(String, String)>,
  List<PercolateSet>,
  Map<String, String>,
);

class _CollectionScreen extends StatelessWidget {
  const _CollectionScreen({
    required this.api,
    required this.id,
    required this.name,
  });

  final PercolateApi api;
  final String id;
  final String name;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<_Collection>(
      title: name,
      load: () async => (
        (await api.collections()).where((c) => c.id == id).firstOrNull,
        await api.myBooks(),
        await api.peopleGroups(),
        await _friendNames(api),
      ),
      builder: (context, data, act) {
        final (collection, books, groups, friends) = data;
        return [
          if (groups.isEmpty && friends.isEmpty)
            PercolateNote(l10n.percolateNoFriends)
          else ...[
            PercolateHeading(l10n.percolateSharedWith),
            PercolateRows(
              children: [
                for (final g in groups)
                  SwitchListTile(
                    title: Text(g.name),
                    value: collection?.groups.contains(g.id) ?? false,
                    onChanged: (v) => act(
                      () => api.setCollectionAccess(id, group: g.id, on: v),
                    ),
                  ),
                for (final MapEntry(:key, :value) in friends.entries)
                  SwitchListTile(
                    secondary: PercolateAvatar(value, size: 32),
                    title: Text(value),
                    value: collection?.people.contains(key) ?? false,
                    onChanged: (v) => act(
                      () => api.setCollectionAccess(id, person: key, on: v),
                    ),
                  ),
              ],
            ),
          ],
          PercolateHeading(l10n.percolateBooksHeading),
          if (books.isEmpty)
            PercolateNote(l10n.percolateNoOwnBooks)
          else
            PercolateRows(
              children: [
                for (final (book, title) in books)
                  CheckboxListTile(
                    title: Text(title),
                    value: collection?.books.contains(book) ?? false,
                    onChanged: (v) =>
                        act(() => api.setCollectionBook(id, book, v ?? false)),
                  ),
              ],
            ),
          _RemoveSet(
            title: l10n.percolateRemoveCollection,
            body: l10n.percolateRemoveCollectionBody,
            remove: () => api.removeCollection(id),
          ),
        ];
      },
    );
  }
}

typedef _Access = (
  PercolatePermissions,
  List<PercolateSet>,
  Map<String, String>,
  Map<String, bool>,
);

/// Exceptions for one of my books: allow it or block it, by person or group.
class PercolateBookAccessScreen extends StatelessWidget {
  const PercolateBookAccessScreen({
    required this.api,
    required this.book,
    super.key,
  });

  final PercolateApi api;
  final PercolateBook book;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<_Access>(
      title: l10n.percolateWhoCanSee,
      load: () async => (
        await api.permissions(),
        await api.peopleGroups(),
        await _friendNames(api),
        await api.bookRules(book.id),
      ),
      builder: (context, data, act) {
        final (may, groups, friends, rules) = data;
        String label(bool? allow) => switch (allow) {
          true => l10n.percolateAllowed,
          false => l10n.percolateBlocked,
          null => l10n.percolateAsUsual,
        };
        Widget row(String id, String name, {required bool group}) =>
            PercolateRow(
              leading: PercolateAvatar(name, size: 32),
              title: name,
              bold: false,
              trailing: Text(label(rules[id])),
              onTap: () async {
                final choice = await percolatePick<String>(
                  context,
                  [
                    ('usual', l10n.percolateAsUsual),
                    // blocking needs no permission; allowing does
                    if (may.mayShare) ('allow', l10n.percolateAllowed),
                    ('block', l10n.percolateBlocked),
                  ],
                  current: switch (rules[id]) {
                    true => 'allow',
                    false => 'block',
                    null => 'usual',
                  },
                  title: name,
                );
                if (choice == null) return;
                await act(
                  () => api.setBookRule(
                    book.id,
                    person: group ? null : id,
                    group: group ? id : null,
                    allow: switch (choice) {
                      'allow' => true,
                      'block' => false,
                      _ => null,
                    },
                  ),
                );
              },
            );
        return [
          PercolateCard(
            child: PercolateRow(
              leading: PercolateThumb(
                size: 56,
                child: PercolateCover(api: api, book: book, label: false),
              ),
              title: book.title,
              subtitle: book.authors,
            ),
          ),
          if (groups.isEmpty && friends.isEmpty)
            PercolateNote(l10n.percolateNoFriends)
          else
            PercolateRows(
              children: [
                for (final g in groups) row(g.id, g.name, group: true),
                for (final MapEntry(:key, :value) in friends.entries)
                  row(key, value, group: false),
              ],
            ),
        ];
      },
    );
  }
}
