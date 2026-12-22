import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_book.dart';
import 'percolate_privacy.dart';
import 'percolate_widgets.dart';

/// The children I look after.
class PercolateGuardianScreen extends StatelessWidget {
  const PercolateGuardianScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // the server lets only a session with a second factor change limits
    final strong = assuranceLevel(api.session!.accessToken) == 'aal2';
    return PercolatePage<List<PercolateChild>>(
      title: l10n.percolateGuardian,
      load: api.children,
      builder: (context, children, act) => ListView(
        children: [
          if (children.isEmpty)
            ListTile(title: Text(l10n.percolateNoChildren))
          else if (!strong)
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: Text(l10n.percolateGuardianNeedsFactor),
            ),
          for (final c in children)
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(c.name),
              onTap: !strong
                  ? null
                  : () async {
                      await percolateOpen(
                        context,
                        PercolateChildScreen(api: api, id: c.id, name: c.name),
                      );
                      await act(() async {});
                    },
            ),
        ],
      ),
    );
  }
}

typedef _Child = (
  PercolateChild?,
  Map<String, String>,
  List<PercolateFriend>,
  List<PercolateCircle>,
  List<PercolateBook>,
);

/// One child's limits and what's been approved.
class PercolateChildScreen extends StatelessWidget {
  const PercolateChildScreen({
    required this.api,
    required this.id,
    required this.name,
    super.key,
  });

  final PercolateApi api;
  final String id;
  final String name;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<_Child>(
      title: name,
      load: () async => (
        (await api.children()).where((c) => c.id == id).firstOrNull,
        await api.warningNames(),
        await api.friends(),
        await api.circles(),
        await api.books(),
      ),
      builder: (context, data, act) {
        final (child, warnings, friends, circles, books) = data;
        if (child == null) {
          return ListView(
            children: [ListTile(title: Text(l10n.percolateNoChildren))],
          );
        }
        final mine = circles.where((c) => c.joined);
        return ListView(
          children: [
            ListTile(
              title: Text(l10n.percolateOldestAge),
              subtitle: Text(
                child.maxAge == null
                    ? l10n.percolateNoAgeLimit
                    : l10n.percolateAge(child.maxAge!),
              ),
              onTap: () async {
                final age = await percolatePick<int>(context, [
                  (-1, l10n.percolateNoAgeLimit),
                  for (var a = 0; a <= 18; a++) (a, l10n.percolateAge(a)),
                ]);
                if (age != null) {
                  await act(
                    () => api.setLimits(id, {'max_age': age < 0 ? null : age}),
                  );
                }
              },
            ),
            ListTile(
              title: Text(l10n.percolateMostSpice),
              subtitle: Text(percolateSpice(l10n, child.maxSpice)),
              onTap: () async {
                final level = await percolatePick<int>(context, [
                  for (var i = 0; i <= 5; i++) (i, percolateSpice(l10n, i)),
                ], current: child.maxSpice);
                if (level != null) {
                  await act(() => api.setLimits(id, {'max_spice': level}));
                }
              },
            ),
            SwitchListTile(
              title: Text(l10n.percolateHideUnrated),
              value: child.hideUnrated,
              onChanged: (v) =>
                  act(() => api.setLimits(id, {'hide_unrated': v})),
            ),
            PercolateHeading(l10n.percolateBlockedContent),
            for (final MapEntry(:key, :value) in warnings.entries)
              CheckboxListTile(
                title: Text(value),
                value: child.blocked.contains(key),
                onChanged: (v) => act(
                  () => api.setLimits(id, {
                    'blocked_tags': [
                      for (final t in child.blocked)
                        if (t != key) t,
                      if (v == true) key,
                    ],
                  }),
                ),
              ),
            PercolateHeading(l10n.percolateTogether),
            SwitchListTile(
              title: Text(l10n.percolateSocialOpen),
              subtitle: Text(l10n.percolateSocialOpenBody),
              value: child.socialOpen,
              onChanged: (v) =>
                  act(() => api.setLimits(id, {'social_open': v})),
            ),
            if (!child.socialOpen) ...[
              for (final f in friends.where((f) => f.accepted && f.id != id))
                CheckboxListTile(
                  title: Text(f.name),
                  value: child.contacts.contains(f.id),
                  onChanged: (v) =>
                      act(() => api.approveContact(id, f.id, v ?? false)),
                ),
              for (final c in mine)
                CheckboxListTile(
                  title: Text(c.name),
                  value: child.circles.contains(c.id),
                  onChanged: (v) =>
                      act(() => api.approveCircle(id, c.id, v ?? false)),
                ),
            ],
            PercolateHeading(l10n.percolateApprovedBooks),
            for (final b in books)
              if (child.allowedBooks.contains(b.id))
                ListTile(
                  title: Text(b.title),
                  trailing: IconButton(
                    tooltip: l10n.percolateTakeOut,
                    icon: const Icon(Icons.close),
                    onPressed: () =>
                        act(() => api.approveBook(id, b.id, false)),
                  ),
                ),
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(l10n.percolateApproveBook),
              onTap: () async {
                final book = await percolatePick<String>(context, [
                  for (final b in books)
                    if (!child.allowedBooks.contains(b.id)) (b.id, b.title),
                ]);
                if (book != null) {
                  await act(() => api.approveBook(id, book, true));
                }
              },
            ),
            PercolateHeading(l10n.percolateDevice),
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(l10n.percolatePairCode),
              subtitle: Text(l10n.percolatePairCodeBody),
              onTap: () => act(() async {
                final code = await api.createPairing(id);
                if (!context.mounted) return;
                await showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text(l10n.percolatePairCode),
                    content: SelectableText(code),
                    actions: [
                      TextButton(
                        onPressed: () => percolateCopy(context, code),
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
          ],
        );
      },
    );
  }
}
