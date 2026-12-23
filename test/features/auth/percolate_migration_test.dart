import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/core/storage/app_database.dart';
import 'package:steeped/core/storage/session_storage.dart';
import 'package:steeped/features/auth/data/server_profile_repository.dart';
import 'package:steeped/features/percolate/percolate_accounts.dart';

final _server = jsonEncode({
  'url': 'https://p.test',
  'name': 'Home',
  'supabase_url': 'https://s.test',
  'supabase_anon_key': 'anon',
});
final _session = jsonEncode({
  'user_id': 'me',
  'access_token': 'a',
  'refresh_token': 'r',
  'expires_at': '2030-01-01T00:00:00.000',
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('schema v10 -> v11 keeps the saved accounts, as Audiobookshelf', () async {
    final db = AppDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute('''
            CREATE TABLE server_profiles (
              id TEXT NOT NULL PRIMARY KEY, server_url TEXT NOT NULL,
              username TEXT NOT NULL, user_id TEXT NOT NULL DEFAULT '',
              display_name TEXT NOT NULL DEFAULT '',
              last_used_at INTEGER NOT NULL DEFAULT 0);
          ''');
          raw.execute(
            "INSERT INTO server_profiles (id, server_url, username) "
            "VALUES ('a','https://a.test','alice')",
          );
          raw.execute('PRAGMA user_version = 10');
        },
      ),
    );
    addTearDown(db.close);

    final kept = await db.select(db.serverProfiles).getSingle();
    expect((kept.id, kept.username), ('a', 'alice'));
    expect(kept.type, audiobookshelfType);
  });

  group('PercolateMigrator', () {
    late AppDatabase db;
    late Directory docs;
    late ServerProfileRepository profiles;
    const secure = FlutterSecureStorage();

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      profiles = ServerProfileRepository(db);
      docs = await Directory.systemTemp.createTemp('percolate');
    });
    tearDown(() async {
      await db.close();
      await docs.delete(recursive: true);
    });

    Future<String?> migrate() => PercolateMigrator(
      db: db,
      storage: SessionStorage(secure),
      profiles: profiles,
      secure: secure,
      documents: () async => docs,
      newId: () => 'p1',
    ).migrateIfNeeded();

    Future<File> download(String path) async {
      final file = File('${docs.path}/percolate_audio/$path/book.json');
      await file.create(recursive: true);
      return file;
    }

    test('moves the sign-in, downloads and unsent places into an account', () async {
      FlutterSecureStorage.setMockInitialValues({
        'percolate_server': _server,
        'percolate_session': _session,
        'percolate_device': 'phone-1',
        'profile:a:legacyToken': 'tok-a',
      });
      await profiles.upsert(
        id: 'a',
        serverUrl: 'https://a.test',
        username: 'alice',
      );
      await download('book-1');
      await download('book-2');
      await db
          .into(db.keyValueEntries)
          .insert(
            KeyValueEntriesCompanion.insert(
              key: 'p:percolate:pending_ebook_progress',
              value: '{}',
            ),
          );

      expect(await migrate(), 'p1');

      final account = (await profiles.find('p1'))!;
      expect(account.type, percolateType);
      expect(account.serverUrl, 'https://p.test');
      expect(account.userId, 'me');
      expect(account.displayName, 'Home');
      expect(await secure.read(key: 'profile:p1:percolateServer'), _server);
      expect(await secure.read(key: 'profile:p1:percolateSession'), _session);
      expect(await secure.read(key: 'percolate_server'), isNull);
      expect(await secure.read(key: 'percolate_session'), isNull);
      expect(await secure.read(key: 'percolate_device:me'), 'phone-1');
      expect(
        File('${docs.path}/percolate_audio/p1/book-1/book.json').existsSync(),
        isTrue,
      );
      expect(
        File('${docs.path}/percolate_audio/p1/book-2/book.json').existsSync(),
        isTrue,
      );
      final places = await db.select(db.keyValueEntries).getSingle();
      expect(places.key, 'p:p1:pending_ebook_progress');

      // the Audiobookshelf account is as it was
      expect((await profiles.find('a'))!.type, audiobookshelfType);
      expect(await secure.read(key: 'profile:a:legacyToken'), 'tok-a');
      // and running again changes nothing
      expect(await migrate(), isNull);
      expect((await profiles.all()).length, 2);
    });

    test('finishes a move that was cut short', () async {
      FlutterSecureStorage.setMockInitialValues({
        'percolate_server': _server,
        'percolate_session': _session,
      });
      await profiles.upsert(
        id: 'old',
        type: percolateType,
        serverUrl: 'https://p.test',
        username: 'Robin',
        userId: 'me',
      );
      await download('old/moved');
      await download('left-behind');

      expect(await migrate(), 'old');
      expect((await profiles.all()).length, 1);
      expect((await profiles.find('old'))!.username, 'Robin');
      for (final book in ['moved', 'left-behind']) {
        expect(
          File('${docs.path}/percolate_audio/old/$book/book.json').existsSync(),
          isTrue,
        );
      }
    });

    test('keeps downloads of a sign-in that had run out', () async {
      FlutterSecureStorage.setMockInitialValues({'percolate_server': _server});
      await download('book-1');

      expect(await migrate(), 'p1');
      expect(await secure.read(key: 'profile:p1:percolateSession'), isNull);
      // whoever signs in to that server next takes it over
      expect((await profiles.findPercolate('https://p.test', 'me'))!.id, 'p1');
    });

    test('an address alone is not an account', () async {
      FlutterSecureStorage.setMockInitialValues({'percolate_server': _server});
      expect(await migrate(), isNull);
      expect(await profiles.all(), isEmpty);
      expect(await secure.read(key: 'percolate_server'), isNull);
    });
  });
}
