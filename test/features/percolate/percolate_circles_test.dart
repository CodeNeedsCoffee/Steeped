import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_book_edit.dart';
import 'package:steeped/features/percolate/percolate_circles.dart';
import 'package:steeped/features/percolate/percolate_invite_friends.dart';
import 'package:steeped/features/percolate/percolate_social.dart';

import 'fake_server.dart';

void main() {
  testWidgets(
    'a moderator sees the reported post and can handle or remove it',
    (tester) async {
      final server = FakeServer({
        '/rest/v1/reports': [
          {
            'id': 'r1',
            'subject_type': 'post',
            'subject_id': 'p1',
            'reason': 'rude',
            'created_at': '2026-12-01T00:00:00Z',
          },
        ],
        '/rest/v1/group_posts': [
          {'body': 'you all have bad taste', 'author_id': 'x'},
        ],
        '/rest/v1/profiles': [
          {'id': 'x', 'display_name': 'Xan'},
        ],
      });
      await tester.pumpWidget(
        app(PercolateReportsScreen(api: fakeApi(server))),
      );
      await tester.pumpAndSettle();
      expect(find.text('you all have bad taste'), findsOneWidget);
      expect(find.textContaining('Reported: rude'), findsOneWidget);
      Future<void> choose(String entry) async {
        await tester.tap(find.byTooltip('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(entry));
        await tester.pumpAndSettle();
      }

      await choose('Mark handled');
      expect(server.last('POST', '/rest/v1/rpc/resolve_report').body, {
        'p_id': 'r1',
      });
      await choose('Remove what was reported');
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(server.last('POST', '/rest/v1/rpc/remove_reported').body, {
        'p_report': 'r1',
      });
    },
  );

  testWidgets('only the owner can remove a member', (tester) async {
    final server = FakeServer({
      '/rest/v1/group_members': [
        {'user_id': 'me', 'role': 'owner'},
        {'user_id': 'x', 'role': 'member'},
      ],
      '/rest/v1/profiles': [
        {'id': 'x', 'display_name': 'Xan'},
      ],
    });
    Future<void> open({required bool owned}) async {
      // start the app afresh each time
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        app(
          PercolateMembersScreen(
            api: fakeApi(server),
            circle: PercolateCircle(
              id: 'g',
              name: 'Club',
              open: true,
              owned: owned,
              joined: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await open(owned: false);
    expect(find.byTooltip('More'), findsNothing);
    await open(owned: true);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make moderator'));
    await tester.pumpAndSettle();
    expect(server.last('POST', '/rest/v1/rpc/set_group_role').body, {
      'p_group': 'g',
      'p_user': 'x',
      'p_role': 'moderator',
    });
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove').last);
    await tester.pumpAndSettle();
    expect(
      server.last('DELETE', '/rest/v1/group_members').query['user_id'],
      'eq.x',
    );
  });

  test('a lent file says so', () async {
    final api = fakeApi(
      FakeServer({
        '/api/v1/books/b/files': {
          'access': 'loan',
          'files': [
            {'id': 'f', 'kind': 'audio'},
          ],
        },
      }),
    );
    expect((await api.files('b')).single.lent, isTrue);
  });

  testWidgets('friends are picked and asked into a circle', (tester) async {
    final server = FakeServer({
      '/rest/v1/rpc/circle_friends': [
        {'user_id': 'a', 'name': 'Ana', 'member': false, 'asked': false},
        {'user_id': 'b', 'name': 'Bea', 'member': true, 'asked': false},
      ],
      '/rest/v1/rpc/ask_to_circle': 1,
    });
    final api = fakeApi(server);
    await tester.pumpWidget(
      app(
        PercolateInviteFriendsScreen(api: api, circle: 'g'),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Already in'), findsOneWidget);

    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send invites'));
    await tester.pumpAndSettle();
    expect(server.last('POST', '/rest/v1/rpc/ask_to_circle').body, {
      'p_group': 'g',
      'p_people': ['a'],
    });
    expect(find.text('Invite sent'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a waiting invite can be answered from Together', (tester) async {
    final server = FakeServer({
      '/rest/v1/rpc/my_circle_asks': [
        {'group_id': 'g', 'circle': 'Club', 'name': 'Ana', 'members': 2},
      ],
    });
    final api = fakeApi(server);
    await tester.pumpWidget(
      app(
        Scaffold(body: PercolateTogether(api: api)),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ana invited you to join Club'), findsOneWidget);

    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();
    expect(server.last('POST', '/rest/v1/rpc/answer_circle_ask').body, {
      'p_group': 'g',
      'p_accept': false,
    });
  });

  testWidgets('a new circle is closed to others unless switched on', (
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
    await tester.tap(find.text('New circle'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      false,
    );
  });

  test('a series goes into a circle after the books already there', () async {
    final server = FakeServer({
      '/rest/v1/group_books': [
        {'work_id': 'a', 'position': 0},
      ],
    });
    await fakeApi(server).addCircleBooks('g', ['a', 'b', 'c']);
    final body = server.last('POST', '/rest/v1/group_books').body as List;
    expect(
      [for (final r in body) ((r as Map)['work_id'], r['position'])],
      [('b', 1), ('c', 2)],
    );
  });

  test('a circle is on the first book I have not finished', () async {
    final server = FakeServer();
    final api = fakeApi(server);
    server.answers.addAll({
      '/rest/v1/group_books': [
        {
          'work_id': 'a',
          'works': {'title': 'One'},
        },
        {
          'work_id': 'b',
          'works': {'title': 'Two'},
        },
      ],
      '/rest/v1/rpc/places': [
        {
          'user_id': api.session!.userId,
          'work_id': 'a',
          'percent': 100,
          'medium': 'audio',
        },
      ],
    });
    expect(await api.circleBook('g'), ('b', 'Two'));
  });

  testWidgets('one switch shows my place to every friend', (tester) async {
    final server = FakeServer({'/rest/v1/friendships': <Object>[]});
    final api = fakeApi(server);
    server.answers['GET /rest/v1/progress_friend_shares'] = [
      {'book_id': 'b'},
    ];
    await tester.pumpWidget(
      app(
        PercolateProgressSharesScreen(
          api: api,
          book: PercolateBook.fromJson({'id': 'b', 'title': 'Dune'}),
        ),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('All friends'));
    await tester.pumpAndSettle();
    expect(server.changes.last.method, 'DELETE');
    expect(server.changes.last.path, '/rest/v1/progress_friend_shares');
  });
}
