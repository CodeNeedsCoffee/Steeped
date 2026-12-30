import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_browse.dart';
import 'package:steeped/features/percolate/percolate_desk.dart';
import 'package:steeped/features/percolate/percolate_have.dart';
import 'package:steeped/features/percolate/percolate_social.dart';
import 'package:steeped/features/percolate/percolate_widgets.dart';

import 'fake_server.dart';

const _browse = '/api/v1/browse';
const _items = '/rest/v1/wishlist_items';

const _dune = PercolateBook(
  id: 'dune',
  title: 'Dune',
  authors: 'Frank Herbert',
  ownerId: 'me',
  hasAudio: true,
);

const _emma = {
  'ref': 'OL1W',
  'title': 'Emma',
  'author': 'Jane Austen',
  'year': 1815,
  'cover': 'https://covers.openlibrary.org/b/id/1-L.jpg',
  'formats': ['ebook', 'paperback'],
};
const _found = {
  'ref': 'a2',
  'title': 'Dune: A Novel (Unabridged)',
  'author': 'Frank Herbert',
  'formats': ['audiobook'],
};

Map<String, Object?> _wish(Map<String, Object?> more) => {
  'id': 'w1',
  'user_id': 'me',
  'title': 'Emma',
  'author': 'Jane Austen',
  'format': 'print',
  'scope': 'private',
  'got_at': null,
  ...more,
};

FakeServer _server([Map<String, Object?>? more]) => FakeServer({
  '/api/v1/features': {'browse': true},
  '$_browse/shelves': {
    'all': [
      {'id': 'week', 'title': 'This week'},
      {'id': 'broken', 'title': 'Broken shelf'},
    ],
    'comics': [
      {'id': 'comics', 'title': 'Popular comics'},
    ],
  },
  '$_browse/shelves/week': [_emma, _found],
  '$_browse/shelves/broken': const Refused(502),
  '$_browse/shelves/comics': [
    {'ref': 'e3', 'title': 'Saga', 'author': 'Vaughan', 'comic': true},
  ],
  '$_browse/search': {
    'books': [_emma],
    'missing': ['Apple Books'],
  },
  '$_browse/books/a2': _found,
  '$_browse/books/OL1W': {
    ..._emma,
    'about': 'Handsome, clever, and rich.',
    'editions': [
      {'format': 'paperback', 'isbn': '9780000000002', 'pages': 474},
      {'format': 'ebook', 'store': 'https://books.apple.com/x'},
    ],
  },
  ...?more,
});

