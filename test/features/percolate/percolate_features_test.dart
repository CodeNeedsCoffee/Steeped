import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:steeped/features/percolate/percolate_offline.dart';
import 'package:dio/dio.dart';
import 'package:steeped/features/percolate/percolate_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_book.dart';
import 'package:steeped/features/percolate/percolate_covers.dart';
import 'package:steeped/features/percolate/percolate_desk.dart';
import 'package:steeped/features/percolate/percolate_history.dart';
import 'package:steeped/features/percolate/percolate_library.dart';
import 'package:steeped/features/percolate/percolate_jam.dart';
import 'package:steeped/features/percolate/percolate_look_controls.dart';
import 'package:steeped/features/percolate/percolate_providers.dart';
import 'package:steeped/features/percolate/percolate_screen.dart';
import 'package:steeped/features/percolate/percolate_signin.dart';
import 'package:steeped/core/audio/audio_handler_provider.dart';
import 'package:steeped/features/percolate/percolate_player.dart';
import 'package:steeped/features/percolate/percolate_social.dart';

import 'fake_server.dart';

/// Answers as a server that hasn't got something: the request fails.
Object? _missing(RequestOptions _) => throw Exception('no such function');

const _joined = {
  '/rest/v1/groups': [
    {'id': 'g', 'name': 'Club', 'owner_id': 'me', 'is_public': false},
  ],
  '/rest/v1/group_members': [
    {'group_id': 'g', 'user_id': 'me'},
  ],
};

/// What was answered before, held without files, which widget tests can't read.
class _MemoryStore extends Fake implements PercolateOffline {
  @override
  final answers = <String, Object?>{};

  @override
  Future<void> get ready => Future.value();

  @override
  final waiting = <PercolateWaiting>[];

  @override
  void belongsTo(String user) {}

  @override
  bool has(String asked) => answers.containsKey(asked);

  @override
  Object? answer(String asked) => answers[asked];

  @override
  void keep(String asked, Object? answer) => answers[asked] = answer;
}

