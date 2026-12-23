import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/core/audio/audio_handler_provider.dart';
import 'package:steeped/core/network/dio_client.dart';
import 'package:steeped/core/storage/app_database.dart';
import 'package:steeped/features/auth/data/server_profile_repository.dart';
import 'package:steeped/features/auth/state/profile_switcher.dart';
import 'package:steeped/features/auth/state/session_controller.dart';
import 'package:steeped/features/auth/state/session_state.dart';
import 'package:steeped/features/library/home_shell_screen.dart';
import 'package:steeped/features/library/library_actions.dart';
import 'package:steeped/features/library/state/to_be_read.dart';
import 'package:steeped/features/library/to_be_read_screen.dart';
import 'package:steeped/features/player/state/pending_sync_controller.dart';
import 'package:steeped/features/player/state/playback_controller.dart';
import 'package:steeped/l10n/l10n.dart';
import 'package:steeped/models/library_item.dart';
import 'package:steeped/models/library_item_detail.dart';
import 'package:steeped/models/personalized_shelf.dart';

import '../percolate/fake_server.dart' show FakeAudio;

Map<String, dynamic> _book(String id, {bool finished = false}) => {
  'id': id,
  'libraryId': 'lib',
  'mediaType': 'book',
  'updatedAt': 1,
  'media': {
    'duration': 3600.0,
    'numTracks': 1,
    'metadata': {'title': 'Book $id', 'authorName': 'Ann'},
  },
  if (finished)
    'userMediaProgress': {'isFinished': true, 'progress': 1, 'currentTime': 0},
};

/// The few Audiobookshelf calls the list needs, with its habit of deleting a
/// playlist along with its last book.
class _Server implements HttpClientAdapter {
  final playlists = <Map<String, dynamic>>[];
  final finished = <String>{};
  final calls = <String>[];
  bool offline = false;

  /// Covers need plugins a test doesn't have; without them a row is told its
  /// title another way.
  bool covers = true;
  int _made = 0;

  List<String> ids(int list) => [
    for (final i in playlists[list]['items'] as List)
      (i as Map)['libraryItemId'] as String,
  ];

  Map<String, dynamic> make(String name, List<String> books) {
    final p = {
      'id': 'p${++_made}',
      'libraryId': 'lib',
      'name': name,
      'items': [for (final b in books) _entry(b)],
    };
    playlists.add(p);
    return p;
  }

  Map<String, dynamic> _entry(String id) => {
    'libraryItemId': id,
    if (covers) 'libraryItem': _book(id) else 'episode': {'title': 'Book $id'},
  };

