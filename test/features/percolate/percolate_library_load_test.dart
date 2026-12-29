import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_downloads.dart';

import 'fake_server.dart';

void main() {
  const books = [
    {'id': '1', 'title': 'Dune'},
  ];

  test('the list comes in one request, and is kept as it came', () async {
    final server = FakeServer({'/rest/v1/rpc/my_books': books});
    final api = fakeApi(server);
    final root = await Directory.systemTemp.createTemp('kept');
    addTearDown(() => root.delete(recursive: true));
    final downloads = PercolateDownloads(api, root: () async => root);

    expect(await downloads.keptLibrary(), isEmpty);
    List<Object?>? rows;
    final read = await api.books(rows: (r) => rows = r);
    expect(read.single.title, 'Dune');
    expect(server.sent.map((s) => s.path), ['/rest/v1/rpc/my_books']);

    await downloads.keepLibrary(rows!);
    expect((await downloads.keptLibrary()).single.title, 'Dune');
    await downloads.removeAll();
    expect(await downloads.keptLibrary(), isEmpty);
    await root.create();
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
    expect(server.sent, hasLength(1));
    await expectLater(api.replaying({}, api.books), throwsA(anything));
  });
}
