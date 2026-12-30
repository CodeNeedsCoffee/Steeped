import 'dart:convert';
import 'dart:typed_data';

import 'package:audio_service/audio_service.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show AudioPlayer;
import 'package:rxdart/rxdart.dart';
import 'package:steeped/features/auth/data/server_profile_repository.dart';
import 'package:steeped/core/audio/audio_handler_provider.dart';
import 'package:steeped/core/audio/steeped_audio_handler.dart';
import 'package:steeped/core/storage/app_database.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_downloads.dart';
import 'package:steeped/features/percolate/percolate_player.dart';
import 'package:steeped/features/percolate/percolate_providers.dart';
import 'package:steeped/l10n/l10n.dart';

/// One request the app made.
typedef Sent = ({
  String method,
  String path,
  Map<String, String> query,
  Object? body,
});

/// An answer that is a refusal.
class Refused {
  const Refused(this.status);

  final int status;
}

/// Answers by path (or "METHOD path"); anything else gets an empty list.
class FakeServer implements HttpClientAdapter {
  FakeServer([Map<String, Object?>? answers]) : answers = {...?answers};

  final Map<String, Object?> answers;
  final sent = <Sent>[];

  /// The requests that change something.
  Iterable<Sent> get changes => sent.where((s) => s.method != 'GET');

  Sent last(String method, String path) =>
      sent.lastWhere((s) => s.method == method && s.path == path);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    sent.add((
      method: options.method,
      path: path,
      query: options.uri.queryParameters,
      body: options.data,
    ));
    // the one-call book list answers with what a test says the books are
    final asked = path == '/rest/v1/rpc/my_books' && !answers.containsKey(path)
        ? '/rest/v1/books'
        : path;
    var body = answers.containsKey('${options.method} $asked')
        ? answers['${options.method} $asked']
        : answers['GET $asked'] ?? answers[asked] ?? <Object>[];
    if (body is Function) {
      body = (body as Object? Function(RequestOptions))(options);
    }
    final refused = body is Refused ? body.status : null;
    return ResponseBody.fromString(
      jsonEncode(refused == null ? body : {'message': 'no'}),
      refused ?? 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// What the app holds when a Percolate account is open, with [api]'s sign-in.
List<Override> signedIn(PercolateApi api, {String name = ''}) => [
  percolateAccountProvider.overrideWith(
    (ref) => PercolateAccount(
      profileId: 'p',
      url: api.server!.url,
      name: name,
      server: api.server,
      session: api.session,
    ),
  ),
  appDatabaseProvider.overrideWith((ref) {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    ref.onDispose(db.close);
    return db;
  }),
  // the saved servers, without watching the database for them
  serverProfilesProvider.overrideWith((ref) => Stream.value(const [])),
];

/// A token whose "aal" claim is [aal].
String fakeToken([String aal = 'aal1']) =>
    'x.${base64Url.encode(utf8.encode(jsonEncode({'aal': aal})))}.y';

/// A signed-in client talking to [server].
PercolateApi fakeApi(FakeServer server, {String aal = 'aal1'}) {
  final api = PercolateApi(dio: Dio()..httpClientAdapter = server);
  api.server = const PercolateServer(
    url: 'https://p.test',
    name: 'Home',
    supabaseUrl: 'https://s.test',
    anonKey: 'anon',
    authUrl: 'https://s.test/auth/v1',
  );
  api.session = PercolateSession(
    userId: 'me',
    accessToken: fakeToken(aal),
    refreshToken: 'r',
    expiresAt: DateTime.now().add(const Duration(hours: 1)),
  );
  return api;
}

/// Silent sound, which can be told what it is doing.
class FakeAudio extends Fake implements SteepedAudioHandler {
  FakeAudio({bool playing = false})
    : playbackState = BehaviorSubject.seeded(PlaybackState(playing: playing));

  @override
  final BehaviorSubject<PlaybackState> playbackState;

  @override
  final mediaItem = BehaviorSubject<MediaItem?>.seeded(null);

  @override
  Stream<double> get globalPositionStream => const Stream.empty();

  @override
  double get globalPositionSeconds => 0;

  @override
  int jumpBackSeconds = 30;

  @override
  int jumpForwardSeconds = 30;

  @override
  bool allowSeekOnMediaControls = true;

  @override
  double playbackSpeed = 1;

  /// What the sleep timer turned the sound down to.
  double volume = 1;

  @override
  Future<void> setVolume(double volume) async => this.volume = volume;

  @override
  AudioPlayer get player => _FakePlayerCore();

  @override
  Future<void> play() async =>
      playbackState.add(playbackState.value.copyWith(playing: true));

  @override
  Future<void> pause() async =>
      playbackState.add(playbackState.value.copyWith(playing: false));

  @override
  Future<void> setSpeed(double speed) async {}
}

class _FakePlayerCore extends Fake implements AudioPlayer {
  @override
  bool get playing => false;

  @override
  double get speed => 1;

  @override
  Stream<double> get speedStream => const Stream.empty();
}

/// Nothing is downloaded: real file access never finishes in a widget test.
class FakeDownloads extends Fake implements PercolateDownloads {
  FakeDownloads([this.kept = const []]);

  final List<PercolateDownload> kept;

  @override
  Future<Map<String, Object?>> keptHome() async => const {};

  @override
  Future<void> keepHome(Map<String, Object?> answers) async {}

  @override
  Future<List<PercolateBook>> keptLibrary() async => const [];

  @override
  Future<void> keepLibrary(List<Object?> rows) async {}

  @override
  Future<List<PercolateDownload>> all() async => kept;

  @override
  Future<PercolateDownload?> find(String bookId) async =>
      kept.where((d) => d.book.id == bookId).firstOrNull;

  @override
  Future<void> removeAll() async {}
}

/// A player stopped at one place in [now].
class FakePlayer extends PercolatePlayer {
  FakePlayer(
    super.ref, {
    PercolateBook? now,
    this.position = Duration.zero,
    this.total,
    List<(String, Duration)> chapters = const [],
  }) {
    book.value = now;
    this.chapters = chapters;
  }

  @override
  final Duration position;

  @override
  final Duration? total;

  @override
  bool get isLoaded => book.value != null;
}

Widget app(
  Widget home, {
  PercolateApi? api,
  ThemeData? theme,
  double scale = 1,
  FakeAudio? audio,
  FakeDownloads? downloads,
  PercolatePlayer Function(Ref)? player,
}) => ProviderScope(
  overrides: [
    if (api != null) ...[
      ...signedIn(api),
      percolateApiProvider.overrideWithValue(api),
    ],
    if (player != null) percolatePlayerProvider.overrideWith(player),
    audioHandlerProvider.overrideWithValue(audio ?? FakeAudio()),
    percolateDownloadsProvider.overrideWithValue(downloads ?? FakeDownloads()),
  ],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: home,
  ),
);
