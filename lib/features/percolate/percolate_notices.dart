import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_desk.dart';
import 'percolate_releases.dart';
import 'percolate_social.dart';
import 'percolate_widgets.dart';

/// What a notice says, or null for one this version doesn't know.
String? percolateNoticeText(AppLocalizations l10n, PercolateNotice notice) {
  String data(String key) => notice.data[key]?.toString() ?? '';
  return switch (notice.event) {
    'friend.request' => l10n.percolateNoticeFriendRequest(data('name')),
    'friend.accepted' => l10n.percolateNoticeFriendAccepted(data('name')),
    'jam.invite' => l10n.percolateInvitedYou(data('name')),
    'circle.invite' => l10n.percolateCircleAsk(data('name'), data('circle')),
    'circle.joined' => l10n.percolateNoticeJoined(data('name'), data('circle')),
    'circle.share' => l10n.percolateNoticeShare(data('title'), data('circle')),
    'tandem.invite' => l10n.percolateNoticeTandem(data('name'), data('title')),
    'checkpoint.added' => l10n.percolateNoticeCheckpoint(
      data('circle'),
      data('label'),
    ),
    'release.announced' => l10n.percolateNoticeAnnounced(data('title')),
    'release.out' => l10n.percolateNoticeOut(data('title')),
    'wish.filled' => l10n.percolateNoticeWish(data('title')),
    'server.down' => l10n.percolateNoticeServerDown,
    'job.failed' => l10n.percolateNoticeJobFailed(data('kind')),
    'admin.test' => l10n.percolateNoticeTest,
    _ => null,
  };
}

/// Goes to what a notice is about; null when there is nowhere to go.
Future<void> Function()? percolateNoticeOpens(
  BuildContext context,
  PercolateApi api,
  String event,
  Map<String, dynamic> data,
) {
  void show(int tab, {bool friends = false}) =>
      percolateDesk(context)?.show?.call(tab, friends: friends);
  switch (event) {
    case 'friend.request' || 'friend.accepted' || 'tandem.invite':
      return () async => show(2, friends: true);
    case 'jam.invite' || 'circle.invite' || 'circle.joined':
      return () async => show(2);
    case 'checkpoint.added' || 'circle.share':
      return () => percolateTry(context, () async {
        // it says which circle only by name
        final circle = (await api.circles())
            .where((c) => c.joined && c.name == data['circle'])
            .firstOrNull;
        if (!context.mounted) return;
        if (circle == null) return show(2);
        await percolateOpen(
          context,
          PercolateCircleScreen(
            api: api,
            circle: circle,
            books: percolateDesk(context)?.books.value ?? const [],
          ),
        );
      });
    case 'release.announced' || 'release.out':
      return () => percolateOpen(context, PercolateReleasesScreen(api: api));
    case 'wish.filled':
      final open = percolateOpensBook(context, api, id: '${data['book_id']}');
      // one that came a moment ago may not be in the library here yet
      return () async => open == null ? show(0) : open();
    default:
      return null;
  }
}

/// Notices, newest first. Opening the list marks them read.
class PercolateNoticesScreen extends StatelessWidget {
  const PercolateNoticesScreen({required this.api, super.key});

  final PercolateApi api;

  Future<List<PercolateNotice>> _load() async {
    final notices = await api.notices();
    try {
      await api.markNoticesRead();
    } on PercolateException {
      // still new the next time
    }
    return notices;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<List<PercolateNotice>>(
      title: l10n.percolateNotices,
      load: _load,
      builder: (context, notices, act) {
        final known = [
          for (final n in notices)
            if (percolateNoticeText(l10n, n) case final text?) (n, text),
        ];
        if (known.isEmpty) return [PercolateNote(l10n.percolateNoNotices)];
        return [
          PercolateRows(
            children: [
              for (final (n, text) in known)
                PercolateRow(
                  title: text,
                  bold: !n.read,
                  onTap: percolateNoticeOpens(context, api, n.event, n.data),
                  subtitle: MaterialLocalizations.of(
                    context,
                  ).formatMediumDate(n.at),
                  trailing: n.read
                      ? null
                      : Builder(
                          builder: (context) => Icon(
                            Icons.circle,
                            size: 10,
                            color: Theme.of(context).colorScheme.primary,
                            semanticLabel: l10n.percolateUnread,
                          ),
                        ),
                ),
            ],
          ),
        ];
      },
    );
  }
}
