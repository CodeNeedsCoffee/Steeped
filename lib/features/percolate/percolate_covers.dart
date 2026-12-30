import 'dart:math' show max, min;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../../core/theme/bookcase.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_look.dart';
import 'percolate_titles.dart';

/// Stands in for a cover: a colour of its own, with the title on it.
class PercolateNoCover extends StatelessWidget {
  const PercolateNoCover({required this.title, this.label = true, super.key});

  final String title;

  /// Whether the title is written on it.
  final bool label;

  static const _colours = [
    [Color(0xFF2F5F73), Color(0xFF132A36)],
    [Color(0xFF8A4A5C), Color(0xFF3B1D2A)],
    [Color(0xFF6B7B3A), Color(0xFF27311A)],
    [Color(0xFF54478C), Color(0xFF201A3D)],
    [Color(0xFFA3632C), Color(0xFF462410)],
    [Color(0xFF37745F), Color(0xFF12332A)],
  ];

  @override
  Widget build(BuildContext context) {
    // the same title always gets the same colour
    final pick = title.codeUnits.fold(0, (a, b) => (a * 31 + b) % 9973) % 6;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _colours[pick],
        ),
      ),
      child: !label
          ? const SizedBox.expand()
          : ExcludeSemantics(
              child: LayoutBuilder(
                builder: (context, box) {
                  final side = box.biggest.shortestSide;
                  final bookcase = percolateBookcase(context);
                  final scaler = MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.3);
                  final body = Theme.of(context).textTheme.bodyMedium!;
                  final full = body.copyWith(
                    fontFamily: body.fontFamily == 'OpenDyslexic'
                        ? null
                        : 'serif',
                    fontSize: 8.5 + side * 0.038,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  );
                  // small enough that the longest word stays in one piece:
                  // with a word to a line, the widest line is that word
                  final words = TextPainter(
                    text: TextSpan(
                      text: title.trim().split(RegExp(r'\s+')).join('\n'),
                      style: DefaultTextStyle.of(context).style.merge(full),
                    ),
                    textDirection: Directionality.of(context),
                    textScaler: scaler,
                  )..layout();
                  final room = side * (bookcase ? 0.88 : 0.92) - 9;
                  final style = full.copyWith(
                    fontSize:
                        full.fontSize! * min(1, max(1, room) / words.width),
                  );
                  words.dispose();
                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      side * (bookcase ? 0.12 : 0.08),
                      side * 0.1,
                      8,
                      side * (bookcase ? 0.13 : 0.08),
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.bottomStart,
                      child: Text(
                        title,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        textScaler: scaler,
                        style: style,
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

/// Covers on the phone. The shared cache keeps only 200 pictures, fewer than a
/// library soon holds, and would then fetch them again while scrolling.
final percolateCoverCache = CacheManager(
  Config('percolateCovers', maxNrOfCacheObjects: 1500),
);

/// A book's cover, whole, with its own colours filling the square around a
/// tall one. A coloured one stands in when it has none.
class PercolateCover extends StatelessWidget {
  const PercolateCover({
    required this.api,
    required this.book,
    this.label = true,
    super.key,
  });

  final PercolateApi api;
  final PercolateBook book;

  /// Whether a stand-in carries the title; not when it is very small.
  final bool label;

  @override
  Widget build(BuildContext context) {
    final none = PercolateNoCover(title: book.title, label: label);
    if (api.server == null) return none;
    // kept on the phone, so scrolling back doesn't fetch it again; one decoded
    // size for every use
    final picture = ResizeImage(
      CachedNetworkImageProvider(
        api.coverUrl(book.id),
        cacheManager: percolateCoverCache,
        headers: api.authHeaders,
      ),
      width: 640,
    );
    Widget image(BoxFit fit, {Color? shade}) => Image(
      image: picture,
      fit: fit,
      color: shade,
      colorBlendMode: BlendMode.srcATop,
      excludeFromSemantics: true,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        none,
        image(BoxFit.cover, shade: const Color(0x8C000000)),
        image(BoxFit.contain),
      ],
    );
  }
}

/// A cover as it looks in this theme: rounded, or a bound book with a lit
/// spine, gold bands and the cream edge of its pages.
class PercolateBound extends StatelessWidget {
  const PercolateBound({
    required this.child,
    this.percent = 0,
    this.small = false,
    super.key,
  });

  final Widget child;

  /// Shown along the bottom edge once above nothing.
  final double percent;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final progress = percent <= 0
        ? null
        : Align(
            alignment: Alignment.bottomCenter,
            child: PercolateProgress(percent, onCover: true),
          );
    if (!percolateBookcase(context)) {
      final round = BorderRadius.circular(small ? 8 : 12);
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: round,
          boxShadow: small
              ? null
              : const [
                  BoxShadow(
                    color: Color(0x40000000),
                    offset: Offset(0, 4),
                    blurRadius: 12,
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: round,
          child: Stack(fit: StackFit.expand, children: [child, ?progress]),
        ),
      );
    }
    const shape = BorderRadius.horizontal(
      left: Radius.circular(2),
      right: Radius.circular(5),
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          BoxShadow(
            color: Color(0x99000000),
            offset: Offset(3, 5),
            blurRadius: 10,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            ?progress,
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  stops: [0, 0.06, 0.09, 0.18],
                  colors: [
                    Color(0x73000000),
                    Color(0x4DFFFFFF),
                    Color(0x40000000),
                    Color(0x00000000),
                  ],
                ),
              ),
            ),
            for (final at in const [-0.87, 0.87])
              Align(
                alignment: Alignment(0, at),
                child: ColoredBox(
                  color: const Color(0xFFD9B266),
                  child: SizedBox(
                    height: small ? 1 : 1.5,
                    width: double.infinity,
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: ColoredBox(
                color: const Color(0xFFEFE0BD),
                child: SizedBox(width: small ? 2 : 4, height: double.infinity),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small cover at the start of a row.
class PercolateThumb extends StatelessWidget {
  const PercolateThumb({required this.child, this.size = 48, super.key});

  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: PercolateBound(small: true, child: child),
    ),
  );
}

/// How wide a cover on a shelf is.
double percolateTileSize(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= percolateWide ||
        percolateLargeText(context)
    ? 140
    : 112;

/// How thick a shelf's board is.
const _board = 17.0;

/// A cover on a shelf, with a line under it.
class PercolateTile extends StatelessWidget {
  const PercolateTile({
    required this.api,
    required this.book,
    required this.caption,
    required this.onTap,
    super.key,
  });

  final PercolateApi api;
  final PercolateBook book;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = percolateTileSize(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: book.title,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: size,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox.square(
                  dimension: size,
                  child: PercolateBound(
                    child: PercolateCover(api: api, book: book),
                  ),
                ),
                SizedBox(height: percolateBookcase(context) ? _board + 11 : 6),
                Text(
                  caption,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  semanticsLabel: caption == book.title ? '' : null,
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    fontSize: 13.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tiles in a line that scrolls; in the bookcase they stand on a shelf.
class PercolateShelfRow extends StatelessWidget {
  const PercolateShelfRow({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final row = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: children,
      ),
    );
    if (!percolateBookcase(context)) return row;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: percolateTileSize(context) + _board,
          child: const PercolateRecess(),
        ),
        row,
      ],
    );
  }
}

/// The shaded back of a shelf and the board books stand on.
class PercolateRecess extends StatelessWidget {
  const PercolateRecess({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      Expanded(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xA6000000), Color(0x4D000000)],
            ),
          ),
          child: SizedBox.expand(),
        ),
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Color(0x8C000000),
              offset: Offset(0, 6),
              blurRadius: 8,
            ),
          ],
        ),
        child: SizedBox(
          height: _board,
          width: double.infinity,
          child: RepaintBoundary(child: BookcaseBoard()),
        ),
      ),
    ],
  );
}

