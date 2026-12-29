import 'package:flutter/material.dart';

import '../../core/patch_icons.dart';
import '../../core/theme/app_skin_style.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/bookcase.dart';
import '../../l10n/l10n.dart';
import '../../widgets/glass_surface.dart';

export 'percolate_look_controls.dart';

/// The pieces Percolate's screens are made of. Each looks right in both
/// themes: frosted bars and soft cards in Glass Modern; boards, paper, brass
/// and leather in Bookshelf.

/// Whether books stand on shelves here (the Bookshelf theme, unless high
/// contrast has flattened it).
bool percolateBookcase(BuildContext context) =>
    Theme.of(context).extension<AppSkinStyle>()?.coverStyle ==
        CoverStyle.bookSpine &&
    Theme.of(context).scaffoldBackgroundColor == Colors.transparent;

/// Whether this lies on a sheet of the bookcase's paper.
bool percolatePaper(BuildContext context) =>
    Theme.of(context).colorScheme.surface == Bookcase.paper;

/// Whether to lay out for a tablet: a rail at the side instead of tabs.
const percolateWide = 760.0;

/// Whether text is set large enough that things need more room.
bool percolateLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

/// In the Bookshelf theme, lists and text sit on a paper page.
Widget percolateOnPaper(BuildContext context, Widget child) =>
    percolateBookcase(context) ? BookcasePaper(child: child) : child;

double _corner(BuildContext context) =>
    Theme.of(context).extension<AppRadii>()?.md ?? 18;

Color percolateLine(BuildContext context) =>
    Theme.of(context).dividerTheme.color ??
    Theme.of(context).colorScheme.outlineVariant;

/// Secondary text: a size down and quieter.
TextStyle percolateSoft(BuildContext context) {
  final theme = Theme.of(context);
  return theme.textTheme.bodyMedium!.copyWith(
    fontSize: 13.5,
    height: 1.35,
    color: theme.colorScheme.onSurfaceVariant,
  );
}

/// The top bar: frosted, or a board with a brass rail.
class PercolateBar extends StatelessWidget implements PreferredSizeWidget {
  const PercolateBar({
    this.title,
    this.titleWidget,
    this.actions = const [],
    this.leading,
    this.root = false,
    super.key,
  });

  final String? title;
  final Widget? titleWidget;
  final List<Widget> actions;
  final Widget? leading;

  /// On a tab's own page the title starts the line, with nothing to go back to.
  final bool root;

  static const _height = 64.0;

  @override
  Size get preferredSize => const Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) {
    final bookcase = percolateBookcase(context);
    final text = title;
    var name =
        titleWidget ??
        (text == null || text.isEmpty
            ? null
            : Text(text, maxLines: 1, overflow: TextOverflow.ellipsis));
    if (bookcase && name != null) name = BookcasePlate(child: name);
    final scheme = Theme.of(context).colorScheme;
    return AppBar(
      toolbarHeight: _height,
      automaticallyImplyLeading: !root,
      leading: leading,
      centerTitle: !root,
      titleSpacing: root ? 16 : 0,
      title: name,
      titleTextStyle: Theme.of(context).textTheme.titleLarge!.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: bookcase ? Bookcase.onBrass : scheme.onSurface,
      ),
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: const Border(),
      flexibleSpace: bookcase
          ? const DecoratedBox(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Color(0x8C000000),
                    offset: Offset(0, 6),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: RepaintBoundary(
                child: BookcaseBoard(rail: 5, child: SizedBox.expand()),
              ),
            )
          : const PercolateFrost(child: SizedBox.expand()),
      actions: [...actions, const SizedBox(width: 8)],
    );
  }
}

/// A bar's own surface: see-through and blurred, or plain when the theme
/// doesn't frost or high contrast is on.
class PercolateFrost extends StatelessWidget {
  const PercolateFrost({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // high contrast draws its outlines in the text colour
    final plain =
        scheme.outline == scheme.onSurface ||
        Theme.of(context).extension<AppSkinStyle>()?.useFrostedSurfaces != true;
    return plain
        ? ColoredBox(color: scheme.surface, child: child)
        : GlassSurface(
            color: scheme.surface.withValues(alpha: 0.72),
            child: child,
          );
  }
}

/// The surface behind the tabs and the player: frosted, or stitched leather.
class PercolateDock extends StatelessWidget {
  const PercolateDock({required this.child, this.stitched = true, super.key});

