import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_push.dart';
import 'percolate_widgets.dart';

/// Which notifications this account wants sent to its phones.
class PercolateAlertsScreen extends StatelessWidget {
  const PercolateAlertsScreen({
    required this.api,
    required this.push,
    super.key,
  });

  final PercolateApi api;
  final PercolatePush push;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<({Set<String> chosen, bool admin, bool available})>(
      title: l10n.percolateAlerts,
      load: () async => (
        chosen: await api.notifyChoices(),
        admin: await api.isAdmin(),
        available: await push.available(),
      ),
      builder: (context, data, act) {
        // the first word of each event the server sends
        final kinds = [
          ('friend', l10n.percolateAlertFriends),
          ('jam', l10n.percolateAlertJams),
          ('tandem', l10n.percolateAlertTandem),
          ('checkpoint', l10n.percolateAlertCheckpoints),
          ('release', l10n.percolateAlertReleases),
          ('rating', l10n.percolateAlertRatings),
          if (data.admin) ('server', l10n.percolateAlertServer),
        ];
        Future<void> choose(String kind, bool on) => act(() async {
          if (on && !await percolateRegisterPush(api, push)) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(l10n.percolateAlertsBlocked)),
              );
            }
            return;
          }
          await api.setNotifyChoices(
            on ? {...data.chosen, kind} : data.chosen.difference({kind}),
          );
        });

        return ListView(
          children: [
            if (!data.available)
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(l10n.percolateAlertsUnavailable),
              ),
            for (final (kind, label) in kinds)
              SwitchListTile(
                title: Text(label),
                value: data.chosen.contains(kind),
                onChanged: data.available ? (v) => choose(kind, v) : null,
              ),
          ],
        );
      },
    );
  }
}
