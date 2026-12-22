import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:path_provider/path_provider.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_widgets.dart';

/// Writes [text] where the person chooses. Returns false when they cancel.
typedef PercolateSaver = Future<bool> Function(String name, String text);

Future<bool> _saveWithDialog(String name, String text) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$name');
  await file.writeAsString(text);
  try {
    return await FlutterFileDialog.saveFile(
          params: SaveFileDialogParams(
            sourceFilePath: file.path,
            fileName: name,
          ),
        ) !=
        null;
  } finally {
    await file.delete();
  }
}

typedef _Privacy = (
  String,
  ({bool discoverable, bool requests}),
  (int, int),
  String,
);

/// Who can find me, and what I can take away or erase.
class PercolatePrivacyScreen extends StatelessWidget {
  const PercolatePrivacyScreen({
    required this.api,
    this.save = _saveWithDialog,
    super.key,
  });

  final PercolateApi api;
  final PercolateSaver save;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<_Privacy>(
      title: l10n.percolatePrivacy,
      load: () async => (
        await api.displayName(),
        await api.privacy(),
        await api.offeredBooks(),
        (await api.serverNotice()).contact,
      ),
      builder: (context, data, act) {
        final (name, privacy, (books, offered), contact) = data;
        void say(String text) {
          if (context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(text)));
          }
        }

        return ListView(
          children: [
            ListTile(
              title: Text(l10n.percolateYourName),
              subtitle: Text(name),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () async {
                final next = await percolateAsk(
                  context,
                  l10n.percolateYourName,
                  initial: name,
                );
                if (next != null) await act(() => api.setDisplayName(next));
              },
            ),
            SwitchListTile(
              title: Text(l10n.percolateDiscoverable),
              value: privacy.discoverable,
              onChanged: (v) => act(() => api.setDiscoverable(v)),
            ),
            SwitchListTile(
              title: Text(l10n.percolateAllowRequests),
              value: privacy.requests,
              onChanged: (v) => act(() => api.setFriendRequests(v)),
            ),
            PercolateHeading(l10n.percolateYourData),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: Text(l10n.percolateExport),
              subtitle: Text(l10n.percolateExportBody),
              onTap: () => act(() async {
                final text = await api.exportData();
                if (await save('percolate-data.json', text)) {
                  say(l10n.percolateExported);
                }
              }),
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: Text(l10n.percolateErase),
              subtitle: Text(l10n.percolateEraseBody),
              onTap: () async {
                if (await percolateConfirm(
                  context,
                  title: l10n.percolateErase,
                  body: l10n.percolateEraseConfirm,
                  action: l10n.percolateEraseAction,
                )) {
                  await act(() async {
                    await api.eraseHistory();
                    say(l10n.percolateErased);
                  });
                }
              },
            ),
            if (books > 0) ...[
              PercolateHeading(l10n.percolateBeforeLeaving),
              SwitchListTile(
                title: Text(l10n.percolateOfferBooks),
                subtitle: Text(
                  offered > 0
                      ? l10n.percolateOfferedCount(offered, books)
                      : l10n.percolateOfferBooksBody,
                ),
                value: offered > 0,
                onChanged: (v) => act(() => api.offerBooks(v)),
              ),
            ],
            if (contact.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(l10n.percolateContact),
                subtitle: SelectableText(contact),
              ),
          ],
        );
      },
    );
  }
}

/// Copies [text] and says so.
Future<void> percolateCopy(BuildContext context, String text) async {
  final messenger = ScaffoldMessenger.of(context);
  final copied = context.l10n.percolateCopied;
  await Clipboard.setData(ClipboardData(text: text));
  messenger.showSnackBar(SnackBar(content: Text(copied)));
}
