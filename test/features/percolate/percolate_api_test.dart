import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';

void main() {
  group('positions across files', () {
    const lengths = [Duration(minutes: 10), Duration(minutes: 20)];

    test('splits and joins a place in the book', () {
      final at = trackAt(lengths, const Duration(minutes: 15));
      expect(at.index, 1);
      expect(at.offset, const Duration(minutes: 5));
      expect(
        bookPosition(lengths, at.index, at.offset),
        const Duration(minutes: 15),
      );
    });

    test('past the end stays in the last file', () {
      expect(trackAt(lengths, const Duration(hours: 2)).index, 1);
    });

    test('never guesses past an unknown length', () {
      final at = trackAt([Duration.zero, lengths[0]], const Duration(hours: 1));
      expect(at.index, 0);
    });
  });

  group('against a fake server', () {
    late HttpServer server;
    late String base;
    final seen = <String>[];

    setUp(() async {
      seen.clear();
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      base = 'http://127.0.0.1:${server.port}';
      server.listen((request) async {
        final path = request.uri.path;
        seen.add(
          '${request.method} $path ${request.headers.value('authorization')}',
        );
        Object body = {};
        var status = 200;
        if (path == '/api/v1/server') {
          body = {
            'name': 'Home',
            'supabase_url': base,
            'supabase_anon_key': 'anon',
            'auth_url': '$base/auth',
          };
        } else if (path == '/auth/verify' || path == '/auth/token') {
          body = {
            'access_token': path == '/auth/verify' ? 'first' : 'second',
            'refresh_token': 'r',
            // already about to expire, so the next call refreshes
            'expires_in': path == '/auth/verify' ? 1 : 3600,
            'user': {'id': 'u1'},
          };
        } else if (path == '/rest/v1/rpc/my_books') {
          body = [
            {
              'id': 'b1',
              'title': 'Dune',
              'book_people': [
                {
                  'role': 'author',
                  'people': {'name': 'Herbert'},
                },
                {
                  'role': 'narrator',
                  'people': {'name': 'Someone'},
                },
              ],
            },
          ];
        } else {
          status = 403;
          body = {'error': "you're not allowed to do that"};
        }
        request.response
          ..statusCode = status
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(body));
        await request.response.close();
      });
    });

    tearDown(() => server.close(force: true));

    test('discovers, signs in, refreshes and lists books', () async {
      final saved = <PercolateSession?>[];
      final api = PercolateApi(onSession: saved.add);
      expect((await api.discover('$base/')).name, 'Home');
      await api.verifyCode('a@b.c', '123456');
      final books = await api.books();
      expect(books.single.authors, 'Herbert');
      expect(seen.last, 'POST /rest/v1/rpc/my_books Bearer second');
      expect(saved.map((s) => s?.accessToken), ['first', 'second']);
    });

    test("shows the server's own words for a problem", () async {
      final api = PercolateApi();
      await api.discover(base);
      expect(
        () => api.redeemInvite('x', 'y', 'z'),
        throwsA(
          isA<PercolateException>().having(
            (e) => e.message,
            'message',
            "you're not allowed to do that",
          ),
        ),
      );
    });
  });

  test('a series stays together and in order', () {
    PercolateBook book(String title, [String? series, num? n]) =>
        PercolateBook.fromJson({
          'id': title,
          'title': title,
          'book_series': [
            if (series != null)
              {
                'sequence': n,
                'series': {'name': series},
              },
          ],
        });
    final books = [
      book('Zed'),
      book('Second', 'Saga', 2),
      book('Apple'),
      book('First', 'Saga', 1),
    ]..sort(PercolateBook.inOrder);
    expect(
      [for (final b in books) b.title],
      ['Apple', 'First', 'Second', 'Zed'],
    );
    expect(books[1].seriesLabel, 'Saga #1');
  });

  test("a book's tags are the words stored with it", () {
    final book = PercolateBook.fromJson({
      'id': '1',
      'title': 'Zed',
      'book_tags': [
        {'tag': 'cozy'},
        {'tag': 'horror'},
      ],
    });
    expect(book.tags, ['cozy', 'horror']);
  });
}
