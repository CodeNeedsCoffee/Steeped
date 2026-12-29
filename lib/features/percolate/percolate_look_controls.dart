import 'package:flutter/material.dart';

import '../../core/patch_icons.dart';
import '../../core/theme/bookcase.dart';
import '../../l10n/l10n.dart';
import 'percolate_look.dart';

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
        border: Border(bottom: BorderSide(color: percolateLine(context))),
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
      side: BorderSide(
        color: selected ? scheme.primary : percolateLine(context),
      ),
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
    final bookcase = percolateBookcase(context) || percolatePaper(context);
    final scheme = Theme.of(context).colorScheme;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: percolateLine(context)),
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
    this.top,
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

  /// Above the fields, such as other ways in.
  final Widget? top;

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
        // the width is narrowed first, so the height is measured at the width
        // the words will really wrap at
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 440,
              minHeight:
                  (box.maxHeight - MediaQuery.paddingOf(context).vertical)
                      .clamp(0, double.infinity),
            ),
            child: IntrinsicHeight(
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
                    ?top,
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
  );
}

/// Grey shapes where the content will be, breathing slowly.
class PercolateSkeleton extends StatefulWidget {
  const PercolateSkeleton({
    this.shelves = false,
    this.section = false,
    super.key,
  });

  /// Shaped like Home rather than a plain list.
  final bool shelves;

  /// Shaped like a book page's tabs, to sit inside a page that scrolls.
  final bool section;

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
    Widget words(double? width) => Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: block(14, width: width, radius: 7),
      ),
    );
    return Semantics(
      label: context.l10n.percolateLoading,
      child: FadeTransition(
        opacity: _pulse,
        child: widget.section
            ? Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      spacing: 12,
                      children: [
                        for (var i = 0; i < 3; i++) Expanded(child: block(32)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    words(null),
                    words(null),
                    words(null),
                    words(220),
                  ],
                ),
              )
            : ListView(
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
                            for (var i = 0; i < 3; i++)
                              Expanded(child: block(112)),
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
