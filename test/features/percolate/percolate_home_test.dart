import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_covers.dart';
import 'package:steeped/features/percolate/percolate_home.dart';
import 'package:steeped/features/percolate/percolate_library.dart';

import 'fake_server.dart';

final _books = [
  PercolateBook(
    id: 'a',
    title: 'Emma',
    authors: 'Austen',
    hasEbook: true,
    ownerId: 'me',
    addedAt: DateTime(2026, 1, 1),
  ),
  PercolateBook(
    id: 'b',
    title: 'Dune',
    authors: 'Herbert, Other',
    series: 'Dune',
    hasAudio: true,
    ownerId: 'them',
    addedAt: DateTime(2026, 2, 1),
  ),
];

void main() {
  test('filters and gathers the library', () {
    expect(
      percolateFiltered(_books, formats: {PercolateFormat.audio}).single.id,
      'b',
    );
    // kinds widen, and groups narrow
    expect(
      percolateFiltered(
        _books,
        formats: {PercolateFormat.audio, PercolateFormat.ebook},
      ),
      hasLength(2),
    );
    expect(
      percolateFiltered(
        _books,
        formats: {PercolateFormat.audio},
        filters: {PercolateFilter.started},
        percents: {'a': 40},
      ),
      isEmpty,
    );
    expect(percolateFiltered(_books, search: 'aus').single.id, 'a');
    // a book nobody rated passes a narrowed spice only when asked for
    expect(percolateFiltered(_books, spice: (0, 1)), [
      for (final b in _books)
        if (b.spice != null && b.spice! <= 1) b,
    ]);
    expect(percolateFiltered(_books, spice: (0, 5), unrated: true), _books);
    expect(percolateGathered(_books, series: false).keys, [
      'Austen',
      'Herbert',
      'Other',
    ]);
    expect(percolateGathered(_books, series: true).keys, ['Dune']);
  });

  test('unmentioned sections keep their place at the end', () {
    expect(percolateSectionOrder(['friends', 'nonsense']), [
      'friends',
      'continue',
      'next',
      'new',
      'recent',
      'wishes',
    ]);
  });

  testWidgets('Home carries on first and leaves out what is hidden', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 3000);
    addTearDown(tester.view.reset);
    final server = FakeServer({
      '/rest/v1/preferences': [
        {
          'home_order': <String>[],
          'home_hidden': ['recent'],
        },
      ],
      '/rest/v1/progress': (RequestOptions options) => [
        if (options.uri.queryParameters['user_id'] == 'eq.me')
          {'user_id': 'me', 'book_id': 'a', 'percent': 40, 'finished_at': null},
      ],
    });
    PercolateBook? opened;
    await tester.pumpWidget(
      app(
        Scaffold(
          body: PercolateHome(
            api: fakeApi(server),
            books: _books,
            onOpen: (b) => opened = b,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('New for you'), findsOneWidget);
    expect(find.text('Recently added'), findsNothing);
    await tester.tap(find.text('Emma').first);
    await tester.pumpAndSettle();
    expect(opened?.id, 'a');
  });

  testWidgets('pulling Home down reads the books and the sections again', (
    tester,
  ) async {
    final server = FakeServer();
    var refreshed = 0;
    await tester.pumpWidget(
      app(
        Scaffold(
          body: PercolateHome(
            api: fakeApi(server),
            books: const [],
            onOpen: (_) {},
            onRefresh: () async => refreshed++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    int reads() =>
        server.sent.where((s) => s.path == '/rest/v1/preferences').length;
    final before = reads();
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(refreshed, 1);
    expect(reads(), before + 1);
  });

  testWidgets('the library shows covers, and series on asking', (tester) async {
    await tester.pumpWidget(
      app(
        Scaffold(
          body: PercolateLibrary(
            api: fakeApi(FakeServer()),
            books: _books,
            downloaded: const {},
            onOpen: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PercolateCell), findsNWidgets(2));
    await tester.tap(find.text('Series'));
    await tester.pumpAndSettle();
    expect(find.text('Dune, 1'), findsOneWidget);
  });
}
