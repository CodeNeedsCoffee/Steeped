import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_book.dart';
import 'percolate_widgets.dart';

/// Lets the person choose a file; null when they cancel.
typedef PercolatePicker = Future<File?> Function();

Future<File?> _pickWithDialog() async {
  final path = await FlutterFileDialog.pickFile(
    params: const OpenFileDialogParams(copyFileToCacheDir: true),
  );
  return path == null ? null : File(path);
}

String percolateSize(int bytes) {
  const gb = 1024 * 1024 * 1024;
  return bytes >= gb
      ? '${(bytes / gb).toStringAsFixed(1)} GB'
      : '${(bytes / (1024 * 1024)).round()} MB';
}

/// Adds a book to the server from a file on this device.
class PercolateUploadScreen extends StatefulWidget {
  const PercolateUploadScreen({
    required this.api,
    this.pick = _pickWithDialog,
    super.key,
  });

  final PercolateApi api;
  final PercolatePicker pick;

  @override
  State<PercolateUploadScreen> createState() => _PercolateUploadScreenState();
}

class _PercolateUploadScreenState extends State<PercolateUploadScreen> {
  PercolateApi get api => widget.api;

  File? _file;
  String _title = '';

  /// The upload to carry on with after a failure.
  String? _upload;
  double? _progress;
  String? _error;

  String get _name => _file!.uri.pathSegments.last;

  Future<void> _choose() async {
    final wrong = context.l10n.percolateWrongType;
    final file = await widget.pick();
    if (file == null || !mounted) return;
    final type = file.path.split('.').last.toLowerCase();
    setState(() {
      _upload = null;
      _progress = null;
      _file = percolateUploadTypes.contains(type) ? file : null;
      _error = _file == null ? wrong : null;
    });
  }

  Future<void> _send() async {
    final failed = context.l10n.percolateUploadStopped;
    setState(() {
      _progress = 0;
      _error = null;
    });
    try {
      _upload ??= await api.startUpload(
        _name,
        await _file!.length(),
        title: _title.trim().isEmpty ? null : _title.trim(),
      );
      final id = await api.sendUpload(
        _upload!,
        _file!,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      final details = await api.bookDetails(id, null);
      if (!mounted) return;
      // straight to the details, to check them and say what's in it
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PercolateEditBookScreen(
            api: api,
            book: id,
            details: details,
            owner: true,
          ),
        ),
      );
    } on PercolateException catch (e) {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _error = '${e.message} $failed';
      });
    } on FileSystemException {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _error = context.l10n.percolateWentWrong;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<(PercolatePermissions, (int, int))>(
      title: l10n.percolateUpload,
      load: () async => (await api.permissions(), await api.storage()),
      builder: (context, data, act) {
        final (may, (used, limit)) = data;
        if (!may.mayUpload) return [PercolateNote(l10n.percolateNoUpload)];
        // an admin with no cap has a limit too large to be worth showing
        final capped = limit <= 1 << 50;
        return [
          PercolateCard(
            child: Builder(
              builder: (context) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    capped
                        ? l10n.percolateStorageOf(
                            percolateSize(used),
                            percolateSize(limit),
                          )
                        : l10n.percolateStorageUsed(percolateSize(used)),
                    style: percolateSoft(context).copyWith(fontSize: 15),
                  ),
                  if (capped && limit > 0) ...[
                    const SizedBox(height: 8),
                    ExcludeSemantics(
                      child: PercolateProgress(used / limit * 100),
                    ),
                  ],
                ],
              ),
            ),
          ),
          PercolatePad(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_file != null) ...[
                  PercolateRow(
                    title: _name,
                    trailing: _progress != null
                        ? null
                        : TextButton(
                            onPressed: _choose,
                            child: Text(l10n.percolateChange),
                          ),
                  ),
                  TextField(
                    enabled: _progress == null && _upload == null,
                    onChanged: (v) => _title = v,
                    decoration: InputDecoration(
                      labelText: l10n.percolateTitleOptional,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_progress case final part?)
                    PercolateProgress(
                      part * 100,
                      label: l10n.percolateUploading,
                    )
                  else
                    PercolateMainButton(
                      label: _upload == null
                          ? l10n.percolateUpload
                          : l10n.percolateCarryOnUpload,
                      onPressed: _send,
                    ),
                ] else
                  PercolateMainButton(
                    label: l10n.percolateChooseFile,
                    onPressed: _choose,
                  ),
                const SizedBox(height: 12),
                Builder(
                  builder: (context) => Text(
                    l10n.percolateUploadPrivate,
                    style: percolateSoft(context),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null)
            PercolateNote(
              _error!,
              error: true,
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            ),
        ];
      },
    );
  }
}
