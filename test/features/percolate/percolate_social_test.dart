import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_social.dart';

import 'fake_server.dart';

void main() {
  testWidgets('with nobody yet, Together says how to start', (tester) async {
    final api = fakeApi(FakeServer());
    await tester.pumpWidget(
      app(
        Scaffold(body: PercolateTogether(api: api)),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Read with someone'), findsOneWidget);
    expect(find.text('New circle'), findsOneWidget);

    await tester.tap(find.text('Friends'));
    await tester.pumpAndSettle();
    expect(find.text('No friends yet.'), findsOneWidget);

    await tester.tap(find.text('Wish list'));
    await tester.pumpAndSettle();
    expect(find.byType(PercolateWishesScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a phone leaves the wish list to its heart', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = fakeApi(FakeServer());
    await tester.pumpWidget(
      app(
        Scaffold(body: PercolateTogether(api: api)),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Friends'));
    await tester.pumpAndSettle();
    expect(find.text('Wish list'), findsNothing);
  });

  testWidgets('a friend is asked by name, and a refusal stays small', (
    tester,
  ) async {
    final server = FakeServer();
    final api = fakeApi(server);
    await tester.pumpWidget(
      app(
        Scaffold(body: PercolateTogether(api: api)),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Friends'));
    await tester.pumpAndSettle();

    Future<void> ask() async {
      await tester.tap(find.text('Add a friend').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'emma');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    await ask();
    expect(
      server.last('POST', '/rest/v1/rpc/request_friend_by_username').body,
      {'p_username': 'emma'},
    );
    expect(find.textContaining('that username'), findsOneWidget);
    ScaffoldMessenger.of(
      tester.element(find.text('No friends yet.')),
    ).removeCurrentSnackBar();

    server.answers['/rest/v1/rpc/request_friend_by_username'] = const Refused(
      403,
    );
    await ask();
    // at the bottom, not a line that pushes the page down
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('No friends yet.'), findsOneWidget);
  });

  testWidgets('a circle hides posts past my place until tapped', (
    tester,
  ) async {
    final server = FakeServer({
      '/rest/v1/group_books': [
        {
          'work_id': 'w',
          'works': {'title': 'Dune'},
        },
      ],
      '/rest/v1/checkpoints': [
        {'id': 'c', 'label': 'Part one', 'percent': 30},
      ],
    });
    final api = fakeApi(server);
    await tester.pumpWidget(
      app(
        PercolateCircleScreen(
          api: _Circle(server),
          circle: const PercolateCircle(
            id: 'g',
            name: 'Club',
            open: false,
            owned: false,
            joined: true,
          ),
        ),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dune'), findsWidgets);
    expect(find.text('Part one'), findsOneWidget);
    expect(find.text('the ending!'), findsNothing);
    expect(find.text("About 80% in. You're at 40%."), findsOneWidget);
    // in the middle, clear of the bar the page scrolls behind
    await Scrollable.ensureVisible(
      tester.element(find.text('Show anyway')),
      alignment: 0.5,
    );
    await tester.pump();
    await tester.tap(find.text('Show anyway'));
    await tester.pump();
    expect(find.text('the ending!'), findsOneWidget);
  });
}

class _Circle extends PercolateApi {
  _Circle(FakeServer fake) : super(dio: Dio()..httpClientAdapter = fake) {
    final like = fakeApi(fake);
    server = like.server;
    session = like.session;
  }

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