  Object? _answer(RequestOptions o) {
    final path = o.path.split('/').skip(1).toList(); // api, ...
    final body = o.data is Map ? o.data as Map : const {};
    if (path[1] == 'libraries' && path.last == 'playlists') {
      return {'results': playlists};
    }
    if (path[1] == 'items') {
      return _book(path[2], finished: finished.contains(path[2]));
    }
    if (path[1] == 'me' && path.length > 3) {
      body['isFinished'] == true
          ? finished.add(path[3])
          : finished.remove(path[3]);
      return {};
    }
    if (path[1] == 'playlists') {
      if (o.method == 'POST' && path.length == 2) {
        return make(body['name'] as String, [
          for (final i in body['items'] as List)
            (i as Map)['libraryItemId'] as String,
        ]);
      }
      final p = playlists.where((p) => p['id'] == path[2]).firstOrNull;
      if (p == null) return null;
      final items = p['items'] as List;
      if (o.method == 'POST') items.add(_entry(body['libraryItemId'] as String));
      if (o.method == 'PATCH' && body['items'] is List) {
        p['items'] = [
          for (final i in body['items'] as List)
            _entry((i as Map)['libraryItemId'] as String),
        ];
      }
      if (o.method == 'DELETE') {
        items.removeWhere((i) => (i as Map)['libraryItemId'] == path[4]);
        if (items.isEmpty) playlists.remove(p);
      }
      return p;
    }
    return {};
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    calls.add('${options.method} ${options.path}');
    final a = _answer(options);
    return ResponseBody.fromString(
      jsonEncode(a ?? {}),
      a == null ? 404 : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late ProviderContainer container;
  late _Server server;

  Future<void> open() async {
    FlutterSecureStorage.setMockInitialValues({
      'session.activeProfile': 'a',
      'profile:a:serverUrl': 'https://one.test',
      'profile:a:legacyToken': 'tok',
      'profile:a:userSnapshot': jsonEncode({
        'id': 'id-a',
        'username': 'alice',
        'type': 'user',
        'isActive': true,
      }),
    });
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        audioHandlerProvider.overrideWithValue(FakeAudio()),
        dioProvider.overrideWithValue(
          Dio(BaseOptions(baseUrl: 'https://one.test'))
            ..httpClientAdapter = server,
        ),
      ],
    );
    container.read(sessionControllerProvider);
    for (var i = 0; i < 200; i++) {
      if (container.read(sessionControllerProvider) is SessionAuthenticated) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('never signed in');
  }

  setUp(() async {
    server = _Server();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await ServerProfileRepository(
      db,
    ).upsert(id: 'a', serverUrl: 'https://one.test', username: 'alice');
    await open();
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  ToBeRead list() => container.read(toBeReadProvider);

  group('the list', () {
    test('is made with the first book, and again when it was emptied', () async {
      expect(await list().add('lib', ['1']), 1);
      expect(server.playlists.single['name'], 'To be read');
      expect(await list().add('lib', ['1', '2']), 1);
      expect(server.ids(0), ['1', '2']);
      await list().remove('lib', '1');
      await list().remove('lib', '2');
      expect(server.playlists, isEmpty);
      await list().add('lib', ['3']);
      expect(server.ids(0), ['3']);
    });

    test('two quick taps make one list', () async {
      await Future.wait([
        list().add('lib', ['1']),
        list().add('lib', ['2']),
      ]);
      expect(server.playlists, hasLength(1));
      expect(server.ids(0), ['1', '2']);
    });

    test('is known by its id once found, even when renamed', () async {
      server.make('to be READ', ['1']);
      await list().add('lib', ['2']);
      expect(server.playlists, hasLength(1));
      server.playlists.single['name'] = 'Later';
      server.make('To be read', []);
      await list().add('lib', ['3']);
      expect(server.ids(0), ['1', '2', '3']);
    });

    test('puts a book on top, and back where it stood', () async {
      await list().add('lib', ['1', '2', '3']);
      await list().add('lib', ['3'], at: 0);
      expect(server.ids(0), ['3', '1', '2']);
      final at = await list().remove('lib', '1');
      expect(at, 1);
      await list().add('lib', ['1'], at: at);
      expect(server.ids(0), ['3', '1', '2']);
    });

    test('lets a finished book go and names the next', () async {
      await list().add('lib', ['1', '2']);
      final left = await list().finished('1');
      expect(left.at, 0);
      expect(left.next!.libraryItemId, '2');
      expect(server.ids(0), ['2']);
    });

    test('a book finished offline leaves when the list is next read', () async {
      await list().add('lib', ['1', '2']);
      server.offline = true;
      expect((await list().finished('1', libraryId: 'lib')).at, isNull);
      server.offline = false;
      final sub = container.listen(toBeReadListProvider('lib'), (_, _) {});
      final seen = await container.read(toBeReadListProvider('lib').future);
      expect([for (final i in seen!.items) i.libraryItemId], ['2']);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(server.ids(0), ['2']);
      sub.close();
    });
  });

  test('Next up follows Continue, without the books already there', () async {
    await list().add('lib', ['1', '2']);
    final sub = container.listen(toBeReadListProvider('lib'), (_, _) {});
    final l = await container.read(toBeReadListProvider('lib').future);
    sub.close();
    PersonalizedShelf shelf(String id, List<LibraryItem> items) =>
        PersonalizedShelf(
          id: id,
          label: id,
          type: ShelfEntityType.item,
          items: items,
          seriesEntries: const [],
          authorEntries: const [],
        );
    final out = withNextUp(
      [
        shelf('continue-listening', [LibraryItem.fromJson(_book('1'))]),
        shelf('recently-added', const []),
      ],
      l,
      'Next up',
    );
    expect([for (final s in out) s.id], [
      'continue-listening',
      nextUpShelf,
      'recently-added',
    ]);
    expect([for (final i in out[1].items) i.id], ['2']);
    expect(withNextUp(const [], null, 'Next up'), isEmpty);
  });

  group('on screen', () {
    Future<void> show(WidgetTester tester, Widget child) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: child),
          ),
        ),
      );
    }

