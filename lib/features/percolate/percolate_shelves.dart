import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_widgets.dart';

String _scopeName(AppLocalizations l10n, String scope) => switch (scope) {
  'friends' => l10n.percolateScopeFriends,
  'public' => l10n.percolateScopeEveryone,
  _ => l10n.percolateScopeMe,
};

/// My shelves: named lists of books, private unless shared.
class PercolateShelvesScreen extends StatelessWidget {
  const PercolateShelvesScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<(List<PercolateShelf>, List<PercolateBook>)>(
      title: l10n.percolateShelves,
      load: () async => (await api.shelves(), await api.books()),
      builder: (context, data, act) {
        final (shelves, books) = data;
        final titles = {for (final b in books) b.id: b.title};
        return ListView(
          children: [
            for (final s in shelves)
              ExpansionTile(
                title: Text(s.name),
                subtitle: Text(_scopeName(l10n, s.scope)),
                children: [
                  for (final id in s.books)
                    if (titles[id] case final title?)
                      ListTile(
                        title: Text(title),
                        trailing: IconButton(
                          tooltip: l10n.percolateTakeOut,
                          icon: const Icon(Icons.close),
                          onPressed: () =>
                              act(() => api.setOnShelf(s, id, false)),
                        ),
                      ),
                  ListTile(
                    leading: const Icon(Icons.add),
                    title: Text(l10n.percolateAdd),
                    onTap: () async {
                      final id = await percolatePick<String>(context, [
                        for (final b in books)
                          if (!s.books.contains(b.id)) (b.id, b.title),
                      ]);
                      if (id != null) {
                        await act(() => api.setOnShelf(s, id, true));
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.lock_outline),
                    title: Text(l10n.percolateWhoCanSee),
                    onTap: () async {
                      final scope = await percolatePick<String>(context, [
                        for (final v in const ['private', 'friends', 'public'])
                          (v, _scopeName(l10n, v)),
                      ], current: s.scope);
                      if (scope != null) {
                        await act(() => api.setShelfScope(s.id, scope));
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.delete_outline),
                    title: Text(l10n.percolateDelete),
                    onTap: () => act(() => api.removeShelf(s.id)),
                  ),
                ],
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(l10n.percolateNewShelf),
              onTap: () async {
                final name = await percolateAsk(context, l10n.percolateName);
                if (name != null) await act(() => api.addShelf(name));
              },
            ),
          ],
        );
      },
    );
  }
}

typedef _Profile = (
  List<PercolateReading>,
  List<PercolateShelf>,
  List<(String, double, String, bool)>,
  List<(String, String)>,
  List<PercolateBook>,
);

/// What one friend has chosen to share.
class PercolateProfileScreen extends StatelessWidget {
  const PercolateProfileScreen({
    required this.api,
    required this.person,
    required this.name,
    super.key,
  });

  final PercolateApi api;
  final String person;
  final String name;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<_Profile>(
      title: name,
      load: () async => (
        await api.friendsReading(person: person),
        await api.shelves(person),
        await api.reviewsBy(person),
        await api.wishesOf(person),
        await api.books(),
      ),
      builder: (context, data, act) {
        final (reading, shelves, reviews, wishes, books) = data;
        final titles = {for (final b in books) b.id: b.title};
        return ListView(
          children: [
            if (reading.isEmpty &&
                shelves.isEmpty &&
                reviews.isEmpty &&
                wishes.isEmpty)
              ListTile(title: Text(l10n.percolateNothingShared)),
            if (reading.isNotEmpty) PercolateHeading(l10n.percolateContinue),
            for (final r in reading)
              ListTile(
                title: Text(titles[r.book] ?? r.title),
                subtitle: Text(l10n.percolatePercent(r.percent.round())),
              ),
            if (shelves.isNotEmpty) PercolateHeading(l10n.percolateShelves),
            for (final s in shelves)
              ListTile(
                title: Text(s.name),
                // books I can't open stay unnamed
                subtitle: Text(
                  [for (final id in s.books) ?titles[id]].join(', '),
                ),
              ),
            if (reviews.isNotEmpty) PercolateHeading(l10n.percolateReviews),
            for (final (title, stars, body, spoiler) in reviews)
              ListTile(
                title: Text(title),
                subtitle: Text(
                  [
                    l10n.percolateRating(
                      stars.toStringAsFixed(stars % 1 == 0 ? 0 : 1),
                    ),
                    if (body.isNotEmpty && !spoiler) body,
                  ].join('\n'),
                ),
              ),
            if (wishes.isNotEmpty) PercolateHeading(l10n.percolateWishes),
            for (final (title, author) in wishes)
              ListTile(
                title: Text(title),
                subtitle: author.isEmpty ? null : Text(author),
              ),
          ],
        );
      },
    );
  }
}
