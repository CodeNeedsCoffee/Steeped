import 'package:flutter/material.dart';

import '../../core/patch_icons.dart';
import '../../core/theme/app_skin_style.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/bookcase.dart';
import '../../l10n/l10n.dart';
import '../../widgets/glass_surface.dart';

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
bool _paper(BuildContext context) =>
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

Color _line(BuildContext context) =>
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
              ? Border(top: BorderSide(color: _line(context)))
              : BorderDirectional(end: BorderSide(color: _line(context))),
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
        : BorderSide(color: _line(context));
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
                        ? BorderSide(color: _line(context))
                        : BorderSide.none,
                    bottom: bookcase && i == children.length - 1
                        ? BorderSide.none
                        : BorderSide(color: _line(context)),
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
    final bookcase = percolateBookcase(context) || _paper(context);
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
      border: Border(top: BorderSide(color: _line(context))),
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

/// Words and buttons on the page itself; on a sheet of paper in the bookcase.
class PercolatePad extends StatelessWidget {
  const PercolatePad({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => percolateBookcase(context)
      ? BookcasePaper(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: child,
          ),
        )
      : Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: child,
        );
}

/// Two or three views of one page, across its width.
class PercolateSeg<T> extends StatelessWidget {
  const PercolateSeg({
    required this.values,
    required this.selected,
    required this.onSelected,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
    super.key,
  });