Future<PercolateApi> _show(
  WidgetTester tester,
  FakeServer server,
  Widget Function(PercolateApi) page,
) async {
  tester.view.physicalSize = const Size(1200, 3000);
  tester.view.devicePixelRatio = 1.5;
  addTearDown(tester.view.reset);
  final api = fakeApi(server);
  await tester.pumpWidget(
    app(
      Consumer(
        builder: (context, ref, _) {
          ref.read(percolateDeskProvider).books.value = const [_dune];
          return page(api);
        },
      ),
      api: api,
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

Map<dynamic, dynamic> _sent(FakeServer server, String method) =>
    server.last(method, _items).body! as Map;

void main() {
  test('a book found elsewhere is known for the one in the library', () {
    PercolateBook book(String id, String title, String by, [String? isbn]) =>
        PercolateBook(id: id, title: title, authors: by, isbn: isbn);
    final have = PercolateHave([
      book('dune', 'Dune', 'Frank Herbert'),
      book('saga1', 'Saga: Volume 1', 'Brian K. Vaughan, Fiona Staples'),
      book('it', 'It', 'Stephen King'),
      book('emil', 'Émile', 'Jean-Jacques Rousseau'),
      book('isbn', 'Something else', 'Nobody', '0-00-000000-0'),
      book('carl', "Carl's Doomsday Scenario", 'Matt Dinniman'),
      book('potter', 'Trilogy: One', ''),
    ]);
    String? find(String title, String author, [String isbn = '']) =>
        have.find(title, author: author, isbn: isbn)?.id;
    expect(find('Dune: A Novel (Unabridged)', 'Herbert, Frank'), 'dune');
    expect(find('DUNE', 'Frank Herbert'), 'dune');
    expect(find('Dune: The Graphic Novel', 'Frank Herbert'), null);
    expect(find('Dune', 'Somebody Else'), null);
    expect(find('Dune', ''), null);
    expect(find('Dune Messiah', 'Frank Herbert'), null);
    expect(find('Saga, Volume 1', 'Brian K. Vaughan'), 'saga1');
    expect(find('Saga: Volume 2', 'Brian K. Vaughan'), null);
    expect(find('It', 'Stephen King'), 'it');
    expect(find('Emile', 'Rousseau'), 'emil');
    expect(find('Another name', 'Nobody', '9780000000002'), 'isbn');
    expect(
      find(
        'Carl’s Doomsday Scenario: Dungeon Crawler Carl, Book 2',
        'Matt Dinniman',
      ),
      'carl',
    );
    expect(find('', ''), null);
  });

  testWidgets('shelves mark what I have, and a broken one stands alone', (
    tester,
  ) async {
    final server = _server();
    final api = await _show(
      tester,
      server,
      (api) => PercolateBrowseScreen(api: api),
    );
    expect(find.text('Emma'), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('Dune.*In your library')), findsOne);
    expect(
      find.bySemanticsLabel(RegExp('Emma.*In your library')),
      findsNothing,
    );
    expect(find.text('Broken shelf'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    // what is beyond the server says nothing about the server
    expect(api.away.value, false);

    await tester.tap(find.text('Comics'));
    await tester.pumpAndSettle();
    expect(find.text('Popular comics'), findsOneWidget);
    expect(find.text('This week'), findsNothing);
  });

  testWidgets('a search says which source was silent, and back leaves it', (
    tester,
  ) async {
    final server = _server();
    await _show(tester, server, (api) => PercolateBrowseScreen(api: api));
    await tester.enterText(find.byType(TextField), 'emma & co');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(server.last('GET', '$_browse/search').query['q'], 'emma & co');
    expect(find.textContaining('Apple Books didn'), findsOneWidget);
    expect(find.text('Jane Austen, 1815'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('This week'), findsOneWidget);
  });

  testWidgets('a book is wished for in the forms picked', (tester) async {
    final server = _server();
    await _show(tester, server, (api) => PercolateBrowseScreen(api: api));
    await tester.tap(find.bySemanticsLabel(RegExp('^Emma')).first);
    await tester.pumpAndSettle();
    expect(find.text('Handsome, clever, and rich.'), findsOneWidget);
    await tester.tap(find.widgetWithText(PercolateChip, 'Ebook'));
    await tester.tap(find.widgetWithText(PercolateChip, 'Hardcover'));
    await tester.pumpAndSettle();
    server.answers['GET $_items'] = [
      _wish({
        'format': 'ebook',
        'formats': ['ebook', 'hardcover'],
        'ref': 'OL1W',
      }),
    ];
    await tester.tap(find.text('Add to wish list'));
    await tester.pumpAndSettle();
    expect(_sent(server, 'POST'), {
      'user_id': 'me',
      'title': 'Emma',
      'author': 'Jane Austen',
      'format': 'ebook',
      'scope': 'private',
      'formats': ['ebook', 'hardcover'],
      'ref': 'OL1W',
      'year': 1815,
      'cover': 'https://covers.openlibrary.org/b/id/1-L.jpg',
    });
    expect(find.text('On your wish list'), findsOneWidget);
    expect(find.text('Add to wish list'), findsNothing);

    // an edition narrows it to its own form
    await tester.tap(find.textContaining('ISBN 9780000000002'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final changed = _sent(server, 'PATCH');
    expect(changed['formats'], ['paperback']);
    expect(changed['isbn'], '9780000000002');
    expect(changed['format'], 'print');

    server.answers['GET $_items'] = <Object>[];
    await tester.tap(find.text('Take off wish list'));
    await tester.pumpAndSettle();
    expect(find.text('Add to wish list'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(_sent(server, 'POST')['ref'], 'OL1W');
  });

  testWidgets('one I have can be opened, and still be wished for', (
    tester,
  ) async {
    await _show(
      tester,
      _server(),
      (api) => PercolateFindScreen(
        api: api,
        wished: PercolateWished(api),
        book: PercolateFind.fromJson(_found),
      ),
    );
    expect(find.text('In your library'), findsOneWidget);
    expect(find.text('Open it'), findsOneWidget);
    expect(find.text('Add to wish list'), findsOneWidget);
  });

  testWidgets('the list has covers and marks where there is a book finder', (
    tester,
  ) async {
    await _show(
      tester,
      _server({
        _items: [
          _wish({'formats': <Object>[], 'ref': 'OL1W'}),
          _wish({'id': 'w2', 'title': 'Dune', 'author': 'Frank Herbert'}),
          _wish({'id': 'w3', 'title': 'Ulysses', 'user_id': 'them'}),
        ],
        '/rest/v1/profiles': [
          {'id': 'them', 'display_name': 'Ada'},
        ],
      }),
      (api) => PercolateWishesScreen(api: api),
    );
    expect(find.text('Find books'), findsOneWidget);
    expect(find.text('Jane Austen, Any format'), findsOneWidget);
    expect(find.text('Frank Herbert, Print'), findsOneWidget);
    expect(find.text('In your library'), findsOneWidget);
    expect(find.text('From others'), findsOneWidget);
    await tester.tap(find.text('Emma'));
    await tester.pumpAndSettle();
    expect(find.byType(PercolateFindScreen), findsOneWidget);
    expect(find.text('On your wish list'), findsOneWidget);
  });

  testWidgets('an older server keeps the plain list', (tester) async {
    final server = _server({
      '/api/v1/features': <String, Object>{},
      _items: (dynamic options) => '${options.uri}'.contains('formats')
          ? const Refused(400)
          : [_wish(const {})],
    });
    final api = await _show(
      tester,
      server,
      (api) => PercolateWishesScreen(api: api),
    );
    expect(find.text('Emma'), findsOneWidget);
    expect(find.text('Find books'), findsNothing);
    expect(find.text('Add'), findsOneWidget);
    expect(api.hasWishDetails, false);
  });
}