    /// The database and the pretend server answer in real time.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    Widget opener(void Function(BuildContext, WidgetRef) tap) => Consumer(
      builder: (context, ref, _) => TextButton(
        onPressed: () => tap(context, ref),
        child: const Text('open'),
      ),
    );

    testWidgets('the button switches on, and Undo switches it off', (
      tester,
    ) async {
      await show(tester, const ToBeReadButton(libraryId: 'lib', itemId: '1'));
      await settle(tester);
      await tester.tap(find.text('To be read'));
      await settle(tester);
      expect(server.ids(0), ['1']);
      expect(find.text('On your To be read list'), findsNWidgets(2));
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(server.playlists, isEmpty);
      expect(find.text('To be read'), findsOneWidget);
    });

    testWidgets('a swipe takes a book off, and Undo puts it back', (
      tester,
    ) async {
      server
        ..covers = false
        ..make('To be read', ['1', '2']);
      await show(tester, const ToBeReadScreen(libraryId: 'lib'));
      await settle(tester);
      expect(find.textContaining('Next up'), findsOneWidget);
      await tester.drag(find.text('Book 1'), const Offset(-600, 0));
      await settle(tester);
      expect(server.ids(0), ['2']);
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(server.ids(0), ['1', '2']);
      expect(find.text('Book 1'), findsOneWidget);
    });

    testWidgets('an unfinished book offers Mark finished, not Start over', (
      tester,
    ) async {
      server.make('To be read', ['1', '2']);
      final item = LibraryItem.fromJson(_book('1'));
      await show(
        tester,
        opener((c, ref) => showItemQuickActions(c, ref, item)),
      );
      await tester.tap(find.text('open'));
      await settle(tester);
      expect(find.text('Start over'), findsNothing);
      expect(find.text('Play next'), findsNothing); // nothing is playing
      await tester.ensureVisible(find.text('Mark finished'));
      await tester.tap(find.text('Mark finished'));
      await settle(tester);
      expect(server.finished, {'1'});
      expect(server.ids(0), ['2']);
      await tester.tap(find.text('Put back'));
      await settle(tester);
      expect(server.ids(0), ['1', '2']);
    });

    testWidgets('Start over asks first', (tester) async {
      server.finished.add('1');
      final item = LibraryItem.fromJson(_book('1'));
      await show(
        tester,
        opener((c, ref) => showItemQuickActions(c, ref, item)),
      );
      await tester.tap(find.text('open'));
      await settle(tester);
      expect(find.text('Mark finished'), findsNothing);
      await tester.ensureVisible(find.text('Start over'));
      await tester.tap(find.text('Start over'));
      await settle(tester);
      expect(find.text('Start over?'), findsOneWidget);
      expect(server.finished, {'1'});
      await tester.tap(find.widgetWithText(FilledButton, 'Start over'));
      await settle(tester);
      expect(server.finished, isEmpty);
    });

    testWidgets('Play next goes right after what is playing', (tester) async {
      late WidgetRef ref;
      await show(tester, opener((_, r) => ref = r));
      await tester.tap(find.text('open'));
      LibraryItem book(String id) => LibraryItem.fromJson(_book(id));
      container.read(currentPlaybackItemProvider.notifier).state =
          LibraryItemDetail.fromJson(_book('1'));
      playNext(ref, book('2'));
      playNext(ref, book('3'));
      List<String> queue() => [
        for (final i in container.read(playQueueProvider)!.items)
          i.libraryItemId,
      ];
      expect(queue(), ['1', '3', '2']);
      playNext(ref, book('2'));
      expect(queue(), ['1', '2', '3']);
      container.read(currentPlaybackItemProvider.notifier).state = null;
    });

    testWidgets('signing out asks, and says what would be lost', (
      tester,
    ) async {
      await tester.runAsync(
        () => container
            .read(pendingSyncRepositoryProvider)
            .enqueue(libraryItemId: '1', currentTime: 5, duration: 10),
      );
      await show(tester, opener(confirmAndSignOut));
      await tester.tap(find.text('open'));
      await settle(tester);
      expect(find.text('Sign out of one.test?'), findsOneWidget);
      expect(find.textContaining('one book hasn’t'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await settle(tester);
      expect(
        container.read(sessionControllerProvider),
        isA<SessionAuthenticated>(),
      );
    });
  });
}
