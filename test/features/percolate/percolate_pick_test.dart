import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_widgets.dart';
import 'package:steeped/l10n/l10n.dart';

void main() {
  testWidgets('a long list to pick from can be searched', (tester) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                picked = await percolatePick<String>(context, [
                  for (var i = 0; i < 20; i++) ('$i', 'Book $i'),
                  ('bunny', 'Bunny, Mona Awad'),
                ]),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'awad bun');
    await tester.pumpAndSettle();
    expect(find.text('Book 1'), findsNothing);
    await tester.tap(find.text('Bunny, Mona Awad'));
    await tester.pumpAndSettle();
    expect(picked, 'bunny');
  });
}
