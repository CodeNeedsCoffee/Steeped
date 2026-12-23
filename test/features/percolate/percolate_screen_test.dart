import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:steeped/core/audio/audio_handler_provider.dart';
import 'package:steeped/core/audio/steeped_audio_handler.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_downloads.dart';
import 'package:steeped/features/percolate/percolate_providers.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_screen.dart';
import 'package:steeped/l10n/l10n.dart';

import 'fake_server.dart';

void main() {
  testWidgets('starts by asking where the library is', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PercolateScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Where is your library?'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an invite link fills in the sign-in form', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PercolateScreen(server: 'https://p.test', invite: 'abc123'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // nothing is contacted until Continue is tapped
    expect(find.text('https://p.test'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('deleting names the child accounts and waits for a yes', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'percolate_server': jsonEncode({
        'url': 'https://p.test',
        'name': 'Home',
        'supabase_url': 'https://s.test',
        'supabase_anon_key': 'anon',
      }),
      'percolate_session': jsonEncode({
        'user_id': 'u1',
        'access_token': 'a',
        'refresh_token': 'r',
        'expires_at': DateTime.now()
            .add(const Duration(hours: 1))
            .toIso8601String(),
      }),
    });
    final fake = _Fake();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          percolateDioProvider.overrideWithValue(
            Dio()..httpClientAdapter = fake,
          ),
          audioHandlerProvider.overrideWithValue(_NoAudio()),
          // real file access never finishes inside a widget test
          percolateDownloadsProvider.overrideWithValue(_NoDownloads()),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PercolateScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> ask() async {
      await tester.tap(find.text('You'));
      await tester.pumpAndSettle();
      // the page is longer than the window
      await tester.scrollUntilVisible(
        find.text('Delete account'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
    }

    await ask();
    expect(find.text('Robin'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(fake.deleted, isFalse);

    await ask();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(fake.deleted, isTrue);
    expect(find.text('Your account was deleted.'), findsOneWidget);
    expect(
      await const FlutterSecureStorage().read(key: 'percolate_session'),
      isNull,
    );
    expect(tester.takeException(), isNull);
  });

  Future<void> start(WidgetTester tester, {List<PercolateDownload>? kept}) {
    final api = fakeApi(
      FakeServer({'/auth/v1/user': (_) => throw Exception('no connection')}),
    );
    FlutterSecureStorage.setMockInitialValues({
      'percolate_server': jsonEncode(api.server!.toJson()),
      'percolate_session': jsonEncode(api.session!.toJson()),
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      app(
        const PercolateScreen(),
        api: api,
        downloads: FakeDownloads(kept ?? const []),
      ),
    );
  }

  testWidgets('out of reach with nothing kept, it offers to try again', (
    tester,
  ) async {
    await start(tester);
    await tester.pumpAndSettle();
    expect(find.text("Can't reach your library"), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    // still offered after looking at something else
    await tester.tap(find.byTooltip('You'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('out of reach, downloads still open in every tab', (
    tester,
  ) async {
    await start(
      tester,
      kept: const [
        PercolateDownload(
          book: PercolateBook(id: 'b', title: 'Emma', authors: 'Austen'),
          files: [],
          paths: [],
        ),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.text("You're offline. Showing what's downloaded."), findsOne);
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text("You're offline. Showing downloads."), findsOne);
    expect(find.text('Emma'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('asking for a code shows it is working and sends once', (
    tester,
  ) async {
    final fake = FakeServer({
      '/api/v1/server': {
        'name': 'Home',
        'supabase_url': 'https://s.test',
        'supabase_anon_key': 'anon',
        'auth_url': 'https://s.test/auth/v1',
      },
    });
    final answer = Completer<void>();
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          percolateDioProvider.overrideWithValue(
            Dio()
              ..httpClientAdapter = fake
              ..interceptors.add(
                InterceptorsWrapper(
                  onRequest: (options, handler) async {
                    if (options.path.endsWith('/otp')) await answer.future;
                    handler.next(options);
                  },
                ),
              ),
          ),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PercolateScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'p.test');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'a@b.test');
    // twice before the button is drawn disabled
    await tester.tap(find.text('Email me a code'));
    await tester.tap(find.text('Email me a code'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    answer.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(fake.sent.where((r) => r.path.endsWith('/otp')), hasLength(1));
  });
}

/// A guardian of one child, on a server with no books.
class _Fake implements HttpClientAdapter {
  bool deleted = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (options.method == 'DELETE') deleted = true;
    final body = switch (path) {
      '/auth/v1/user' => {'factors': <Object>[]},
      '/rest/v1/account_limits' => [
        {'user_id': 'c1'},
      ],
      '/rest/v1/profiles' => [
        {'display_name': 'Robin'},
      ],
      '/api/v1/account' => {'accounts_deleted': 2},
      _ => <Object>[],
    };
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// The player is never touched in this test beyond being stopped.
class _NoAudio extends Fake implements SteepedAudioHandler {}

class _NoDownloads extends Fake implements PercolateDownloads {
  @override
  Future<List<PercolateDownload>> all() async => const [];

  @override
  Future<void> removeAll() async {}
}
