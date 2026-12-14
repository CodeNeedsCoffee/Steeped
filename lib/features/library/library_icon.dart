import 'package:flutter/material.dart';

import '../../core/patch_icons.dart';

/// The icon an Audiobookshelf admin gave a library (the server's
/// `libraryIcons` list). The web UI draws them from its own icon font, so
/// each maps to the nearest Material icon; unknown names fall back to the
/// `database` look.
///
/// Most are [PatchIcon]s: they are new since 1.0.1, whose icon font lacks
/// them (see lib/core/patch_icons.dart).
Widget libraryIcon(String name) => switch (name) {
  'audiobookshelf' => const PatchIcon(PatchIcons.autoStories),
  'books-1' || 'books-2' => const Icon(Icons.library_books),
  'book-1' => const PatchIcon(PatchIcons.book),
  'microphone-1' || 'microphone-3' => const PatchIcon(PatchIcons.mic),
  'radio' => const PatchIcon(PatchIcons.radio),
  'podcast' => const Icon(Icons.podcasts),
  'rss' => const Icon(Icons.rss_feed),
  'headphones' => const PatchIcon(PatchIcons.headphones),
  'music' => const Icon(Icons.music_note),
  'file-picture' => const PatchIcon(PatchIcons.image),
  'rocket' => const PatchIcon(PatchIcons.rocketLaunch),
  'power' => const PatchIcon(PatchIcons.powerSettingsNew),
  'star' => const PatchIcon(PatchIcons.star),
  'heart' => const PatchIcon(PatchIcons.favorite),
  _ => const PatchIcon(PatchIcons.storage),
};