void main() {
  testWidgets('a circle counts new posts, and a listening friend is joined', (
    tester,
  ) async {
    final server = FakeServer({
      ..._joined,
      '/rest/v1/rpc/circle_new_posts': [
        {'group_id': 'g', 'posts': 3},
      ],
      '/rest/v1/rpc/friends_listening': [
        {'user_id': 'sam', 'name': 'Sam', 'book_id': 'b', 'title': 'Night'},
      ],
      '/rest/v1/rpc/join_listener': [
        {'jam': 'j', 'book': 'b'},
      ],
    });
    final api = fakeApi(server);
    (String, String)? joined;
    await tester.pumpWidget(
      app(
        Scaffold(
          body: PercolateTogether(
            api: api,
            onJoinJam: (jam, book) async => joined = (jam, book),
          ),
        ),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('3 new posts'), findsOneWidget);
    expect(find.text('Sam is listening to Night'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Join').first);
    await tester.pumpAndSettle();
    expect(server.last('POST', '/rest/v1/rpc/join_listener').body, {
      'p_user': 'sam',
    });
    expect(joined, ('j', 'b'));
  });

  testWidgets('Together still opens on a server without the new parts', (
    tester,
  ) async {
    final api = fakeApi(
      FakeServer({
        ..._joined,
        '/rest/v1/rpc/circle_new_posts': _missing,
        '/rest/v1/rpc/friends_listening': _missing,
      }),
    );
    await tester.pumpWidget(
      app(
        Scaffold(body: PercolateTogether(api: api)),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Club'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a book says when it was published, offers its other '
      'narrators and takes a problem report', (tester) async {
    PercolateBook copy(String id, String who, int hours) => PercolateBook(
      id: id,
      title: 'Low Water',
      authors: 'Ines',
      workId: 'w',
      hasAudio: true,
      narrators: who,
      duration: Duration(hours: hours),
    );
    final server = FakeServer({
      '/rest/v1/books': [
        {'title': 'Low Water', 'owner_id': 'them', 'published_year': 2025},
      ],
      '/rest/v1/rpc/book_age': <Object>[],
    });
    final api = fakeApi(server);
    final first = copy('a', 'Jonah', 12);
    await tester.pumpWidget(
      app(
        PercolateBookScreen(
          api: api,
          book: first,
          books: [first, copy('b', 'Petra', 13)],
        ),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Published 2025'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Jonah'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Petra, 13'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Report a problem'));
    await tester.tap(find.text('Report a problem'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Chapter 2 is silent');
    await tester.tap(find.text('Tell the admin'));
    await tester.pumpAndSettle();
    expect(server.last('POST', '/rest/v1/reports').body, {
      'reporter_id': 'me',
      'subject_type': 'problem',
      'subject_id': 'a',
      'reason': 'Chapter 2 is silent',
    });
  });

  testWidgets('a search also finds series, authors and narrators', (
    tester,
  ) async {
    final api = fakeApi(FakeServer(const {}));
    await tester.pumpWidget(
      app(
        Scaffold(
          body: PercolateLibrary(
            api: api,
            books: [
              const PercolateBook(
                id: 'a',
                title: 'Low Water',
                authors: 'Ines Harrow',
                series: 'Tidewater',
                narrators: 'Jonah Vell',
              ),
            ],
            downloaded: const {},
            onOpen: (_) {},
            searching: true,
          ),
        ),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Narrators'), findsNothing);
    await tester.enterText(find.byType(TextField), 'jonah');
    await tester.pumpAndSettle();
    expect(find.text('Narrators'), findsOneWidget);
    expect(find.text('Jonah Vell'), findsOneWidget);
    expect(find.text('Ines Harrow'), findsNothing);
  });

  testWidgets('the cover of the book that is playing opens the player', (
    tester,
  ) async {
    const playing = PercolateBook(
      id: 'a',
      title: 'Low Water',
      authors: 'Ines',
      hasAudio: true,
    );
    final api = fakeApi(
      FakeServer({
        '/rest/v1/books': [
          {'title': 'Low Water', 'owner_id': 'them'},
        ],
        '/rest/v1/rpc/book_age': <Object>[],
      }),
    );
    var opened = 0;
    await tester.pumpWidget(
      app(
        PercolateBookScreen(api: api, book: playing),
        api: api,
        player: (ref) => FakePlayer(ref, now: playing),
      ),
    );
    await tester.pumpAndSettle();
    ProviderScope.containerOf(
      tester.element(find.byType(PercolateBookScreen)),
    ).read(percolateDeskProvider).player = () =>
        opened++;
    await tester.tap(find.byType(PercolateCover).first);
    expect(opened, 1);
  });

  testWidgets('the player rings its button while the sound is on its way, '
      'and its bookmark button says it marked the place', (tester) async {
    const playing = PercolateBook(
      id: 'a',
      title: 'Low Water',
      authors: 'Ines',
      hasAudio: true,
    );
    final server = FakeServer(const {});
    final api = fakeApi(server);
    final audio = FakeAudio(playing: true);
    await tester.pumpWidget(
      app(
        PercolatePlayerScreen(onBook: (_) {}),
        api: api,
        audio: audio,
        player: (ref) => FakePlayer(ref, now: playing),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    audio.playbackState.add(
      audio.playbackState.value.copyWith(
        processingState: AudioProcessingState.buffering,
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    audio.playbackState.add(
      audio.playbackState.value.copyWith(
        processingState: AudioProcessingState.ready,
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Bookmark'));
    await tester.tap(find.text('Bookmark'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Bookmarked'), findsOneWidget);
    expect(server.changes.single.path, '/rest/v1/bookmarks');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Bookmarked'), findsNothing);
  });

  testWidgets('a book page shows that its tabs are on their way', (
    tester,
  ) async {
    const b = PercolateBook(id: 'a', title: 'Low Water', authors: 'Ines');
    final api = fakeApi(
      FakeServer({
        '/rest/v1/books': [
          {'title': 'Low Water', 'owner_id': 'them'},
        ],
        '/rest/v1/rpc/book_age': <Object>[],
      }),
    );
    await tester.pumpWidget(
      app(
        PercolateBookScreen(api: api, book: b),
        api: api,
      ),
    );
    expect(find.byType(PercolateSkeleton), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(PercolateSkeleton), findsNothing);
    expect(find.text('About'), findsOneWidget);
  });

  testWidgets('a book opened before shows as it was while the server is slow', (
    tester,
  ) async {
    const b = PercolateBook(id: 'a', title: 'Low Water', authors: 'Ines');
    final store = _MemoryStore();
    final answers = <String, Object?>{
      '/rest/v1/books': [
        {'title': 'Low Water', 'owner_id': 'them', 'description': 'Tides.'},
      ],
      '/rest/v1/rpc/book_age': <Object>[],
    };
    final first = fakeApi(FakeServer(answers))..offlineStore = store;
    await tester.pumpWidget(
      app(
        PercolateBookScreen(api: first, book: b),
        api: first,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tides.'), findsOneWidget);

    final never = Completer<Object?>();
    final slow = fakeApi(FakeServer({'/rest/v1/books': (_) => never.future}))
      ..offlineStore = store;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      app(
        PercolateBookScreen(api: slow, book: b),
        api: slow,
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Tides.'), findsOneWidget);
    expect(find.byType(PercolateSkeleton), findsNothing);
    never.complete(<Object>[]);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('history lists what was listened to, and can be erased', (
    tester,
  ) async {
    final server = FakeServer({
      '/rest/v1/listening_sessions': [
        {
          'started_at': '2026-12-20T18:00:00Z',
          'listened_ms': 1800000,
          'books': {'title': 'Low Water'},
        },
      ],
    });
    final api = fakeApi(server);
    await tester.pumpWidget(app(PercolateHistoryScreen(api: api), api: api));
    await tester.pumpAndSettle();
    expect(find.text('Low Water'), findsOneWidget);

    await tester.tap(find.text('Erase listening history'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Erase'));
    await tester.pumpAndSettle();
    expect(
      server.changes.map((s) => s.path),
      containsAll(['/rest/v1/listening_sessions', '/rest/v1/progress_history']),
    );
  });

  test('a join makes the sharer lead from where they are', () async {
    final server = FakeServer({
      '/rest/v1/jam_sessions': [
        {
          'host_id': 'me',
          'book_id': 'a',
          'control': 'host',
          'playing': true,
          'position_ms': 0,
          'rate': 1,
          'anchored_at': '2026-12-23T10:00:00Z',
          'version': 0,
          'ended_at': null,
        },
      ],
      '/rest/v1/rpc/server_time': '2026-12-23T10:00:00Z',
      '/rest/v1/rpc/control_jam': 1,
    });
    final api = fakeApi(server);
    final container = ProviderContainer(
      overrides: [
        ...signedIn(api),
        percolateApiProvider.overrideWithValue(api),
        audioHandlerProvider.overrideWithValue(FakeAudio()),
        percolatePlayerProvider.overrideWith(
          (ref) => FakePlayer(ref, position: const Duration(minutes: 5)),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(percolateJamProvider).adopt('j');
    final sent = server.last('POST', '/rest/v1/rpc/control_jam').body! as Map;
    expect(sent['p_position_ms'], 300000);
    expect(container.read(percolateJamProvider).hosting, isTrue);
  });

  test('Apple and Google are offered only where they can work', () {
    const both = {'apple', 'google'};
    expect(percolateProviders(both, TargetPlatform.android), [
      'apple',
      'google',
    ]);
    expect(percolateProviders({'google'}, TargetPlatform.android), ['google']);
    // an iPhone app may not offer Google without Apple
    expect(percolateProviders({'google'}, TargetPlatform.iOS), isEmpty);
    expect(percolateProviders(both, TargetPlatform.linux), isEmpty);
  });

  test('the browser gets a challenge and the phone keeps its key', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    String? opened;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('steeped/signin'), (
          call,
        ) async {
          opened = call.arguments as String;
          return null;
        });
    final browser = PercolateBrowserSignIn();
    final server = fakeApi(FakeServer()).server!;
    await browser.start(server, 'google', invite: 'code', username: 'jo');

    final url = Uri.parse(opened!);
    expect(url.path, '/auth/v1/authorize');
    expect(url.queryParameters['provider'], 'google');
    expect(url.queryParameters['redirect_to'], percolateSignInReturn);
    final pending = (await browser.take())!;
    expect(url.queryParameters['code_challenge'], isNot(pending.verifier));
    expect(pending.invite, 'code');
    expect(await browser.take(), isNull);
  });

  testWidgets('an account that was never invited is turned away', (
    tester,
  ) async {
    final server = FakeServer({
      '/auth/v1/token': {
        'access_token': fakeToken(),
        'refresh_token': 'r',
        'expires_in': 3600,
        'user': {'id': 'stranger'},
      },
      '/auth/v1/user': {'factors': <Object>[]},
      '/auth/v1/settings': {
        'external': {'google': true},
      },
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          percolateDioProvider.overrideWithValue(
            Dio()..httpClientAdapter = server,
          ),
          percolateDownloadsProvider.overrideWithValue(FakeDownloads()),
          percolateBrowserSignInProvider.overrideWithValue(
            _Waiting(fakeApi(server).server!),
          ),
        ],
        child: app(const PercolateScreen(adding: true, code: 'abc')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('isn’t a member'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(server.last('POST', '/auth/v1/token').body, {
      'auth_code': 'abc',
      'code_verifier': 'v',
    });
  });
}

class _Waiting extends PercolateBrowserSignIn {
  _Waiting(this.server);
  final PercolateServer server;

  @override
  Future<PercolatePending?> take() async =>
      (server: server, verifier: 'v', invite: '', username: '');
}
