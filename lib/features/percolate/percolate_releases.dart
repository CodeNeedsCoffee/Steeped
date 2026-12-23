import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_desk.dart';
import 'percolate_social.dart';
import 'percolate_widgets.dart';

/// What a release format is called.
String percolateFormat(AppLocalizations l10n, String format) =>
    switch (format) {
      'audiobook' => l10n.percolateAudiobook,
      'ebook' => l10n.percolateEbook,
      'print' => l10n.percolatePrint,
      'comic' => l10n.percolateComic,
      _ => format,
    };

typedef _Releases = (
  List<PercolateFollow>,
  List<PercolateRelease>,
  List<(String, String, String, int)>,
);

/// New releases for what I follow, and what people most want.
class PercolateReleasesScreen extends StatelessWidget {
  const PercolateReleasesScreen({required this.api, super.key});

  final PercolateApi api;

  /// Opens the book if it is in the library, and offers to wish for it if not.
  VoidCallback _taps(
    BuildContext context,
    String title,
    String format, [
    String author = '',
  ]) =>
      percolateOpensBook(context, api, title: title, author: author) ??
      () => percolateMenu(context, title, [
        (
          context.l10n.percolateWantThis,
          () => percolateTry(
            context,
            () => percolateWishFor(
              context,
              api,
              title: title,
              author: author,
              format: format,
            ),
          ),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<_Releases>(
      title: l10n.percolateReleases,
      load: () async {
        final follows = await api.follows();
        return (follows, await api.releases(follows), await api.mostWanted());
      },
      builder: (context, data, act) {
        final (follows, releases, wanted) = data;
        final dates = MaterialLocalizations.of(context);
        return [
          PercolateHeading(l10n.percolateComingOut),
          if (releases.isEmpty)
            PercolateNote(l10n.percolateNoReleases)
          else
            PercolateRows(
              children: [
                for (final r in releases)
                  PercolateRow(
                    title: r.title,
                    onTap: _taps(context, r.title, r.format),
                    subtitle: [
                      r.date == null
                          ? l10n.percolateDateUnknown
                          : dates.formatMediumDate(r.date!),
                      percolateFormat(l10n, r.format),
                      ?r.publisher,
                    ].join(' · '),
                  ),
              ],
            ),
          PercolateHeading(l10n.percolateFollowing),
          if (follows.isEmpty)
            PercolateNote(l10n.percolateNotFollowing)
          else
            PercolateRows(
              children: [
                for (final f in follows)
                  PercolateRow(
                    title: f.name,
                    trailing: TextButton(
                      onPressed: () => act(() => api.unfollow(f.id)),
                      child: Text(l10n.percolateUnfollow),
                    ),
                  ),
              ],
            ),
          PercolateHeading(l10n.percolateMostWanted),
          if (wanted.isEmpty)
            PercolateNote(l10n.percolateNothingWanted)
          else
            PercolateRows(
              children: [
                for (final (title, author, format, people) in wanted)
                  PercolateRow(
                    title: title,
                    onTap: _taps(context, title, format, author),
                    subtitle: [
                      if (author.isNotEmpty) author,
                      percolateFormat(l10n, format),
                    ].join(' · '),
                    trailing: Text(l10n.percolatePeopleCount(people)),
                  ),
              ],
            ),
        ];
      },
    );
  }
}
