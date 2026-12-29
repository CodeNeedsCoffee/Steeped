import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_book.dart';
import 'package:steeped/features/percolate/percolate_signin.dart';
import 'package:steeped/features/percolate/percolate_book_menu.dart';
import 'package:steeped/features/percolate/percolate_controls.dart';
import 'package:steeped/features/percolate/percolate_desk.dart';
import 'package:steeped/features/percolate/percolate_finished.dart';
import 'package:steeped/features/percolate/percolate_library.dart';
import 'package:steeped/features/percolate/percolate_list.dart';
import 'package:steeped/features/percolate/percolate_notices.dart';
import 'package:steeped/features/percolate/percolate_shelves.dart';
import 'package:steeped/features/percolate/percolate_social.dart';
import 'package:steeped/features/percolate/percolate_upload.dart';

import 'fake_server.dart';

const _books = [
  PercolateBook(
    id: 'a',
    title: 'Dune',
    authors: 'Herbert',
    hasAudio: true,
    series: 'Dune',
    sequence: 1,
    narrators: 'Simon Vance',
    duration: Duration(hours: 2),
  ),
  PercolateBook(
    id: 'b',
    title: 'Emma',
    authors: 'Austen',
    hasAudio: true,
    duration: Duration(hours: 1),
  ),
  PercolateBook(
    id: 'c',
    title: 'Dune Messiah',
    authors: 'Herbert',
    hasAudio: true,
    series: 'Dune',
    sequence: 2,
  ),
];

Map<String, Object?> _row(String id, String title) => {
  'id': id,
  'title': title,
  'media_files': [
    {'kind': 'audio', 'mime_type': 'audio/mp4'},
  ],
};

Map<String, Object?> _tbr(List<String> books) => {
  'id': 't',
  'name': 'To be Read',
  'scope': 'private',
  'kind': 'tbr',
  'playlist_items': [
    // the server may answer in any order
    for (final (i, b) in books.indexed.toList().reversed)
      {'book_id': b, 'ordinal': i * 2},
  ],
};

FakeServer _server([Map<String, Object?> more = const {}]) => FakeServer({
  '/rest/v1/books': [_row('a', 'Dune'), _row('b', 'Emma'), _row('c', 'Kim')],
  ...more,
});

Future<PercolateDesk> _show(
  WidgetTester tester,
  FakeServer server,
  Widget Function(PercolateApi api) page,
) async {
  tester.view.physicalSize = const Size(900, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = fakeApi(server);
  await tester.pumpWidget(app(page(api), api: api));
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(Navigator).first),
  ).read(percolateDeskProvider);
}

