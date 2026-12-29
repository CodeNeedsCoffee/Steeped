import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_book_edit.dart';
import 'percolate_widgets.dart';

/// Lets the person choose files; none when they cancel.
typedef PercolatePicker = Future<List<File>> Function();

Future<List<File>> _pickWithDialog() async {
  try {
    final paths = await const MethodChannel(
      'steeped/files',
    ).invokeListMethod<String>('pick');
    return [for (final p in paths ?? const <String>[]) File(p)];
  } on MissingPluginException {
    // an iPhone, which chooses them one at a time
  }
  final path = await FlutterFileDialog.pickFile(
    params: const OpenFileDialogParams(copyFileToCacheDir: true),
  );
  return [if (path != null) File(path)];
}

String percolateSize(int bytes) {
  const gb = 1024 * 1024 * 1024;
  return bytes >= gb
      ? '${(bytes / gb).toStringAsFixed(1)} GB'
      : '${(bytes / (1024 * 1024)).round()} MB';
}

/// Files by name, with 2 before 10: the order the parts of a book play in.
List<File> percolateInPlayOrder(Iterable<File> files) {
  String key(File f) => f.uri.pathSegments.last.toLowerCase().replaceAllMapped(
    RegExp(r'\d+'),
    (m) => m[0]!.padLeft(12, '0'),
  );
  return [...files]..sort((a, b) => key(a).compareTo(key(b)));
}

/// Adds a book to the server from files on this device.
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

  /// The files of one book, in the order they will play.
  List<File> _files = const [];
  String _title = '';

  /// How many have arrived, and the book they went into.
  int _sent = 0;
  String? _book;

  /// The upload to carry on with after a failure.
  String? _upload;
  double? _progress;
  bool _stop = false;
  String? _error;

  static String _name(File f) => f.uri.pathSegments.last;

  /// Whether anything has gone to the server.
  bool get _begun => _upload != null || _sent > 0;

  Future<void> _choose({bool more = false}) async {
    final wrong = context.l10n.percolateWrongType;
    final failed = context.l10n.percolateChooseFailed;
    final List<File> picked;
    try {
      picked = await widget.pick();
    } on PlatformException {
      if (mounted) setState(() => _error = failed);
      return;
    }
    if (picked.isEmpty || !mounted) return;
    final good = [
      for (final f in picked)
        if (percolateUploadTypes.contains(f.path.split('.').last.toLowerCase()))
          f,
    ];
    setState(() {
      if (!more) {
        _upload = _book = null;
        _sent = 0;
        _files = const [];
      }
      _progress = null;
      final names = {for (final f in _files) _name(f)};
      _files = [
        ..._files,
        for (final f in good)
          if (names.add(_name(f))) f,
      ];
      // what has gone already keeps its place
      _files = [
        ..._files.take(_sent),
        ...percolateInPlayOrder(_files.skip(_sent)),
      ];
      _error = good.length < picked.length ? wrong : null;
    });
  }

  Future<void> _send() async {
    final l10n = context.l10n;
    setState(() {
      _progress = 0;
      _stop = false;
      _error = null;
    });
    try {
      final sizes = [for (final f in _files) await f.length()];
      final all = sizes.fold(0, (a, b) => a + b);
      while (_sent < _files.length) {
        final file = _files[_sent];
        final before = sizes.take(_sent).fold(0, (a, b) => a + b);
        _upload ??= await api.startUpload(
          _name(file),
          sizes[_sent],
          title: _book != null || _title.trim().isEmpty ? null : _title.trim(),
          bookId: _book,
        );
        final id = await api.sendUpload(
          _upload!,
          file,
          stopped: () => _stop || !mounted,
          onProgress: (p) {
            if (!mounted) return;
            setState(
              () =>
                  _progress = all == 0 ? 0 : (before + p * sizes[_sent]) / all,
            );
          },
        );
        if (!mounted) return;
        if (id == null) {
          setState(() {
            _progress = null;
            _error = l10n.percolateUploadPaused;
          });
          return;
        }
        _book ??= id;
        _upload = null;
        setState(() => _sent++);
      }
      final details = await api.bookDetails(_book!, null);
      if (!mounted) return;
      // straight to the details, to check them and say what's in it
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PercolateEditBookScreen(
            api: api,
            book: _book!,
            details: details,
            owner: true,
          ),
        ),
      );
    } on PercolateException catch (e) {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _error = e.status == 507
            ? l10n.percolateUploadFull
            : '${e.message} ${l10n.percolateUploadStopped}';
      });
    } on FileSystemException {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _error = l10n.percolateWentWrong;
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
                if (_files.isNotEmpty) ...[
                  for (final (i, f) in _files.indexed)
                    PercolateRow(
                      title: _name(f),
                      trailing: i < _sent
                          ? Icon(Icons.check, semanticLabel: l10n.percolateDone)
                          : _progress != null || (i == _sent && _begun)
                          ? null
                          : IconButton(
                              tooltip: l10n.percolateRemove,
                              icon: const Icon(Icons.close),
                              onPressed: () => setState(
                                () => _files = [..._files]..removeAt(i),
                              ),
                            ),
                    ),
                  if (_files.length > 1)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Builder(
                        builder: (context) => Text(
                          l10n.percolateFilesOneBook,
                          style: percolateSoft(context),
                        ),
                      ),
                    ),
                  if (_progress == null)
                    Wrap(
                      children: [
                        TextButton(
                          style: percolateFlush,
                          onPressed: () => _choose(more: true),
                          child: Text(l10n.percolateAddFiles),
                        ),
                        TextButton(
                          onPressed: _choose,
                          child: Text(l10n.percolateChange),
                        ),
                      ],
                    ),
                  TextField(
                    enabled: _progress == null && !_begun,
                    onChanged: (v) => _title = v,
                    decoration: InputDecoration(
                      labelText: l10n.percolateTitleOptional,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_progress case final part?) ...[
                    PercolateProgress(
                      part * 100,
                      label: _files.length > 1 && _sent < _files.length
                          ? l10n.percolateUploadPart(_sent + 1, _files.length)
                          : l10n.percolateUploading,
                    ),
                    const SizedBox(height: 8),
                    PercolateSideButton(
                      label: l10n.percolateCancelUpload,
                      onPressed: _stop
                          ? null
                          : () => setState(() => _stop = true),
                    ),
                  ] else
                    PercolateMainButton(
                      label: _begun
                          ? l10n.percolateCarryOnUpload
                          : l10n.percolateUpload,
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
