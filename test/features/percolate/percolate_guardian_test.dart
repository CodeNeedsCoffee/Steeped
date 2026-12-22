import 'dart:io';

import 'package:dio/dio.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_guardian.dart';
import 'package:steeped/features/percolate/percolate_upload.dart';

import 'fake_server.dart';

final _child = {
  '/rest/v1/account_limits': [
    {
      'user_id': 'c',
      'max_age': 12,
      'max_spice': 0,
      'hide_unrated': true,
      'blocked_tags': <String>[],
      'social_open': false,
    },
  ],
  '/rest/v1/profiles': [
    {'id': 'c', 'display_name': 'Robin'},
  ],
};

void main() {
  testWidgets('limits need a session with a second factor', (tester) async {
    await tester.pumpWidget(
      app(PercolateGuardianScreen(api: fakeApi(FakeServer(_child)))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Robin'));
    await tester.pumpAndSettle();
    expect(find.text('Books up to age'), findsNothing);
  });

  testWidgets('a guardian changes a limit', (tester) async {
    final server = FakeServer(_child);
    await tester.pumpWidget(
      app(PercolateGuardianScreen(api: fakeApi(server, aal: 'aal2'))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Robin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide books with no rating'));
    await tester.pumpAndSettle();
    final sent = server.last('PATCH', '/rest/v1/account_limits');
    expect(sent.body, {'hide_unrated': false});
    expect(sent.query['user_id'], 'eq.c');
  });

  test('pairing signs the device in with the code', () async {
    final server = FakeServer({
      '/api/v1/pair': {'token_hash': 'h', 'type': 'magiclink'},
      '/auth/v1/verify': {
        'user': {'id': 'c'},
        'access_token': fakeToken(),
        'refresh_token': 'r',
        'expires_in': 3600,
      },
    });
    final api = fakeApi(server)..session = null;
    await api.pair(' abc ');
    expect(server.last('POST', '/api/v1/pair').body, {'code': 'abc'});
    expect(server.last('POST', '/auth/v1/verify').body, {
      'type': 'magiclink',
      'token_hash': 'h',
    });
    expect(api.me, 'c');
  });

  test('an upload goes in parts and ends with the book', () async {
    final file = File('${Directory.systemTemp.createTempSync().path}/a.epub')
      ..writeAsBytesSync([1, 2, 3, 4, 5]);
    addTearDown(() => file.parent.deleteSync(recursive: true));
    var sent = 0;
    final server = FakeServer({
      'PATCH /api/v1/uploads/u': (RequestOptions _) =>
          ++sent == 3 ? {'book_id': 'b'} : <String, Object>{},
    });
    final id = await fakeApi(server).sendUpload('u', file, part: 2);
    expect(id, 'b');
    expect(sent, 3);
  });

  test('only file types the server takes', () {
    expect(percolateUploadTypes, containsAll(['m4b', 'epub', 'cbz']));
    expect(percolateSize(3 * 1024 * 1024), '3 MB');
  });
}