  final List<(T, String)> values;
  final T selected;
  final ValueChanged<T> onSelected;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin,
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: _line(context))),
      ),
      child: Row(
        children: [
          for (final (value, label) in values)
            Expanded(
              child: _Choice(
                label: label,
                selected: value == selected,
                underline: true,
                onTap: () => onSelected(value),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Kinds of thing to look at, in a line that scrolls when it must.
class PercolateKinds<T> extends StatelessWidget {
  const PercolateKinds({
    required this.values,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<(T, String)> values;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: box.maxWidth > 500 ? 0 : box.maxWidth - 16,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final (value, label) in values)
              _Choice(
                label: label,
                selected: value == selected,
                onTap: () => onSelected(value),
              ),
          ],
        ),
      ),
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.underline = false,
  });

  final String label;
  final bool selected;
  final bool underline;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bookcase = percolateBookcase(context);
    final brass = bookcase && selected;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(underline ? 4 : 20),
        child: Ink(
          decoration: BoxDecoration(
            gradient: brass ? Bookcase.brass : null,
            color: selected && !underline && !bookcase
                ? theme.colorScheme.surfaceContainerHighest
                : null,
            borderRadius: bookcase
                ? BorderRadius.circular(4)
                : underline
                ? null
                : BorderRadius.circular(20),
            border: underline && selected && !bookcase
                ? Border(
                    bottom: BorderSide(
                      color: theme.colorScheme.primary,
                      width: 2,
                    ),
                  )
                : null,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: underline ? 4 : 11,
            vertical: 11,
          ),
          // tabs share the width evenly, so a long word shrinks to fit
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium!.copyWith(
                fontSize: 14.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                color: brass
                    ? Bookcase.onBrass
                    : selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of several things that can be on: outlined, or filled when it is.
class PercolateChip extends StatelessWidget {
  const PercolateChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ink = selected ? scheme.onPrimary : scheme.onSurface;
    return FilterChip(
      label: Text(label),
      labelStyle: theme.textTheme.bodyMedium!.copyWith(
        fontSize: 14,
        color: ink,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
      ),
      selected: selected,
      checkmarkColor: ink,
      backgroundColor: Colors.transparent,
      selectedColor: scheme.primary,
      side: BorderSide(color: selected ? scheme.primary : _line(context)),
      onSelected: onSelected,
    );
  }
}

/// A round button with only an icon: play, or add.
class PercolateRound extends StatelessWidget {
  const PercolateRound({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 76,
    super.key,
  });

  final IconData icon;

  /// What a screen reader says.
  final String label;
  final double size;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final bookcase = percolateBookcase(context);
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: label,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.primary,
            gradient: bookcase ? Bookcase.brass : null,
            border: bookcase ? Border.all(color: Bookcase.brassEdge) : null,
            boxShadow: bookcase
                ? const [
                    BoxShadow(color: Color(0xFF5A3A10), offset: Offset(0, 4)),
                    BoxShadow(
                      color: Color(0x73000000),
                      offset: Offset(0, 6),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: Icon(
              icon,
              size: size * 0.45,
              color: bookcase ? Bookcase.onBrass : scheme.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// A page's own title, where a tablet has no bar to say it.
class PercolatePageTitle extends StatelessWidget {
  const PercolatePageTitle(this.text, {this.action, this.onAction, super.key});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => PercolateHeading(
    text,
    size: 24,
    action: action,
    onAction: onAction,
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
  );
}

/// The card shown where there is nothing yet, with what to do about it.
class PercolateWelcome extends StatelessWidget {
  const PercolateWelcome({
    required this.title,
    required this.body,
    this.action,
    this.onAction,
    this.other,
    this.onOther,
    super.key,
  });

  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;
  final String? other;
  final VoidCallback? onOther;

  @override
  Widget build(BuildContext context) => PercolateHeroCard(
    ribbon: false,
    child: Builder(
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge!.copyWith(
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(body, style: percolateSoft(context).copyWith(fontSize: 15)),
          if (action != null) ...[
            const SizedBox(height: 14),
            OverflowBar(
              spacing: 10,
              overflowSpacing: 10,
              overflowAlignment: OverflowBarAlignment.center,
              children: [
                PercolateMainButton(label: action!, onPressed: onAction),
                if (other != null)
                  PercolateSideButton(label: other!, onPressed: onOther),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

/// The one main thing to do on a screen.
class PercolateMainButton extends StatelessWidget {
  const PercolateMainButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    super.key,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  /// Shows that the press is being worked on.
  final bool busy;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      disabledForegroundColor: Theme.of(
        context,
      ).colorScheme.onSurface.withValues(alpha: 0.6),
      minimumSize: const Size(64, 48),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      textStyle: Theme.of(context).textTheme.labelLarge!.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
    ),
    onPressed: onPressed,
    child: busy
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Flexible(child: Text(label, textAlign: TextAlign.center)),
            ],
          )
        : _iconed(icon, label),
  );
}

/// Beside or under the main one.
class PercolateSideButton extends StatelessWidget {
  const PercolateSideButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final bookcase = percolateBookcase(context) || _paper(context);
    final scheme = Theme.of(context).colorScheme;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: _line(context)),
        backgroundColor: bookcase ? const Color(0x14140800) : null,
        shape: bookcase
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(5))
            : null,
        textStyle: Theme.of(context).textTheme.labelLarge!.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
      onPressed: onPressed,
      child: _iconed(icon, label),
    );
  }
}

Widget _iconed(IconData? icon, String label) => icon == null
    ? Text(label, textAlign: TextAlign.center)
    : Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 22),
          const SizedBox(width: 8),
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      );

/// An icon over a small label, never a box.
class PercolateControl extends StatelessWidget {
  const PercolateControl({
    required this.label,
    this.icon,
    this.patch,
    this.words,
    this.semantics,
    this.count = 0,
    this.onTap,
    super.key,
  });

  final String label;
  final IconData? icon;
  final PatchIconData? patch;

  /// Shown in place of an icon, such as a speed.
  final String? words;
  final String? semantics;
  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: semantics ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Badge(
                isLabelVisible: count > 0,
                label: Text('$count'),
                child: SizedBox(
                  height: 26,
                  child: words != null
                      ? FittedBox(
                          child: Text(
                            words!,
                            style: theme.textTheme.titleMedium!.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        )
                      : patch != null
                      ? PatchIcon(patch!)
                      : Icon(icon),
                ),
              ),
              const SizedBox(height: 3),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: percolateSoft(context).copyWith(fontSize: 12),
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

/// A whole page saying what happened, one main thing to do about it, and
/// sometimes another.
class PercolateFlow extends StatelessWidget {
  const PercolateFlow({
    required this.title,
    this.body,
    this.children = const [],
    this.action,
    this.onAction,
    this.other,
    this.onOther,
    this.actionLast = false,
    this.last,
    this.busy = false,
    super.key,
  });

  /// The main button's press is being worked on.
  final bool busy;

  /// Under everything else.
  final Widget? last;

  final String title;
  final String? body;

  /// Between the words and the buttons, such as fields.
  final List<Widget> children;
  final String? action;
  final VoidCallback? onAction;
  final String? other;
  final VoidCallback? onOther;

  /// Puts the buttons at the bottom of the page instead of under the words.
  final bool actionLast;

  @override
  Widget build(BuildContext context) => percolateOnPaper(
    context,
    LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: MediaQuery.paddingOf(context),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (box.maxHeight - MediaQuery.paddingOf(context).vertical)
                .clamp(0, double.infinity),
          ),
          child: IntrinsicHeight(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Spacer(),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall!
                            .copyWith(
                              fontSize: 22,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      if (body case final words? when words.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          words,
                          textAlign: TextAlign.center,
                          style: percolateSoft(context).copyWith(fontSize: 15),
                        ),
                      ],
                      const SizedBox(height: 16),
                      ...children,
                      if (actionLast) const Spacer(),
                      if (action != null)
                        PercolateMainButton(
                          label: action!,
                          onPressed: onAction,
                          busy: busy,
                        ),
                      if (other != null) ...[
                        const SizedBox(height: 8),
                        TextButton(onPressed: onOther, child: Text(other!)),
                      ],
                      ?last,
                      if (!actionLast) const Spacer(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Grey shapes where the content will be, breathing slowly.
class PercolateSkeleton extends StatefulWidget {
  const PercolateSkeleton({this.shelves = false, super.key});

  /// Shaped like Home rather than a plain list.
  final bool shelves;

  @override
  State<PercolateSkeleton> createState() => _PercolateSkeletonState();
}

class _PercolateSkeletonState extends State<PercolateSkeleton>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
    lowerBound: 0.45,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = percolateBookcase(context)
        ? const Color(0x1FFDF0D8)
        : Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget block(double height, {double? width, double radius = 12}) =>
        Container(
          height: height,
          width: width,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(radius),
          ),
        );
    Widget line(double width) => Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 28, 0, 12),
        child: block(18, width: width),
      ),
    );
    return Semantics(
      label: context.l10n.percolateLoading,
      child: FadeTransition(
        opacity: _pulse,
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding:
              MediaQuery.paddingOf(context) +
              const EdgeInsets.fromLTRB(16, 12, 16, 0),
          children: widget.shelves
              ? [
                  block(220, radius: 28),
                  line(160),
                  Row(
                    spacing: 12,
                    children: [
                      for (var i = 0; i < 3; i++) Expanded(child: block(112)),
                    ],
                  ),
                  line(125),
                  block(64),
                  const SizedBox(height: 10),
                  block(64),
                ]
              : [
                  for (var i = 0; i < 6; i++) ...[
                    block(56),
                    const SizedBox(height: 10),
                  ],
                ],
        ),
      ),
    );
  }
}
