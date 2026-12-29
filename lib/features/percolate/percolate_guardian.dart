import 'percolate_signin.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_book.dart';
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
      builder: (context, children, act) => [
        if (children.isEmpty)
          PercolateNote(l10n.percolateNoChildren)
        else if (!strong)
          PercolateNote(l10n.percolateGuardianNeedsFactor),
        if (children.isNotEmpty)
          PercolateRows(
            children: [
              for (final c in children)
                PercolateRow(
                  leading: PercolateAvatar(c.name),
                  title: c.name,
                  onTap: !strong
                      ? null
                      : () async {
                          await percolateOpen(
                            context,
                            PercolateChildScreen(
                              api: api,
                              id: c.id,
                              name: c.name,
                            ),
                          );
                          await act(() async {});
                        },
                ),
            ],
          ),
      ],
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
        if (child == null) return [PercolateNote(l10n.percolateNoChildren)];
        final mine = circles.where((c) => c.joined);
        return [
          PercolateRows(
            children: [
              ListTile(
                title: Text(l10n.percolateOldestAge),
                trailing: Text(
                  child.maxAge == null
                      ? l10n.percolateNoAgeLimit
                      : '${child.maxAge}',
                ),
                onTap: () async {
                  final age = await percolatePick<int>(
                    context,
                    [
                      (-1, l10n.percolateNoAgeLimit),
                      for (var a = 0; a <= 18; a++) (a, '$a'),
                    ],
                    current: child.maxAge ?? -1,
                    title: l10n.percolateOldestAge,
                  );
                  if (age != null) {
                    await act(
                      () =>
                          api.setLimits(id, {'max_age': age < 0 ? null : age}),
                    );
                  }
                },
              ),
              ListTile(
                title: Text(l10n.percolateMostSpice),
                subtitle: Text(percolateSpice(l10n, child.maxSpice)),
                onTap: () async {
                  final level = await percolatePick<int>(
                    context,
                    [for (var i = 0; i <= 5; i++) (i, percolateSpice(l10n, i))],
                    current: child.maxSpice,
                    title: l10n.percolateMostSpice,
                  );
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
            ],
          ),
          if (warnings.isNotEmpty) ...[
            PercolateHeading(l10n.percolateBlockedContent),
            PercolateRows(
              children: [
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
              ],
            ),
          ],
          PercolateHeading(l10n.percolateTogether),
          PercolateRows(
            children: [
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
                    secondary: PercolateAvatar(f.name, size: 32),
                    title: Text(f.name),
                    value: child.contacts.contains(f.id),
                    onChanged: (v) =>
                        act(() => api.approveContact(id, f.id, v ?? false)),
                  ),
                for (final c in mine)
                  CheckboxListTile(
                    secondary: PercolateAvatar(c.name, size: 32),
                    title: Text(c.name),
                    value: child.circles.contains(c.id),
                    onChanged: (v) =>
                        act(() => api.approveCircle(id, c.id, v ?? false)),
                  ),
              ],
            ],
          ),
          PercolateHeading(l10n.percolateApprovedBooks),
          PercolateRows(
            children: [
              for (final b in books)
                if (child.allowedBooks.contains(b.id))
                  PercolateRow(
                    leading: PercolateThumb(
                      child: PercolateCover(api: api, book: b, label: false),
                    ),
                    title: b.title,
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
                  ], title: l10n.percolateApproveBook);
                  if (book != null) {
                    await act(() => api.approveBook(id, book, true));
                  }
                },
              ),
            ],
          ),
          PercolateHeading(l10n.percolateDevice),
          PercolateRows(
            children: [
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(l10n.percolatePairCode),
                subtitle: Text(l10n.percolatePairCodeBody),
                onTap: () => act(() async {
                  final code = await api.createPairing(id);
                  if (!context.mounted) return;
                  await percolateDialog<void>(
                    context,
                    dismissible: false,
                    (_) => PercolatePairDialog(
                      server: api.server!.url,
                      code: code,
                    ),
                  );
                }),
              ),
            ],
          ),
        ];
      },
    );
  }
}

/// What a child's phone opens to sign in: the server and the one-off code.
String percolatePairLink(String server, String code) => Uri.parse(
  percolateSignInReturn,
).replace(queryParameters: {'server': server, 'pair': code}).toString();

/// The code as a QR for the child's camera, and as words to type.
class PercolatePairDialog extends StatelessWidget {
  const PercolatePairDialog({
    required this.server,
    required this.code,
    super.key,
  });

  final String server;
  final String code;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: PercolateSheetTitle(context.l10n.percolatePairCodeTitle),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // white behind it, or a dark theme makes it unreadable to a camera
        Container(
          width: 200,
          height: 200,
          color: Colors.white,
          padding: const EdgeInsets.all(8),
          child: QrImageView(
            data: percolatePairLink(server, code),
            semanticsLabel: context.l10n.percolatePairQr,
          ),
        ),
        const SizedBox(height: 12),
        Text(context.l10n.percolatePairScan, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        SelectableText(
          code,
          style: Theme.of(context).textTheme.headlineSmall!.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => percolateCopy(context, code),
        child: Text(context.l10n.percolateCopy),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.percolateDone),
      ),
    ],
  );
}
