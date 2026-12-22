import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/ebook/data/reading_position.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_notes.dart';

void main() {
  late _Server server;
  PercolateNotes device() {
    final disk = <String, String>{};
    return PercolateNotes(
      server,
      (k) async => disk[k],
      (k, v) async => disk[k] = v,
    );
  }

  EbookHighlight mark(String text) =>
      EbookHighlight(paragraph: 1, text: text, createdAt: DateTime(2026));
  Future<List<String>> texts(PercolateNotes d) async =>
      [for (final h in await d.loadHighlights('b')) h.text]..sort();

  setUp(() => server = _Server());

  test('highlights reach another device, and removals do too', () async {
    final phone = device(), tablet = device();
    await phone.saveHighlights('b', [mark('one'), mark('two')]);
    expect(await texts(tablet), ['one', 'two']);

    await tablet.saveHighlights('b', [mark('two')]);
    expect(await texts(phone), ['two']);
  });

  test('saving does not remove what another device added', () async {
    final phone = device(), tablet = device();
    await phone.loadHighlights('b');
    await tablet.saveHighlights('b', [mark('theirs')]);
    await phone.saveHighlights('b', [mark('mine')]);
    await phone.saveHighlights('b', [mark('mine'), mark('more')]);
    expect(await texts(tablet), ['mine', 'more', 'theirs']);
  });

  test('changes made offline are sent later', () async {
    final phone = device();
    await phone.saveHighlights('b', [mark('old')]);
    server.offline = true;
    await phone.saveHighlights('b', [mark('new')]);
    expect(await texts(phone), ['new']);
    server.offline = false;
    expect(await texts(phone), ['new']);
    expect(await texts(device()), ['new']);
  });

  test('a bookmark keeps its place and takes a new name', () async {
    final phone = device(), tablet = device();
    final b = EbookBookmark(
      location: 'epubcfi(/6/4!/4/2 )',
      fraction: 0.25,
      label: 'here',
      createdAt: DateTime(2026),
    );
    await phone.saveBookmarks('b', [b]);
    final seen = (await tablet.loadBookmarks('b')).single;
    expect((seen.location, seen.fraction), (b.location, 0.25));

    await tablet.saveBookmarks('b', [seen.withLabel('there')]);
    expect((await phone.loadBookmarks('b')).single.label, 'there');
    expect(server.rows['bookmarks'], hasLength(1));
  });
}

class _Server extends PercolateApi {
  final rows = <String, List<Map<String, dynamic>>>{};
  var offline = false;
  var _ids = 0;

  void _check() {
    if (offline) throw PercolateException('offline');
  }

  @override
  Future<List<Map<String, dynamic>>> notes(
    String table,
    String select,
    String bookId,
  ) async {
    _check();
    return [...?rows[table]];
  }

  @override
  Future<void> addNote(
    String table,
    String bookId,
    Map<String, Object?> row,
  ) async {
    _check();
    (rows[table] ??= []).add({
      ...row,
      'id': '${_ids++}',
      'created_at': DateTime(2026).toIso8601String(),
    });
  }

  @override
  Future<void> changeNote(
    String table,
    String id,
    Map<String, Object?> row,
  ) async {
    _check();
    rows[table]!.firstWhere((r) => r['id'] == id).addAll(row);
  }

  @override
  Future<void> removeNote(String table, String id) async {
    _check();
    rows[table]!.removeWhere((r) => r['id'] == id);
  }
}
