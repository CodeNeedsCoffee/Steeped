import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'percolate_api.dart';

/// An audiobook kept on the device, with the place last reached in it.
class PercolateDownload {
  const PercolateDownload({
    required this.book,
    required this.files,
    required this.paths,
    this.position = Duration.zero,
    this.positionAt,
    this.chapters = const [],
  });

  final PercolateBook book;
  final List<PercolateFile> files;
  final List<String> paths;
  final Duration position;
  final DateTime? positionAt;
  final List<(String, Duration)> chapters;
}

/// Audiobooks saved for listening without a connection: one folder per book,
/// with a `book.json` that is written last, so a half-finished download is
/// never listed.
class PercolateDownloads {
  PercolateDownloads(this._api, {Future<Directory> Function()? root})
    : _root = root ?? _defaultRoot;

  final PercolateApi _api;
  final Future<Directory> Function() _root;

  static Future<Directory> _defaultRoot() async => Directory(
    '${(await getApplicationDocumentsDirectory()).path}/percolate_audio',
  );

  Future<Directory> _folder(String bookId) async =>
      Directory('${(await _root()).path}/$bookId');

  Future<void> download(
    PercolateBook book,
    List<PercolateFile> files, {
    void Function(double)? onProgress,
  }) async {
    final folder = await _folder(book.id);
    await folder.create(recursive: true);
    for (final (i, f) in files.indexed) {
      final path = '${folder.path}/${f.id}';
      if (await File(path).exists() && await File(path).length() == f.size) {
        continue;
      }
      await _api.download(
        await _api.streamUrl(f.id),
        '$path.part',
        onProgress: (p) => onProgress?.call((i + p) / files.length),
      );
      await File('$path.part').rename(path);
    }
    var chapters = const <(String, Duration)>[];
    try {
      chapters = await _api.chapters(book.id);
    } catch (_) {
      // the audio is what matters; chapters are asked for again when online
    }
    await _write(folder, book, files, chapters, Duration.zero, null);
  }

  Future<void> _write(
    Directory folder,
    PercolateBook book,
    List<PercolateFile> files,
    List<(String, Duration)> chapters,
    Duration position,
    DateTime? at,
  ) async {
    final part = File('${folder.path}/book.json.part');
    await part.writeAsString(
      jsonEncode({
        'id': book.id,
        'title': book.title,
        'authors': book.authors,
        'work_id': book.workId,
        'series': book.series,
        'sequence': book.sequence,
        'chapters': [
          for (final c in chapters) [c.$1, c.$2.inMilliseconds],
        ],
        'files': [
          for (final f in files)
            {
              'id': f.id,
              'duration_ms': f.duration.inMilliseconds,
              'mime': f.mime,
              'size': f.size,
            },
        ],
        'position_ms': position.inMilliseconds,
        'position_at': at?.toUtc().toIso8601String(),
      }),
    );
    await part.rename('${folder.path}/book.json');
  }

  /// The download of a book, or null when it isn't complete.
  Future<PercolateDownload?> find(String bookId) async {
    final folder = await _folder(bookId);
    try {
      final j =
          jsonDecode(await File('${folder.path}/book.json').readAsString())
              as Map<String, dynamic>;
      final files = [
        for (final f in j['files'] as List)
          PercolateFile(
            id: f['id'] as String,
            kind: 'audio',
            duration: Duration(milliseconds: f['duration_ms'] as int),
            mime: f['mime'] as String,
            size: f['size'] as int,
          ),
      ];
      final paths = [for (final f in files) '${folder.path}/${f.id}'];
      for (final p in paths) {
        if (!await File(p).exists()) return null;
      }
      return PercolateDownload(
        book: PercolateBook(
          id: j['id'] as String,
          title: j['title'] as String,
          authors: j['authors'] as String,
          workId: j['work_id'] as String?,
          series: j['series'] as String?,
          sequence: j['sequence'] as num?,
          hasAudio: true,
          duration: files.fold(Duration.zero, (sum, f) => sum + f.duration),
        ),
        chapters: [
          for (final c in j['chapters'] as List? ?? const [])
            ((c as List)[0] as String, Duration(milliseconds: c[1] as int)),
        ],
        files: files,
        paths: paths,
        position: Duration(milliseconds: j['position_ms'] as int),
        positionAt: DateTime.tryParse(j['position_at'] as String? ?? ''),
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<PercolateDownload>> all() async {
    final root = await _root();
    if (!await root.exists()) return const [];
    final found = <PercolateDownload>[];
    await for (final entry in root.list()) {
      if (entry is! Directory) continue;
      final d = await find(entry.uri.pathSegments.lastWhere((s) => s != ''));
      if (d != null) found.add(d);
    }
    return found..sort((a, b) => a.book.title.compareTo(b.book.title));
  }

  Future<void> savePosition(String bookId, Duration position) async {
    final d = await find(bookId);
    if (d == null) return;
    await _write(
      await _folder(bookId),
      d.book,
      d.files,
      d.chapters,
      position,
      DateTime.now(),
    );
  }

  Future<void> remove(String bookId) async {
    final folder = await _folder(bookId);
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  Future<void> removeAll() async {
    final root = await _root();
    if (await root.exists()) await root.delete(recursive: true);
  }
}
