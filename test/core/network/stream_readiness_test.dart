import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/core/network/stream_readiness.dart';

/// A real HTTP server whose answers each test scripts.
class _Server {
  _Server._(this._http) {
    _http.listen((request) async {
      ranges.add(request.headers.value('range'));
      final answer = answers.length > 1 ? answers.removeAt(0) : answers.first;
      await Future<void>.delayed(answer.$2);
      request.response.statusCode = answer.$1;
      request.response.add(List.filled(200000, 1));
      await request.response.close().catchError((_) {});
    });
  }

  static Future<_Server> start(List<(int, Duration)> answers) async =>
      _Server._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0))
        ..answers = answers;

  final HttpServer _http;
  List<(int, Duration)> answers = [];
  final ranges = <String?>[];
  Uri get uri => Uri.parse('http://127.0.0.1:${_http.port}/file');
  Future<void> stop() => _http.close(force: true);
}

const _now = Duration.zero;
const _slow = Duration(milliseconds: 300);

void main() {
  late ProviderContainer container;
  setUp(() => container = ProviderContainer());
  tearDown(() => container.dispose());

  Future<StreamWaitOutcome> wait(
    Uri uri, {
    bool Function()? isCancelled,
    Stream<void>? networkChanges,
    Duration limit = const Duration(seconds: 20),
    Duration pause = const Duration(milliseconds: 20),
  }) => waitForStream(
    uri: uri,
    probe: container.read(streamProbeProvider),
    isCancelled: isCancelled ?? () => false,
    networkChanges: networkChanges,
    limit: limit,
    quickEnough: const Duration(milliseconds: 150),
    pauses: [pause],
  );

  Future<_Server> server(List<(int, Duration)> answers) async {
    final s = await _Server.start(answers);
    addTearDown(s.stop);
    return s;
  }

  test('a prompt answer is ready at once, asking for a single byte', () async {
    final s = await server([(206, _now)]);
    expect(await wait(s.uri), StreamWaitOutcome.ready);
    expect(s.ranges, ['bytes=0-0']);
  });

  test('waits out slow answers until the server is prompt again', () async {
    final s = await server([(206, _slow), (206, _slow), (206, _now)]);
    expect(await wait(s.uri), StreamWaitOutcome.ready);
    expect(s.ranges, hasLength(3));
  });

  test('a server that is always slow still gets a try', () async {
    final s = await server([(206, _slow)]);
    expect(await wait(s.uri), StreamWaitOutcome.ready);
    expect(s.ranges, hasLength(3));
  });

  test('keeps waiting through 5xx, 429 and 408', () async {
    final s = await server([
      (502, _now),
      (503, _now),
      (429, _now),
      (408, _now),
      (200, _now),
    ]);
    expect(await wait(s.uri), StreamWaitOutcome.ready);
    expect(s.ranges, hasLength(5));
  });

  test('a refused token and a missing file end the wait', () async {
    expect(
      await wait((await server([(401, _now)])).uri),
      StreamWaitOutcome.unauthorized,
    );
    expect(
      await wait((await server([(404, _now)])).uri),
      StreamWaitOutcome.unavailable,
    );
  });

  test('gives up at the limit when nothing answers', () async {
    final s = await _Server.start([(206, _now)]);
    final uri = s.uri;
    await s.stop();
    expect(
      await wait(uri, limit: const Duration(milliseconds: 200)),
      StreamWaitOutcome.timedOut,
    );
  });

  test('cancelling ends a long pause promptly', () async {
    final s = await server([(503, _now)]);
    var cancelled = false;
    Timer(const Duration(milliseconds: 200), () => cancelled = true);
    final watch = Stopwatch()..start();
    expect(
      await wait(
        s.uri,
        pause: const Duration(seconds: 15),
        isCancelled: () => cancelled,
      ),
      StreamWaitOutcome.cancelled,
    );
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('a network change skips one pause, not all of them', () async {
    final s = await server([(503, _now)]);
    final network = StreamController<void>.broadcast();
    addTearDown(network.close);
    var cancelled = false;
    Timer(const Duration(milliseconds: 100), () => network.add(null));
    Timer(const Duration(milliseconds: 1500), () => cancelled = true);
    await wait(
      s.uri,
      pause: const Duration(seconds: 15),
      networkChanges: network.stream,
      isCancelled: () => cancelled,
    );
    expect(s.ranges, hasLength(2));
  });
}
