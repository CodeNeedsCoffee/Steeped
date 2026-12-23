import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_privacy.dart';
import 'percolate_widgets.dart';

/// Invites I've made, and how many I have left.
class PercolateInvitesScreen extends StatelessWidget {
  const PercolateInvitesScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<(PercolatePermissions, List<PercolateInvite>)>(
      title: l10n.percolateInvites,
      load: () async => (await api.permissions(), await api.invites()),
      builder: (context, data, act) {
        final (may, invites) = data;
        final left = may.invites - invites.where((i) => i.counts).length;
        final dates = MaterialLocalizations.of(context);
        return ListView(
          children: [
            ListTile(
              title: Text(
                may.admin
                    ? l10n.percolateInviteAnyone
                    : left > 0
                    ? l10n.percolateInvitesLeft(left)
                    : l10n.percolateNoInvitesLeft,
              ),
              subtitle: Text(l10n.percolateInviteLasts),
            ),
            if (may.admin || left > 0)
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(l10n.percolateMakeInvite),
                onTap: () => act(() async {
                  final code = await api.createInvite();
                  final url = api.server!.url;
                  final page = (await api.features()).invitePage;
                  if (!context.mounted) return;
                  // the code goes after "#", which is never sent to a server
                  final message = page
                      ? l10n.percolateInviteLink('$url/invite#$code', url, code)
                      : l10n.percolateInviteMessage(url, code);
                  await showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: Text(l10n.percolateInviteReady),
                      content: SelectableText(message),
                      actions: [
                        TextButton(
                          onPressed: () => percolateCopy(context, message),
                          child: Text(l10n.percolateCopy),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(l10n.percolateDone),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            for (final i in invites)
              ListTile(
                title: Text(
                  i.used
                      ? l10n.percolateInviteUsed
                      : i.cancelled
                      ? l10n.percolateInviteCancelled
                      : i.open
                      ? l10n.percolateInviteOpen(
                          dates.formatMediumDate(i.expiresAt),
                        )
                      : l10n.percolateInviteExpired,
                ),
                trailing: i.open
                    ? TextButton(
                        onPressed: () => act(() => api.cancelInvite(i.id)),
                        child: Text(l10n.cancel),
                      )
                    : null,
              ),
          ],
        );
      },
    );
  }
}
