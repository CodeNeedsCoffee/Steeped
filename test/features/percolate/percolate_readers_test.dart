import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_readers.dart';

import 'fake_server.dart';

const _everything = {
  'kindle': {'available': true, 'from_address': 'books@p.test'},
  'koreader': {'server_path': '/koreader'},
  'lookup': true,
  'convert': true,
};

void main() {
  test('a server without the extras offers none', () async {
    final can = await fakeApi(FakeServer()).features();
    expect(
      (can.kindleFrom, can.koreaderPath, can.lookup, can.convert),
      (null, null, false, false),
    );
  });

  test('a lookup that could not ask says why', () async {
    final api = fakeApi(
      FakeServer({
        '/api/v1/books/b/lookup': {
          'results': <Object>[],
          'problems': ["Open Library couldn't be asked just now"],
        },
      }),
    );
    expect(api.lookup('b', title: 'Dune'), throwsA(isA<PercolateException>()));
  });

  testWidgets('a Kindle address and an e-reader login are set up', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    addTearDown(tester.view.reset);
    final server = FakeServer({
      '/api/v1/features': _everything,
      'GET /api/v1/koreader': {'readers': <Object>[]},
      'POST /api/v1/koreader': {'username': 'quill', 'password': 'hunter'},
      '/rest/v1/ebook_deliveries': [
        {
          'status': 'failed',
          'error': 'too large',
          'media_files': {
            'books': {'title': 'Dune'},
          },
        },
      ],
    });
    await tester.pumpWidget(app(PercolateReadersScreen(api: fakeApi(server))));
    await tester.pumpAndSettle();
    expect(find.text('Not sent: too large'), findsOneWidget);
    expect(find.textContaining('books@p.test'), findsOneWidget);

    Future<void> type(String entry, String text) async {
      await tester.tap(find.text(entry));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), text);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    await type("Your Kindle's email address", 'me@example.com');
    expect(server.changes, isEmpty);
    await type("Your Kindle's email address", 'me@kindle.com');
    expect(server.last('POST', '/rest/v1/kindle_targets').body, {
      'user_id': 'me',
      'kindle_email': 'me@kindle.com',
    });

    await type('Add an e-reader', 'Kobo');
    expect(server.last('POST', '/api/v1/koreader').body, {'name': 'Kobo'});
    expect(find.textContaining('https://p.test/koreader'), findsOneWidget);
  });

  test('the server notice is empty when the server cannot say', () async {
    final api = fakeApi(
      FakeServer({
        '/rest/v1/rpc/server_notice': {
          'notice': ' Down Sunday ',
          'contact': '',
        },
      }),
    );
    expect(await api.serverNotice(), (notice: 'Down Sunday', contact: ''));
    expect(await fakeApi(FakeServer()).serverNotice(), (
      notice: '',
      contact: '',
    ));
  });
}
