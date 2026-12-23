import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_desk.dart';
import 'percolate_list.dart';
import 'percolate_reviews.dart';
import 'percolate_widgets.dart';

/// My lists: what I mean to read, then the shelves I named myself.
class PercolateShelvesScreen extends StatelessWidget {
  const PercolateShelvesScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<List<PercolateShelf>>(
      title: l10n.percolateShelves,
      load: api.lists,
      builder: (context, lists, act) {
        final shelves = [
          for (final s in lists)
            if (!s.toBeRead) s,
        ];
        final next = lists.where((s) => s.toBeRead).firstOrNull;
        Future<void> open(Widget page) async {
          await percolateOpen(context, page);
          await act(() async {});
        }

        String about(int books, String scope) => [
          l10n.percolateBookCount(books),
          percolateScopeName(l10n, scope),
        ].join(' · ');
        return [
          PercolateRows(
            children: [
              if (api.hasToBeRead ?? false)
                PercolateRow(
                  leading: const Icon(Icons.bookmark_outline),
                  title: l10n.percolateToBeRead,
                  subtitle: about(
                    next?.books.length ?? 0,
                    next?.scope ?? 'private',
                  ),
                  onTap: () => open(PercolateListScreen.toBeRead(api: api)),
                ),
              for (final s in shelves)
                PercolateRow(
                  title: s.name,
                  subtitle: about(s.books.length, s.scope),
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
                  var id = '';
                  await act(() async => id = await api.addShelf(name));
                  if (id.isNotEmpty && context.mounted) {
                    await open(PercolateListScreen.shelf(api: api, id: id));
                  }
                },
              ),
            ],
          ),
          if (shelves.isEmpty) PercolateNote(l10n.percolateShelvesExplained),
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
        await api.lists(person),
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
                    title: s.toBeRead ? l10n.percolateToBeRead : s.name,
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
