import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_offline.dart';

import 'fake_server.dart';

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('offline'));
  tearDown(() => dir.delete(recursive: true));

  PercolateOffline store() =>
      PercolateOffline(() async => File('${dir.path}/offline.json'));

  /// A server that can be taken away and given back.
  (FakeServer, void Function(bool)) flaky(Map<String, Object?> answers) {
    final server = FakeServer(answers);
    return (
      server,
      (bool up) {
        for (final path in answers.keys.toList()) {
          server.answers[path] = up ? answers[path] : const Refused(503);
        }
        for (final call in ['to_be_read', 'my_paper_books']) {
          server.answers['/rest/v1/rpc/$call'] = up
              ? <Object>[]
              : const Refused(503);
        }
      },
    );
  }

  const list = [
    {
      'id': 't',
      'name': '',
      'scope': 'private',
      'kind': 'tbr',
      'playlist_items': [
        {'book_id': 'a', 'ordinal': 0},
      ],
    },
  ];

  test('what was read is there without the server', () async {
    final (server, up) = flaky({
      '/rest/v1/rpc/my_books': [
        {'id': 'a', 'title': 'Dune'},
      ],
    });
    final api = fakeApi(server)..offlineStore = store();
    await api.books();
    up(false);
    expect((await api.books()).single.title, 'Dune');
    expect(api.away.value, isTrue);
  });

  test('a change made out of reach shows, is kept, and is sent', () async {
    final (server, up) = flaky({'/rest/v1/playlists': list});
    var api = fakeApi(server)..offlineStore = store();
    expect((await api.toBeRead())!.books, ['a']);
    up(false);
    await api.setToBeRead('b', true);
    expect((await api.toBeRead())!.books, ['a', 'b']);

    // the app is closed and opened again, still out of reach
    await Future<void>.delayed(const Duration(milliseconds: 100));
    api = fakeApi(server)..offlineStore = store();
    expect((await api.toBeRead())!.books, ['a', 'b']);

    server.sent.clear();
    up(true);
    await api.sendWaiting();
    expect(server.last('POST', '/rest/v1/rpc/to_be_read').body, {
      'p_book': 'b',
      'p_on': true,
      'p_top': false,
    });
    expect(api.offlineStore!.waiting, isEmpty);
  });

  test("a no from the server is not covered for", () async {
    final server = FakeServer({'/rest/v1/playlists': list});
    final api = fakeApi(server)..offlineStore = store();
    await api.toBeRead();
    server.answers['/rest/v1/playlists'] = const Refused(403);
    await expectLater(api.toBeRead(), throwsA(isA<PercolateException>()));
    server.answers['/rest/v1/rpc/to_be_read'] = const Refused(403);
    await expectLater(
      api.setToBeRead('b', true),
      throwsA(isA<PercolateException>()),
    );
    expect(api.offlineStore!.waiting, isEmpty);
  });

  test("another person's answers are never used", () async {
    final (server, up) = flaky({'/rest/v1/playlists': list});
    final api = fakeApi(server)..offlineStore = store();
    await api.toBeRead();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final other = store();
    await other.ready;
    other.belongsTo('somebody else');
    expect(other.has('anything'), isFalse);
    expect(other.waiting, isEmpty);
    up(false);
  });

  test('once away it answers at once, until it is reached again', () async {
    final (server, up) = flaky({
      '/rest/v1/rpc/my_books': [
        {'id': 'a', 'title': 'Dune'},
      ],
      '/rest/v1/books': <Object>[],
    });
    final api = fakeApi(server)..offlineStore = store();
    await api.books();
    up(false);
    await api.books();
    server.sent.clear();
    await api.books();
    expect(server.sent, isEmpty);
    expect(await api.reach(), isFalse);
    up(true);
    expect(await api.reach(), isTrue);
    expect(api.away.value, isFalse);
  });
}
