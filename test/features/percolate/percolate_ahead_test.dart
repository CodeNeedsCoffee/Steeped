import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_ahead.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_models.dart';

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('ahead'));
  tearDown(() => dir.delete(recursive: true));

  final audio = [
    Uint8List.fromList(List.generate(100, (i) => i)),
    Uint8List.fromList(List.generate(50, (i) => 200 - i)),
  ];

  var up = true;
  int? refusing, linkRefusing;
  var links = 0;
  final fetched = <String>[];
  setUp(() {
    up = true;
    refusing = linkRefusing = null;
    links = 0;
    fetched.clear();
  });

  PercolateAhead make({int window = 1000}) => PercolateAhead(
    book: 'b',
    files: [
      for (final (i, a) in audio.indexed)
        PercolateFile(
          id: '$i',
          kind: 'audio',
          duration: Duration.zero,
          size: a.length,
        ),
    ],
    root: () async => dir,
    piece: 10,
    window: window,
    pause: const Duration(milliseconds: 5),
    link: (id) async {
      if (!up) throw PercolateException('away');
      if (linkRefusing != null) throw PercolateException('no', linkRefusing);
      return '$id-${++links}';
    },
    fetch: (url, start, end) async {
      if (!up) throw PercolateException('away');
      final refused = refusing;
      if (refused != null) {
        refusing = null;
        throw PercolateException('no', refused);
      }
      fetched.add('$url:$start');
      return audio[int.parse(url.split('-').first)].sublist(start, end);
    },
  );

  Future<List<int>> all(Stream<List<int>> s) async => [
    for (final c in await s.toList()) ...c,
  ];
  Future<void> settle() => Future.delayed(const Duration(milliseconds: 200));

  test('reads any range', () async {
    final ahead = make();
    expect(await all(ahead.read(0, 13, 47)), audio[0].sublist(13, 47));
    await ahead.close();
  });

  test('what was fetched ahead plays without the server', () async {
    final ahead = make();
    await all(ahead.read(0, 0, 5));
    await settle();
    up = false;
    expect(await all(ahead.read(0, 0, 100)), audio[0]);
    // and on into the next file
    expect(await all(ahead.read(1, 0, 50)), audio[1]);
    await ahead.close();
  });

  test('past what is saved it waits, then carries on', () async {
    final ahead = make(window: 20);
    await all(ahead.read(0, 0, 5));
    await settle();
    up = false;
    final got = <int>[];
    final reading = ahead.read(0, 0, 100).listen(got.addAll).asFuture<void>();
    await settle();
    expect(got, audio[0].sublist(0, 30));
    up = true;
    await reading;
    expect(got, audio[0]);
    await ahead.close();
  });

  test('an address that ran out is replaced', () async {
    final ahead = make(window: 1);
    await all(ahead.read(0, 0, 5));
    await settle();
    refusing = 404;
    expect(await all(ahead.read(0, 40, 50)), audio[0].sublist(40, 50));
    expect(fetched.last, '0-2:40');
    await ahead.close();
  });

  test('when no longer allowed it stops and removes what was saved', () async {
    final ahead = make(window: 1);
    await all(ahead.read(0, 0, 5));
    await settle();
    ahead.forgetLinks();
    linkRefusing = 403;
    await expectLater(
      all(ahead.read(0, 40, 50)),
      throwsA(isA<PercolateException>()),
    );
    expect(Directory('${dir.path}/percolate_ahead/b').existsSync(), isFalse);
  });

  test('a full server is noted', () async {
    final ahead = make(window: 1);
    refusing = 503;
    final reading = all(ahead.read(0, 0, 10));
    await Future<void>.delayed(const Duration(milliseconds: 2));
    expect(ahead.full, isTrue);
    expect(await reading, audio[0].sublist(0, 10));
    expect(ahead.full, isFalse);
    await ahead.close();
  });

  test(
    'a long read asks for the next pieces before the first is back',
    () async {
      final ahead = make();
      final gates = <Completer<void>>[];
      var waiting = 0;
      final held = PercolateAhead(
        book: ahead.book,
        files: ahead.files,
        root: ahead.root,
        link: ahead.link,
        piece: ahead.piece,
        window: ahead.window,
        fetch: (url, start, end) async {
          final gate = Completer<void>();
          gates.add(gate);
          waiting++;
          await gate.future;
          return ahead.fetch(url, start, end);
        },
      );
      final got = held.read(0, 0, audio[0].length).expand((b) => b).toList();
      while (waiting < 4) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      var done = false;
      unawaited(got.whenComplete(() => done = true));
      while (!done) {
        for (final gate in gates) {
          if (!gate.isCompleted) gate.complete();
        }
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(await got, audio[0]);
      // one address for each file, however many pieces were in the air
      expect(links, lessThanOrEqualTo(audio.length));
      await held.close();
    },
  );
}
