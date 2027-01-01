import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_look.dart';
import 'package:steeped/features/percolate/percolate_notices.dart';
import 'package:steeped/l10n/l10n.dart';

class _Api extends PercolateApi {
  var marked = false;

  @override
  Future<List<PercolateNotice>> notices() async => [
    for (final event in ['friend.request', 'wish.filled', 'something.new'])
      PercolateNotice(
        event: event,
        data: const {'name': 'Ana', 'title': 'Dune', 'book_id': 'b1'},
        at: DateTime(2030),
        read: false,
      ),
  ];

  @override
  Future<void> markNoticesRead() async => marked = true;
}

void main() {
  testWidgets('notices are listed, unknown ones skipped, and marked read', (
    tester,
  ) async {
    final api = _Api();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PercolateNoticesScreen(api: api),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ana wants to be friends'), findsOneWidget);
    expect(find.text('From your wish list: Dune is here'), findsOneWidget);
    expect(find.byType(PercolateRow), findsNWidgets(2));
    expect(api.marked, isTrue);
  });
}
