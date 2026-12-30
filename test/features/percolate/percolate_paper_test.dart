import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_book.dart';
import 'package:steeped/features/percolate/percolate_covers.dart';
import 'package:steeped/features/percolate/percolate_desk.dart';
import 'package:steeped/features/percolate/percolate_home.dart';
import 'package:steeped/features/percolate/percolate_library.dart';
import 'package:steeped/features/percolate/percolate_list.dart';
import 'package:steeped/features/percolate/percolate_offline.dart';
import 'package:steeped/features/percolate/percolate_paper.dart';
import 'package:steeped/features/percolate/percolate_paper_add.dart';
import 'package:steeped/features/percolate/percolate_profile.dart';
import 'package:steeped/features/percolate/percolate_social.dart';
import 'package:steeped/features/percolate/percolate_titles.dart';
import 'package:steeped/l10n/gen/app_localizations_en.dart';

import 'fake_server.dart';

const _rpc = '/rest/v1/rpc';

const _audio = PercolateBook(
  id: 'dune-a',
  title: 'Dune',
  authors: 'Frank Herbert',
  workId: 'dune',
  ownerId: 'me',
  hasAudio: true,
  duration: Duration(hours: 21),
);
const _paper = PercolateBook(
  id: 'dune-p',
  title: 'Dune',
  authors: 'Frank Herbert',
  workId: 'dune',
  ownerId: 'me',
  isPaper: true,
  pages: 400,
);
const _comic = PercolateBook(
  id: 'saga',
  title: 'Saga',
  authors: 'Vaughan',
  workId: 'saga',
  ownerId: 'me',
  isComic: true,
);
const _all = [_audio, _paper, _comic];

Map<String, Object?> _row(PercolateBook b) => {
  'id': b.id,
  'title': b.title,
  'work_id': b.workId,
  'owner_id': b.ownerId,
  'is_paper': b.isPaper,
  'page_count': b.pages,
  'duration_ms': b.hasAudio ? b.duration.inMilliseconds : null,
  'media_files': [
    if (b.hasAudio) {'kind': 'audio', 'mime_type': 'audio/mpeg'},
    if (b.isComic)
      {'kind': 'ebook', 'mime_type': 'application/vnd.comicbook+zip'},
  ],
  'book_people': [
    {
      'role': 'author',
      'people': {'name': b.authors},
    },
  ],
};

/// The library as the server tells it.
Map<String, Object?> _served(List<PercolateBook> books) => {
  '$_rpc/my_books': [
    for (final b in books)
      if (!b.isPaper) _row(b),
  ],
  '$_rpc/my_paper_books': [
    for (final b in books)
      if (b.isPaper) _row(b),
  ],
};

/// [child] with the desk already knowing [books].
Widget _with(
  PercolateApi api,
  Widget child, {
  List<PercolateBook> books = _all,
  Map<String, double> percents = const {},
  List<String> recent = const [],
}) => app(
  Consumer(
    builder: (context, ref, _) {
      ref.read(percolateDeskProvider)
        ..books.value = books
        ..percents.value = percents
        ..recent = recent;
      return child;
    },
  ),
  api: api,
);

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 3000);
  tester.view.devicePixelRatio = 1.5;
  addTearDown(tester.view.reset);
}

/// A page with one button that asks how far I am.
Widget _asks(PercolateApi api, PercolateBook book) => _with(
  api,
  Scaffold(
    body: Consumer(
      builder: (context, ref, _) => TextButton(
        onPressed: () => percolateStart(context, ref, book),
        child: const Text('go'),
      ),
    ),
  ),
);

Finder _field(String label) => find.widgetWithText(TextField, label);

Map<dynamic, dynamic> _body(FakeServer server, String call) =>
    server.last('POST', '$_rpc/$call').body! as Map;

