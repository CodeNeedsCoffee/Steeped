import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_push.dart';
import 'percolate_widgets.dart';

/// The first word of each event the server sends, and what to call it.
List<(String, String)> _alertKinds(AppLocalizations l10n, bool admin) => [
  ('friend', l10n.percolateAlertFriends),
  ('circle', l10n.percolateAlertCircles),
  ('jam', l10n.percolateAlertJams),
  ('tandem', l10n.percolateAlertTandem),
  ('checkpoint', l10n.percolateAlertCheckpoints),
  ('wish', l10n.percolateAlertWishes),
  ('release', l10n.percolateAlertReleases),
  ('rating', l10n.percolateAlertRatings),
  if (admin) ('server', l10n.percolateAlertServer),
];

/// Asked once after signing in: what to be told about. Everything starts off.
class PercolateAlertsWelcome extends StatefulWidget {
  const PercolateAlertsWelcome({
    required this.api,
    required this.push,
    required this.admin,
    super.key,
  });

  final PercolateApi api;
  final PercolatePush push;
  final bool admin;

  @override
  State<PercolateAlertsWelcome> createState() => _PercolateAlertsWelcomeState();
}

class _PercolateAlertsWelcomeState extends State<PercolateAlertsWelcome> {
  final _chosen = <String>{};
  bool _busy = false;

  Future<void> _done() async {
    if (_chosen.isEmpty) return Navigator.pop(context);
    setState(() => _busy = true);
    final blocked = context.l10n.percolateAlertsBlocked;
    await percolateTry(context, () async {
      if (!await percolateRegisterPush(widget.api, widget.push)) {
        throw PercolateException(blocked);
      }
      await widget.api.setNotifyChoices(_chosen);
    });
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolateSheet(
      title: l10n.percolateAlertsAsk,
      body: l10n.percolateAlertsAskBody,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (kind, label) in _alertKinds(l10n, widget.admin))
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(label),
              value: _chosen.contains(kind),
              onChanged: _busy
                  ? null
                  : (on) => setState(
                      () => on ? _chosen.add(kind) : _chosen.remove(kind),
                    ),
            ),
          const SizedBox(height: 8),
          PercolateMainButton(
            label: _chosen.isEmpty
                ? l10n.percolateAlertsSkip
                : l10n.percolateAlertsOn,
            onPressed: _busy ? null : _done,
          ),
        ],
      ),
    );
  }
}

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
        final kinds = _alertKinds(l10n, data.admin);
        Future<void> choose(String kind, bool on) => act(() async {
          if (on && !await percolateRegisterPush(api, push)) {
            if (context.mounted) {
              percolateSay(context, l10n.percolateAlertsBlocked);
            }
            return;
          }
          await api.setNotifyChoices(
            on ? {...data.chosen, kind} : data.chosen.difference({kind}),
          );
        });

        return [
          if (!data.available) PercolateNote(l10n.percolateAlertsUnavailable),
          PercolateRows(
            children: [
              for (final (kind, label) in kinds)
                SwitchListTile(
                  title: Text(label),
                  value: data.chosen.contains(kind),
                  onChanged: data.available ? (v) => choose(kind, v) : null,
                ),
            ],
          ),
        ];
      },
    );
  }
}
