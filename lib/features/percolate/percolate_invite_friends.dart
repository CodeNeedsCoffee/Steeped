import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_widgets.dart';

/// Picks which friends to ask into a circle I own. A code is still here for
/// someone who isn't a friend yet.
class PercolateInviteFriendsScreen extends StatefulWidget {
  const PercolateInviteFriendsScreen({
    required this.api,
    required this.circle,
    super.key,
  });

  final PercolateApi api;
  final String circle;

  @override
  State<PercolateInviteFriendsScreen> createState() =>
      _PercolateInviteFriendsScreenState();
}

class _PercolateInviteFriendsScreenState
    extends State<PercolateInviteFriendsScreen> {
  final _picked = <String>{};

  PercolateApi get api => widget.api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<List<PercolateCircleFriend>>(
      title: l10n.percolateInviteFriends,
      load: () => api.circleFriends(widget.circle),
      builder: (context, friends, act) => [
        if (friends.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(l10n.percolateNoFriendsToInvite),
          )
        else ...[
          for (final f in friends)
            CheckboxListTile(
              title: Text(f.name),
              subtitle: f.member
                  ? Text(l10n.percolateAlreadyIn)
                  : f.asked
                  ? Text(l10n.percolateAlreadyAsked)
                  : null,
              value: f.member || f.asked || _picked.contains(f.id),
              onChanged: f.member || f.asked
                  ? null
                  : (on) => setState(
                      () => on! ? _picked.add(f.id) : _picked.remove(f.id),
                    ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: PercolateMainButton(
              label: l10n.percolateSendInvites,
              onPressed: _picked.isEmpty
                  ? null
                  : () => act(() async {
                      final sent = await api.askToCircle(widget.circle, [
                        ..._picked,
                      ]);
                      _picked.clear();
                      if (context.mounted) {
                        percolateSay(context, l10n.percolateInvitesSent(sent));
                      }
                    }),
            ),
          ),
        ],
        ListTile(
          leading: const Icon(Icons.lock_outline),
          title: Text(l10n.percolateInviteCode),
          subtitle: Text(l10n.percolateInviteCodeBody),
          onTap: () => percolateTry(context, () async {
            final code = await api.circleInvite(widget.circle);
            if (!context.mounted) return;
            await percolateShow(context, l10n.percolateInviteAsk, code);
          }),
        ),
      ],
    );
  }
}
