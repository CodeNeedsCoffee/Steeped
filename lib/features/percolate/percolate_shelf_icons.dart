import 'package:flutter/material.dart';

import '../../core/patch_icons.dart';
import '../../l10n/l10n.dart';
import 'percolate_widgets.dart';

/// The icons a shelf can have, by the name the server keeps.
const _icons = <String, Widget>{
  'bookmark': Icon(Icons.bookmark_outline),
  'favorite': PatchIcon(PatchIcons.favorite),
  'star': PatchIcon(PatchIcons.star),
  'fire': PatchIcon(PatchIcons.localFireDepartment),
  'rocket': PatchIcon(PatchIcons.rocketLaunch),
  'moon': Icon(Icons.bedtime),
  'book': Icon(Icons.menu_book),
  'stories': PatchIcon(PatchIcons.autoStories),
  'headphones': PatchIcon(PatchIcons.headphones),
  'music': Icon(Icons.music_note),
  'mic': PatchIcon(PatchIcons.mic),
  'radio': PatchIcon(PatchIcons.radio),
};

/// A shelf's icon; the plain shelf for none, or one a newer app chose.
Widget percolateShelfIcon(String? name) =>
    _icons[name] ?? const Icon(Icons.collections_bookmark_outlined);

/// The name of the icon picked, or null when the sheet is closed.
Future<String?> percolatePickShelfIcon(
  BuildContext context, {
  String? current,
}) => percolateSheet<String>(
  context,
  (context) => PercolateSheet(
    title: context.l10n.percolateShelfIcon,
    child: Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final MapEntry(key: name, value: icon) in _icons.entries)
          IconButton(
            tooltip: context.l10n.percolateShelfIconName(name),
            isSelected: name == current,
            style: IconButton.styleFrom(
              minimumSize: const Size.square(56),
              backgroundColor: name == current
                  ? Theme.of(context).colorScheme.secondaryContainer
                  : null,
            ),
            icon: icon,
            onPressed: () => Navigator.pop(context, name),
          ),
      ],
    ),
  ),
);
