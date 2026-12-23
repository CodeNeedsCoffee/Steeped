import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/core/theme/bookcase.dart';
import 'package:steeped/core/theme/bookshelf_skin.dart';
import 'package:steeped/core/theme/glass_modern_skin.dart';
import 'package:steeped/core/theme/high_contrast.dart';
import 'package:steeped/core/theme/skin.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_home.dart';
import 'package:steeped/features/percolate/percolate_library.dart';
import 'package:steeped/features/percolate/percolate_widgets.dart';

import 'fake_server.dart';

const _emma = PercolateBook(id: 'e', title: 'Emma', authors: 'Jane Austen');

void main() {
  final shelf = const BookshelfSkin().buildTheme(ThemeVariant.dark);
  final glass = const GlassModernSkin().buildTheme(ThemeVariant.dark);

  Future<void> open(
    WidgetTester tester,
    ThemeData theme,
    void Function(BuildContext) popup,
  ) async {
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => popup(context),
              child: const Text('open'),
            ),
          ),
        ),
        theme: theme,
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  void menu(BuildContext context) =>
      percolateMenu(context, 'A menu', [('Do it', () {})]);
  void ask(BuildContext context) => percolateAsk(context, 'A name');

  testWidgets('in the bookcase, sheets and dialogs are paper', (tester) async {
    await open(tester, shelf, menu);
    expect(
      find.ancestor(
        of: find.text('Do it'),
        matching: find.byType(BookcasePaper),
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    await open(tester, shelf, ask);
    final field = tester.element(find.byType(TextField));
    expect(Theme.of(field).colorScheme.surface, Bookcase.paper);
    // the cursor is dark ink, not the brass of the page behind
    expect(DefaultSelectionStyle.of(field).cursorColor, Bookcase.paperLink);
  });

  testWidgets('elsewhere they are not', (tester) async {
    await open(tester, glass, menu);
    expect(find.text('Do it'), findsOneWidget);
    expect(find.byType(BookcasePaper), findsNothing);
  });

  testWidgets('in high contrast, popups have an outline', (tester) async {
    for (final theme in [highContrast(shelf), highContrast(glass)]) {
      await tester.pumpWidget(const SizedBox());
      await open(tester, theme, ask);
      final dialog = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(Material),
            )
            .first,
      );
      expect((dialog.shape! as RoundedRectangleBorder).side.width, 1.5);

      await tester.pumpWidget(const SizedBox());
      await open(tester, theme, menu);
      final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
      expect((sheet.shape! as RoundedRectangleBorder).side.width, 1.5);
    }
  });

  testWidgets('Edit Home opens and lists the sections', (tester) async {
    final api = fakeApi(FakeServer());
    await tester.pumpWidget(
      app(
        Scaffold(
          body: PercolateHome(api: api, books: const [_emma], onOpen: (_) {}),
        ),
        api: api,
        theme: glass,
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Edit Home'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Edit Home'));
    await tester.pumpAndSettle();
    expect(find.text('Hide'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a search leaves out collections without a match', (
    tester,
  ) async {
    final api = fakeApi(
      FakeServer({
        '/rest/v1/libraries': [
          {
            'id': 'c',
            'name': 'Classics',
            'owner_id': 'me',
            'library_books': [
              {'book_id': 'e'},
            ],
          },
        ],
      }),
    );
    await tester.pumpWidget(
      app(
        Scaffold(
          body: PercolateLibrary(
            api: api,
            books: const [_emma],
            downloaded: const {},
            searching: true,
            onOpen: (_) {},
          ),
        ),
        api: api,
        theme: glass,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collections'));
    await tester.pumpAndSettle();
    expect(find.text('Classics'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Classics'), findsNothing);
    expect(
      find.text('Nothing matches. Remove a filter or try fewer words.'),
      findsOneWidget,
    );
  });
}
