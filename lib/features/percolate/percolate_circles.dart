import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_widgets.dart';

/// Who is in a circle. Its owner can remove people and choose moderators.
class PercolateMembersScreen extends StatelessWidget {
  const PercolateMembersScreen({
    required this.api,
    required this.circle,
    super.key,
  });

  final PercolateApi api;
  final PercolateCircle circle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<List<(String, String, String)>>(
      title: l10n.percolateMembers,
      load: () => api.circleMembers(circle.id),
      builder: (context, members, act) => ListView(
        children: [
          for (final (id, name, role) in members)
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(name),
              subtitle: switch (role) {
                'owner' => Text(l10n.percolateOwner),
                'moderator' => Text(l10n.percolateModerator),
                _ => null,
              },
              trailing: !circle.owned || role == 'owner'
                  ? null
                  : PopupMenuButton<void>(
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          onTap: () => act(
                            () => api.setModerator(
                              circle.id,
                              id,
                              role != 'moderator',
                            ),
                          ),
                          child: Text(
                            role == 'moderator'
                                ? l10n.percolateMakeMember
                                : l10n.percolateMakeModerator,
                          ),
                        ),
                        PopupMenuItem(
                          onTap: () async {
                            if (await percolateConfirm(
                              context,
                              title: l10n.percolateRemoveMember(name),
                              body: l10n.percolateRemoveMemberBody,
                              action: l10n.percolateTakeOut,
                            )) {
                              await act(() => api.removeMember(circle.id, id));
                            }
                          },
                          child: Text(l10n.percolateTakeOut),
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

/// Open reports for a circle's moderator or an admin.
class PercolateReportsScreen extends StatelessWidget {
  const PercolateReportsScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<List<PercolateReport>>(
      title: l10n.percolateReports,
      load: api.reportsToHandle,
      builder: (context, reports, act) => ListView(
        children: [
          if (reports.isEmpty) ListTile(title: Text(l10n.percolateNoReports)),
          for (final r in reports)
            ListTile(
              isThreeLine: true,
              title: Text(r.content ?? l10n.percolateContentGone),
              subtitle: Text(
                [?r.author, l10n.percolateReportedBecause(r.reason)].join('\n'),
              ),
              trailing: PopupMenuButton<void>(
                itemBuilder: (_) => [
                  PopupMenuItem(
                    onTap: () => act(() => api.resolveReport(r.id)),
                    child: Text(l10n.percolateHandled),
                  ),
                  if (r.content != null)
                    PopupMenuItem(
                      onTap: () async {
                        if (await percolateConfirm(
                          context,
                          title: l10n.percolateRemoveContent,
                          body: l10n.percolateRemoveContentBody,
                          action: l10n.percolateTakeOut,
                        )) {
                          await act(() => api.removeReported(r.id));
                        }
                      },
                      child: Text(l10n.percolateRemoveContent),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// After joining a circle: offers to show the members my place in its book.
Future<void> percolateOfferProgress(
  BuildContext context,
  PercolateApi api,
  String circle,
) async {
  final book = await api.circleBook(circle);
  if (book == null) return;
  final mine = await api.myCopy(book.$1);
  if (mine == null || !context.mounted) return;
  final l10n = context.l10n;
  if (await percolateConfirm(
    context,
    title: l10n.percolateShareProgressCircle,
    body: l10n.percolateShareProgressCircleBody(book.$2),
    action: l10n.percolateShare,
  )) {
    await api.setProgressShare(mine, circle: circle, on: true);
  }
}
