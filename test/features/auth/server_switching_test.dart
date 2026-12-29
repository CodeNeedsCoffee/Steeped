import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/core/audio/audio_handler_provider.dart';
import 'package:steeped/core/router/app_router.dart';
import 'package:steeped/core/storage/app_database.dart';
import 'package:steeped/features/auth/data/server_profile_repository.dart';
import 'package:steeped/features/auth/state/profile_switcher.dart';
import 'package:steeped/features/auth/state/session_controller.dart';
import 'package:steeped/features/auth/state/session_state.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_providers.dart';
import 'package:steeped/l10n/l10n.dart';

import '../percolate/fake_server.dart';

PercolateServer _server(String host) => PercolateServer(
  url: 'https://$host',
  name: host,
  supabaseUrl: 'https://s.$host',
  anonKey: 'anon',
  authUrl: 'https://s.$host/auth/v1',
);

PercolateSession _session(String user) => PercolateSession(
  userId: user,
  accessToken: fakeToken(),
  refreshToken: 'r',
  expiresAt: DateTime.now().add(const Duration(hours: 1)),
);

Future<void> _until(ProviderContainer c, bool Function(SessionState) ok) async {
  for (var i = 0; i < 200; i++) {
    if (ok(c.read(sessionControllerProvider))) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('never reached: ${c.read(sessionControllerProvider)}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('switching', () {
    late AppDatabase db;
    late ProviderContainer container;
    late Directory docs;

    setUp(() async {
      // one Audiobookshelf account on a legacy-token server (no network)
      FlutterSecureStorage.setMockInitialValues({
        'session.activeProfile': 'a',
        'profile:a:serverUrl': 'https://one.test',
        'profile:a:legacyToken': 'tok-a',
        'profile:a:userSnapshot': jsonEncode({
          'id': 'id-a',
          'username': 'alice',
          'type': 'user',
          'isActive': true,
        }),
        // and the single Percolate sign-in of the version before
        'percolate_server': jsonEncode(_server('p.test').toJson()),
        'percolate_session': jsonEncode(_session('me').toJson()),
      });
      db = AppDatabase.forTesting(NativeDatabase.memory());
      docs = await Directory.systemTemp.createTemp('percolate');
      await ServerProfileRepository(
        db,
      ).upsert(id: 'a', serverUrl: 'https://one.test', username: 'alice');
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          percolateDocumentsProvider.overrideWithValue(() async => docs),
          audioHandlerProvider.overrideWithValue(FakeAudio()),
        ],
      );
      container.read(sessionControllerProvider);
      await _until(container, (s) => s is SessionAuthenticated);
    });

    tearDown(() async {
      container.dispose();
      await db.close();
      await docs.delete(recursive: true);
    });

    SessionController controller() =>
        container.read(sessionControllerProvider.notifier);
    Future<ServerProfile> percolate() async =>
        (await container.read(serverProfileRepositoryProvider).all())
            .firstWhere((p) => p.type == percolateType);

    test('both kinds are listed, and each opens as itself', () async {
      final p = await percolate();
      expect(container.read(activeProfileIdProvider), 'a');

      await controller().switchTo(p.id);
      expect(
        container.read(sessionControllerProvider),
        isA<SessionPercolate>(),
      );
      expect(container.read(activeProfileIdProvider), p.id);
      expect(
        container.read(percolateApiProvider).server!.url,
        'https://p.test',
      );
      expect(container.read(percolateApiProvider).session!.userId, 'me');

      await controller().switchTo('a');
      final abs =
          container.read(sessionControllerProvider) as SessionAuthenticated;
      expect(abs.serverUrl, 'https://one.test');
      expect(abs.user.effectiveToken, 'tok-a');
      expect(container.read(percolateApiProvider).session, isNull);
    });

    test('the app reopens on the account used last', () async {
      final p = await percolate();
      await controller().switchTo(p.id);

      final again = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(again.dispose);
      again.read(sessionControllerProvider);
      await _until(again, (s) => s is SessionPercolate);
      expect(again.read(activeProfileIdProvider), p.id);
    });

    test('adding reuses the same person and keeps others apart', () async {
      final first = await percolate();
      await controller().addPercolate(
        server: _server('p.test'),
        session: _session('me'),
        name: 'Robin',
      );
      expect(container.read(activeProfileIdProvider), first.id);

      await controller().addPercolate(
        server: _server('p.test'),
        session: _session('other'),
      );
      await controller().addPercolate(
        server: _server('q.test'),
        session: _session('me'),
      );
      final all = await container.read(serverProfileRepositoryProvider).all();
      expect(all.where((p) => p.type == percolateType).length, 3);
      expect(all.where((p) => p.type == audiobookshelfType).length, 1);
    });

    test('a refreshed token is saved to the account it belongs to', () async {
      final p = await percolate();
      await controller().switchTo(p.id);
      final old = container.read(percolateApiProvider);
      await controller().addPercolate(
        server: _server('q.test'),
        session: _session('other'),
      );
      // a late sign-out of the first connection touches only the first
      old.signOut();
      await Future<void>.delayed(Duration.zero);
      const storage = FlutterSecureStorage();
      expect(
        await storage.read(key: 'profile:${p.id}:percolateSession'),
        isNull,
      );
      final q = container.read(activeProfileIdProvider)!;
      expect(await storage.read(key: 'profile:$q:percolateSession'), isNotNull);
    });

    test('removing a Percolate account leaves the rest alone', () async {
      final p = await percolate();
      final book = File('${docs.path}/percolate_audio/${p.id}/b/book.json');
      await book.create(recursive: true);

      await container.read(profileSwitcherProvider).removePercolate(p.id);

      expect(book.existsSync(), isFalse);
      final all = await container.read(serverProfileRepositoryProvider).all();
      expect([for (final x in all) x.id], ['a']);
      expect(container.read(activeProfileIdProvider), 'a');
      expect(
        await const FlutterSecureStorage().read(key: 'profile:a:legacyToken'),
        'tok-a',
      );
    });

    test(
      'downloads kept at sign-out are there after signing in again',
      () async {
        final sessions = controller();
        Future<String> signIn(String user) async {
          await sessions.addPercolate(
            server: _server('k.test'),
            session: _session(user),
          );
          return container.read(activeProfileIdProvider)!;
        }

        File book(String id) =>
            File('${docs.path}/percolate_audio/$id/b/book.json');
        final first = await signIn('me');
        await book(first).create(recursive: true);
        await container
            .read(profileSwitcherProvider)
            .removePercolate(first, keepDownloads: true);
        expect(book(first).existsSync(), isFalse);

        // not for someone else
        expect(book(await signIn('other')).existsSync(), isFalse);
        expect(book(await signIn('me')).existsSync(), isTrue);
      },
    );
  });

  testWidgets('sign in, add a second server, switch and remove, in the app', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final fake = FakeServer({
      '/auth/v1/verify': (RequestOptions o) => {
        'access_token': fakeToken(),
        'refresh_token': 'r',
        'expires_in': 3600,
        'user': {'id': 'u-${o.uri.host}'},
      },
      '/auth/v1/user': {'factors': <Object>[]},
    });
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        percolateDioProvider.overrideWithValue(Dio()..httpClientAdapter = fake),
        percolateDownloadsProvider.overrideWithValue(FakeDownloads(const [])),
        // real file access never finishes in a widget test
        percolateDocumentsProvider.overrideWithValue(
          () async => throw const FileSystemException('none'),
        ),
        audioHandlerProvider.overrideWithValue(FakeAudio()),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await db.close();
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Audiobookshelf or Percolate. Invite links work too.'),
      findsOneWidget,
    );

    Future<void> signIn(String host) async {
      router.push('/add-percolate', extra: _server(host));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'me@example.test');
      await tester.tap(find.text('Email me a code'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '123456');
      await tester.tap(find.text('Sign in').last);
      await tester.pumpAndSettle();
    }

    String open() => container.read(percolateAccountProvider)!.url;

    await signIn('one.test');
    expect(container.read(sessionControllerProvider), isA<SessionPercolate>());
    expect(open(), 'https://one.test');
    expect(find.text('Library'), findsOneWidget);

    await signIn('two.test');
    expect(open(), 'https://two.test');
    expect(find.text('two.test'), findsOneWidget);

    // the Audiobookshelf screens are not reachable from a Percolate account
    router.go('/home');
    await tester.pumpAndSettle();
    expect(find.text('Library'), findsOneWidget);

    Future<void> openList() async {
      await tester.tap(find.byTooltip('You'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Servers and accounts'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Servers and accounts'));
      await tester.pumpAndSettle();
    }

    await openList();
    expect(find.text('Percolate'), findsNWidgets(2));
    // the one not in use
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    expect(open(), 'https://one.test');
    expect(find.text('one.test'), findsOneWidget);
    expect(find.text('Servers and accounts'), findsNothing);

    await openList();
    await tester.tap(find.byTooltip('More').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Remove, keep downloads'));
    await tester.pumpAndSettle();
    expect(
      (await container.read(serverProfileRepositoryProvider).all()).length,
      1,
    );

    // an invite link adds beside what is open, and can be backed out of
    final kept = open();
    router.go('/percolate?server=https://three.test&invite=abc123');
    await tester.pumpAndSettle();
    expect(find.text('https://three.test'), findsOneWidget);
    expect(open(), kept);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('Library'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
