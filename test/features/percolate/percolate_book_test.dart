import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_book.dart';

import 'fake_server.dart';

FakeServer _server(String owner) => FakeServer({
  '/rest/v1/books': [
    {'title': 'Dune', 'owner_id': owner, 'spice': 1, 'lendable': true},
  ],
  '/rest/v1/rpc/book_age': [
    {'suggested': 12, 'effective': 12},
  ],
  '/rest/v1/content_warnings': [
    {'slug': 'violence', 'label': 'Violence'},
    {'slug': 'death', 'label': 'Death and grief'},
  ],
  '/rest/v1/book_warnings': [
    {'warning': 'violence'},
  ],
  '/rest/v1/rating_suggestions': [
    {'id': 's1', 'warning': 'death', 'spice': null},
  ],
});

const _book = PercolateBook(id: 'b', title: 'Dune', authors: 'Herbert');

Future<void> _open(WidgetTester tester, FakeServer server) async {
  tester.view.physicalSize = const Size(900, 6000);
  addTearDown(tester.view.reset);
  final api = fakeApi(server);
  await tester.pumpWidget(
    app(
      PercolateBookScreen(api: api, book: _book),
      api: api,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the menu is off until the book has loaded', (tester) async {
    final server = _server('me');
    final details = server.answers['/rest/v1/books'];
    server.answers['/rest/v1/books'] = (Object? _) =>
        throw DioException.connectionError(
          requestOptions: RequestOptions(),
          reason: 'offline',
        );
    await _open(tester, server);
    bool on() =>
        tester
            .widget<IconButton>(
              find.ancestor(
                of: find.byIcon(Icons.more_vert),
                matching: find.byType(IconButton),
              ),
            )
            .onPressed !=
        null;
    expect(on(), isFalse);

    server.answers['/rest/v1/books'] = details;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(on(), isTrue);
  });

  testWidgets('a bookmark with nothing written still shows under Notes', (
    tester,
  ) async {
    final server = _server('me');
    server.answers['/rest/v1/bookmarks'] = [
      {'id': 'm1', 'user_id': 'me', 'note': null, 'position_ms': 3723000},
      {'id': 'm2', 'user_id': 'them', 'note': null, 'position_ms': 1000},
    ];
    await _open(tester, server);
    await tester.tap(find.text('Notes'));
    await tester.pumpAndSettle();
    expect(find.text('Bookmark at 1:02:03'), findsOneWidget);
    // someone else's bare bookmark says nothing, and there is nothing to share
    expect(find.textContaining('Bookmark at'), findsOneWidget);
    expect(find.text('Share'), findsNothing);
  });

  testWidgets('a reader sees warnings only on asking, and can suggest', (
    tester,
  ) async {
    final server = _server('someone');
    await _open(tester, server);
    expect(find.text('12+'), findsOneWidget);
    expect(find.text('Violence'), findsNothing);
    expect(find.text('Edit details'), findsNothing);
    await tester.tap(find.text('Warnings'));
    await tester.pumpAndSettle();
    expect(find.text('Violence'), findsOneWidget);

    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suggest a warning or spice level'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Death and grief'));
    await tester.pumpAndSettle();
    expect(server.last('POST', '/rest/v1/rating_suggestions').body, {
      'book_id': 'b',
      'user_id': 'me',
      'warning': 'death',
    });
  });

  testWidgets('the owner decides suggestions and edits details', (
    tester,
  ) async {
    final server = _server('me');
    await _open(tester, server);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(server.last('POST', '/rest/v1/rpc/decide_suggestion').body, {
      'p_id': 's1',
      'p_approve': true,
    });

    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage this book'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit details'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Dune 2');
    await tester.tap(find.text('Death and grief'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      (server.last('PATCH', '/rest/v1/books').body! as Map)['title'],
      'Dune 2',
    );
    expect(server.last('POST', '/rest/v1/book_warnings').body, {
      'book_id': 'b',
      'warning': 'death',
    });
  });

  testWidgets('the owner edits who wrote a book, and only what changed', (
    tester,
  ) async {
    final server = _server('me');
    await _open(tester, server);
    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manage this book'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit details'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Authors, one per line'),
      'Frank Herbert\nMartin Luther King, Jr.',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(server.last('POST', '/rest/v1/rpc/set_book_credits').body, {
      'p_book': 'b',
      'p_authors': ['Frank Herbert', 'Martin Luther King, Jr.'],
    });
  });

  test('credits are asked for by the columns the server has', () async {
    final server = FakeServer({
      '/rest/v1/books': [
        {
          'book_people': [
            {
              'role': 'narrator',
              'ordinal': 1,
              'people': {'name': 'Second'},
            },
            {
              'role': 'narrator',
              'ordinal': 0,
              'people': {'name': 'First'},
            },
          ],
          'book_series': <Object>[],
        },
      ],
    });
    final credits = await fakeApi(server).bookCredits('b');
    expect(credits.narrators, ['First', 'Second']);
    expect(server.sent.last.query['select'], contains('ordinal'));
  });
}
