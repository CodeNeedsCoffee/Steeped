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

  PercolatePermissions? _may;
  (int, int)? _storage;
  File? _file;
  String _title = '';

  /// The upload to carry on with after a failure.
  String? _upload;
  double? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final may = await api.permissions();
      final storage = await api.storage();
      if (mounted) {
        setState(() {
          _may = may;
          _storage = storage;
        });
      }
    } on PercolateException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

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
    final may = _may, storage = _storage;
    return Scaffold(
      appBar: PercolateBar(title: l10n.percolateUpload),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (may == null && _error == null)
              Center(
                child: CircularProgressIndicator(
                  semanticsLabel: l10n.percolateLoading,
                ),
              ),
            if (may != null && !may.mayUpload) Text(l10n.percolateNoUpload),
            if (may != null && may.mayUpload) ...[
              if (storage != null)
                // an admin with no cap has a limit too large to be worth showing
                Text(
                  storage.$2 > 1 << 50
                      ? l10n.percolateStorageUsed(percolateSize(storage.$1))
                      : l10n.percolateStorageOf(
                          percolateSize(storage.$1),
                          percolateSize(storage.$2),
                        ),
                ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _progress != null ? null : _choose,
                child: Text(l10n.percolateChooseFile),
              ),
              if (_file != null) ...[
                ListTile(title: Text(_name)),
                TextField(
                  enabled: _progress == null && _upload == null,
                  onChanged: (v) => _title = v,
                  decoration: InputDecoration(
                    labelText: l10n.percolateTitleOptional,
                  ),
                ),
                const SizedBox(height: 16),
                if (_progress != null)
                  LinearProgressIndicator(
                    value: _progress,
                    semanticsLabel: l10n.percolateUploading,
                  )
                else
                  FilledButton(
                    onPressed: _send,
                    child: Text(
                      _upload == null
                          ? l10n.percolateUpload
                          : l10n.percolateCarryOnUpload,
                    ),
                  ),
              ],
              ListTile(title: Text(l10n.percolateUploadPrivate)),
            ],
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    );
  }
}
