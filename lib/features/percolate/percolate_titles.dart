import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/patch_icons.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_icons.dart';
import 'percolate_look.dart';

/// The books by title: the copies of one story count as one, wherever I am in
/// it and whichever of them I use.
class PercolateTitles {
  PercolateTitles(
    List<PercolateBook> books, {
    Map<String, double> percents = const {},
    this.recent = const [],
  }) {
    for (final b in books) {
      (_copies[_story(b)] ??= []).add(b);
    }
    int place(PercolateBook b) => _places[b.id] ?? _places.length;
    for (final copies in _copies.values) {
      final latest = copies.reduce((a, b) => place(b) < place(a) ? b : a);
      final done = copies.any((b) => (percents[b.id] ?? 0) >= 100);
      final percent = done ? 100.0 : percents[latest.id] ?? 0;
      for (final b in copies) {
        if (percent > 0) this.percents[b.id] = percent;
      }
    }
  }

  /// The copies I used last, the latest first.
  final List<String> recent;
  late final _places = {for (final (i, id) in recent.indexed) id: i};
  final _copies = <String, List<PercolateBook>>{};

  /// How far I am in the title each copy is of: where I was last in any of
  /// them, and finished once one is.
  final percents = <String, double>{};

  static String _story(PercolateBook b) => b.workId ?? b.id;

  /// Every copy of the title [b] is of, itself among them.
  List<PercolateBook> copies(PercolateBook b) => _copies[_story(b)] ?? [b];

  Set<PercolateFormat> formats(PercolateBook b) => {
    for (final c in copies(b)) ...c.formats,
  };

  /// [ids], with the other copies of the same titles.
  Set<String> withCopies(Iterable<String> ids) {
    final wanted = ids.toSet();
    return {
      ...wanted,
      for (final copies in _copies.values)
        if (copies.any((b) => wanted.contains(b.id)))
          for (final b in copies) b.id,
    };
  }

  /// Whether another copy of the same kind was chosen over [b].
  bool _passedOver(PercolateBook b) {
    final mine = b.preferredAt ?? DateTime(0);
    return copies(b).any(
      (c) =>
          (c.preferredAt?.isAfter(mine) ?? false) &&
          setEquals(c.formats, b.formats),
    );
  }

  /// Each title in [books] once, where its first copy stood: the copy used
  /// last, or else the one with most to offer. A main copy stands in for the
  /// others of its kind.
  List<PercolateBook> once(Iterable<PercolateBook> books) {
    int rank(PercolateBook b) =>
        (_passedOver(b) ? _places.length + 100 : 0) +
        (_places[b.id] ?? _places.length + (b.formats.firstOrNull?.index ?? 9));

    final out = <String, PercolateBook>{};
    for (final b in books) {
      final story = _story(b), have = out[story];
      if (have == null || rank(b) < rank(have)) out[story] = b;
    }
    return out.values.toList();
  }
}

/// The formats found among [books], in their usual order.
Set<PercolateFormat> percolateFormatsIn(Iterable<PercolateBook> books) {
  final found = {for (final b in books) ...b.formats};
  return {
    for (final f in PercolateFormat.values)
      if (found.contains(f)) f,
  };
}

/// Whether [b] is in one of the formats [wanted]; none wanted lets all through.
bool percolateInFormat(PercolateBook b, Set<PercolateFormat> wanted) =>
    wanted.isEmpty || b.formats.any(wanted.contains);

/// What one copy is, such as "Audiobook".
String percolateFormatName(AppLocalizations l10n, PercolateFormat format) =>
    switch (format) {
      PercolateFormat.audio => l10n.percolateAudiobook,
      PercolateFormat.ebook => l10n.percolateEbook,
      PercolateFormat.comic => l10n.percolateComic,
      PercolateFormat.paper => l10n.percolatePaperBook,
    };

/// A format as a small picture.
class PercolateFormatIcon extends StatelessWidget {
  const PercolateFormatIcon(this.format, {this.size, this.color, super.key});

  final PercolateFormat format;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) => switch (format) {
    PercolateFormat.audio => PatchIcon(
      PatchIcons.headphones,
      size: size,
      color: color,
    ),
    PercolateFormat.ebook => PatchIcon(
      PercolateIcons.screen,
      size: size,
      color: color,
    ),
    PercolateFormat.comic => PatchIcon(
      PercolateIcons.panels,
      size: size,
      color: color,
    ),
    PercolateFormat.paper => Icon(Icons.menu_book, size: size, color: color),
  };
}

/// The formats a title comes in, side by side.
class PercolateFormatMarks extends StatelessWidget {
  const PercolateFormatMarks(
    this.formats, {
    this.size = 16,
    this.color,
    super.key,
  });

  final Set<PercolateFormat> formats;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: [
      for (final f in formats) percolateFormatName(context.l10n, f),
    ].join(', '),
    child: ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          for (final f in formats)
            PercolateFormatIcon(
              f,
              size: size,
              color: color ?? percolateSoft(context).color,
            ),
        ],
      ),
    ),
  );
}

/// Narrows what is shown to some formats, or with none picked shows them all.
/// There is nothing to pick between, and nothing shown, when all is of one.
class PercolateFormatChips extends StatelessWidget {
  const PercolateFormatChips({
    required this.found,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final Set<PercolateFormat> found;
  final Set<PercolateFormat> selected;
  final ValueChanged<Set<PercolateFormat>> onChanged;

  @override
  Widget build(BuildContext context) {
    if (found.length < 2) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final f in found)
          PercolateChip(
            label: switch (f) {
              PercolateFormat.audio => l10n.percolateAudio,
              PercolateFormat.ebook => l10n.percolateEbooks,
              PercolateFormat.comic => l10n.percolateComics,
              PercolateFormat.paper => l10n.percolatePaper,
            },
            selected: selected.contains(f),
            onSelected: (on) =>
                onChanged(on ? {...selected, f} : ({...selected}..remove(f))),
          ),
      ],
    );
  }
}
