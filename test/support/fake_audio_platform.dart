import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// The fake platform is the only way to replay native events in a unit test.
// ignore: depend_on_referenced_packages
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:steeped/models/library_item_detail.dart';

/// Replays what just_audio 0.10.6's AudioPlayer.m sends for a load at a
/// position: 0 while loading, 0 again as `buffering` (its timeControlStatus
/// observer, when already set to play), and only then the real position.
class FakeIosPlayer extends AudioPlayerPlatform {
  FakeIosPlayer(super.id);

  final _events = StreamController<PlaybackEventMessage>.broadcast();

  void send(ProcessingStateMessage state, Duration position) => _events.add(
    PlaybackEventMessage(
      processingState: state,
      updateTime: DateTime.now(),
      updatePosition: position,
      bufferedPosition: position,
      duration: const Duration(seconds: 1000),
      icyMetadata: null,
      currentIndex: 0,
      androidAudioSessionId: null,
    ),
  );

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _events.stream;

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    Future<void> tick() =>
        Future<void>.delayed(const Duration(milliseconds: 60));
    send(ProcessingStateMessage.loading, Duration.zero);
    await tick();
    send(ProcessingStateMessage.buffering, Duration.zero);
    await tick();
    send(ProcessingStateMessage.ready, Duration.zero);
    unawaited(
      tick().then(
        (_) => send(ProcessingStateMessage.ready, request.initialPosition!),
      ),
    );
    return LoadResponse(duration: const Duration(seconds: 1000));
  }

  int plays = 0;

  @override
  Future<PlayResponse> play(PlayRequest request) async {
    plays++;
    return PlayResponse();
  }
  @override
  Future<PauseResponse> pause(PauseRequest request) async => PauseResponse();
  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async =>
      SetVolumeResponse();
  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async =>
      SetSpeedResponse();
  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async =>
      SetPitchResponse();
  @override
  Future<SetSkipSilenceResponse> setSkipSilence(
    SetSkipSilenceRequest request,
  ) async => SetSkipSilenceResponse();
  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async =>
      SetLoopModeResponse();
  @override
  Future<SetShuffleModeResponse> setShuffleMode(
    SetShuffleModeRequest request,
  ) async => SetShuffleModeResponse();
  @override
  Future<SetShuffleOrderResponse> setShuffleOrder(
    SetShuffleOrderRequest request,
  ) async => SetShuffleOrderResponse();
}

class FakeIosPlatform extends JustAudioPlatform {
  /// The player last created, which is the one in use.
  late FakeIosPlayer player;

  /// How long creating a native player takes.
  Duration initTime = Duration.zero;

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    await Future<void>.delayed(initTime);
    return player = FakeIosPlayer(request.id);
  }
  @override
  Future<DisposePlayerResponse> disposePlayer(
    DisposePlayerRequest request,
  ) async => DisposePlayerResponse();
  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(
    DisposeAllPlayersRequest request,
  ) async => DisposeAllPlayersResponse();
}

/// Installs the fake for the running test and returns it.
FakeIosPlatform installFakeIosPlatform() {
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('com.ryanheise.audio_session'),
        (_) async => null,
      );
  final platform = FakeIosPlatform();
  JustAudioPlatform.instance = platform;
  return platform;
}

/// A one-track, 1000 s book.
final fakeBook = LibraryItemDetail.fromJson({
  'id': 'book',
  'mediaType': 'book',
  'media': {
    'metadata': {'title': 'Book'},
    'duration': 1000,
    'tracks': [
      {'index': 1, 'contentUrl': '/f', 'duration': 1000, 'startOffset': 0},
    ],
  },
});
