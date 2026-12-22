import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_widgets.dart';

typedef _Readers = (
  PercolateFeatures,
  String?,
  List<PercolateDelivery>,
  List<PercolateReader>,
);

/// Asks for a Kindle's email address and saves it. False when left as it was.
Future<bool> percolateAskKindle(
  BuildContext context,
  PercolateApi api, {
  String initial = '',
}) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final email = await percolateAsk(
    context,
    l10n.percolateKindleAddress,
    initial: initial,
    keyboard: TextInputType.emailAddress,
  );
  if (email == null) return false;
  if (!RegExp(r'^[^@\s]+@kindle\.com$', caseSensitive: false).hasMatch(email)) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.percolateKindleAddressWrong)),
    );
    return false;
  }
  await api.setKindleAddress(email);
  return true;
}

/// Kindle and KOReader.
class PercolateReadersScreen extends StatelessWidget {
  const PercolateReadersScreen({required this.api, super.key});

  final PercolateApi api;

  Future<_Readers> _load() async {
    final can = await api.features();
    final kindle = can.kindleFrom != null;
    return (
      can,
      kindle ? await api.kindleAddress() : null,
      kindle ? await api.deliveries() : const <PercolateDelivery>[],
      can.koreaderPath != null
          ? await api.readers()
          : const <PercolateReader>[],
    );
  }

  Future<void> _add(
    BuildContext context,
    String path,
    Future<void> Function(Future<void> Function()) act,
  ) async {
    final l10n = context.l10n;
    final name = await percolateAsk(context, l10n.percolateReaderName);
    if (name == null) return;
    (String, String)? login;
    await act(() async => login = await api.addReader(name));
    if (login == null || !context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        scrollable: true,
        content: SelectableText(
          l10n.percolateReaderLogin(
            '${api.server!.url}$path',
            login!.$1,
            login!.$2,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<_Readers>(
      title: l10n.percolateEreaders,
      load: _load,
      builder: (context, data, act) {
        final (can, address, sent, readers) = data;
        final from = can.kindleFrom;
        final path = can.koreaderPath;
        return ListView(
          children: [
            if (from == null && path == null)
              ListTile(title: Text(l10n.percolateNoEreaders)),
            if (from != null) ...[
              PercolateHeading(l10n.percolateKindleHeading),
              ListTile(
                title: Text(address ?? l10n.percolateKindleAddress),
                subtitle: Text(l10n.percolateKindleApprove(from)),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => act(
                  () async =>
                      percolateAskKindle(context, api, initial: address ?? ''),
                ),
              ),
              for (final d in sent)
                ListTile(
                  dense: true,
                  title: Text(d.title),
                  subtitle: Text(switch (d.status) {
                    'sent' => l10n.percolateDeliverySent,
                    'failed' => l10n.percolateDeliveryFailed(d.error ?? ''),
                    _ => l10n.percolateDeliveryQueued,
                  }),
                ),
            ],
            if (path != null) ...[
              PercolateHeading(l10n.percolateKoreader),
              for (final r in readers)
                ListTile(
                  leading: const Icon(Icons.menu_book),
                  title: Text(r.name),
                  subtitle: Text(r.username),
                  trailing: IconButton(
                    tooltip: l10n.percolateTakeOut,
                    icon: const Icon(Icons.close),
                    onPressed: () async {
                      if (await percolateConfirm(
                        context,
                        title: l10n.percolateRemoveReader(r.name),
                        body: l10n.percolateRemoveReaderBody,
                        action: l10n.percolateTakeOut,
                      )) {
                        await act(() => api.removeReader(r.device));
                      }
                    },
                  ),
                ),
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(l10n.percolateAddReader),
                onTap: () => _add(context, path, act),
              ),
            ],
          ],
        );
      },
    );
  }
}