void main() {
  group('a title', () {
    test('counts once, in the copy used last', () {
      final titles = PercolateTitles(
        _all,
        percents: {'dune-a': 80, 'dune-p': 30},
        recent: ['dune-p', 'dune-a'],
      );
      expect(titles.once(_all).map((b) => b.id), ['dune-p', 'saga']);
      expect(titles.formats(_audio), {
        PercolateFormat.audio,
        PercolateFormat.paper,
      });
      expect(titles.percents['dune-a'], 30, reason: 'where I was last');
      expect(titles.withCopies(['dune-a']), {'dune-a', 'dune-p'});
    });

    test('is finished once a copy is', () {
      final titles = PercolateTitles(
        _all,
        percents: {'dune-a': 100, 'dune-p': 30},
        recent: ['dune-p', 'dune-a'],
      );
      expect(titles.percents['dune-p'], 100);
    });

    test('never opened shows the copy with most to offer', () {
      expect(PercolateTitles(_all).once([_paper, _audio]).single, _audio);
    });

    test('sorts by the time it takes, heard or read', () {
      expect(_audio.length, const Duration(hours: 21));
      expect(_paper.length.inMinutes, 400 * 60 ~/ 31);
      expect(_comic.length, Duration.zero);
    });
  });

  test('an ISBN is known by its check digit', () {
    expect(percolateIsbn('978-0-441-17271-9'), '9780441172719');
    expect(percolateIsbn('0 441 17271 7'), '0441172717');
    expect(percolateIsbn('080442957x'), '080442957X');
    expect(percolateIsbn('9780441172718'), isNull);
    expect(percolateIsbn('Dune 2'), isNull);
    expect(percolateIsbn('1984'), isNull);
  });

  test('what is left of a paper book is said in pages', () {
    final l10n = AppLocalizationsEn();
    expect(percolateLeft(l10n, _paper, 25), 'Page 100 of 400');
    expect(percolateLeft(l10n, _comic, 25), '25%');
  });

  group('the library', () {
    Future<void> show(WidgetTester tester, List<PercolateBook> books) async {
      _tall(tester);
      await tester.pumpWidget(
        _with(
          fakeApi(FakeServer()),
          Scaffold(
            body: PercolateLibrary(
              api: fakeApi(FakeServer()),
              books: books,
              downloaded: const {},
              onOpen: (_) {},
              onUpload: () {},
              onPaper: () {},
            ),
          ),
          books: books,
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows a title once, and narrows by format', (tester) async {
      await show(tester, _all);
      expect(find.byType(PercolateCell), findsNWidgets(2));
      expect(
        find.bySemanticsLabel(RegExp('Dune.*Audiobook.*Paper book')),
        findsWidgets,
      );

      await tester.tap(find.text('Filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Paper'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show books'));
      await tester.pumpAndSettle();
      expect(find.text('Filter (1)'), findsOneWidget);
      expect(
        tester.widget<PercolateCell>(find.byType(PercolateCell)).book.id,
        'dune-p',
      );
    });

    testWidgets('has no formats to pick when all is one format', (
      tester,
    ) async {
      await show(tester, [_audio]);
      expect(
        find.descendant(
          of: find.byType(PercolateLibrary),
          matching: find.text('Paper'),
        ),
        findsNothing,
      );
      expect(
        tester.widget<PercolateCell>(find.byType(PercolateCell)).formats,
        isEmpty,
      );
    });

    testWidgets('asks what to add', (tester) async {
      await show(tester, _all);
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      expect(find.text('Add a paper book'), findsOneWidget);
    });
  });

  group('saying how far I am', () {
    Future<FakeServer> open(
      WidgetTester tester,
      PercolateBook book, {
      Map<String, Object?> answers = const {},
    }) async {
      final server = FakeServer({..._served(_all), ...answers});
      await tester.pumpWidget(_asks(fakeApi(server), book));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      return server;
    }

    const place = {
      'GET /rest/v1/progress': [
        {
          'book_id': 'dune-p',
          'percent': 25,
          'locator': '100',
          'medium': 'paper',
          'recorded_at': '2026-12-20T10:00:00Z',
        },
      ],
    };

    testWidgets('by the page, with the time it took', (tester) async {
      final server = await open(tester, _paper, answers: place);
      expect(find.textContaining('Last time: page 100 of 400'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(_field("Page you've reached"))
            .controller!
            .selection,
        const TextSelection(baseOffset: 0, extentOffset: 3),
      );
      await tester.enterText(_field("Page you've reached"), '140');
      await tester.enterText(_field('Minutes spent, if you like'), '45');
      await tester.pump();
      expect(find.text('Page 140 of 400 · 35%'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final said = _body(server, 'log_paper');
      expect(said['p_book'], 'dune-p');
      expect(said['p_page'], 140);
      expect(said['p_percent'], 35);
      expect(said['p_minutes'], 45);
      expect(find.text("Saved. You're at 35%."), findsOneWidget);
    });

    testWidgets('by the pages read today', (tester) async {
      final server = await open(tester, _paper, answers: place);
      await tester.tap(find.text('Today'));
      await tester.pump();
      await tester.enterText(_field('Pages read today'), '20');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(_body(server, 'log_paper')['p_page'], 120);
    });

    testWidgets('never past the last page', (tester) async {
      final server = await open(tester, _paper, answers: place);
      await tester.enterText(_field("Page you've reached"), '401');
      await tester.pump();
      await tester.tap(find.text('Save'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(server.sent.where((s) => s.path.endsWith('log_paper')), isEmpty);
    });

    testWidgets('asks for the last page once', (tester) async {
      const unknown = PercolateBook(
        id: 'x',
        title: 'Emma',
        authors: '',
        ownerId: 'me',
        isPaper: true,
      );
      final server = await open(tester, unknown);
      expect(find.text('Page'), findsNothing);
      await tester.enterText(_field('Last page of the story'), '200');
      await tester.pump();
      await tester.tap(find.text('Page'));
      await tester.pump();
      await tester.enterText(_field("Page you've reached"), '50');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(server.last('PATCH', '/rest/v1/books').body, {'page_count': 200});
      expect(_body(server, 'log_paper')['p_percent'], 25);
    });

    testWidgets('finished asks what is next', (tester) async {
      final server = await open(tester, _paper, answers: place);
      await tester.tap(find.text('I finished it'));
      await tester.pumpAndSettle();
      expect(_body(server, 'log_paper')['p_percent'], 100);
      expect(find.textContaining('Rate'), findsOneWidget);
    });
  });

  test('out of reach, a paper book is added and logged all the same', () async {
    final dir = await Directory.systemTemp.createTemp('paper');
    addTearDown(() => dir.delete(recursive: true));
    final up = {
      ..._served([_audio]),
      '/rest/v1/progress': <Object>[],
    };
    final server = FakeServer(up);
    final api = fakeApi(server)
      ..offlineStore = PercolateOffline(
        () async => File('${dir.path}/offline.json'),
      );
    await api.books();
    await api.myReading();
    for (final path in [
      ...up.keys,
      '$_rpc/add_paper_book',
      '$_rpc/log_paper',
    ]) {
      server.answers[path] = const Refused(503);
    }
    final id = await api.addPaper(book: 'dune-a', pages: 400, page: 100);
    await api.logPaper(id, percent: 50, page: 200, minutes: 30);

    final added = (await api.books()).singleWhere((b) => b.isPaper);
    expect((added.id, added.title, added.workId), (id, 'Dune', 'dune'));
    expect(added.pages, 400);
    expect((await api.myReading()).first.percent, 50);

    server.answers
      ..clear()
      ..addAll(up);
    server.sent.clear();
    await api.sendWaiting();
    expect(
      server.changes
          .map((s) => s.path)
          .where((p) => p.contains('paper') && !p.contains('my_')),
      ['$_rpc/add_paper_book', '$_rpc/log_paper'],
    );
    expect(_body(server, 'log_paper')['p_minutes'], 30);
  });

  group('adding a paper book', () {
    Future<FakeServer> open(
      WidgetTester tester, {
      List<PercolateBook> books = const [_audio, _comic],
      Map<String, Object?> answers = const {},
    }) async {
      _tall(tester);
      final server = FakeServer({
        ..._served(books),
        '/api/v1/features': {'lookup': true, 'paper': true},
        ...answers,
      });
      final api = fakeApi(server);
      await tester.pumpWidget(
        _with(api, PercolateAddPaperScreen(api: api), books: books),
      );
      await tester.pumpAndSettle();
      return server;
    }

    testWidgets('of a title I have keeps the story, and stays private', (
      tester,
    ) async {
      final server = await open(tester);
      await tester.enterText(_field('Title, author or ISBN'), 'dune');
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('You have the audiobook'));
      await tester.pumpAndSettle();
      expect(find.text('Show how far you are'), findsNothing);
      await tester.enterText(_field('Last page of the story'), '412');
      await tester.pump();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      final sent = _body(server, 'add_paper_book');
      expect(sent['p_book'], 'dune-a');
      expect(sent['p_pages'], 412);
      expect(sent['p_share'], isFalse);
      expect(sent.containsKey('p_title'), isFalse);
    });

    testWidgets('typed under another name can be linked to a book here', (
      tester,
    ) async {
      final server = await open(tester);
      await tester.enterText(_field('Title, author or ISBN'), 'Arrakis');
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Type it in').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Link to a book in your library'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Dune, Frank').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      final sent = _body(server, 'add_paper_book');
      expect(sent['p_book'], 'dune-a');
      expect(sent.containsKey('p_title'), isFalse);
      expect(sent['p_authors'] ?? const <Object>[], isEmpty);
    });

    testWidgets('of a title I share offers to share, before saving', (
      tester,
    ) async {
      final server = await open(
        tester,
        answers: {
          '/rest/v1/progress_shares': [
            {'with_user': 'them', 'with_group': null},
          ],
        },
      );
      await tester.enterText(_field('Title, author or ISBN'), 'dune');
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('You have the audiobook'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      await tester.tap(find.byType(SwitchListTile));
      await tester.pump();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(_body(server, 'add_paper_book')['p_share'], isFalse);
    });

    testWidgets('found at Open Library, only once asked', (tester) async {
      final server = await open(
        tester,
        answers: {
          '/api/v1/lookup': {
            'results': [
              {
                'id': 'OL1W',
                'title': 'Piranesi',
                'authors': ['Susanna Clarke'],
                'year': 2020,
                'pages': 272,
                'isbn': '9781526622426',
              },
            ],
          },
        },
      );
      await tester.enterText(_field('Title, author or ISBN'), 'piranesi');
      await tester.pumpAndSettle();
      expect(server.sent.where((s) => s.path == '/api/v1/lookup'), isEmpty);
      await tester.tap(find.text('Search Open Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Piranesi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      final sent = _body(server, 'add_paper_book');
      expect(sent['p_title'], 'Piranesi');
      expect(sent['p_authors'], ['Susanna Clarke']);
      expect(sent['p_openlibrary'], 'OL1W');
      expect(sent['p_pages'], 272);
    });

    testWidgets('an account that may not look up can still type it in', (
      tester,
    ) async {
      final server = await open(
        tester,
        answers: {'/api/v1/lookup': const Refused(403)},
      );
      await tester.enterText(_field('Title, author or ISBN'), 'My own book');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search Open Library'));
      await tester.pumpAndSettle();
      expect(find.textContaining('off for this account'), findsOneWidget);
      await tester.tap(find.text('Type it in myself'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(_body(server, 'add_paper_book')['p_title'], 'My own book');
    });

    testWidgets('typed in, asks whether it is a story already here', (
      tester,
    ) async {
      final server = await open(tester);
      await tester.enterText(_field('Title, author or ISBN'), 'x');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Type it in myself'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Title'), 'DUNE');
      await tester.pump();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(server.sent.where((s) => s.path.endsWith('add_paper_book')), []);
      await tester.tap(find.textContaining('Yes, same as Dune'));
      await tester.pumpAndSettle();
      expect(_body(server, 'add_paper_book')['p_book'], 'dune-a');
    });
  });

  testWidgets("a paper book's page logs, and turns to the other copy", (
    tester,
  ) async {
    _tall(tester);
    final server = FakeServer({
      ..._served(_all),
      '/rest/v1/books': [
        {..._row(_paper), 'description': ''},
      ],
    });
    final api = fakeApi(server);
    await tester.pumpWidget(
      _with(api, PercolateBookScreen(api: api, book: _paper, books: _all)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Log pages'), findsOneWidget);
    expect(find.textContaining('nothing'), findsNothing);
    await tester.tap(find.text('Audiobook'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<PercolateBookScreen>(find.byType(PercolateBookScreen))
          .book
          .id,
      'dune-a',
    );
  });

  testWidgets('a list narrows to a format, and starts that copy', (
    tester,
  ) async {
    _tall(tester);
    final server = FakeServer({
      ..._served(_all),
      '/rest/v1/playlists': [
        {
          'id': 't',
          'name': '',
          'scope': 'private',
          'kind': 'tbr',
          'playlist_items': [
            {'book_id': 'dune-a', 'ordinal': 0},
            {'book_id': 'saga', 'ordinal': 1},
          ],
        },
      ],
    });
    final api = fakeApi(server);
    await tester.pumpWidget(_with(api, PercolateListScreen.toBeRead(api: api)));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.drag_handle), findsNWidgets(2));
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Paper'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show books'));
    await tester.pumpAndSettle();
    expect(find.text('Saga'), findsNothing);
    expect(find.byIcon(Icons.drag_handle), findsNothing);
    await tester.tap(find.text('Start with Dune'));
    await tester.pumpAndSettle();
    expect(_field("Page you've reached"), findsOneWidget);
  });

  testWidgets("someone's shared shelf names their paper books", (tester) async {
    final server = FakeServer({
      ..._served([_comic]),
      '/rest/v1/playlists': [
        {
          'id': 's',
          'name': 'Loved',
          'scope': 'friends',
          'user_id': 'them',
          'playlist_items': [
            {'book_id': 'saga', 'ordinal': 0},
          ],
        },
      ],
      '$_rpc/shelf_paper': [
        {
          'playlist_id': 's',
          'book_id': 'theirs',
          'work_id': 'w',
          'title': 'Emma',
          'authors': 'Jane Austen',
          'ordinal': 1,
        },
      ],
    });
    final api = fakeApi(server);
    await tester.pumpWidget(
      _with(
        api,
        PercolateProfileScreen(api: api, person: 'them', name: 'Robin'),
        books: [_comic],
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Loved'), 200);
    expect(find.text('2 books'), findsOneWidget);
    await tester.tap(find.text('Loved'));
    await tester.pumpAndSettle();
    expect(find.text('Jane Austen · Paper book'), findsOneWidget);
  });

  group('a circle', () {
    Future<FakeServer> open(
      WidgetTester tester,
      List<PercolateBook> books,
    ) async {
      _tall(tester);
      final server = FakeServer({
        ..._served(books),
        '/rest/v1/group_books': [
          {
            'work_id': 'dune',
            'works': {'title': 'Dune'},
          },
        ],
        '/rest/v1/group_checkpoints': [
          {'id': 'k', 'label': 'Part one', 'pct': 50},
        ],
      });
      final api = fakeApi(server);
      api.hasPaper = true;
      await tester.pumpWidget(
        _with(
          api,
          PercolateCircleScreen(
            api: api,
            circle: const PercolateCircle(
              id: 'c',
              name: 'Sand',
              open: false,
              joined: true,
              owned: false,
            ),
          ),
          books: books,
        ),
      );
      await tester.pumpAndSettle();
      return server;
    }

    testWidgets('marks a checkpoint read on paper', (tester) async {
      final server = await open(tester, [_paper]);
      expect(
        find.textContaining('About page 200 in your copy'),
        findsOneWidget,
      );
      await tester.tap(find.text("I've read this far"));
      await tester.pumpAndSettle();
      expect(_body(server, 'log_paper')['p_percent'], 50);
      expect(_body(server, 'log_paper')['p_page'], 200);
    });

    testWidgets('lets me join in on paper, seen by the circle', (tester) async {
      final server = await open(tester, []);
      await tester.tap(find.text('I have it on paper'));
      await tester.pumpAndSettle();
      expect(find.text('To Sand'), findsOneWidget);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      final sent = _body(server, 'add_paper_book');
      expect(sent['p_work'], 'dune');
      expect(sent['p_share'], isTrue);
      expect(sent['p_circle'], 'c');
    });
  });
}
