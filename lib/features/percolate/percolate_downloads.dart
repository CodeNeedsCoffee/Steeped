import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' show CancelToken;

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
    this.ebook,
    this.ebookPath,
  });

  final PercolateBook book;

  /// The audio, and where each file of it is.
  final List<PercolateFile> files;
  final List<String> paths;
  final Duration position;
  final DateTime? positionAt;
  final List<(String, Duration)> chapters;

  /// The ebook, when it was kept too.
  final PercolateFile? ebook;
  final String? ebookPath;

  List<PercolateFile> get everything => [...files, ?ebook];
}

/// Brings one file from [url] to [path], telling how much has arrived.
typedef PercolateFetch =
    Future<void> Function(
      String url,
      String path, {
      void Function(double)? onProgress,
      CancelToken? cancel,
    });

/// Audiobooks saved for listening without a connection: one folder per book,
/// with a `book.json` that is written last, so a half-finished download is
/// never listed.
class PercolateDownloads {
  PercolateDownloads(
    this._api, {
    required Future<Directory> Function() root,
    PercolateFetch? fetch,
  }) : _root = root,
       _fetch = fetch ?? _api.download;

  final PercolateFetch _fetch;

  final PercolateApi _api;
  final Future<Directory> Function() _root;

  Future<Directory> _folder(String bookId) async =>
      Directory('${(await _root()).path}/$bookId');

  Future<void> download(
    PercolateBook book,
    List<PercolateFile> files, {
    void Function(double)? onProgress,
    CancelToken? cancel,
  }) async {
    final folder = await _folder(book.id);
    await folder.create(recursive: true);
    // so the rest can be fetched if the app is closed before the end
    await File(
      '${folder.path}/wanted.json',
    ).writeAsString(jsonEncode(_describe(book, files)));
    final all = files.fold(0, (sum, f) => sum + f.size);
    var before = 0;
    for (final (i, f) in files.indexed) {
      final path = '${folder.path}/${f.id}';
      if (await File(path).exists() && await File(path).length() == f.size) {
        before += f.size;
        continue;
      }
      await _fetch(
        await _api.streamUrl(f.id),
        '$path.part',
        cancel: cancel,
        onProgress: (p) => onProgress?.call(
          all == 0
              ? (i + p) / files.length
              : ((before + p * f.size) / all).clamp(0, 1),
        ),
      );
      await File('$path.part').rename(path);
      before += f.size;
    }
    var chapters = const <(String, Duration)>[];
    try {
      chapters = await _api.chapters(book.id);
    } catch (_) {
      // the audio is what matters; chapters are asked for again when online
    }
    await _write(folder, book, files, chapters, Duration.zero, null);
    try {
      await File('${folder.path}/wanted.json').delete();
    } catch (_) {
      // harmless: a finished book isn't fetched again
    }
  }

  /// Books whose download was cut short, with what to fetch.
  Future<List<(PercolateBook, List<PercolateFile>)>> unfinished() async {
    final root = await _root();
    if (!await root.exists()) return const [];
    final found = <(PercolateBook, List<PercolateFile>)>[];
    await for (final entry in root.list()) {
      if (entry is! Directory) continue;
      try {
        final wanted = File('${entry.path}/wanted.json');
        if (!await wanted.exists()) continue;
        if (await File('${entry.path}/book.json').exists()) continue;
        final j =
            jsonDecode(await wanted.readAsString()) as Map<String, dynamic>;
        final files = _files(j);
        found.add((_book(j, files), files));
      } catch (_) {
        // it can be asked for again
      }
    }
    return found;
  }

  static Map<String, Object?> _describe(
    PercolateBook book,
    List<PercolateFile> files,
  ) => {
    'id': book.id,
    'title': book.title,
    'authors': book.authors,
    'work_id': book.workId,
    'series': book.series,
    'sequence': book.sequence,
    'files': [
      for (final f in files)
        {
          'id': f.id,
          'kind': f.kind,
          'duration_ms': f.duration.inMilliseconds,
          'mime': f.mime,
          'size': f.size,
        },
    ],
  };

