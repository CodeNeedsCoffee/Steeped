import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show PlayerException;
import 'package:steeped/core/audio/audio_handler_provider.dart';
import 'package:steeped/core/audio/car_content_tree.dart';
import 'package:steeped/core/audio/steeped_audio_handler.dart';
import 'package:steeped/core/network/connectivity_service.dart';
import 'package:steeped/core/storage/app_database.dart';
import 'package:steeped/features/auth/data/server_profile_repository.dart';
import 'package:steeped/features/auth/state/session_controller.dart';
import 'package:steeped/features/auth/state/session_state.dart';
import 'package:steeped/features/player/state/playback_controller.dart';
import 'package:steeped/features/stats/state/history_state.dart';
import 'package:steeped/features/stats/state/stats_providers.dart';

/// Stands in for the platform player. Loading asks the real test server for
/// the file and gives up quickly, the way ExoPlayer does after 8 seconds.
class _FakeHandler extends BaseAudioHandler implements SteepedAudioHandler {
  static const patience = Duration(milliseconds: 400);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  void Function()? onItemFinished;
  @override
  void Function(PlayerException)? onPlayerError;
  @override
  CarContentTree? contentTree;
  @override
  int jumpBackSeconds = 30;
  @override
  int jumpForwardSeconds = 30;
  @override
  bool allowSeekOnMediaControls = true;
  @override
  double playbackSpeed = 1;
  @override
  double globalPositionSeconds = 0;

  final loads = <double>[];
  bool get playing => playbackState.value.playing;

  void _emit({bool? playing, AudioProcessingState? state}) {
    final now = playbackState.value;
    playbackState.add(
      now.copyWith(
        playing: playing ?? now.playing,
        processingState: state ?? now.processingState,
      ),
    );
  }

  @override
  Future<void> loadItem({
    required item,
    required List<Uri> sourceUris,
    double startPosition = 0,
    Uri? artUri,
  }) async {
    loads.add(startPosition);
    globalPositionSeconds = startPosition;
    _emit(state: AudioProcessingState.loading);
    final client = HttpClient();
    try {
      final request = await client.getUrl(sourceUris.first).timeout(patience);
      final response = await request.close().timeout(patience);
      if (response.statusCode >= 400) throw const HttpException('refused');
      _emit(state: AudioProcessingState.ready);
    } catch (_) {
      _emit(state: AudioProcessingState.idle);
      throw PlayerException(0, 'Source error', null);
    } finally {
      client.close(force: true);
    }
  }

  void breakStream() {
    _emit(state: AudioProcessingState.idle);
    onPlayerError?.call(PlayerException(0, 'Source error', null));
  }

  @override
  Future<void> play() async => _emit(playing: true);
  @override
  Future<void> pause() async => _emit(playing: false);
  @override
  Future<void> stop() async =>
      _emit(playing: false, state: AudioProcessingState.idle);
  @override
  Future<void> seekToGlobalPosition(double seconds) async =>
      globalPositionSeconds = seconds;
}

class _Online extends Fake implements Connectivity {
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => [
    ConnectivityResult.wifi,
  ];
  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

/// Ending a session refreshes History, which these tests don't cover.
class _NoHistory extends HistoryController {
  @override
  HistoryState build() => const HistoryState.initial();
}

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late HttpServer server;
  late _FakeHandler handler;

  /// While set, audio requests hang until it completes.
  Completer<void>? stall;
  late int audioStatus;

