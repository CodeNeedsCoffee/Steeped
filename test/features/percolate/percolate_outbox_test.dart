import 'dart:async';

import 'package:audio_service/audio_service.dart' show MediaItem;
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:steeped/core/audio/audio_handler_provider.dart';
import 'package:steeped/core/storage/app_database.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_outbox.dart';
import 'package:steeped/features/percolate/percolate_player.dart';
import 'package:steeped/features/percolate/percolate_providers.dart';
import 'package:steeped/models/library_item_detail.dart';

import 'fake_server.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeServer server;
  late AppDatabase db;
  late PercolateOutbox outbox;
  final at = DateTime.utc(2026, 12, 1, 8);
  const save = '/rest/v1/rpc/save_progress';

  Object? away(RequestOptions _) => throw Exception('no connection');

  setUp(() {
    server = FakeServer();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    outbox = PercolateOutbox(db, fakeApi(server));
  });
  tearDown(() => db.close());

  test('a kept place is sent once, with the time it was reached', () async {
    server.answers[save] = away;
    await outbox.keepPlace((
      book: 'b',
      position: const Duration(minutes: 10),
      total: const Duration(minutes: 100),
      at: at,
    ));
    await outbox.send();
    expect((await outbox.place('b'))?.position, const Duration(minutes: 10));

    // another start of the app
    outbox = PercolateOutbox(db, fakeApi(server));
    server.answers.remove(save);
    server.sent.clear();
    await outbox.send();
    final body = server.last('POST', save).body! as Map;
    expect(body['p_recorded_at'], at.toIso8601String());
    expect(body['p_position_ms'], 600000);
    expect(body['p_percent'], 10);

    server.sent.clear();
    await outbox.send();
    expect(server.sent, isEmpty);
  });

  test('a newer place is not dropped when an older one arrives', () async {
    await outbox.keepPlace((
      book: 'b',
      position: const Duration(minutes: 10),
      total: const Duration(minutes: 100),
      at: at,
    ));
    await outbox.placeSent('b', at.subtract(const Duration(minutes: 1)));
    expect(await outbox.place('b'), isNotNull);
    await outbox.placeSent('b', at);
    expect(await outbox.place('b'), isNull);
  });

  test('listening time that was never sent goes too', () async {
    await outbox.keepSitting('s', 'b', at, const Duration(minutes: 30));
    await outbox.send();
    final body =
        server.last('POST', '/rest/v1/listening_sessions').body! as Map;
    expect(body['id'], 's');
    expect(body['started_at'], at.toIso8601String());
    expect(body['listened_ms'], 1800000);
  });

  test('a broken stream gets new addresses and carries on', () async {
    final audio = _Audio();
    var link = 0;
    server.answers.addAll({
      '/api/v1/files/f/link': (RequestOptions _) => {'url': '/s/${++link}'},
    });
    final api = fakeApi(server);
    final container = ProviderContainer(
      overrides: [
        ...signedIn(api),
        percolateApiProvider.overrideWithValue(api),
        audioHandlerProvider.overrideWithValue(audio),
        percolateDownloadsProvider.overrideWithValue(FakeDownloads()),
      ],
    );
    addTearDown(container.dispose);
    final player = container.read(percolatePlayerProvider);
    await player.play(
      const PercolateBook(id: 'b', title: 'Emma', authors: ''),
      const [
        PercolateFile(id: 'f', kind: 'audio', duration: Duration(hours: 1)),
      ],
      from: const Duration(minutes: 7),
    );
    expect(audio.core.position, const Duration(minutes: 7));

    // the player forgets where it was
    audio.onPlayerError!(PlayerException(0, 'Source error', null));
    audio.core.position = Duration.zero;
    expect(player.position, const Duration(minutes: 7));
    await Future<void>.delayed(const Duration(milliseconds: 2500));

    expect(audio.loaded, ['/s/1', '/s/2']);
    expect(audio.core.position, const Duration(minutes: 7));
    expect(player.trouble.value, isNull);
    await player.stop();
  });
}

class _Audio extends FakeAudio {
  _Audio() : super(playing: true);

  final core = _Core();
  final loaded = <String>[];

  @override
  AudioPlayer get player => core;

  @override
  void Function()? onItemFinished;

  @override
  void Function(PlayerException)? onPlayerError;

  @override
  Future<void> loadItem({
    required LibraryItemDetail item,
    required List<Uri> sourceUris,
    List<AudioSource>? sources,
    double startPosition = 0,
    Uri? artUri,
    Map<String, String>? artHeaders,
  }) async {
    loaded.add(sourceUris.single.path);
    core.position = Duration(milliseconds: (startPosition * 1000).round());
    mediaItem.add(MediaItem(id: item.id, title: item.title));
  }

  @override
  Future<void> stop() async {}
}

class _Core extends Fake implements AudioPlayer {
  @override
  Duration position = Duration.zero;

  @override
  int? get currentIndex => 0;

  @override
  bool get playing => true;

  @override
  Future<void> seek(Duration? position, {int? index}) async =>
      this.position = position!;
}
