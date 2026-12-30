import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import 'percolate_actions.dart';
import 'percolate_api.dart';
import 'percolate_desk.dart';
import 'percolate_paper.dart';
import 'percolate_player.dart';
import 'percolate_widgets.dart';

/// The book in hand, one tap from carrying on.
class PercolateHero extends ConsumerWidget {
  const PercolateHero({
    required this.api,
    required this.book,
    required this.percent,
    required this.left,
    required this.onOpen,
    this.chapter,
    super.key,
  });

  final PercolateApi api;
  final PercolateBook book;
  final double percent;
  final String left;
  final (int, int)? chapter;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final reads = book.hasEbook || book.isComic;
    return PercolateSpot(
      book: book.id,
      child: PercolateHeroCard(
        child: Builder(
          builder: (context) {
            final soft = percolateSoft(context).copyWith(fontSize: 15);
            final words = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.title,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge!.copyWith(
                    fontSize: 19,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (book.authors.isNotEmpty)
                  Text(
                    book.authors,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: soft,
                  ),
                if (chapter case (final now, final all))
                  Text(l10n.percolateChapterOf(now, all), style: soft),
              ],
            );
            final progress = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PercolateProgress(percent),
                const SizedBox(height: 6),
                Text(left, style: percolateSoft(context)),
              ],
            );
            // words and buttons side by side need room
            final stacked = percolateLargeText(context);
            Widget actions({required bool wide}) {
              final play = book.hasAudio
                  ? PercolatePlayButton(book: book, started: true)
                  : book.isPaper
                  ? PercolateMainButton(
                      icon: percolateStartIcon(book),
                      label: l10n.percolateLogPages,
                      onPressed: () => percolateLogPages(context, ref, book),
                    )
                  : null;
              final read = !reads
                  ? null
                  : play == null
                  ? PercolateMainButton(
                      icon: Icons.menu_book,
                      label: l10n.percolateRead,
                      onPressed: () => percolateRead(context, ref, book),
                    )
                  : PercolateSideButton(
                      icon: Icons.menu_book,
                      label: l10n.percolateRead,
                      onPressed: () => percolateRead(context, ref, book),
                    );
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [?play, ?read],
                );
              }
              return Row(
                spacing: 10,
                children: [
                  if (play != null) wide ? play : Expanded(child: play),
                  if (read != null)
                    wide || play != null ? read : Expanded(child: read),
                ],
              );
            }

            Widget cover(double size) => SizedBox.square(
              dimension: size,
              child: PercolateBound(
                child: PercolateCover(api: api, book: book),
              ),
            );
            return InkWell(
              // the book in the player opens the player
              onTap: () {
                final playing = ref.read(percolatePlayerProvider).book.value;
                final open = ref.read(percolateDeskProvider).player;
                playing?.id == book.id && open != null ? open() : onOpen();
              },
              child: LayoutBuilder(
                builder: (context, box) => box.maxWidth > 480 && !stacked
                    ? Row(
                        children: [
                          cover(160),
                          const SizedBox(width: 24),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                words,
                                const SizedBox(height: 10),
                                progress,
                                const SizedBox(height: 12),
                                actions(wide: true),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              cover(stacked ? 88 : 116),
                              const SizedBox(width: 14),
                              Expanded(child: words),
                            ],
                          ),
                          const SizedBox(height: 14),
                          progress,
                          const SizedBox(height: 14),
                          actions(wide: false),
                        ],
                      ),
              ),
            );
          },
        ),
      ),
    );
  }
}
