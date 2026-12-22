import 'dart:convert';

import '../ebook/data/reading_position.dart';
import 'percolate_api.dart';

/// Keeps a reader's highlights and bookmarks on the device and on the server.
///
/// Opening a book merges both sides. Saving only sends this device's changes:
/// pulling then would add things the open reader doesn't know about, and its
/// next save would remove them.
class PercolateNotes {
  PercolateNotes(this._api, this._read, this._write);

  final PercolateApi _api;
  final Future<String?> Function(String key) _read;
  final Future<void> Function(String key, String value) _write;

  Future<void> _queue = Future.value();

  Future<List<EbookHighlight>> loadHighlights(String book) =>
      _next(() => _open(_highlights, book));

  Future<void> saveHighlights(String book, List<EbookHighlight> items) =>
      _next(() => _save(_highlights, book, items));

  Future<List<EbookBookmark>> loadBookmarks(String book) =>
      _next(() => _open(_bookmarks, book));

  Future<void> saveBookmarks(String book, List<EbookBookmark> items) =>
      _next(() => _save(_bookmarks, book, items));

  /// One at a time, so two quick changes can't both add the same row.
  Future<T> _next<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  String _key(String part, _Kind<Object?> kind, String book) =>
      'percolate_$part${kind.table}:${_api.session?.userId}:$book';

  Future<List<T>> _stored<T>(_Kind<T> kind, String key) async {
    try {
      return [
        for (final e in jsonDecode(await _read(key) ?? '[]') as List)
          kind.fromJson(e as Map<String, dynamic>),
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> _store<T>(_Kind<T> kind, String key, Iterable<T> items) =>
      _write(key, jsonEncode([for (final i in items) kind.toJson(i)]));

  /// This person's rows on the server, by the item they stand for.
  Future<Map<String, (String, T)>> _remote<T>(
    _Kind<T> kind,
    String book,
  ) async {
    final rows = await _api.notes(kind.table, kind.select, book);
    return {
      for (final r in rows)
        if (kind.fromRow(r) case final T item)
          kind.key(item): (r['id'] as String, item),
    };
  }

  Future<List<T>> _open<T>(_Kind<T> kind, String book) async {
    final localKey = _key('', kind, book);
    final baseKey = _key('synced_', kind, book);
    final local = {
      for (final i in await _stored(kind, localKey)) kind.key(i): i,
    };
    final base = {for (final i in await _stored(kind, baseKey)) kind.key(i): i};
    try {
      final remote = await _remote(kind, book);
      final merged = <String, T>{};
      for (final key in {...local.keys, ...remote.keys}) {
        final here = local[key];
        final there = remote[key]?.$2;
        final was = base[key];
        if (here != null && there != null) {
          merged[key] = was != null && kind.same(here, was) ? there : here;
        } else if (was == null) {
          // new on one side; otherwise it was removed on the other
          merged[key] = here ?? there!;
        }
      }
      await _push(kind, book, remote, base, merged);
      await _store(kind, localKey, merged.values);
      await _store(kind, baseKey, merged.values);
      return merged.values.toList();
    } on PercolateException {
      return local.values.toList();
    }
  }

  Future<void> _save<T>(_Kind<T> kind, String book, List<T> items) async {
    await _store(kind, _key('', kind, book), items);
    final baseKey = _key('synced_', kind, book);
    final base = {for (final i in await _stored(kind, baseKey)) kind.key(i): i};
    try {
      final remote = await _remote(kind, book);
      await _push(kind, book, remote, base, {
        for (final i in items) kind.key(i): i,
      });
      await _store(kind, baseKey, items);
    } on PercolateException {
      // sent the next time the book is opened or changed
    }
  }

  /// Makes the server match what changed here since [base].
  Future<void> _push<T>(
    _Kind<T> kind,
    String book,
    Map<String, (String, T)> remote,
    Map<String, T> base,
    Map<String, T> mine,
  ) async {
    for (final MapEntry(:key, value: item) in mine.entries) {
      if (!kind.syncable(item)) continue;
      final there = remote[key];
      final was = base[key];
      if (there == null) {
        if (was == null) {
          await _api.addNote(kind.table, book, kind.toRow(item));
        }
      } else if (!kind.same(item, there.$2) &&
          (was == null || !kind.same(item, was))) {
        await _api.changeNote(kind.table, there.$1, kind.toRow(item));
      }
    }
    for (final key in base.keys) {
      if (mine.containsKey(key)) continue;
      if (remote[key] case final there?) {
        await _api.removeNote(kind.table, there.$1);
      }
    }
  }
}

class _Kind<T> {
  const _Kind({
    required this.table,
    required this.select,
    required this.key,
    required this.same,
    required this.toRow,
    required this.fromRow,
    required this.toJson,
    required this.fromJson,
    this.syncable = _always,
  });

  static bool _always(Object? _) => true;

  final String table;
  final String select;
  final String Function(T) key;
  final bool Function(T, T) same;
  final Map<String, Object?> Function(T) toRow;

  /// Null for a row this reader can't show, such as an audio bookmark.
  final T? Function(Map<String, dynamic>) fromRow;
  final Map<String, dynamic> Function(T) toJson;
  final T Function(Map<String, dynamic>) fromJson;

  /// False keeps an item on this device only.
  final bool Function(T) syncable;
}

// A highlight's locator is "p:<paragraph number>". Text longer than the server
// accepts stays on the device.
final _highlights = _Kind<EbookHighlight>(
  table: 'highlights',
  select: 'id,locator,quote,created_at',
  key: (h) => '${h.paragraph}:${h.text}',
  same: (a, b) => true,
  syncable: (h) => h.text.runes.length <= 2000,
  toRow: (h) => {'locator': 'p:${h.paragraph}', 'quote': h.text},
  fromRow: (r) {
    final at = r['locator'] as String;
    final paragraph = at.startsWith('p:')
        ? int.tryParse(at.substring(2))
        : null;
    final quote = r['quote'] as String?;
    if (paragraph == null || quote == null) return null;
    return EbookHighlight(
      paragraph: paragraph,
      text: quote,
      createdAt: DateTime.parse(r['created_at'] as String),
    );
  },
  toJson: (h) => h.toJson(),
  fromJson: EbookHighlight.fromJson,
);

// A bookmark's locator is "<how far through, 0 to 1> <CFI or page>"; its name
// is the note.
final _bookmarks = _Kind<EbookBookmark>(
  table: 'bookmarks',
  select: 'id,locator,note,created_at',
  key: (b) => b.location,
  same: (a, b) => a.label == b.label,
  toRow: (b) => {'locator': '${b.fraction} ${b.location}', 'note': b.label},
  fromRow: (r) {
    final at = r['locator'] as String?;
    final space = at?.indexOf(' ') ?? -1;
    final fraction = space > 0
        ? double.tryParse(at!.substring(0, space))
        : null;
    if (fraction == null) return null;
    return EbookBookmark(
      location: at!.substring(space + 1),
      fraction: fraction,
      label: (r['note'] as String?) ?? '',
      createdAt: DateTime.parse(r['created_at'] as String),
    );
  },
  toJson: (b) => b.toJson(),
  fromJson: EbookBookmark.fromJson,
);