void main() {
  test('an invite address pasted as the server is taken apart', () {
    expect(percolateInviteLink('https://b.test/invite#AB-12'), (
      server: 'https://b.test',
      code: 'AB-12',
    ));
    expect(percolateInviteLink(' https://b.test:81/x/invite/#c '), (
      server: 'https://b.test:81/x',
      code: 'c',
    ));
    for (final other in [
      'b.test',
      'steeped://app/invite#c',
      'https://b.test',
      'https://b.test/invite',
    ]) {
      expect(percolateInviteLink(other), isNull);
    }
  });

  group('the to-be-read list', () {
    test('is read in order, apart from the shelves', () async {
      final api = fakeApi(
        FakeServer({
          '/rest/v1/playlists': [
            _tbr(['b', 'a']),
            {
              'id': 's',
              'name': 'Summer',
              'scope': 'friends',
              'kind': 'shelf',
              'playlist_items': <Object>[],
            },
          ],
        }),
      );
      expect((await api.toBeRead())!.books, ['b', 'a']);
      expect((await api.shelves()).single.name, 'Summer');
      expect(api.hasToBeRead, isTrue);
    });

    test('is left out on a server without one', () async {
      final server = FakeServer();
      server.answers['/rest/v1/playlists'] = (RequestOptions o) =>
          '${o.uri.queryParameters['select']}'.contains('kind')
          ? const Refused(400)
          : [
              {
                'id': 's',
                'name': 'Summer',
                'scope': 'private',
                'playlist_items': <Object>[],
              },
            ];
      final api = fakeApi(server);
      expect(await api.toBeRead(), isNull);
      expect(api.hasToBeRead, isFalse);
      expect((await api.shelves()).single.name, 'Summer');
    });

    testWidgets('moves a book to the top and takes one out', (tester) async {
      final server = _server({
        '/rest/v1/playlists': [
          _tbr(['a', 'b', 'c']),
        ],
      });
      await _show(
        tester,
        server,
        (api) => PercolateListScreen.toBeRead(api: api),
      );
      expect(
        tester.getTopLeft(find.text('Dune')).dy,
        lessThan(tester.getTopLeft(find.text('Emma')).dy),
      );
      expect(find.text('Start with Dune'), findsOneWidget);

      await tester.tap(find.byTooltip('More').at(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to the top'));
      await tester.pumpAndSettle();
      expect(server.last('POST', '/rest/v1/rpc/reorder_playlist').body, {
        'p_playlist': 't',
        'p_books': ['c', 'a', 'b'],
      });

      await tester.drag(find.text('Emma'), const Offset(-800, 0));
      await tester.pumpAndSettle();
      // the request leaves after the row has closed up, with no frame to wait on
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle(); // the message with Undo slides in
      expect(server.last('POST', '/rest/v1/rpc/to_be_read').body, {
        'p_book': 'b',
        'p_on': false,
        'p_top': false,
      });
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(
        (server.last('POST', '/rest/v1/rpc/to_be_read').body! as Map)['p_on'],
        isTrue,
      );
    });

    testWidgets('an empty one offers the library', (tester) async {
      final server = _server({
        '/rest/v1/playlists': [_tbr(const [])],
      });
      await _show(
        tester,
        server,
        (api) => PercolateListScreen.toBeRead(api: api),
      );
      await tester.tap(find.text('Add from your library'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Emma'));
      await tester.tap(find.text('Kim'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add 2 books'));
      await tester.pumpAndSettle();
      expect(
        [
          for (final s in server.sent)
            if (s.path == '/rest/v1/rpc/to_be_read') (s.body! as Map)['p_book'],
        ],
        ['b', 'c'],
      );
    });

    testWidgets('is a button on the book page', (tester) async {
      final server = _server({
        '/rest/v1/playlists': [_tbr(const [])],
      });
      final desk = await _show(
        tester,
        server,
        (api) => PercolateBookScreen(api: api, book: _books.first),
      );
      expect(find.text('Add to To be Read'), findsNothing);
      desk.toBeRead.value = const [];
      await tester.pumpAndSettle();
      server.answers['/rest/v1/playlists'] = [
        _tbr(['a']),
      ];
      await tester.tap(find.text('Add to To be Read'));
      await tester.pumpAndSettle();
      expect(find.text('On your To be Read list'), findsWidgets);
      expect(find.text('Undo'), findsOneWidget);
    });
  });

  group('finished', () {
    test('uses the call for it', () async {
      final server = FakeServer();
      await fakeApi(server).setFinished('a', true);
      expect(server.changes.single.path, '/rest/v1/rpc/set_finished');
    });

    test('an older server is told by the place', () async {
      final server = FakeServer({
        '/rest/v1/rpc/set_finished': const Refused(404),
        '/rest/v1/rpc/start_over': const Refused(404),
        '/rest/v1/progress': [
          {
            'medium': 'audio',
            'position_ms': 5000,
            'locator': null,
            'percent': 40,
          },
        ],
      });
      final api = fakeApi(server);
      await api.setFinished('a', true);
      final sent = server.last('POST', '/rest/v1/rpc/save_progress').body!;
      expect((sent as Map)['p_percent'], 100);
      expect(sent['p_position_ms'], 5000);

      await api.startOver('a');
      expect(server.changes.last.method, 'DELETE');
      expect(server.changes.last.query['book_id'], 'eq.a');
    });

    test('the next in the series is the first one not finished', () {
      expect(percolateNextInSeries(_books[0], _books, const {})?.id, 'c');
      expect(
        percolateNextInSeries(_books[0], _books, const {'c': 100}),
        isNull,
      );
      expect(percolateNextInSeries(_books[1], _books, const {}), isNull);
    });
  });

  testWidgets('held down, a book opens its menu', (tester) async {
    final server = _server();
    await _show(
      tester,
      server,
      (api) => Scaffold(
        body: Center(
          child: PercolateHold(book: _books.first, child: const Text('here')),
        ),
      ),
    );
    await tester.longPress(find.text('here'));
    await tester.pumpAndSettle();
    expect(find.text('Listen'), findsOneWidget);
    await tester.tap(find.text('Mark finished'));
    await tester.pumpAndSettle();
    expect(server.last('POST', '/rest/v1/rpc/set_finished').body, {
      'p_book': 'a',
      'p_finished': true,
    });
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(server.last('POST', '/rest/v1/rpc/set_finished').body, {
      'p_book': 'a',
      'p_finished': false,
    });
  });

  group('the library', () {
    test('is read in parts, showing what has come so far', () async {
      // a server from before it sent the list in one answer
      final server = FakeServer({'/rest/v1/rpc/my_books': const Refused(404)});
      server.answers['/rest/v1/books'] = (RequestOptions o) {
        final from = int.parse(o.uri.queryParameters['offset']!);
        return [
          for (var i = from; i < 700 && i < from + 500; i++)
            _row('$i', 'Book $i'),
        ];
      };
      var first = 0;
      final all = await fakeApi(server).books(soFar: (b) => first = b.length);
      expect(first, 500);
      expect(all, hasLength(700));
    });

    test('finds narrators, and filters what is finished or listed', () {
      List<String> ids(List<PercolateBook> b) => [for (final x in b) x.id];
      expect(ids(percolateFiltered(_books, search: 'vance')), ['a']);
      expect(
        ids(
          percolateFiltered(
            _books,
            filters: {PercolateFilter.finished},
            percents: const {'b': 100, 'a': 20},
          ),
        ),
        ['b'],
      );
      expect(
        ids(
          percolateFiltered(
            _books,
            filters: {PercolateFilter.toBeRead},
            toBeRead: const ['c'],
          ),
        ),
        ['c'],
      );
    });

    testWidgets('comes back the way it was left', (tester) async {
      var shown = true;
      late StateSetter set;
      await _show(
        tester,
        _server(),
        (api) => Scaffold(
          body: StatefulBuilder(
            builder: (context, s) {
              set = s;
              return shown
                  ? PercolateLibrary(
                      api: api,
                      books: _books,
                      downloaded: const {},
                      onOpen: (_) {},
                    )
                  : const SizedBox();
            },
          ),
        ),
      );
      double y(String title) => tester
          .getTopLeft(
            find.byWidgetPredicate((w) => w is Tooltip && w.message == title),
          )
          .dy;
      double x(String title) => tester
          .getTopLeft(
            find.byWidgetPredicate((w) => w is Tooltip && w.message == title),
          )
          .dx;
      bool before(String a, String b) =>
          y(a) < y(b) || (y(a) == y(b) && x(a) < x(b));
      expect(before('Dune', 'Emma'), isTrue);

      Future<void> sort() async {
        await tester.tap(find.text('Sort'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Title').last);
        await tester.pumpAndSettle();
      }

      // the same order chosen again turns round
      await sort();
      expect(before('Emma', 'Dune'), isTrue);

      set(() => shown = false);
      await tester.pumpAndSettle();
      set(() => shown = true);
      await tester.pumpAndSettle();
      expect(before('Emma', 'Dune'), isTrue);
    });
  });

  testWidgets('a notice goes to what it is about', (tester) async {
    final server = _server({
      '/rest/v1/notifications': [
        {
          'event': 'friend.request',
          'data': {'name': 'Ada'},
          'created_at': '2026-12-20T10:00:00Z',
          'read_at': null,
        },
      ],
    });
    final desk = await _show(
      tester,
      server,
      (api) => PercolateNoticesScreen(api: api),
    );
    (int, bool)? went;
    desk.show = (tab, {friends = false}) => went = (tab, friends);
    await tester.tap(find.textContaining('Ada'));
    await tester.pumpAndSettle();
    expect(went, (2, true));
  });

  testWidgets('a bookmark shows its chapter and takes a note', (tester) async {
    final server = _server({
      '/rest/v1/chapters': [
        {'title': 'One', 'start_ms': 0},
        {'title': 'Two', 'start_ms': 60000},
      ],
      '/rest/v1/bookmarks': [
        {'id': 'm', 'position_ms': 90000, 'note': null},
      ],
    });
    await _show(
      tester,
      server,
      (api) => PercolateBookmarksScreen(api: api, book: _books.first),
    );
    expect(find.text('Two'), findsOneWidget);
    await tester.tap(find.byTooltip('Note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'the duel');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(server.last('PATCH', '/rest/v1/bookmarks').body, {
      'note': 'the duel',
    });
  });

  testWidgets("a wish that arrived goes on the list, a friend's can be mine", (
    tester,
  ) async {
    final server = _server({
      '/rest/v1/wishlist_items': [
        for (final (id, who, title) in [
          ('w', 'me', 'Emma'),
          ('x', 'them', 'Ulysses'),
        ])
          {
            'id': id,
            'user_id': who,
            'title': title,
            'author': null,
            'format': 'audiobook',
            'scope': 'friends',
            'got_at': null,
          },
      ],
      '/rest/v1/profiles': [
        {'id': 'them', 'display_name': 'Ada'},
      ],
    });
    final desk = await _show(
      tester,
      server,
      (api) => PercolateWishesScreen(api: api),
    );
    desk.books.value = _books;
    desk.toBeRead.value = const [];
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to To be Read'));
    await tester.pumpAndSettle();
    expect(
      (server.last('POST', '/rest/v1/rpc/to_be_read').body! as Map)['p_book'],
      'b',
    );

    await tester.tap(find.text('Ulysses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I want this too'));
    await tester.pumpAndSettle();
    final wish = server.last('POST', '/rest/v1/wishlist_items').body! as Map;
    expect(wish['title'], 'Ulysses');
    expect(wish['user_id'], 'me');
  });

  testWidgets('a shelf opens on a page of its own', (tester) async {
    final server = _server({
      '/rest/v1/playlists': [
        {
          'id': 's',
          'name': 'Summer',
          'scope': 'private',
          'kind': 'shelf',
          'playlist_items': [
            {'book_id': 'b', 'ordinal': 0},
          ],
        },
      ],
    });
    await _show(tester, server, (api) => PercolateShelvesScreen(api: api));
    await tester.tap(find.text('Summer'));
    await tester.pumpAndSettle();
    expect(find.text('Emma'), findsOneWidget);
    await tester.tap(find.byTooltip('More').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Winter');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(server.last('PATCH', '/rest/v1/playlists').body, {'name': 'Winter'});
  });

  testWidgets('a shelf takes an icon, and the hint goes for good', (
    tester,
  ) async {
    final server = _server({
      '/rest/v1/playlists': [
        {
          'id': 's',
          'name': 'Summer',
          'scope': 'private',
          'kind': 'shelf',
          'icon': null,
          'playlist_items': <Object>[],
        },
      ],
    });
    await _show(tester, server, (api) => PercolateShelvesScreen(api: api));
    expect(find.textContaining('your own playlists'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.textContaining('your own playlists'), findsNothing);

    await tester.tap(find.text('Summer'));
    await tester.pumpAndSettle();
    // the hint stays away when the page is built again
    await tester.tap(find.byTooltip('More').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change icon'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Rocket'));
    await tester.pumpAndSettle();
    expect(server.last('PATCH', '/rest/v1/playlists').body, {'icon': 'rocket'});
  });

  test('the parts of a book play in the order of their numbers', () {
    expect(
      [
        for (final f in percolateInPlayOrder([
          File('x/Part 10.mp3'),
          File('x/part 2.mp3'),
          File('x/Part 1.mp3'),
        ]))
          f.uri.pathSegments.last,
      ],
      ['Part 1.mp3', 'part 2.mp3', 'Part 10.mp3'],
    );
  });

  test('a new account sends its invite with the request for a code', () async {
    final server = FakeServer();
    await fakeApi(server).requestCode('a@b.c', invite: 'xyz');
    expect(server.sent.single.body, {
      'email': 'a@b.c',
      'create_user': true,
      'data': {'invite': 'xyz'},
    });
  });
}