  final Widget child;
  final bool stitched;

  @override
  Widget build(BuildContext context) {
    if (percolateBookcase(context)) {
      final theme = Theme.of(context);
      return Theme(
        data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(
            primary: const Color(0xFFFFD58A),
            onSurface: Bookcase.onLeather,
            onSurfaceVariant: const Color(0xFFE6CBA5),
          ),
        ),
        child: BookcaseLeather(
          stitched: stitched,
          child: RepaintBoundary(
            child: Material(
              type: MaterialType.transparency,
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Bookcase.onLeather),
                child: IconTheme.merge(
                  data: const IconThemeData(color: Bookcase.onLeather),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return PercolateFrost(
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: stitched
              ? Border(top: BorderSide(color: percolateLine(context)))
              : BorderDirectional(
                  end: BorderSide(color: percolateLine(context)),
                ),
        ),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}

/// A tab in the dock or a place in the rail.
class PercolateDestination extends StatelessWidget {
  const PercolateDestination({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.rail = false,
    this.count = 0,
    super.key,
  });

  final PatchIconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool rail;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    final glyph = Badge(
      isLabelVisible: count > 0,
      label: Text('$count'),
      child: PatchIcon(icon, color: color),
    );
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodyMedium!.copyWith(
        fontSize: rail ? 15 : 12,
        color: color,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: rail
            ? Ink(
                decoration: BoxDecoration(
                  color: selected
                      ? (percolateBookcase(context)
                            ? const Color(0x66140800)
                            : theme.colorScheme.surfaceContainerHighest)
                      : null,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    glyph,
                    const SizedBox(width: 12),
                    Expanded(child: text),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [glyph, const SizedBox(height: 2), text],
                ),
              ),
      ),
    );
  }
}

/// A soft card, or a sheet of paper.
class PercolateCard extends StatelessWidget {
  const PercolateCard({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
    this.radius,
    this.outlined = false,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final double? radius;

  /// Drawn round in the main colour: something happening now.
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final inside = InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    );
    if (percolateBookcase(context)) {
      return BookcasePaper(margin: margin, child: inside);
    }
    final theme = Theme.of(context);
    final shape = theme.cardTheme.shape;
    final side = outlined
        ? BorderSide(color: theme.colorScheme.primary)
        : shape is OutlinedBorder
        ? shape.side
        : BorderSide(color: percolateLine(context));
    return Card(
      margin: margin,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: side,
        borderRadius: BorderRadius.circular(radius ?? _corner(context)),
      ),
      child: inside,
    );
  }
}

/// The card for the book in hand. In Bookshelf it is an open book with a
/// leather spine and a ribbon.
class PercolateHeroCard extends StatelessWidget {
  const PercolateHeroCard({required this.child, this.ribbon = true, super.key});

  final Widget child;
  final bool ribbon;

  @override
  Widget build(BuildContext context) {
    if (!percolateBookcase(context)) {
      return PercolateCard(
        radius: Theme.of(context).extension<AppRadii>()?.lg ?? 28,
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.symmetric(horizontal: 16),
        child: child,
      );
    }
    return Stack(
      children: [
        BookcasePaper(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(
                left: BorderSide(color: Color(0xFF6B231D), width: 10),
              ),
            ),
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
        if (ribbon)
          const PositionedDirectional(
            end: 38,
            top: 0,
            child: ExcludeSemantics(child: _Ribbon()),
          ),
      ],
    );
  }
}

class _Ribbon extends StatelessWidget {
  const _Ribbon();

  @override
  Widget build(BuildContext context) => const ClipPath(
    clipper: _RibbonShape(),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF7C1F1A), Color(0xFFB8342A), Color(0xFF7C1F1A)],
        ),
      ),
      child: SizedBox(width: 20, height: 46),
    ),
  );
}

class _RibbonShape extends CustomClipper<Path> {
  const _RibbonShape();

  @override
  Path getClip(Size size) => Path()
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(size.width / 2, size.height * 0.82)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_RibbonShape old) => false;
}

/// Switches, checkboxes and list tiles in [child] look like a [PercolateRow].
Widget percolateTiles(BuildContext context, Widget child) => ListTileTheme(
  data: ListTileThemeData(
    contentPadding: EdgeInsets.zero,
    minVerticalPadding: 9,
    minLeadingWidth: 0,
    horizontalTitleGap: 12,
    titleTextStyle: Theme.of(
      context,
    ).textTheme.bodyLarge!.copyWith(fontSize: 15.5),
    subtitleTextStyle: percolateSoft(context),
    leadingAndTrailingTextStyle: percolateSoft(context),
  ),
  child: child,
);

