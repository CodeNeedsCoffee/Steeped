import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_library.dart';
import 'percolate_widgets.dart';

/// Home's sections, in their usual order.
const percolateSections = ['continue', 'new', 'recent', 'wishes', 'friends'];

/// The chosen order, with any section not mentioned keeping its usual place
/// at the end.
List<String> percolateSectionOrder(List<String> chosen) => [
  ...chosen.where(percolateSections.contains),
  ...percolateSections.where((s) => !chosen.contains(s)),
];

String _sectionName(AppLocalizations l10n, String section) => switch (section) {
  'continue' => l10n.percolateContinue,
  'new' => l10n.percolateNewForYou,
  'recent' => l10n.percolateRecentlyAdded,
  'wishes' => l10n.percolateWishes,
  _ => l10n.percolateFriendsReading,
};

typedef _Home = (
  ({List<String> order, Set<String> hidden}),
  List<PercolateReading>,
  List<PercolateReading>,
  List<PercolateWish>,
);

/// What to carry on with, and what's new.
class PercolateHome extends StatelessWidget {
  const PercolateHome({
    required this.api,
    required this.books,
    required this.onOpen,
    this.onRefresh,
    super.key,
  });

  final PercolateApi api;
  final List<PercolateBook> books;
  final void Function(PercolateBook) onOpen;

  /// Reads the books again when Home is pulled down.
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolateLoaded<_Home>(
      onPull: onRefresh,
      load: () async => (
        await api.homeChoices(),
        await api.myReading(),
        await api.friendsReading(),
        await api.wishes(),
      ),
      builder: (context, data, act) {
        final (choices, mine, friends, wishes) = data;
        final byId = {for (final b in books) b.id: b};
        final started = {for (final r in mine) r.book};
        final newest = [...books]
          ..sort(
            (a, b) =>
                (b.addedAt ?? DateTime(0)).compareTo(a.addedAt ?? DateTime(0)),
          );

        Widget book(PercolateBook b, {double? percent}) => ListTile(
          leading: SizedBox.square(
            dimension: 56,
            child: PercolateCover(api: api, book: b),
          ),
          title: Text(b.title),
          subtitle: percent == null
              ? (b.authors.isEmpty ? null : Text(b.authors))
              : LinearProgressIndicator(
                  value: percent / 100,
                  semanticsLabel: l10n.percolatePercent(percent.round()),
                ),
          onTap: () => onOpen(b),
        );

        List<Widget> rows(String section) => switch (section) {
          'continue' => [
            for (final r
                in mine.where((r) => !r.finished && r.percent > 0).take(5))
              if (byId[r.book] case final b?) book(b, percent: r.percent),
          ],
          // shared with me and not yet opened
          'new' => [
            for (final b
                in newest
                    .where(
                      (b) =>
                          b.ownerId != null &&
                          b.ownerId != api.me &&
                          !started.contains(b.id),
                    )
                    .take(5))
              book(b),
          ],
          'recent' => [for (final b in newest.take(5)) book(b)],
          'wishes' => [
            for (final w
                in wishes.where((w) => w.owner == null && !w.got).take(5))
              ListTile(
                title: Text(w.title),
                subtitle: w.author.isEmpty ? null : Text(w.author),
              ),
          ],
          _ => [
            for (final r in friends.where((r) => !r.finished).take(8))
              ListTile(
                title: Text(
                  l10n.percolateIsReading(
                    r.who,
                    byId[r.book]?.title ?? r.title,
                  ),
                ),
                subtitle: LinearProgressIndicator(
                  value: r.percent / 100,
                  semanticsLabel: l10n.percolatePercent(r.percent.round()),
                ),
              ),
          ],
        };

        final shown = [
          for (final s in percolateSectionOrder(choices.order))
            if (!choices.hidden.contains(s))
              if (rows(s) case final items when items.isNotEmpty) (s, items),
        ];
        return ListView(
          children: [
            if (shown.isEmpty) ListTile(title: Text(l10n.percolateNoBooks)),
            for (final (section, items) in shown) ...[
              PercolateHeading(_sectionName(l10n, section)),
              ...items,
            ],
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextButton(
                onPressed: () async {
                  await percolateOpen(
                    context,
                    PercolateArrangeScreen(api: api),
                  );
                  await act(() async {});
                },
                child: Text(l10n.percolateArrange),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Puts Home's sections in order and hides the ones not wanted.
class PercolateArrangeScreen extends StatelessWidget {
  const PercolateArrangeScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<({List<String> order, Set<String> hidden})>(
      title: l10n.percolateArrange,
      load: api.homeChoices,
      builder: (context, choices, act) {
        final order = percolateSectionOrder(choices.order);
        Future<void> move(int i, int by) => act(() {
          final next = [...order];
          next.insert(i + by, next.removeAt(i));
          return api.saveHomeChoices(next, choices.hidden);
        });
        return ListView(
          children: [
            for (final (i, s) in order.indexed)
              CheckboxListTile(
                title: Text(_sectionName(l10n, s)),
                value: !choices.hidden.contains(s),
                onChanged: (v) => act(
                  () => api.saveHomeChoices(
                    order,
                    v == true
                        ? ({...choices.hidden}..remove(s))
                        : {...choices.hidden, s},
                  ),
                ),
                secondary: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.percolateMoveUp,
                      icon: const Icon(Icons.keyboard_arrow_up),
                      onPressed: i == 0 ? null : () => move(i, -1),
                    ),
                    IconButton(
                      tooltip: l10n.percolateMoveDown,
                      icon: const Icon(Icons.keyboard_arrow_down),
                      onPressed: i == order.length - 1
                          ? null
                          : () => move(i, 1),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
