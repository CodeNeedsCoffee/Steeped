import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How the server answered a one-byte request for an audio file.
class StreamProbeResult {
  const StreamProbeResult({required this.status, required this.took});

  /// HTTP status, or null when nothing answered (offline, timed out).
  final int? status;
  final Duration took;
}

typedef StreamProbe = Future<StreamProbeResult> Function(Uri uri);

/// Asks for one byte of an audio file, waiting far longer than the platform
/// players do.
///
/// ExoPlayer drops a request after 8 seconds without an answer and
/// `just_audio` offers no way to change that, so a server that is alive but
/// slow (evan, 2026-12-21: its disk was saturated by another job) fails every
/// attempt. This finds out when the server is answering promptly again.
///
/// Its own [Dio], without the auth interceptor: a 401 here means "refresh the
/// token, then retry" and is handled by the caller, never as a sign-out.
final streamProbeProvider = Provider<StreamProbe>((ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
      responseType: ResponseType.stream,
      validateStatus: (_) => true,
    ),
  );
  ref.onDispose(() => dio.close(force: true));
  return (uri) async {
    final watch = Stopwatch()..start();
    final cancel = CancelToken();
    try {
      final response = await dio.getUri<ResponseBody>(
        uri,
        options: Options(headers: {'Range': 'bytes=0-0'}),
        cancelToken: cancel,
      );
      return StreamProbeResult(
        status: response.statusCode,
        took: watch.elapsed,
      );
    } on DioException {
      return StreamProbeResult(status: null, took: watch.elapsed);
    } finally {
      // The headers are the answer; never pull the body, which is the whole
      // file if the server ignores Range.
      cancel.cancel();
    }
  };
});

enum StreamWaitOutcome {
  /// The server is answering quickly enough for the player.
  ready,

  /// The token was refused (401/403).
  unauthorized,

  /// The server answered that this file can't be had (404 and the like).
  unavailable,

  /// Still not answering after the whole limit.
  timedOut,

  /// The caller no longer wants the stream.
  cancelled,
}

/// Waits until the server can serve [uri] at a pace the player accepts.
///
/// [isCancelled] is checked between steps, including during a pause. An event
/// on [networkChanges] skips the current pause (or the next one, if it arrives
/// mid-probe), so playback returns as soon as Wi-Fi does.
Future<StreamWaitOutcome> waitForStream({
  required Uri uri,
  required StreamProbe probe,
  required bool Function() isCancelled,
  Stream<void>? networkChanges,
  Duration limit = const Duration(minutes: 30),
  Duration quickEnough = const Duration(seconds: 4),
  List<Duration> pauses = const [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 15),
    Duration(seconds: 30),
  ],
}) async {
  final watch = Stopwatch()..start();
  var tries = 0;
  var slowAnswers = 0;
  // One subscription for the whole wait: Android reports the current network
  // to every new listener, so subscribing per pause would skip them all.
  var networkChanged = false;
  final sub = networkChanges?.listen(
    (_) => networkChanged = true,
    onError: (_) {},
  );
  try {
    while (true) {
      if (isCancelled()) return StreamWaitOutcome.cancelled;
      final result = await probe(uri);
      if (isCancelled()) return StreamWaitOutcome.cancelled;

      final status = result.status;
      if (status == 401 || status == 403) return StreamWaitOutcome.unauthorized;
      // 408/429 are "later", not "no".
      if (status != null &&
          status >= 400 &&
          status < 500 &&
          status != 408 &&
          status != 429) {
        return StreamWaitOutcome.unavailable;
      }
      if (status != null && status < 400) {
        if (result.took <= quickEnough) return StreamWaitOutcome.ready;
        // Always slow is still worth a try now and then: the player may get
        // lucky, and refusing forever would be worse than failing again.
        if (++slowAnswers >= 3) return StreamWaitOutcome.ready;
      }
      if (watch.elapsed >= limit) return StreamWaitOutcome.timedOut;

      final pause = pauses[tries < pauses.length ? tries : pauses.length - 1];
      tries++;
      final paused = Stopwatch()..start();
      while (paused.elapsed < pause && !networkChanged && !isCancelled()) {
        await Future<void>.delayed(pause < _pollEvery ? pause : _pollEvery);
      }
      networkChanged = false;
    }
  } finally {
    unawaited(sub?.cancel());
  }
}

const _pollEvery = Duration(milliseconds: 250);
