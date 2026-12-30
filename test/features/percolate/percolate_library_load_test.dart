import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_downloads.dart';

import 'fake_server.dart';

void main() {
  const books = [
    {'id': '1', 'title': 'Dune'},
  ];
  const paper = [
    {'id': '2', 'title': 'Emma', 'is_paper': true},
  ];

  test(
    'the list comes at once with the paper books, and is kept as it came',
    () async {
      final server = FakeServer({
        '/rest/v1/rpc/my_books': books,
        '/rest/v1/rpc/my_paper_books': paper,
      });
      final api = fakeApi(server);
      final root = await Directory.systemTemp.createTemp('kept');
      addTearDown(() => root.delete(recursive: true));
      final downloads = PercolateDownloads(api, root: () async => root);

      expect(await downloads.keptLibrary(), isEmpty);
      List<Object?>? rows;
      final read = await api.books(rows: (r) => rows = r);
      expect(read.map((b) => (b.title, b.isPaper)), [
        ('Dune', false),
        ('Emma', true),
      ]);
      expect(api.hasPaper, isTrue);
      expect(
        server.sent.map((s) => s.path),
        unorderedEquals([
          '/rest/v1/rpc/my_books',
          '/rest/v1/rpc/my_paper_books',
        ]),
      );

      await downloads.keepLibrary(rows!);
      final kept = await downloads.keptLibrary();
      expect(kept.map((b) => b.isPaper), [false, true]);
      await downloads.removeAll();
      expect(await downloads.keptLibrary(), isEmpty);
      await root.create();
    },
  );

  test('an older server, or a failing one, just has no paper books', () async {
    for (final (status, has) in [(404, false), (500, null)]) {
      final api = fakeApi(
        FakeServer({
          '/rest/v1/rpc/my_books': books,
          '/rest/v1/rpc/my_paper_books': Refused(status),
        }),
      );
      expect((await api.books()).single.title, 'Dune');
      expect(api.hasPaper, has);
    }
  });

  test('a server without it is read the old way', () async {
    final server = FakeServer({
      '/rest/v1/rpc/my_books': const Refused(404),
      '/rest/v1/books': books,
    });
    expect((await fakeApi(server).books()).single.title, 'Dune');
  });

  test('answers noted once can be read back without the server', () async {
    final server = FakeServer({'/rest/v1/rpc/my_books': books});
    final api = fakeApi(server);
    final kept = <String, Object?>{};
    await api.remembering(kept, api.books);
    final again = await api.replaying(kept, api.books);
    expect(again.single.title, 'Dune');
    expect(server.sent, hasLength(2));
    await expectLater(api.replaying({}, api.books), throwsA(anything));
  });
}
