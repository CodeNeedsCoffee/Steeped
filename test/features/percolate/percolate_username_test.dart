import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_models.dart';
import 'package:steeped/features/percolate/percolate_profile.dart';

import 'fake_server.dart';

void main() {
  final card = PercolateProfileCard(
    username: 'evan',
    name: 'Evan',
    joined: DateTime(2026),
  );
  final field = find.widgetWithText(TextField, 'Username');

  Future<FakeServer> open(WidgetTester tester, [Object? answer]) async {
    tester.view.physicalSize = const Size(1200, 5000);
    addTearDown(tester.view.reset);
    final server = FakeServer({'PATCH /rest/v1/profiles': ?answer});
    final api = fakeApi(server);
    await tester.pumpWidget(
      app(
        PercolateEditProfileScreen(api: api, card: card),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    return server;
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }

  Map<Object?, Object?> sent(FakeServer server) =>
      server.last('PATCH', '/rest/v1/profiles').body! as Map;

  testWidgets('a new username is saved in lower case', (tester) async {
    final server = await open(tester);
    await tester.enterText(field, 'Coffee_Fan');
    await save(tester);
    expect(sent(server)['username'], 'coffee_fan');
  });

  testWidgets('an unchanged username is not sent', (tester) async {
    final server = await open(tester);
    await save(tester);
    expect(sent(server).containsKey('username'), isFalse);
  });

  testWidgets('a username that will not do cannot be saved', (tester) async {
    final server = await open(tester);
    await tester.enterText(field, 'a b');
    await tester.pump();
    await save(tester);
    expect(server.changes, isEmpty);
  });

  testWidgets('a taken username is said', (tester) async {
    await open(tester, const Refused(409));
    await tester.enterText(field, 'emma');
    await save(tester);
    expect(find.text('Someone already has that username.'), findsOneWidget);
  });
}