/// Rows with a line between them; on paper in the bookcase.
class PercolateRows extends StatelessWidget {
  const PercolateRows({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    final bookcase = percolateBookcase(context);
    final rows = Builder(
      builder: (context) => percolateTiles(
        context,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, c) in children.indexed)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    top: i == 0 && !bookcase
                        ? BorderSide(color: percolateLine(context))
                        : BorderSide.none,
                    bottom: bookcase && i == children.length - 1
                        ? BorderSide.none
                        : BorderSide(color: percolateLine(context)),
                  ),
                ),
                child: c,
              ),
          ],
        ),
      ),
    );
    return bookcase
        ? BookcasePaper(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: rows,
            ),
          )
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: rows,
          );
  }
}

/// A thumbnail or initial, a title and a line of detail.
class PercolateRow extends StatelessWidget {
  const PercolateRow({
    required this.title,
    this.subtitle,
    this.below,
    this.leading,
    this.trailing,
    this.onTap,
    this.bold = true,
    this.danger = false,
    this.struck = false,
    super.key,
  });

  final String title;
  final String? subtitle;

  /// Under the text, such as a progress bar.
  final Widget? below;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool bold;
  final bool danger;

  /// Crossed out: done with.
  final bool struck;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              if (leading != null) ...[
                IconTheme.merge(
                  data: IconThemeData(
                    color: danger
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  child: leading!,
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge!.copyWith(
                        fontSize: 15.5,
                        fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
                        color: danger ? theme.colorScheme.error : null,
                        decoration: struck ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (subtitle case final text? when text.isNotEmpty)
                      Text(text, style: percolateSoft(context)),
                    if (below != null) ...[const SizedBox(height: 6), below!],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.45,
                  ),
                  child: DefaultTextStyle.merge(
                    style: percolateSoft(context),
                    textAlign: TextAlign.end,
                    child: TextButtonTheme(
                      data: TextButtonThemeData(
                        style: _flushEnd.merge(theme.textButtonTheme.style),
                      ),
                      child: IconButtonTheme(
                        data: IconButtonThemeData(
                          style: IconButton.styleFrom(
                            alignment: AlignmentDirectional.centerEnd,
                            padding: EdgeInsets.zero,
                          ),
                        ),
                        child: trailing!,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Words to press that start, or end, exactly where the text around them does.
final percolateFlush = TextButton.styleFrom(
  padding: const EdgeInsetsDirectional.only(end: 16),
  alignment: AlignmentDirectional.centerStart,
);
final _flushEnd = TextButton.styleFrom(
  padding: const EdgeInsetsDirectional.only(start: 12),
  alignment: AlignmentDirectional.centerEnd,
);

/// A heading, with something to do at the end of its line.
class PercolateHeading extends StatelessWidget {
  const PercolateHeading(
    this.text, {
    this.action,
    this.onAction,
    this.padding = const EdgeInsets.fromLTRB(16, 24, 16, 8),
    this.size = 17,
    super.key,
  });

  final double size;

  final String text;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.titleMedium!.copyWith(
      fontSize: size,
      fontWeight: FontWeight.w700,
    );
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            // lets screen readers jump between headings
            child: Semantics(
              header: true,
              // a brass nameplate in the bookcase
              child: !percolateBookcase(context)
                  ? Text(text, style: style)
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: BookcasePlate(
                        child: Text(
                          text,
                          style: style.copyWith(color: Bookcase.onBrass),
                        ),
                      ),
                    ),
            ),
          ),
          if (action != null)
            TextButton(
              // its words end where the content does
              style: _flushEnd,
              onPressed: onAction,
              child: Text(
                action!,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }
}

/// A short line saying what changed and what still works.
class PercolateNote extends StatelessWidget {
  const PercolateNote(this.text, {this.margin, this.error = false, super.key});

  final String text;
  final EdgeInsets? margin;
  final bool error;

  @override
  Widget build(BuildContext context) => PercolateCard(
    radius: 12,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    margin: margin ?? const EdgeInsets.fromLTRB(16, 0, 16, 12),
    child: Builder(
      builder: (context) => Semantics(
        liveRegion: error,
        child: Text(
          text,
          style: error
              ? TextStyle(color: Theme.of(context).colorScheme.error)
              : null,
        ),
      ),
    ),
  );
}

/// How far in: a plain bar, or brass in a groove.
class PercolateProgress extends StatelessWidget {
  const PercolateProgress(
    this.percent, {
    this.label,
    this.onCover = false,
    super.key,
  });

  final double percent;

  /// What a screen reader says; the percentage by default.
  final String? label;

  /// Along the bottom edge of a cover.
  final bool onCover;

  @override
  Widget build(BuildContext context) {
    final bookcase = percolateBookcase(context) || percolatePaper(context);
    final scheme = Theme.of(context).colorScheme;
    final part = (percent / 100).clamp(0.0, 1.0);
    final round = onCover ? BorderRadius.zero : BorderRadius.circular(5);
    return Semantics(
      label: label ?? context.l10n.percolatePercent(percent.round()),
      child: ClipRRect(
        borderRadius: round,
        child: SizedBox(
          height: bookcase ? 9 : 6,
          child: ColoredBox(
            color: onCover || bookcase
                ? const Color(0x73000000)
                : scheme.onSurface.withValues(alpha: 0.14),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: part,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: onCover ? Colors.white : scheme.primary,
                    gradient: bookcase ? Bookcase.brass : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The dots that open a menu.
class PercolateMore extends StatelessWidget {
  const PercolateMore({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: context.l10n.percolateMore,
    icon: const Icon(Icons.more_vert),
    onPressed: onPressed,
  );
}

/// Someone's initial in a circle.
class PercolateAvatar extends StatelessWidget {
  const PercolateAvatar(this.name, {this.size = 40, super.key});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bookcase = percolateBookcase(context);
    final scheme = Theme.of(context).colorScheme;
    final color = bookcase ? Bookcase.onBrass : scheme.onPrimary;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: scheme.primary,
          gradient: bookcase ? Bookcase.brass : null,
          border: bookcase
              ? Border.all(color: Bookcase.brassEdge, width: 2)
              : null,
        ),
        child: name.trim().isEmpty
            ? Icon(Icons.person_outline, size: size * 0.6, color: color)
            : Text(
                name.trim().characters.first.toUpperCase(),
                // it has to stay inside the circle
                textScaler: TextScaler.noScaling,
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                  fontSize: size * 0.42,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
      ),
    );
  }
}

/// Something someone wrote, with a line above it.
class PercolateQuote extends StatelessWidget {
  const PercolateQuote({required this.children, this.trailing, super.key});

  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: percolateLine(context))),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: DefaultTextStyle.merge(
              style: Theme.of(
                context,
              ).textTheme.bodyLarge!.copyWith(fontSize: 15, height: 1.4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

/// [PercolateRows] for a list that grows with the library: a row is built only
/// as it scrolls into view.
class PercolateSliverRows extends StatelessWidget {
  const PercolateSliverRows({
    required this.count,
    required this.row,
    super.key,
  });

  final int count;
  final Widget Function(int i) row;

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SliverToBoxAdapter();
    final bookcase = percolateBookcase(context);
    final around = Theme.of(context);
    final theme = bookcase ? BookcasePaper.ink(around) : around;
    final rows = SliverList.builder(
      itemCount: count,
      itemBuilder: (_, i) {
        final tile = Builder(
          builder: (context) => percolateTiles(
            context,
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: i == 0 && !bookcase
                      ? BorderSide(color: percolateLine(context))
                      : BorderSide.none,
                  bottom: bookcase && i == count - 1
                      ? BorderSide.none
                      : BorderSide(color: percolateLine(context)),
                ),
              ),
              child: row(i),
            ),
          ),
        );
        if (!bookcase) return tile;
        return Theme(
          data: theme,
          child: Material(type: MaterialType.transparency, child: tile),
        );
      },
    );
    if (!bookcase) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: rows,
      );
    }
    // the same sheet of paper BookcasePaper draws, around a lazy list
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      sliver: DecoratedSliver(
        decoration: const BoxDecoration(
          gradient: Bookcase.page,
          borderRadius: BookcasePaper.shape,
          boxShadow: [
            BoxShadow(
              color: Color(0x8C000000),
              offset: Offset(0, 6),
              blurRadius: 12,
            ),
          ],
        ),
        sliver: SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          sliver: rows,
        ),
      ),
    );
  }
}
