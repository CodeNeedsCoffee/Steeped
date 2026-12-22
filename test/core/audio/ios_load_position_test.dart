import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// The fake platform is the only way to replay iOS's events in a unit test.
// ignore: depend_on_referenced_packages
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:steeped/core/audio/steeped_audio_handler.dart';
import 'package:steeped/models/library_item_detail.dart';

/// Replays what just_audio 0.10.6's AudioPlayer.m sends for a load at a
/// position: 0 while loading, 0 again as `buffering` (its timeControlStatus
/// observer, when already set to play), and only then the real position.
class _IosPlayer extends AudioPlayerPlatform {
  _IosPlayer(super.id);

  final _events = StreamController<PlaybackEventMessage>.broadcast();

  void _send(ProcessingStateMessage state, Duration position) => _events.add(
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
    _send(ProcessingStateMessage.loading, Duration.zero);
    await tick();
    _send(ProcessingStateMessage.buffering, Duration.zero);
    await tick();
    _send(ProcessingStateMessage.ready, Duration.zero);
    unawaited(
      tick().then(
        (_) => _send(ProcessingStateMessage.ready, request.initialPosition!),
      ),
    );
    return LoadResponse(duration: const Duration(seconds: 1000));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async => PlayResponse();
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

class _IosPlatform extends JustAudioPlatform {
  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async =>
      _IosPlayer(request.id);
  @override
  Future<DisposePlayerResponse> disposePlayer(
    DisposePlayerRequest request,
  ) async => DisposePlayerResponse();
  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(
    DisposeAllPlayersRequest request,
  ) async => DisposeAllPlayersResponse();
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test('loading at 600s on iOS never shows the beginning', () async {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.ryanheise.audio_session'),
      (_) async => null,
    );
    JustAudioPlatform.instance = _IosPlatform();
    final item = LibraryItemDetail.fromJson({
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
    final handler = SteepedAudioHandler();
    final shown = <double>[];
    final lockScreen = <double>[];
    Future<void> load() => handler.loadItem(
      item: item,
      sourceUris: [Uri.parse('https://example.test/f')],
      startPosition: 600,
    );
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 300));

    // Opening the book, then reloading it while set to play, as a reconnect
    // does.
    final subs = [
      handler.globalPositionStream.listen(shown.add),
      handler.playbackState
          .skip(1)
          .listen((s) => lockScreen.add(s.updatePosition.inMilliseconds / 1000)),
    ];
    // Before any load the player really is at 0.
    await settle();
    shown.clear();
    lockScreen.clear();
    await load();
    unawaited(handler.play());
    await settle();
    await load();
    await settle();

    expect(shown, isNotEmpty);
    expect(shown, everyElement(greaterThan(590)));
    expect(lockScreen, isNotEmpty);
    expect(lockScreen, everyElement(greaterThan(590)));
    for (final s in subs) {
      await s.cancel();
    }
  });
}
