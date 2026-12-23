import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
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
            final made = await showDialog<(double, String, bool, bool)>(
              context: context,
              builder: (_) => _WriteReview(mine),
            );
            if (made == null) return;
            await act(
              () => api.saveReview(
                work,
                rating: made.$1,
                body: made.$2,
                spoiler: made.$3,
                scope: made.$4 ? 'friends' : 'public',
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        if (reviews.isEmpty)
          Text(l10n.percolateNoReviews, style: percolateSoft(context)),
        for (final r in reviews)
          _ReviewTile(
            r,
            menu: r.mine
                ? null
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

class _WriteReview extends StatefulWidget {
  const _WriteReview(this.current);
  final PercolateReview? current;

  @override
  State<_WriteReview> createState() => _WriteReviewState();
}

class _WriteReviewState extends State<_WriteReview> {
  late var _rating = widget.current?.rating ?? 4.0;
  late var _spoiler = widget.current?.spoiler ?? false;
  late var _friends = widget.current?.scope == 'friends';
  late final _body = TextEditingController(text: widget.current?.body);

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.percolateRating(percolateStars(_rating))),
            Slider(
              value: _rating,
              min: 0.5,
              max: 5,
              divisions: 9,
              onChanged: (v) => setState(() => _rating = v),
            ),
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
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, (
            _rating,
            _body.text.trim(),
            _spoiler,
            _friends,
          )),
          child: Text(l10n.percolateSave),
        ),
      ],
    );
  }
}
