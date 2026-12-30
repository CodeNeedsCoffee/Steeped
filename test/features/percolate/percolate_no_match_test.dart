import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_browse.dart';
import 'package:steeped/features/percolate/percolate_library.dart';
import 'package:steeped/features/percolate/percolate_models.dart';

import 'fake_server.dart';

void main() {
  testWidgets('a search that finds nothing leads on to the wish list', (
    tester,
  ) async {
    final server = FakeServer({
      '/api/v1/features': {'browse': true},
    });
    final api = fakeApi(server);
    await tester.pumpWidget(
      app(
        Scaffold(
          body: PercolateLibrary(
            api: api,
            books: const [
              PercolateBook(id: 'a', title: 'Dune', authors: '', narrators: ''),
            ],
            downloaded: const {},
            searching: true,
            onOpen: (_) {},
          ),
        ),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'legends and lattes');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add “legends and lattes” to your wish list'));
    await tester.pumpAndSettle();
    final found = tester.widget<PercolateBrowseScreen>(
      find.byType(PercolateBrowseScreen),
    );
    expect(found.search, 'legends and lattes');
    expect(find.text('Not here? Add it to your wish list'), findsOneWidget);
  });
}
