import 'package:flutter/widgets.dart';

import '../../l10n/l10n.dart';
import '../ebook/data/reading_position.dart';
import '../ebook/reader_sharing.dart';
import 'percolate_api.dart';
import 'percolate_widgets.dart';

/// Highlights of one book, shared through the Percolate server.
class PercolateReaderSharing implements ReaderSharing {
  PercolateReaderSharing(this._api, this._book);

  final PercolateApi _api;
  final String _book;

  @override
  Future<({bool own, bool others})> shown() async {
    try {
      return await _api.highlightChoices();
    } on PercolateException {
      return (own: true, others: true);
    }
  }

  @override
  Future<void> show({bool? own, bool? others}) async {
    try {
      if (own != null) await _api.setPreference('show_own_highlights', own);
      if (others != null) {
        await _api.setPreference('show_others_highlights', others);
      }
    } on PercolateException {
      // offline: the choice lasts while the book is open
    }
  }

  @override
  Future<List<OthersHighlight>> others() async {
    try {
      return await _api.othersHighlights(_book);
    } on PercolateException {
      return const [];
    }
  }

  @override
  Future<void> offerToShare(
    BuildContext context,
    List<EbookHighlight> added,
  ) async {
    final List<PercolateCircle> circles;
    try {
      circles = await _api.circles();
      // nobody to share with: don't ask
      if (circles.isEmpty && !(await _api.friends()).any((f) => f.accepted)) {
        return;
      }
    } on PercolateException {
      return;
    }
    if (!context.mounted) return;
    final l10n = context.l10n;
    final choice = await percolatePick<(String, String?)>(context, [
      (('private', null), l10n.percolateScopeMe),
      (('friends', null), l10n.percolateScopeFriends),
      for (final c in circles) (('group', c.id), c.name),
      (('public', null), l10n.percolateScopeEveryone),
    ], title: l10n.percolateWhoCanSee);
    if (choice == null || choice.$1 == 'private' || !context.mounted) return;
    await percolateTry(context, () async {
      final rows = await _api.notes('highlights', 'id,locator,quote', _book);
      var shared = 0;
      for (final h in added) {
        for (final r in rows) {
          if (r['locator'] == 'p:${h.paragraph}' && r['quote'] == h.text) {
            await _api.shareNote(
              'highlights',
              r['id'] as String,
              scope: choice.$1,
              circle: choice.$2,
            );
            shared++;
          }
        }
      }
      if (shared == 0 && context.mounted) {
        percolateSay(context, context.l10n.percolateShareLater);
      }
    });
  }
}
