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
        return ListView(
          children: [
            if (!may.mayShare) ListTile(title: Text(l10n.percolateNoSharing)),
            PercolateHeading(l10n.percolateGroups),
            for (final g in groups)
              ListTile(
                title: Text(g.name),
                subtitle: Text(l10n.percolatePeopleCount(g.members.length)),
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
            PercolateHeading(l10n.percolateCollections),
            for (final c in collections)
              ListTile(
                title: Text(c.name),
                subtitle: Text(l10n.percolateBooksCount(c.books.length)),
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
        );
      },
    );
  }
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
        return ListView(
          children: [
            if (friends.isEmpty) ListTile(title: Text(l10n.percolateNoFriends)),
            for (final MapEntry(:key, :value) in friends.entries)
              CheckboxListTile(
                title: Text(value),
                value: members.contains(key),
                onChanged: (v) =>
                    act(() => api.setGroupMember(id, key, v ?? false)),
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(l10n.percolateRemoveGroup),
              onTap: () async {
                if (!await percolateConfirm(
                  context,
                  title: l10n.percolateRemoveGroup,
                  body: l10n.percolateRemoveGroupBody,
                  action: l10n.percolateRemove,
                )) {
                  return;
                }
                await api.removePeopleGroup(id);
                if (context.mounted) Navigator.pop(context);
              },
            ),
          ],
        );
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
        return ListView(
          children: [
            PercolateHeading(l10n.percolateSharedWith),
            for (final g in groups)
              SwitchListTile(
                title: Text(g.name),
                value: collection?.groups.contains(g.id) ?? false,
                onChanged: (v) =>
                    act(() => api.setCollectionAccess(id, group: g.id, on: v)),
              ),
            for (final MapEntry(:key, :value) in friends.entries)
              SwitchListTile(
                title: Text(value),
                value: collection?.people.contains(key) ?? false,
                onChanged: (v) =>
                    act(() => api.setCollectionAccess(id, person: key, on: v)),
              ),
            PercolateHeading(l10n.percolateBooksHeading),
            if (books.isEmpty) ListTile(title: Text(l10n.percolateNoOwnBooks)),
            for (final (book, title) in books)
              CheckboxListTile(
                title: Text(title),
                value: collection?.books.contains(book) ?? false,
                onChanged: (v) =>
                    act(() => api.setCollectionBook(id, book, v ?? false)),
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(l10n.percolateRemoveCollection),
              onTap: () async {
                if (!await percolateConfirm(
                  context,
                  title: l10n.percolateRemoveCollection,
                  body: l10n.percolateRemoveCollectionBody,
                  action: l10n.percolateRemove,
                )) {
                  return;
                }
                await api.removeCollection(id);
                if (context.mounted) Navigator.pop(context);
              },
            ),
          ],
        );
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
        Widget row(String id, String name, {required bool group}) => ListTile(
          title: Text(name),
          subtitle: Text(label(rules[id])),
          onTap: () async {
            final choice = await percolatePick<String>(context, [
              ('usual', l10n.percolateAsUsual),
              // blocking needs no permission; allowing does
              if (may.mayShare) ('allow', l10n.percolateAllowed),
              ('block', l10n.percolateBlocked),
            ]);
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
        return ListView(
          children: [
            ListTile(title: Text(book.title)),
            if (groups.isEmpty && friends.isEmpty)
              ListTile(title: Text(l10n.percolateNoFriends)),
            for (final g in groups) row(g.id, g.name, group: true),
            for (final MapEntry(:key, :value) in friends.entries)
              row(key, value, group: false),
          ],
        );
      },
    );
  }
}
