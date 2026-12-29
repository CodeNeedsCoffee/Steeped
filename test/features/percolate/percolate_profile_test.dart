import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_profile.dart';

import 'fake_server.dart';

Map<String, Object?> card({List<String> hidden = const []}) => {
  'username': 'kira',
  'display_name': 'Kira',
  'bio': 'Dragons, mostly.',
  'avatar_emoji': '🦊',
  'avatar_color': 2,
  'hidden': hidden,
  'joined': '2026-03-05T12:00:00Z',
  'picks': ['time', 'pages', 'finished'],
  'range': '30',
  'stats': {'time': 7200000, 'pages': 812, 'finished': 4, 'streak': 6},
};

void main() {
  testWidgets('a friend sees who they are and what they share', (tester) async {
    final server = FakeServer({
      '/rest/v1/rpc/profile_card': card(hidden: ['wishes']),
      '/rest/v1/wishlist_items': [
        {'title': 'A secret wish', 'author': 'Someone'},
      ],
    });
    await tester.pumpWidget(
      app(
        PercolateProfileScreen(
          api: fakeApi(server),
          person: 'them',
          name: 'Kira',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dragons, mostly.'), findsOneWidget);
    expect(find.text('@kira · Member since March 2026'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('A secret wish'), findsNothing);
    expect(find.text('Block Kira'), findsOneWidget);
    expect(find.text('Edit profile'), findsNothing);
  });

  testWidgets('I can change my picture and hide a section', (tester) async {
    final server = FakeServer({'/rest/v1/rpc/profile_card': card()});
    await tester.pumpWidget(
      app(
        PercolateProfileScreen(
          api: fakeApi(server),
          person: 'me',
          name: 'Kira',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('🐼'));
    await tester.pumpAndSettle();
    for (final label in ['Reading now', 'Save']) {
      await tester.scrollUntilVisible(
        find.text(label),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    final saved = server.last('PATCH', '/rest/v1/profiles').body as Map;
    expect(saved['avatar_emoji'], '🐼');
    expect(saved['profile_hidden'], ['reading']);
    expect(saved['bio'], 'Dragons, mostly.');
  });

  testWidgets('Reading now folds, and finished books are left out of it', (
    tester,
  ) async {
    final server = FakeServer({
      '/rest/v1/rpc/profile_card': card(),
      '/rest/v1/progress': [
        {
          'user_id': 'me',
          'book_id': 'a',
          'percent': 40,
          'finished_at': null,
          'works': {'title': 'Halfway there'},
        },
        {
          'user_id': 'me',
          'book_id': 'b',
          'percent': 100,
          'finished_at': null,
          'works': {'title': 'At the end'},
        },
        {
          'user_id': 'me',
          'book_id': 'd',
          'percent': 0.2,
          'finished_at': null,
          'works': {'title': 'Only opened'},
        },
        {
          'user_id': 'me',
          'book_id': 'c',
          'percent': 30,
          'finished_at': '2026-05-01T00:00:00Z',
          'works': {'title': 'Marked done'},
        },
      ],
    });
    await tester.pumpWidget(
      app(
        PercolateProfileScreen(
          api: fakeApi(server),
          person: 'me',
          name: 'Kira',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('At the end'), findsNothing);
    expect(find.text('Marked done'), findsNothing);
    expect(find.text('Only opened'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Reading now'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Halfway there'), findsOneWidget);
    await tester.tap(find.text('Reading now'));
    await tester.pumpAndSettle();
    expect(find.text('Halfway there'), findsNothing);
  });

  testWidgets('the Read shelf is listed, with its own choice of who sees it', (
    tester,
  ) async {
    final server = FakeServer({
      '/rest/v1/rpc/profile_card': card(),
      '/rest/v1/privacy_settings': [
        {'read_scope': 'private'},
      ],
    });
    await tester.pumpWidget(
      app(
        PercolateProfileScreen(
          api: fakeApi(server),
          person: 'me',
          name: 'Kira',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Read'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Only me').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Friends'));
    await tester.pumpAndSettle();

    expect(server.last('POST', '/rest/v1/privacy_settings').body, {
      'user_id': 'me',
      'read_scope': 'friends',
    });
  });

  testWidgets('three stats are picked to show, over a chosen stretch', (
    tester,
  ) async {
    final server = FakeServer({'/rest/v1/rpc/profile_card': card()});
    await tester.pumpWidget(
      app(
        PercolateProfileScreen(
          api: fakeApi(server),
          person: 'me',
          name: 'Kira',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('812'), findsOneWidget);
    expect(find.text('Last 30 days'), findsOneWidget);

    await tester.tap(find.text('Choose stats to show'));
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).last;
    for (final label in ['Pages read', 'Days in a row', 'Save']) {
      await tester.scrollUntilVisible(
        find.text(label),
        200,
        scrollable: scrollable,
      );
      // clear of the bar, which lies over the top of the list
      await Scrollable.ensureVisible(
        tester.element(find.text(label)),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    final saved = server.last('PATCH', '/rest/v1/profiles').body as Map;
    expect(saved['stat_picks'], ['time', 'finished', 'streak']);
    expect(saved['stat_range'], '30');
  });
}
