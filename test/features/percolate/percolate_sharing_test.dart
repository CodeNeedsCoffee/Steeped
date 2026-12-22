import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_invites.dart';
import 'package:steeped/features/percolate/percolate_releases.dart';
import 'package:steeped/features/percolate/percolate_sharing.dart';

import 'fake_server.dart';

void main() {
  testWidgets('counts the invites left and shows a new code once', (
    tester,
  ) async {
    final server = FakeServer({
      '/rest/v1/member_permissions': [
        {'can_upload': false, 'can_share': false, 'invite_limit': 2},
      ],
      '/rest/v1/invites': [
        // an expired one gives the invite back
        {
          'id': 'i1',
          'expires_at': '2000-01-01T00:00:00Z',
          'used_at': null,
          'revoked_at': null,
        },
      ],
      '/rest/v1/rpc/create_invite': 'abc123',
    });
    await tester.pumpWidget(app(PercolateInvitesScreen(api: fakeApi(server))));
    await tester.pumpAndSettle();
    expect(find.text('Invites you have left: 2'), findsOneWidget);
    expect(find.text('Expired'), findsOneWidget);
    await tester.tap(find.text('Make an invite'));
    await tester.pumpAndSettle();
    expect(find.textContaining('invite code abc123'), findsOneWidget);
  });

  testWidgets('blocking a book for a friend needs no sharing permission', (
    tester,
  ) async {
    final server = FakeServer({
      '/rest/v1/friendships': [
        {
          'user_a': 'me',
          'user_b': 'f',
          'requested_by': 'me',
          'accepted_at': '2026-01-01T00:00:00Z',
        },
      ],
      '/rest/v1/profiles': [
        {'id': 'f', 'display_name': 'Ana'},
      ],
    });
    await tester.pumpWidget(
      app(
        PercolateBookAccessScreen(
          api: fakeApi(server),
          book: const PercolateBook(id: 'b', title: 'Dune', authors: ''),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();
    expect(find.text('Allowed'), findsNothing);
    await tester.tap(find.widgetWithText(ListTile, 'Blocked').last);
    await tester.pumpAndSettle();
    expect(server.last('POST', '/rest/v1/book_rules').body, {
      'book_id': 'b',
      'person_id': 'f',
      'allow': false,
    });
  });

  testWidgets('releases lists follows and what people want', (tester) async {
    final server = FakeServer({
      '/rest/v1/follows': [
        {
          'id': 'w',
          'person_id': 'p1',
          'series_id': null,
          'people': {'name': 'Le Guin'},
        },
      ],
      '/rest/v1/releases': [
        {'title': 'New one', 'format': 'ebook', 'release_date': null},
      ],
      '/rest/v1/rpc/most_wanted': [
        {'title': 'Piranesi', 'author': null, 'format': 'print', 'people': 3},
      ],
    });
    await tester.pumpWidget(app(PercolateReleasesScreen(api: fakeApi(server))));
    await tester.pumpAndSettle();
    expect(find.text('New one'), findsOneWidget);
    expect(find.text('Le Guin'), findsOneWidget);
    expect(find.text('People: 3'), findsOneWidget);
    await tester.tap(find.text('Unfollow'));
    await tester.pumpAndSettle();
    expect(server.last('DELETE', '/rest/v1/follows').query['id'], 'eq.w');
  });
}