  static List<PercolateFile> _files(Map<String, dynamic> j) => [
    for (final f in j['files'] as List)
      PercolateFile(
        id: f['id'] as String,
        kind: f['kind'] as String? ?? 'audio',
        duration: Duration(milliseconds: f['duration_ms'] as int),
        mime: f['mime'] as String,
        size: f['size'] as int,
      ),
  ];

  static PercolateBook _book(
    Map<String, dynamic> j,
    List<PercolateFile> files,
  ) => PercolateBook(
    id: j['id'] as String,
    title: j['title'] as String,
    authors: j['authors'] as String,
    workId: j['work_id'] as String?,
    series: j['series'] as String?,
    sequence: j['sequence'] as num?,
    hasAudio: files.any((f) => f.kind == 'audio'),
    hasEbook: files.any((f) => f.kind == 'ebook' && f.ebookFormat != 'cbz'),
    isComic: files.any((f) => f.ebookFormat == 'cbz'),
    duration: files.fold(Duration.zero, (sum, f) => sum + f.duration),
  );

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
        ..._describe(book, files),
        'chapters': [
          for (final c in chapters) [c.$1, c.$2.inMilliseconds],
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
      final all = _files(j);
      String path(PercolateFile f) => '${folder.path}/${f.id}';
      for (final f in all) {
        if (!await File(path(f)).exists()) return null;
      }
      final files = [
        for (final f in all)
          if (f.kind == 'audio') f,
      ];
      final ebook = all.where((f) => f.kind == 'ebook').firstOrNull;
      return PercolateDownload(
        book: _book(j, all),
        chapters: [
          for (final c in j['chapters'] as List? ?? const [])
            ((c as List)[0] as String, Duration(milliseconds: c[1] as int)),
        ],
        files: files,
        paths: [for (final f in files) path(f)],
        ebook: ebook,
        ebookPath: ebook == null ? null : path(ebook),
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
      d.everything,
      d.chapters,
      position,
      DateTime.now(),
    );
  }

  Future<void> remove(String bookId) async {
    final folder = await _folder(bookId);
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  /// The library as last read, kept with the account's downloads so signing
  /// out removes it too. It is what the app shows while it asks again.
  Future<List<PercolateBook>> keptLibrary() async {
    try {
      final file = File('${(await _root()).path}/library.json');
      final j = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      if (j['user'] != _api.session?.userId) return const [];
      return [
        for (final b in j['books'] as List)
          PercolateBook.fromJson(b as Map<String, dynamic>),
      ]..sort(PercolateBook.inOrder);
    } catch (_) {
      return const []; // never kept, or unreadable: the server has it
    }
  }

  Future<void> keepLibrary(List<Object?> rows) async {
    final user = _api.session?.userId;
    if (user == null) return;
    try {
      final root = await _root();
      await root.create(recursive: true);
      final part = File('${root.path}/library.json.part');
      await part.writeAsString(jsonEncode({'user': user, 'books': rows}));
      await part.rename('${root.path}/library.json');
    } catch (_) {
      // only makes the next start slower
    }
  }

  /// The server's answers behind Home, as last read, so it opens filled in.
  Future<Map<String, Object?>> keptHome() async {
    try {
      final file = File('${(await _root()).path}/home.json');
      final j = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      if (j['user'] != _api.session?.userId) return const {};
      return j['answers'] as Map<String, dynamic>;
    } catch (_) {
      return const {};
    }
  }

  Future<void> keepHome(Map<String, Object?> answers) async {
    final user = _api.session?.userId;
    if (user == null) return;
    try {
      final root = await _root();
      await root.create(recursive: true);
      final part = File('${root.path}/home.json.part');
      await part.writeAsString(jsonEncode({'user': user, 'answers': answers}));
      await part.rename('${root.path}/home.json');
    } catch (_) {
      // only makes the next start slower
    }
  }

  Future<void> removeAll() async {
    final root = await _root();
    if (await root.exists()) await root.delete(recursive: true);
  }
}
