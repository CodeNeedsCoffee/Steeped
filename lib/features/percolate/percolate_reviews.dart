import 'package:flutter/material.dart';

import '../../core/patch_icons.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_icons.dart';
import 'percolate_moderation.dart';
import 'percolate_widgets.dart';

/// Everyone's reviews of a story, and writing your own.
class PercolateReviews extends StatelessWidget {
  const PercolateReviews({
    required this.api,
    required this.work,
    required this.reviews,
    required this.act,
    super.key,
  });

  final PercolateApi api;
  final String work;
  final List<PercolateReview> reviews;

  /// Runs a change and then loads again.
  final Future<void> Function(Future<void> Function()) act;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final mine = reviews.where((r) => r.mine).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        PercolateSideButton(
          label: mine == null
              ? l10n.percolateWriteReview
              : l10n.percolateChangeReview,
          onPressed: () async {
            var saved = false;
            await percolateTry(context, () async {
              saved = await percolateWriteReview(context, api, work, mine);
            });
            if (saved) await act(() async {});
          },
        ),
        const SizedBox(height: 8),
        if (reviews.isEmpty)
          Text(l10n.percolateNoReviews, style: percolateSoft(context)),
        for (final r in reviews)
          _ReviewTile(
            r,
            menu: r.mine
                ? IconButton(
                    tooltip: l10n.percolateDeleteReview,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (await percolateConfirm(
                        context,
                        title: l10n.percolateDeleteReview,
                        body: l10n.percolateDeleteReviewBody,
                        action: l10n.percolateDelete,
                      )) {
                        await act(() => api.deleteReview(work));
                      }
                    },
                  )
                : PercolateModerationMenu(
                    api: api,
                    kind: 'review',
                    subject: r.id,
                    authorId: r.authorId,
                    author: r.author,
                    onBlocked: () => act(() async {}),
                  ),
          ),
      ],
    );
  }
}

class _ReviewTile extends StatefulWidget {
  const _ReviewTile(this.review, {this.menu});
  final PercolateReview review;
  final Widget? menu;

  @override
  State<_ReviewTile> createState() => _ReviewTileState();
}

class _ReviewTileState extends State<_ReviewTile> {
  var _shown = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.review;
    final hidden = r.spoiler && !r.mine && !_shown;
    final l10n = context.l10n;
    final stars = percolateStars(r.rating);
    return PercolateQuote(
      trailing: widget.menu,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: r.mine ? l10n.percolateYou : r.author,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const TextSpan(text: '  '),
              TextSpan(
                text: '★ $stars',
                semanticsLabel: l10n.percolateRating(stars),
              ),
            ],
          ),
        ),
        if (hidden)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: PercolateSideButton(
                label: l10n.percolateRevealSpoiler,
                onPressed: () => setState(() => _shown = true),
              ),
            ),
          )
        else if (r.body.isNotEmpty)
          Text(r.body),
      ],
    );
  }
}

/// 4 or 4.5.
String percolateStars(double rating) =>
    rating.toStringAsFixed(rating % 1 == 0 ? 0 : 1);

/// Asks for a review and saves it. Returns whether there was one.
Future<bool> percolateWriteReview(
  BuildContext context,
  PercolateApi api,
  String work,
  PercolateReview? mine,
) async {
  // a new one starts shown to whoever privacy settings say
  final friends = mine == null
      ? (await api.sharingChoices()).reviews == 'friends'
      : mine.scope == 'friends';
  if (!context.mounted) return false;
  final made = await percolateSheet<(double, String, bool, bool)>(
    context,
    (_) => _WriteReview(mine, friends: friends),
  );
  if (made == null) return false;
  await api.saveReview(
    work,
    rating: made.$1,
    body: made.$2,
    spoiler: made.$3,
    scope: made.$4 ? 'friends' : 'public',
  );
  return true;
}

class _WriteReview extends StatefulWidget {
  const _WriteReview(this.current, {required this.friends});
  final PercolateReview? current;
  final bool friends;

  @override
  State<_WriteReview> createState() => _WriteReviewState();
}

class _WriteReviewState extends State<_WriteReview> {
  /// None until one is chosen.
  late double? _rating = widget.current?.rating;
  late var _spoiler = widget.current?.spoiler ?? false;
  late var _friends = widget.friends;
  late final _body = TextEditingController(text: widget.current?.body);

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rating = _rating;
    final stars = rating == null
        ? l10n.percolateNoStars
        : l10n.percolateRating(percolateStars(rating));
    return PercolateSheet(
      title: widget.current == null
          ? l10n.percolateWriteReview
          : l10n.percolateChangeReview,
      body: stars,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: l10n.percolateStarsLabel,
            slider: true,
            value: stars,
            increasedValue: stars,
            decreasedValue: stars,
            onIncrease: () =>
                setState(() => _rating = ((rating ?? 0) + 0.5).clamp(0.5, 5)),
            onDecrease: () =>
                setState(() => _rating = ((rating ?? 1) - 0.5).clamp(0.5, 5)),
            excludeSemantics: true,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    iconSize: 36,
                    // tapped again, it takes half a star off
                    onPressed: () => setState(
                      () => _rating = rating == i ? i - 0.5 : i.toDouble(),
                    ),
                    icon: PatchIcon(
                      (rating ?? 0) >= i
                          ? PatchIcons.star
                          : (rating ?? 0) >= i - 0.5
                          ? PercolateIcons.starHalf
                          : PercolateIcons.starOpen,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            l10n.percolateHalfStars,
            textAlign: TextAlign.center,
            style: percolateSoft(context),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _body,
            maxLines: 6,
            minLines: 3,
            decoration: InputDecoration(labelText: l10n.percolateReviewText),
          ),
          SwitchListTile(
            title: Text(l10n.percolateSpoiler),
            value: _spoiler,
            onChanged: (v) => setState(() => _spoiler = v),
          ),
          SwitchListTile(
            title: Text(l10n.percolateFriendsOnly),
            value: _friends,
            onChanged: (v) => setState(() => _friends = v),
          ),
          const SizedBox(height: 12),
          PercolateMainButton(
            label: l10n.percolateSave,
            onPressed: rating == null
                ? null
                : () => Navigator.pop(context, (
                    rating,
                    _body.text.trim(),
                    _spoiler,
                    _friends,
                  )),
          ),
        ],
      ),
    );
  }
}
