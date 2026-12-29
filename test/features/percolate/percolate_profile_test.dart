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
  'stats': {'year_ms': 7200000, 'finished_year': 4, 'finished': 9},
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
}
