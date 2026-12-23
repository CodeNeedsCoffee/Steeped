import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_desk.dart';
import 'percolate_reviews.dart';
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
        final mine = {for (final b in books) b.id: b};
        return [
          PercolateRows(
            children: [
              for (final s in shelves)
                ExpansionTile(
                  title: Text(
                    s.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Builder(
                    builder: (context) => Text(
                      _scopeName(l10n, s.scope),
                      style: percolateSoft(context),
                    ),
                  ),
                  shape: const Border(),
                  children: [
                    for (final id in s.books)
                      if (mine[id] case final book?)
                        PercolateRow(
                          leading: PercolateThumb(
                            child: PercolateCover(
                              api: api,
                              book: book,
                              label: false,
                            ),
                          ),
                          title: book.title,
                          subtitle: book.authors,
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
                        ], title: s.name);
                        if (id != null) {
                          await act(() => api.setOnShelf(s, id, true));
                        }
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.lock_outline),
                      title: Text(l10n.percolateWhoCanSee),
                      onTap: () async {
                        final scope = await percolatePick<String>(
                          context,
                          [
                            for (final v in const [
                              'private',
                              'friends',
                              'public',
                            ])
                              (v, _scopeName(l10n, v)),
                          ],
                          current: s.scope,
                          title: l10n.percolateWhoCanSee,
                        );
                        if (scope != null) {
                          await act(() => api.setShelfScope(s.id, scope));
                        }
                      },
                    ),
                    PercolateRow(
                      leading: const Icon(Icons.delete_outline),
                      title: l10n.percolateDelete,
                      bold: false,
                      danger: true,
                      onTap: () async {
                        if (await percolateConfirm(
                          context,
                          title: l10n.percolateRemoveShelf,
                          body: l10n.percolateRemoveShelfBody(s.name),
                          action: l10n.percolateDelete,
                        )) {
                          await act(() => api.removeShelf(s.id));
                        }
                      },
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
          ),
        ];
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
        return [
          Center(child: PercolateAvatar(name, size: 72)),
          const SizedBox(height: 12),
          if (reading.isEmpty &&
              shelves.isEmpty &&
              reviews.isEmpty &&
              wishes.isEmpty)
            PercolateNote(l10n.percolateNothingShared),
          if (reading.isNotEmpty) ...[
            PercolateHeading(l10n.percolateReadingNow),
            PercolateRows(
              children: [
                for (final r in reading)
                  PercolateRow(
                    title: titles[r.book] ?? r.title,
                    onTap: percolateOpensBook(context, api, id: r.book),
                    below: PercolateProgress(r.percent),
                    trailing: Text(l10n.percolatePercent(r.percent.round())),
                  ),
              ],
            ),
          ],
          if (shelves.isNotEmpty) ...[
            PercolateHeading(l10n.percolateShelves),
            PercolateRows(
              children: [
                for (final s in shelves)
                  PercolateRow(
                    title: s.name,
                    // books I can't open stay unnamed
                    subtitle: [
                      for (final id in s.books) ?titles[id],
                    ].join(', '),
                  ),
              ],
            ),
          ],
          if (reviews.isNotEmpty) ...[
            PercolateHeading(l10n.percolateReviews),
            PercolateRows(
              children: [
                for (final (title, stars, body, spoiler) in reviews)
                  PercolateRow(
                    title: title,
                    onTap: percolateOpensBook(context, api, title: title),
                    subtitle: [
                      l10n.percolateRating(percolateStars(stars)),
                      if (body.isNotEmpty && !spoiler) body,
                    ].join('\n'),
                  ),
              ],
            ),
          ],
          if (wishes.isNotEmpty) ...[
            PercolateHeading(l10n.percolateWishes),
            PercolateRows(
              children: [
                for (final (title, author) in wishes)
                  PercolateRow(title: title, subtitle: author),
              ],
            ),
          ],
        ];
      },
    );
  }
}
