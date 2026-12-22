import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_downloads.dart';

void main() {
  late Directory root;
  late _Files server;
  late PercolateDownloads downloads;
  const book = PercolateBook(id: 'b1', title: 'Dune', authors: 'Herbert');
  const files = [
    PercolateFile(
      id: 'f1',
      kind: 'audio',
      duration: Duration(hours: 1),
      size: 3,
    ),
    PercolateFile(
      id: 'f2',
      kind: 'audio',
      duration: Duration(hours: 2),
      size: 3,
    ),
  ];

  setUp(() {
    root = Directory.systemTemp.createTempSync('percolate');
    server = _Files();
    final api = PercolateApi(dio: Dio()..httpClientAdapter = server)
      ..server = const PercolateServer(
        url: 'https://p.test',
        name: 'Home',
        supabaseUrl: 'https://s.test',
        anonKey: 'anon',
        authUrl: 'https://s.test/auth/v1',
      );
    api.session = PercolateSession(
      userId: 'u1',
      accessToken: 'a',
      refreshToken: 'r',
      expiresAt: DateTime.now().add(const Duration(hours: 1)),
    );
    downloads = PercolateDownloads(api, root: () async => root);
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('keeps a book and the place in it, until removed', () async {
    var progress = 0.0;
    await downloads.download(book, files, onProgress: (p) => progress = p);
    expect(progress, 1);

    var kept = (await downloads.all()).single;
    expect(kept.book.title, 'Dune');
    expect(kept.chapters, [('One', Duration.zero)]);
    expect(File(kept.paths.first).readAsStringSync(), 'abc');
    expect(kept.positionAt, isNull);

    await downloads.savePosition('b1', const Duration(minutes: 70));
    kept = (await downloads.find('b1'))!;
    expect(kept.position, const Duration(minutes: 70));
    expect(kept.positionAt, isNotNull);

    await downloads.remove('b1');
    expect(await downloads.all(), isEmpty);
  });

  test('a download that stops half way is not listed, then resumes', () async {
    server.failOn = 'f2';
    await expectLater(
      downloads.download(book, files),
      throwsA(isA<PercolateException>()),
    );
    expect(await downloads.all(), isEmpty);

    server.failOn = null;
    server.fetched.clear();
    await downloads.download(book, files);
    // the finished file isn't fetched again
    expect(server.fetched, ['f2']);
    expect(await downloads.all(), hasLength(1));
  });
}

class _Files implements HttpClientAdapter {
  String? failOn;
  final fetched = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final parts = options.uri.pathSegments;
    if (options.method == 'POST') {
      final id = parts[parts.length - 2];
      return ResponseBody.fromString(
        '{"url":"/api/v1/stream/$id"}',
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    final id = parts.last;
    if (id == 'chapters') {
      return ResponseBody.fromString(
        '[{"title":"One","start_ms":0}]',
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (id == failOn) return ResponseBody.fromString('', 500);
    fetched.add(id);
    return ResponseBody.fromString(
      'abc',
      200,
      headers: {
        Headers.contentLengthHeader: ['3'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
