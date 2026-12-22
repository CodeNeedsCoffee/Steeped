import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_social.dart';
import 'package:steeped/l10n/l10n.dart';

void main() {
  testWidgets('friends, circles and the wish list open', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: PercolateTogether(api: _Empty())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No friends yet.'), findsOneWidget);

    await tester.tap(find.text('Circles'));
    await tester.pumpAndSettle();
    expect(find.text('New circle'), findsOneWidget);

    await tester.tap(find.text('Wish list'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

class _Empty extends PercolateApi {
  @override
  Future<List<PercolateFriend>> friends() async => const [];

  @override
  Future<bool> discoverable() async => false;

  @override
  Future<Set<String>> sharingWith() async => const {};

  @override
  Future<List<(String, String, String)>> jamInvites() async => const [];

  @override
  Future<List<PercolateCircle>> circles() async => const [];

  @override
  Future<List<PercolateWish>> wishes() async => const [];
}
