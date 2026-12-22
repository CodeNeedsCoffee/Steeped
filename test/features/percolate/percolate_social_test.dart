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

  testWidgets('a circle hides posts past my place until tapped', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PercolateCircleScreen(
          api: _Circle(),
          circle: const PercolateCircle(
            id: 'g',
            name: 'Club',
            open: false,
            owned: false,
            joined: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dune'), findsOneWidget);
    expect(find.text('Part one'), findsOneWidget);
    expect(find.text('the ending!'), findsNothing);
    await tester.tap(find.textContaining('Hidden until you reach 80%'));
    await tester.pump();
    expect(find.text('the ending!'), findsOneWidget);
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
  Future<List<PercolateTandem>> tandems() async => const [];

  @override
  Future<List<(String, String)>> blocked() async => const [];

  @override
  Future<List<PercolateCircle>> circles() async => const [];

  @override
  Future<List<PercolateWish>> wishes() async => const [];
}

class _Circle extends PercolateApi {
  @override
  Future<bool> moderates(String circle) async => false;

  @override
  Future<List<PercolatePost>> posts(String circle) async => const [
    PercolatePost(
      id: '1',
      author: 'Ana',
      body: 'the ending!',
      mine: false,
      spoilerAt: 80,
    ),
  ];

  @override
  Future<(String, String)?> circleBook(String circle) async => ('w', 'Dune');

  @override
  Future<List<(String, String, double)>> checkpoints(
    String circle,
    String work,
  ) async => const [('c', 'Part one', 30)];

  @override
  Future<double> myPercent(String work) async => 40;
}
