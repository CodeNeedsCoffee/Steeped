import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/core/patch_icons.dart';
import 'package:steeped/features/library/library_icon.dart';

Object shapeOf(Widget w) => switch (w) {
  Icon(:final icon) => icon!,
  PatchIcon(:final icon) => icon,
  _ => throw StateError('unexpected $w'),
};

void main() {
  test('every server icon name maps to its own icon', () {
    const names = [
      'database',
      'audiobookshelf',
      'books-1',
      'books-2',
      'book-1',
      'microphone-1',
      'microphone-3',
      'radio',
      'podcast',
      'rss',
      'headphones',
      'music',
      'file-picture',
      'rocket',
      'power',
      'star',
      'heart',
    ];
    for (final n in names) {
      expect(libraryIcon(n), isNotNull);
    }
    expect(shapeOf(libraryIcon('headphones')), PatchIcons.headphones);
    expect(shapeOf(libraryIcon('book-1')), PatchIcons.book);
    expect(shapeOf(libraryIcon('podcast')), Icons.podcasts);
    expect(shapeOf(libraryIcon('database')), PatchIcons.storage);
  });

  test('an unknown name falls back to the database icon', () {
    expect(shapeOf(libraryIcon('something-new')), PatchIcons.storage);
    expect(shapeOf(libraryIcon('')), PatchIcons.storage);
  });
}
