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
    for (final event in ['friend.request', 'something.new'])
      PercolateNotice(
        event: event,
        data: const {'name': 'Ana'},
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
    expect(find.byType(PercolateRow), findsOneWidget);
    expect(api.marked, isTrue);
  });
}
