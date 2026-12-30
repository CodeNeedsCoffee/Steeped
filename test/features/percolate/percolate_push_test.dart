import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_alerts.dart';
import 'package:steeped/features/percolate/percolate_push.dart';

import 'fake_server.dart';

class _Push extends PercolatePush {
  _Push({this.address = 'fcm-1', this.there = true});

  final String? address;
  final bool there;
  bool forgotten = false;

  @override
  Future<bool> available() async => there;

  @override
  Future<String?> token() async => address;

  @override
  Future<void> forget() async => forgotten = true;
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<FakeServer> open(WidgetTester tester, PercolatePush push) async {
    final server = FakeServer({
      'GET /rest/v1/preferences': [
        {
          'notify': ['jam'],
        },
      ],
    });
    await tester.pumpWidget(
      app(PercolateAlertsScreen(api: fakeApi(server), push: push)),
    );
    await tester.pumpAndSettle();
    return server;
  }

  testWidgets('choosing a kind gives the server this phone', (tester) async {
    final server = await open(tester, _Push());
    expect(find.text('Your server stops answering'), findsNothing);
    await tester.tap(find.text('Releases you are waiting for'));
    await tester.pumpAndSettle();

    final device = server.last('POST', '/rest/v1/devices').body! as Map;
    final token = server.last('POST', '/rest/v1/push_tokens').body! as Map;
    expect(token['device_id'], device['id']);
    expect(token['token'], 'fcm-1');
    final chosen = server.last('POST', '/rest/v1/preferences').body! as Map;
    expect(chosen['notify'], ['jam', 'release']);
  });

  testWidgets('a phone that says no is not saved', (tester) async {
    final server = await open(tester, _Push(address: null));
    await tester.tap(find.text('Releases you are waiting for'));
    await tester.pumpAndSettle();
    expect(server.changes, isEmpty);
    expect(find.textContaining('Allow notifications'), findsOneWidget);
  });

  testWidgets('a copy without push says so', (tester) async {
    await open(tester, _Push(there: false));
    expect(find.textContaining("can't receive"), findsOneWidget);
    for (final t in tester.widgetList<SwitchListTile>(
      find.byType(SwitchListTile),
    )) {
      expect(t.onChanged, isNull);
    }
  });

  test('signing out removes the phone', () async {
    final server = FakeServer();
    final api = fakeApi(server);
    final push = _Push();
    await percolateForgetPush(api, push);
    expect(server.sent, isEmpty);

    await percolateRegisterPush(api, push);
    await percolateForgetPush(api, push);
    expect(server.last('DELETE', '/rest/v1/devices').query['id'], isNotNull);
    expect(push.forgotten, isTrue);
  });

  test('a phone is registered again when the app opens', () async {
    final server = FakeServer({
      'GET /rest/v1/preferences': [
        {
          'notify': ['jam'],
        },
      ],
    });
    await percolateKeepPush(fakeApi(server), _Push());
    final token = server.last('POST', '/rest/v1/push_tokens').body! as Map;
    expect(token['token'], 'fcm-1');
  });

  test('a phone nobody chose anything for is left alone', () async {
    final server = FakeServer();
    await percolateKeepPush(fakeApi(server), _Push());
    expect(server.changes, isEmpty);
  });
}
