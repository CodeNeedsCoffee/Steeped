import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_book.dart';
import 'package:steeped/features/percolate/percolate_desk.dart';
import 'package:steeped/features/percolate/percolate_models.dart';
import 'package:steeped/features/percolate/percolate_titles.dart';

import 'fake_server.dart';

void main() {
  PercolateBook copy(String id, {DateTime? main}) => PercolateBook(
    id: id,
    title: id,
    authors: '',
    narrators: '',
    workId: 'w',
    hasEbook: true,
    preferredAt: main,
  );

  test('the main copy is the one shown, to whoever can open it', () {
    final old = copy('old', main: DateTime(2026));
    final main = copy('main', main: DateTime(2027));
    final other = copy('other');
    // even where another was read last
    final titles = PercolateTitles([old, main, other], recent: ['other']);
    expect(titles.once([old, main, other]).single.id, 'main');
    // without access to it, the next one chosen, and then any
    expect(PercolateTitles([old, other]).once([old, other]).single.id, 'old');
    expect(PercolateTitles([other]).once([other]).single.id, 'other');
    // a title is never hidden where the main copy is filtered out
    expect(titles.once([other]).single.id, 'other');
  });

  testWidgets('two copies are joined, and the main one asked for', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    var joined = false;
    Map<String, Object?> row(String id, String title) => {
      'id': id,
      'title': title,
      'owner_id': 'me',
      'work_id': joined ? 'one' : id,
      'media_files': [
        {'kind': 'ebook', 'mime_type': 'application/epub+zip'},
      ],
    };
    final server = FakeServer({
      '/rest/v1/rpc/my_books': (_) => [
        row('a', 'Magic'),
        row('b', 'Magic (2018)'),
      ],
      '/rest/v1/books': [
        {...row('a', 'Magic'), 'description': ''},
      ],
      '/rest/v1/rpc/set_paper_story': (_) {
        joined = true;
        return null;
      },
      '/api/v1/features': {'paper': true},
    });
    final api = fakeApi(server);
    const first = PercolateBook(
      id: 'a',
      title: 'Magic',
      authors: '',
      workId: 'a',
      ownerId: 'me',
      hasEbook: true,
    );
    const second = PercolateBook(
      id: 'b',
      title: 'Magic (2018)',
      authors: '',
      workId: 'b',
      ownerId: 'me',
      hasEbook: true,
    );
    await tester.pumpWidget(
      app(
        Consumer(
          builder: (context, ref, _) {
            ref.read(percolateDeskProvider).books.value = [first, second];
            return PercolateBookScreen(
              api: api,
              book: first,
              books: const [first, second],
            );
          },
        ),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder what) async {
      await tester.tap(what);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('More'));
    await tap(find.text('Manage this book'));
    await tap(find.text('Same story as another book'));
    await tap(find.textContaining('Magic (2018)').last);
    expect(find.text('Choose the main copy'), findsOneWidget);
    await tap(find.textContaining('Magic (2018)').last);
    expect(server.last('POST', '/rest/v1/rpc/set_paper_story').body, {
      'p_book': 'a',
      'p_like': 'b',
    });
    expect(server.last('POST', '/rest/v1/rpc/set_main_copy').body, {
      'p_book': 'b',
    });
    expect(tester.takeException(), isNull);
  });
}
