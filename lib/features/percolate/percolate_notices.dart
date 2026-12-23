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
class PercolateNoticesScreen extends StatefulWidget {
  const PercolateNoticesScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  State<PercolateNoticesScreen> createState() => _PercolateNoticesScreenState();
}

class _PercolateNoticesScreenState extends State<PercolateNoticesScreen> {
  List<PercolateNotice>? _notices;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final notices = await widget.api.notices();
      if (mounted) setState(() => _notices = notices);
      await widget.api.markNoticesRead();
    } on PercolateException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final notices = _notices;
    return Scaffold(
      appBar: PercolateBar(title: l10n.percolateNotices),
      body: SafeArea(
        child: ListView(
          children: [
            if (_error != null) ListTile(title: Text(_error!)),
            if (notices == null && _error == null)
              const Center(child: CircularProgressIndicator()),
            if (notices != null && notices.isEmpty)
              ListTile(title: Text(l10n.percolateNoNotices)),
            for (final n in notices ?? const <PercolateNotice>[])
              if (percolateNoticeText(l10n, n) case final text?)
                ListTile(
                  leading: Icon(n.read ? Icons.circle_outlined : Icons.circle),
                  title: Text(text),
                  subtitle: Text(
                    MaterialLocalizations.of(context).formatMediumDate(n.at),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