/// Covers in rows of three or more, each row on a shelf of its own.
class PercolateGrid extends StatelessWidget {
  const PercolateGrid({
    required this.count,
    required this.cell,
    required this.caption,
    this.captions = false,
    super.key,
  });

  final int count;
  final Widget Function(BuildContext context, int i) cell;

  /// A line under cell [i], shown when [captions] or the screen is wide.
  final String Function(int i) caption;
  final bool captions;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, box) {
      final width = box.crossAxisExtent;
      final bookcase = percolateBookcase(context);
      final large = percolateLargeText(context);
      final across = width < 500
          ? (large ? 2 : 3)
          : (width / (large ? 210 : 150)).floor();
      final under = captions || width >= 500;
      final side = bookcase ? 10.0 : 16.0, gap = bookcase ? 0.0 : 12.0;
      final each = (width - side * 2 - gap * (across - 1)) / across;
      return SliverList.builder(
        itemCount: (count / across).ceil(),
        itemBuilder: (context, row) {
          final cells = [
            for (var i = row * across; i < (row + 1) * across; i++)
              if (i < count) i,
          ];
          final covers = SizedBox(
            height: bookcase ? each - 4 + _board : each,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: gap,
              children: [
                for (final i in cells)
                  SizedBox(
                    width: each,
                    child: bookcase
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(6, 8, 6, _board),
                            child: FractionallySizedBox(
                              // heights vary a little, the same way each time
                              widthFactor: 1 - (i * 7 % 4) * 0.035,
                              child: AspectRatio(
                                aspectRatio: 1,
                                child: cell(context, i),
                              ),
                            ),
                          )
                        : AspectRatio(aspectRatio: 1, child: cell(context, i)),
                  ),
              ],
            ),
          );
          return Padding(
            padding: EdgeInsets.fromLTRB(side, 0, side, under ? 20 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (bookcase)
                  Stack(
                    children: [
                      const Positioned.fill(child: PercolateRecess()),
                      covers,
                    ],
                  )
                else
                  covers,
                if (under)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: gap,
                      children: [
                        for (final i in cells)
                          SizedBox(
                            width: each,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: bookcase ? 6 : 0,
                              ),
                              // the cover above already says it
                              child: ExcludeSemantics(
                                child: Text(
                                  caption(i),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodyMedium!
                                      .copyWith(fontSize: 13.5, height: 1.35),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      );
    },
  );
}

/// One book in a grid.
class PercolateCell extends StatelessWidget {
  const PercolateCell({
    required this.api,
    required this.book,
    required this.onTap,
    this.percent = 0,
    this.downloaded = false,
    this.toBeRead = false,
    this.formats = const {},
    super.key,
  });

  final PercolateApi api;
  final PercolateBook book;
  final VoidCallback onTap;
  final double percent;
  final bool downloaded;

  /// Whether it is on my to-be-read list, which gets a small mark.
  final bool toBeRead;

  /// The formats its title comes in, marked where a library has several.
  final Set<PercolateFormat> formats;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: [
        book.title,
        if (book.authors.isNotEmpty) book.authors,
        for (final f in formats) percolateFormatName(l10n, f),
        if (percent > 0) l10n.percolatePercent(percent.round()),
        if (downloaded) l10n.percolateDownloaded,
        if (toBeRead) l10n.percolateToBeRead,
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: book.title,
        // held down, a cover opens its menu
        triggerMode: TooltipTriggerMode.manual,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PercolateBound(
                percent: percent,
                child: PercolateCover(api: api, book: book),
              ),
              if (formats.isNotEmpty)
                PositionedDirectional(
                  top: 6,
                  start: 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xB3000000),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: PercolateFormatMarks(
                        formats,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              if (toBeRead)
                PositionedDirectional(
                  top: 6,
                  end: 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.bookmark,
                        size: 14,
                        color: scheme.onPrimary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two covers, one behind the other: a series.
class PercolateStack extends StatelessWidget {
  const PercolateStack({
    required this.api,
    required this.books,
    required this.label,
    required this.onTap,
    super.key,
  });

  final PercolateApi api;
  final List<PercolateBook> books;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(
            alignment: Alignment.topRight,
            child: FractionallySizedBox(
              widthFactor: 0.86,
              heightFactor: 0.86,
              child: PercolateBound(
                child: PercolateCover(
                  api: api,
                  book: books[books.length > 1 ? 1 : 0],
                  label: false,
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomLeft,
            child: FractionallySizedBox(
              widthFactor: 0.86,
              heightFactor: 0.86,
              child: PercolateBound(
                child: PercolateCover(api: api, book: books.first),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
