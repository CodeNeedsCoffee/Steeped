import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/l10n.dart';
import 'data/server_profile_repository.dart';
import 'masked_server_address.dart';
import 'state/profile_switcher.dart';
import 'state/session_controller.dart';

/// Every saved server and account, of either kind, with switch and remove, and
/// the way to add another. Shown from both sides of the app.
class AccountsList extends ConsumerWidget {
  const AccountsList({this.canAdd = true, super.key});

  /// Whether another may be added from here, or that is elsewhere.
  final bool canAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(serverProfilesProvider).valueOrNull ?? const [];
    final activeId = ref.watch(activeProfileIdProvider);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in profiles)
          ListTile(
            contentPadding: EdgeInsets.zero,
            selected: p.id == activeId,
            leading: Icon(
              p.id == activeId ? Icons.check_circle : Icons.person_outline,
              semanticLabel: p.id == activeId
                  ? context.l10n.accountInUse
                  : null,
            ),
            title: Text(accountName(p)),
            subtitle: Wrap(
              spacing: 6,
              children: [
                Text(accountType(p), style: theme.textTheme.bodySmall),
                MaskedServerAddress(
                  hostOfServerUrl(p.serverUrl),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            onTap: p.id == activeId
                ? null
                : () => confirmAndSwitchProfile(context, ref, p),
            trailing: PopupMenuButton<String>(
              tooltip: context.l10n.more,
              onSelected: (v) {
                if (v == 'switch') confirmAndSwitchProfile(context, ref, p);
                if (v == 'remove') confirmAndRemoveProfile(context, ref, p);
              },
              itemBuilder: (ctx) => [
                if (p.id != activeId)
                  PopupMenuItem(
                    value: 'switch',
                    child: Text(ctx.l10n.switchAction),
                  ),
                PopupMenuItem(value: 'remove', child: Text(ctx.l10n.remove)),
              ],
            ),
          ),
        if (canAdd)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.add),
            title: Text(context.l10n.addServerOrAccount),
            onTap: () => context.push('/add-server'),
          ),
      ],
    );
  }
}
