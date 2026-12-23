import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/patch_icons.dart';
import '../../l10n/l10n.dart';
import 'percolate_actions.dart';
import 'percolate_api.dart';
import 'percolate_icons.dart';
import 'percolate_desk.dart';
import 'percolate_reviews.dart';
import 'percolate_widgets.dart';

/// The book after [book] in its series that I haven't finished.
PercolateBook? percolateNextInSeries(
  PercolateBook book,
  List<PercolateBook> books,
  Map<String, double> percents,
) {
  final here = book.sequence;
  if (book.series == null || here == null) return null;
  final after = [
    for (final b in books)
      if (b.series == book.series &&
          (b.sequence ?? here) > here &&
          (percents[b.id] ?? 0) < 100)
        b,
  ]..sort((a, b) => a.sequence!.compareTo(b.sequence!));
  // the kind just listened to, where both are there
  return after
          .where((b) => b.sequence == after.first.sequence && b.hasAudio)
          .firstOrNull ??
      after.firstOrNull;
}

/// What to do when a book has played to its end.
Future<void> showPercolateFinished(
  BuildContext context,
  PercolateApi api,
  PercolateBook book,
  PercolateDesk desk,
) {
  final series = percolateNextInSeries(
    book,
    desk.books.value,
    desk.percents.value,
  );
  final listed = (desk.toBeRead.value ?? const [])
      .where((id) => id != book.id && id != series?.id)
      .map(desk.book)
      .nonNulls
      .firstOrNull;
  return percolateSheet<void>(
    context,
    (sheet) => Consumer(
      builder: (sheet, ref, _) {
        final l10n = sheet.l10n;
        Widget next(String heading, PercolateBook b) => PercolateRow(
          leading: PercolateThumb(
            child: PercolateCover(api: api, book: b, label: false),
          ),
          title: b.title,
          subtitle: heading,
          trailing: ExcludeSemantics(
            child: Icon(b.hasAudio ? Icons.play_arrow : Icons.menu_book),
          ),
          onTap: () {
            Navigator.pop(sheet);
            if (b.hasAudio) {
              percolateListen(context, ref, b);
            } else {
              percolateRead(context, ref, b);
            }
          },
        );
        return PercolateSheet(
          title: l10n.percolateFinishedTitle(book.title),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (series != null)
                next(l10n.percolateNextInSeries(series.series!), series),
              if (listed != null) next(l10n.percolateNextToBeRead, listed),
              if (book.workId case final work?)
                PercolateRow(
                  leading: const PatchIcon(PercolateIcons.starOpen),
                  title: l10n.percolateRateIt,
                  onTap: () async {
                    Navigator.pop(sheet);
                    await percolateRate(context, api, work);
                  },
                ),
              const SizedBox(height: 8),
              PercolateSideButton(
                label: l10n.percolateDone,
                onPressed: () => Navigator.pop(sheet),
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Asks for my rating of a story, starting from the one I gave before.
Future<void> percolateRate(
  BuildContext context,
  PercolateApi api,
  String work,
) => percolateTry(context, () async {
  final mine = (await api.reviews(work)).where((r) => r.mine).firstOrNull;
  if (!context.mounted) return;
  if (await percolateWriteReview(context, api, work, mine) && context.mounted) {
    percolateSay(context, context.l10n.percolateReviewSaved);
  }
});
