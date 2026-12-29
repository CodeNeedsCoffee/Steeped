import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/core/storage/app_database.dart';
import 'package:steeped/features/percolate/percolate_outbox.dart';
import 'package:steeped/features/percolate/percolate_reading.dart';

import 'fake_server.dart';

List<int> zip(Map<String, String> files) {
  final archive = Archive();
  files.forEach((name, text) {
    final bytes = utf8.encode(text);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  });
  return ZipEncoder().encode(archive)!;
}

void main() {
  test('an EPUB is measured by its words, a comic by its pictures', () {
    final book = zip({
      'ch1.xhtml': '<html><head><title>x</title></head><p>${'a' * 3000}</p>',
      'ch2.html': '<p>${'b' * 700}</p>',
      'style.css': 'p {}',
    });
    expect(percolateArchivePages(book, 'epub'), 3);
    final comic = zip({'1.jpg': 'x', '2.PNG': 'x', 'info.xml': 'x'});
    expect(percolateArchivePages(comic, 'cbz'), 2);
    expect(percolateArchivePages([1, 2, 3], 'epub'), isNull);
  });

  testWidgets('counts reading while the reader is in use, not while idle', (
    tester,
  ) async {
    final server = FakeServer();
    final api = fakeApi(server);
    var now = DateTime(2026, 6, 1, 12);
    var playing = false;
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    Future<void> pass(Duration time) async {
      for (var t = Duration.zero; t < time; t += PercolateReadingTimer.every) {
        now = now.add(PercolateReadingTimer.every);
        await tester.pump(PercolateReadingTimer.every);
      }
    }

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PercolateReadingTimer(
          api: api,
          outbox: PercolateOutbox(db, api),
          book: 'b1',
          elsewhere: () => playing,
          now: () => now,
          child: const SizedBox.expand(),
        ),
      ),
    );
    int listened() =>
        (server.last('POST', '/rest/v1/listening_sessions').body
                as Map)['listened_ms']
            as int;

    await pass(const Duration(minutes: 2));
    expect(listened(), const Duration(minutes: 2).inMilliseconds);

    // left alone: it stops at the five minutes
    await pass(const Duration(minutes: 20));
    expect(listened(), lessThanOrEqualTo(6 * 60000));
    final stopped = server.changes.length;
    playing = true;
    await tester.tapAt(const Offset(10, 10));
    await pass(const Duration(minutes: 2));
    expect(server.changes.length, stopped);

    await tester.pumpWidget(const SizedBox());
  });
}
