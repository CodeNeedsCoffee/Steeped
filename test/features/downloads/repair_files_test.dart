import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/core/storage/app_database.dart';
import 'package:steeped/core/storage/local_audio_files.dart';
import 'package:steeped/features/downloads/data/download_repository.dart';
import 'package:steeped/features/localmedia/data/local_media_repository.dart';

/// On an iPhone, 2026-12-22: no downloaded book would play, with "Cannot
/// Open" (-11828), because the files were called `track_1.audio`.
void main() {
  late Directory root;
  late AppDatabase db;
  // The app's folder before and after an update.
  late String before;
  late String after;

  final m4b = [0, 0, 0, 28, ...'ftypM4B '.codeUnits, 1, 2, 3, 4];

  DownloadRepository repo({String? docs, bool needsExtension = true}) =>
      DownloadRepository(
        db,
        documentsDir: () async => Directory(docs ?? before),
        needsExtension: needsExtension,
      );

  Future<void> download(String docs, List<List<int>> tracks) async {
    final dir = '$docs/steeped_downloads/book';
    await Directory(dir).create(recursive: true);
    await File('$dir/cover.jpg').writeAsBytes([1]);
    await db
        .into(db.downloadedItems)
        .insert(
          DownloadedItemsCompanion.insert(
            itemId: 'book',
            serverUrl: 'https://example.test',
            title: 'Book',
            status: const Value('complete'),
            coverLocalPath: Value('$dir/cover.jpg'),
          ),
        );
    for (final (i, bytes) in tracks.indexed) {
      final path = '$dir/track_${i + 1}.audio';
      await File(path).writeAsBytes(bytes);
      await db
          .into(db.downloadedTracks)
          .insert(
            DownloadedTracksCompanion.insert(
              itemId: 'book',
              trackIndex: i + 1,
              startOffset: i * 10,
              duration: 10,
              localPath: Value(path),
              status: const Value('complete'),
            ),
          );
    }
  }

  Future<List<String>> paths() async => [
    for (final t in await repo().localTracksFor('book')) t.localPath!,
  ];

  setUp(() async {
    root = await Directory.systemTemp.createTemp('steeped_repair');
    before = '${root.path}/A/Documents';
    after = '${root.path}/B/Documents';
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  test('downloaded tracks get the extension of what they contain', () async {
    await download(before, [m4b, 'ID3....'.codeUnits]);
    await repo().repairFiles('book');

    final dir = '$before/steeped_downloads/book';
    expect(await paths(), ['$dir/track_1.m4a', '$dir/track_2.mp3']);
    expect(await File('$dir/track_1.m4a').readAsBytes(), m4b);

    await repo().repairFiles();
    expect(await paths(), ['$dir/track_1.m4a', '$dir/track_2.mp3']);
  });

  test('files are found again after an update moves the app folder', () async {
    await download(before, [m4b]);
    await Directory('${root.path}/A').rename('${root.path}/B');
    await repo(docs: after).repairFiles();

    final dir = '$after/steeped_downloads/book';
    expect(await paths(), ['$dir/track_1.m4a']);
    final offline = await repo().buildOfflineItemDetail('book');
    expect(offline!.localCoverPath, '$dir/cover.jpg');
    expect(await File(offline.tracks.single.contentUrl).exists(), isTrue);
  });

  test('a rename the app was killed before recording is picked up', () async {
    await download(before, [m4b]);
    await withAudioExtension((await paths()).single);
    await Directory('${root.path}/A').rename('${root.path}/B');
    await repo(docs: after).repairFiles();

    expect(await paths(), ['$after/steeped_downloads/book/track_1.m4a']);
  });

  test('two repairs at once do not trip over each other', () async {
    await download(before, [m4b]);
    await Future.wait([repo().repairFiles(), repo().repairFiles('book')]);
    expect((await paths()).single, endsWith('track_1.m4a'));
  });

  test('Android files keep their names, and missing files are left', () async {
    await download(before, [m4b, m4b]);
    final stored = await paths();
    await repo(needsExtension: false).repairFiles();
    expect(await paths(), stored);

    await File(stored.last).delete();
    await repo().repairFiles();
    expect(await paths(), [
      stored.first.replaceAll('.audio', '.m4a'),
      stored.last,
    ]);
  });

  test('imported files are found after the app folder moves', () async {
    const file = 'steeped_local_media/1_a.mp3';
    await File('$after/$file').create(recursive: true);
    await db
        .into(db.localMediaItems)
        .insert(
          LocalMediaItemsCompanion.insert(
            id: '1',
            title: 'A',
            localPath: '$before/$file',
          ),
        );
    final item = await LocalMediaRepository(
      db,
      documentsDir: () async => Directory(after),
    ).buildPlayableItem('1');
    expect(item!.tracks.single.contentUrl, '$after/$file');
  });

  test('audio formats are recognised', () {
    List<int> t(String s) => s.codeUnits;
    expect(audioExtensionFor(m4b), 'm4a');
    expect(audioExtensionFor(t('ID3\x04')), 'mp3');
    expect(audioExtensionFor([0xff, 0xfb, 0x90]), 'mp3');
    expect(audioExtensionFor([0xff, 0xf3, 0x90]), 'mp3');
    expect(audioExtensionFor([0xff, 0xf1, 0x50]), 'aac');
    expect(audioExtensionFor([0xff, 0xf9, 0x50]), 'aac');
    expect(audioExtensionFor(t('fLaC')), 'flac');
    expect(audioExtensionFor(t('OggS')), 'ogg');
    expect(audioExtensionFor(t('RIFF1234WAVE')), 'wav');
    expect(audioExtensionFor(t('FORM1234AIFF')), 'aiff');
    expect(audioExtensionFor([0, 0, 0, 0]), 'mp3');
  });
}