  setUp(() async {
    stall = null;
    audioStatus = 206;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      if (request.uri.path.contains('/file/')) {
        await stall?.future;
        response.statusCode = audioStatus;
        response.add([1]);
      } else {
        response.headers.contentType = ContentType.json;
        response.write(
          jsonEncode({
            'id': 'book',
            'mediaType': 'book',
            'media': {
              'metadata': {'title': 'Book'},
              'duration': 1000,
              'tracks': [
                {
                  'index': 1,
                  'contentUrl': '/api/items/book/file/1',
                  'duration': 1000,
                  'startOffset': 0,
                },
              ],
            },
            'userMediaProgress': {'currentTime': 120, 'duration': 1000},
          }),
        );
      }
      await response.close().catchError((_) {});
    });
    final url = 'http://127.0.0.1:${server.port}';
    FlutterSecureStorage.setMockInitialValues({
      'session.activeProfile': 'a',
      'profile:a:serverUrl': url,
      'profile:a:legacyToken': 'tok',
      'profile:a:userSnapshot': jsonEncode({
        'id': 'id-a',
        'username': 'a',
        'type': 'user',
        'isActive': true,
        'permissions': {'download': true},
      }),
    });
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await ServerProfileRepository(
      db,
    ).upsert(id: 'a', serverUrl: url, username: 'a', lastUsedAt: 1);
    handler = _FakeHandler();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        audioHandlerProvider.overrideWithValue(handler),
        connectivityProvider.overrideWithValue(_Online()),
        historyControllerProvider.overrideWith(_NoHistory.new),
      ],
    );
    container.read(sessionControllerProvider);
    for (var i = 0; i < 200; i++) {
      if (container.read(sessionControllerProvider) is SessionAuthenticated) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(
      container.read(sessionControllerProvider),
      isA<SessionAuthenticated>(),
    );
  });

  tearDown(() async {
    if (stall?.isCompleted == false) stall!.complete();
    await container.read(playbackControllerProvider.notifier).closePlayer();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    container.dispose();
    await server.close(force: true);
    await db.close();
  });

  PlaybackController controller() =>
      container.read(playbackControllerProvider.notifier);
  bool reconnecting() => container.read(isReconnectingProvider);
  Future<void> settle([int ms = 600]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  Future<void> startPlaying() async {
    await controller().playItem('book');
    expect(handler.playing, isTrue);
    expect(handler.loads, [120]);
    handler.globalPositionSeconds = 300;
  }

  test('a stalled server is waited for, without spending reloads', () async {
    await startPlaying();
    stall = Completer();
    handler.breakStream();
    await settle(3500);
    expect(handler.loads, hasLength(1), reason: 'no reload while it stalls');
    expect(reconnecting(), isTrue);

    stall!.complete();
    await settle();
    expect(handler.loads, [120, 300], reason: 'resumes where it stopped');
    expect(handler.playing, isTrue);
    expect(reconnecting(), isFalse);
  });

  test('a book that fails to open starts once the server answers', () async {
    stall = Completer();
    await controller().playItem('book');
    expect(handler.playing, isTrue, reason: 'keeps the player service alive');
    expect(reconnecting(), isTrue);

    stall!.complete();
    await settle();
    expect(handler.loads, [120, 120]);
    expect(handler.playbackState.value.processingState,
        AudioProcessingState.ready);
    expect(reconnecting(), isFalse);
  });

  test('pausing stops the reconnect, playing starts it again', () async {
    await startPlaying();
    stall = Completer();
    handler.breakStream();
    await settle(300);
    // As from the lock screen: straight to the handler.
    await handler.pause();
    await settle(100);
    expect(reconnecting(), isFalse);
    stall!.complete();
    await settle();
    expect(handler.playing, isFalse);
    expect(handler.loads, hasLength(1));

    await handler.play();
    await settle();
    expect(handler.loads, [120, 300]);
    expect(handler.playing, isTrue);
  });

  test('pause then play while still waiting ends up playing', () async {
    await startPlaying();
    stall = Completer();
    handler.breakStream();
    await settle(300);
    await handler.pause();
    await settle(100);
    await handler.play();
    await settle(100);
    expect(reconnecting(), isTrue);
    stall!.complete();
    await settle();
    expect(handler.loads, [120, 300]);
    expect(handler.playing, isTrue);
  });

  test('a skip made while waiting is where playback resumes', () async {
    await startPlaying();
    stall = Completer();
    handler.breakStream();
    await settle(300);
    await handler.seekToGlobalPosition(500);
    stall!.complete();
    await settle();
    expect(handler.loads, [120, 500]);
  });

  test('a missing file gives up at once and play tries again', () async {
    await startPlaying();
    audioStatus = 404;
    handler.breakStream();
    await settle();
    expect(handler.playing, isFalse);
    expect(reconnecting(), isFalse);
    expect(container.read(reconnectNoticeProvider), ReconnectNotice.failed);

    audioStatus = 206;
    await controller().resume();
    await settle();
    expect(handler.loads, [120, 300]);
    expect(handler.playing, isTrue);
    expect(container.read(reconnectNoticeProvider), ReconnectNotice.none);
  });

  test('closing the player ends the wait for good', () async {
    await startPlaying();
    stall = Completer();
    handler.breakStream();
    await settle(300);
    await controller().closePlayer();
    stall!.complete();
    await settle();
    expect(handler.loads, hasLength(1));
    expect(handler.playing, isFalse);
    expect(reconnecting(), isFalse);
  });

  test('a stall that ends by itself is left alone', () async {
    await startPlaying();
    stall = Completer();
    handler.onPlayerError!(PlayerException(0, 'stall', null));
    await settle(300);
    handler.globalPositionSeconds = 302; // Audio is moving again.
    stall!.complete();
    await settle();
    expect(handler.loads, hasLength(1));
    expect(reconnecting(), isFalse);
  });
}
