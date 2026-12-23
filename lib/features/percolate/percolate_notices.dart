import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_widgets.dart';

/// What a notice says, or null for one this version doesn't know.
String? percolateNoticeText(AppLocalizations l10n, PercolateNotice notice) {
  String data(String key) => notice.data[key]?.toString() ?? '';
  return switch (notice.event) {
    'friend.request' => l10n.percolateNoticeFriendRequest(data('name')),
    'friend.accepted' => l10n.percolateNoticeFriendAccepted(data('name')),
    'jam.invite' => l10n.percolateInvitedYou(data('name')),
    'tandem.invite' => l10n.percolateNoticeTandem(data('name'), data('title')),
    'checkpoint.added' => l10n.percolateNoticeCheckpoint(
      data('circle'),
      data('label'),
    ),
    'release.announced' => l10n.percolateNoticeAnnounced(data('title')),
    'release.out' => l10n.percolateNoticeOut(data('title')),
    'server.down' => l10n.percolateNoticeServerDown,
    'job.failed' => l10n.percolateNoticeJobFailed(data('kind')),
    'admin.test' => l10n.percolateNoticeTest,
    _ => null,
  };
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
