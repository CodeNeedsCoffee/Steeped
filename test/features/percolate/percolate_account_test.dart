import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_privacy.dart';
import 'package:steeped/features/percolate/percolate_security.dart';

import 'fake_server.dart';

void main() {
  testWidgets('privacy saves choices and exports my data', (tester) async {
    final server = FakeServer({
      '/rest/v1/profiles': [
        {'display_name': 'Sam'},
      ],
      '/rest/v1/books': [
        {'offered_to_admin': false},
      ],
      '/rest/v1/rpc/export_my_data': {'profiles': <Object>[]},
    });
    String? saved;
    await tester.pumpWidget(
      app(
        PercolatePrivacyScreen(
          api: fakeApi(server),
          save: (name, text) async {
            saved = text;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Let people send me friend requests'));
    await tester.pumpAndSettle();
    expect(server.last('POST', '/rest/v1/privacy_settings').body, {
      'user_id': 'me',
      'accepts_friend_requests': false,
    });

    await tester.scrollUntilVisible(
      find.text('Export my data'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export my data'));
    await tester.pumpAndSettle();
    expect(saved, contains('"profiles"'));
    expect(find.text('Your data was saved.'), findsOneWidget);
  });

  testWidgets('erasing history waits for a yes', (tester) async {
    final server = FakeServer();
    await tester.pumpWidget(app(PercolatePrivacyScreen(api: fakeApi(server))));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Erase listening history'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Erase listening history'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(server.changes, isEmpty);

    await tester.tap(find.text('Erase listening history'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Erase'));
    await tester.pumpAndSettle();
    expect(server.changes.map((s) => (s.method, s.path)), [
      ('DELETE', '/rest/v1/progress'),
      ('DELETE', '/rest/v1/progress_history'),
      ('DELETE', '/rest/v1/listening_sessions'),
      ('DELETE', '/rest/v1/manual_progress'),
    ]);
    expect(server.changes.every((s) => s.query['user_id'] == 'eq.me'), isTrue);
  });

  testWidgets('who sees new reviews, and the ones already written', (
    tester,
  ) async {
    final server = FakeServer();
    await tester.pumpWidget(app(PercolatePrivacyScreen(api: fakeApi(server))));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('New reviews'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('New reviews'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Friends'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change them all'));
    await tester.pumpAndSettle();

    expect(server.last('POST', '/rest/v1/privacy_settings').body, {
      'user_id': 'me',
      'review_scope': 'friends',
    });
    final all = server.last('PATCH', '/rest/v1/reviews');
    expect(all.query['user_id'], 'eq.me');
    expect(all.body, {'scope': 'friends'});
  });

  testWidgets('offers to turn on two-step sign-in', (tester) async {
    final server = FakeServer({
      '/auth/v1/user': {'factors': <Object>[]},
      'POST /auth/v1/factors': {
        'id': 'f1',
        'totp': {'secret': 'ABC123', 'uri': 'otpauth://totp/x?secret=ABC123'},
      },
    });
    await tester.pumpWidget(app(PercolateSecurityScreen(api: fakeApi(server))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turn on two-step sign-in'));
    await tester.pumpAndSettle();
    expect(find.text('ABC123'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
  });

  test('a recovery code is sent without spaces or dashes', () async {
    final server = FakeServer({'/api/v1/recover': <String, Object>{}});
    await fakeApi(server).useRecoveryCode('AB12-cd34 ef56');
    expect(server.last('POST', '/api/v1/recover').body, {
      'code': 'ab12cd34ef56',
    });
  });
}
