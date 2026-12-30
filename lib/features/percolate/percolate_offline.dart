import 'dart:convert';
import 'dart:io';

/// A change made out of reach, waiting to be sent.
typedef PercolateWaiting = ({
  String method,
  String url,
  Object? data,
  Map<String, String> headers,
});

/// What the server last answered, and the changes it hasn't had yet, kept on
/// the device so the app reads and works the same without a connection.
///
/// A change is also written into the kept answers, so it shows at once. That
/// only has to look right until the server is back and asked again.
class PercolateOffline {
  PercolateOffline(Future<File> Function() file) {
    ready = _open(file);
  }

  /// Answers kept; the ones asked for longest ago go first.
  static const _room = 600;

  late final Future<void> ready;
  File? _file;
  String? _user;
  final _answers = <String, Object?>{};
  final waiting = <PercolateWaiting>[];
  Future<void> _turn = Future.value();
  bool _dirty = false;

  Future<void> _open(Future<File> Function() file) async {
    try {
      _file = await file();
      if (!_file!.existsSync()) return;
      final j = jsonDecode(_file!.readAsStringSync()) as Map<String, dynamic>;
      _user = j['user'] as String?;
      _answers.addAll(j['answers'] as Map<String, dynamic>);
      for (final w in j['waiting'] as List) {
        waiting.add((
          method: w['method'] as String,
          url: w['url'] as String,
          data: w['data'],
          headers: (w['headers'] as Map).cast<String, String>(),
        ));
      }
    } catch (_) {
      // nothing kept yet, or unreadable: the server has it
    }
  }

  /// Another person's answers and changes are never used.
  void belongsTo(String user) {
    if (_user == user) return;
    _user = user;
    _answers.clear();
    waiting.clear();
  }

  bool has(String asked) => _answers.containsKey(asked);

  /// Every answer kept, to read a page as it was last seen.
  Map<String, Object?> get answers => Map.of(_answers);

  /// A copy, so whoever reads it can't change what is kept.
  Object? answer(String asked) => jsonDecode(jsonEncode(_answers[asked]));

  void keep(String asked, Object? answer) {
    _answers.remove(asked);
    _answers[asked] = answer;
    while (_answers.length > _room) {
      _answers.remove(_answers.keys.first);
    }
    _save();
  }

  void wait(PercolateWaiting change) {
    waiting.add(change);
    _show(change);
    _save();
  }

  void sent(PercolateWaiting change) {
    waiting.remove(change);
    _save();
  }

  /// One write at a time, taking whatever has changed by then. Nothing waits
  /// for it.
  void _save() {
    if (_dirty) return;
    _dirty = true;
    _turn = _turn.then((_) async {
      _dirty = false;
      final file = _file;
      if (file == null) return;
      try {
        final text = jsonEncode({
          'user': _user,
          'answers': _answers,
          'waiting': [
            for (final w in waiting)
              {
                'method': w.method,
                'url': w.url,
                'data': w.data,
                'headers': w.headers,
              },
          ],
        });
        await file.parent.create(recursive: true);
        final part = File('${file.path}.part');
        await part.writeAsString(text);
        await part.rename(file.path);
      } catch (_) {
        // the storage is closing
      }
    });
  }

  /// The kept rows of [table], with the question each list answers.
  Iterable<(Map<String, String>, List<Object?>)> _kept(String table) sync* {
    for (final MapEntry(:key, :value) in _answers.entries) {
      if (value is! List || !key.startsWith('GET ')) continue;
      final uri = Uri.parse(key.split(' ')[1]);
      if (uri.path.endsWith('/rest/v1/$table')) {
        yield (uri.queryParameters, value);
      }
    }
  }

  static Map<String, String> _equals(Map<String, String> query) => {
    for (final MapEntry(:key, :value) in query.entries)
      if (value.startsWith('eq.')) key: value.substring(3),
  };

  /// Whether [row] is one the change named: every column it can be checked on
  /// agrees, and there is at least one.
  static bool _named(Object? row, Map<String, String> where) {
    if (row is! Map) return false;
    var checked = 0;
    for (final MapEntry(:key, :value) in where.entries) {
      if (!row.containsKey(key)) continue;
      if ('${row[key]}' != value) return false;
      checked++;
    }
    return checked > 0;
  }

  void _show(PercolateWaiting change) {
    final uri = Uri.parse(change.url);
    final path = uri.path.split('/rest/v1/').last;
    final data = change.data;
    if (path.startsWith('rpc/')) {
      if (data is Map) _call(path.substring(4), data);
      return;
    }
    final where = _equals(uri.queryParameters);
    for (final (query, rows) in _kept(path)) {
      switch (change.method) {
        case 'DELETE':
          rows.removeWhere((r) => _named(r, where));
        case 'PATCH' when data is Map:
          for (final r in rows) {
            if (_named(r, where)) (r as Map).addAll(data);
          }
        case 'POST':
          for (final row in data is List ? data : [data]) {
            if (row is Map) _add(rows, row, query, uri.queryParameters);
          }
      }
    }
  }

  void _add(
    List<Object?> rows,
    Map<dynamic, dynamic> row,
    Map<String, String> asked,
    Map<String, String> change,
  ) {
    // an upsert changes the row already there
    if (change['on_conflict'] case final String columns) {
      final same = {
        for (final c in columns.split(','))
          if (row[c] != null) c: '${row[c]}',
      };
      final there = rows.where((r) => _named(r, same)).toList();
      if (there.isNotEmpty) {
        for (final r in there) {
          (r as Map).addAll(row);
        }
        return;
      }
    }
    for (final MapEntry(:key, :value) in _equals(asked).entries) {
      if (row.containsKey(key) && '${row[key]}' != value) return;
    }
    rows.add(<String, dynamic>{
      'id': 'waiting-${waiting.length}',
      'created_at': DateTime.now().toUtc().toIso8601String(),
      ...row,
    });
  }

  /// The calls that change something a screen reads back.
  void _call(String name, Map<dynamic, dynamic> args) {
    final book = args['p_book'];
    switch (name) {
      case 'set_finished' || 'start_over':
        final done = args['p_finished'] == true;
        final place = <String, dynamic>{
          'percent': done ? 100 : 0,
          'position_ms': 0,
          'finished_at': done ? DateTime.now().toUtc().toIso8601String() : null,
        };
        for (final (query, rows) in _kept('progress')) {
          var found = false;
          for (final r in rows) {
            if (r is! Map || r['book_id'] != book) continue;
            r.addAll(place);
            found = true;
          }
          final one = _equals(query)['book_id'];
          if (!found && done && (one == null || one == book)) {
            rows.add(<String, dynamic>{
              'book_id': book,
              'user_id': _user,
              'medium': 'audio',
              ...place,
            });
          }
        }
      case 'log_paper':
        final percent = args['p_percent'];
        if (percent is! num) return;
        final now = DateTime.now().toUtc().toIso8601String();
        _putPaper(book, {
          'percent': percent,
          'locator': args['p_page']?.toString(),
          'recorded_at': args['p_at'] ?? now,
          'finished_at': percent >= 100 ? now : null,
        });
      case 'add_paper_book':
        _addPaper(args);
      case 'to_be_read':
        for (final (query, rows) in _kept('playlists')) {
          if (_equals(query)['user_id'] != _user) continue;
          var list = rows.whereType<Map>().where((r) => r['kind'] == 'tbr');
          if (list.isEmpty) {
            if (args['p_on'] != true) continue;
            rows.add(<String, dynamic>{
              'id': 'waiting-tbr',
              'name': '',
              'scope': 'private',
              'kind': 'tbr',
              'playlist_items': <Object?>[],
            });
            list = rows.whereType<Map>().where((r) => r['kind'] == 'tbr');
          }
          final items = [...list.first['playlist_items'] as List]
            ..removeWhere((i) => (i as Map)['book_id'] == book);
          if (args['p_on'] == true) {
            final places = [
              for (final i in items) ((i as Map)['ordinal'] as num?) ?? 0,
            ]..sort();
            items.add(<String, dynamic>{
              'book_id': book,
              'ordinal': places.isEmpty
                  ? 0
                  : args['p_top'] == true
                  ? places.first - 1
                  : places.last + 1,
            });
          }
          list.first['playlist_items'] = items;
        }
      case 'reorder_playlist':
        final books = args['p_books'] as List;
        for (final (_, rows) in _kept('playlists')) {
          for (final r in rows) {
            if (r is! Map || r['id'] != args['p_playlist']) continue;
            r['playlist_items'] = [
              for (final (i, b) in books.indexed)
                <String, dynamic>{'book_id': b, 'ordinal': i},
            ];
          }
        }
    }
  }

  /// Every kept answer to the call [name].
  Iterable<List<Object?>> _told(String name) sync* {
    for (final MapEntry(:key, :value) in _answers.entries) {
      if (value is! List || !key.startsWith('POST ')) continue;
      if (Uri.parse(key.split(' ')[1]).path.endsWith('/rpc/$name')) yield value;
    }
  }

  /// My place in a paper book, first in the lists: it is the latest.
  void _putPaper(Object? book, Map<String, dynamic> place) {
    final work = [
      for (final rows in _told('my_paper_books'))
        for (final r in rows)
          if (r is Map && r['id'] == book) r['work_id'],
    ].firstOrNull;
    for (final (query, rows) in _kept('progress')) {
      final asked = _equals(query);
      if (![null, book].contains(asked['book_id']) ||
          ![null, work].contains(asked['work_id']) ||
          ![null, _user].contains(asked['user_id']) ||
          ![null, 'paper'].contains(asked['medium'])) {
        continue;
      }
      rows
        ..removeWhere((r) => r is Map && r['book_id'] == book)
        ..insert(0, <String, dynamic>{
          'book_id': book,
          'work_id': work,
          'user_id': _user,
          'medium': 'paper',
          ...place,
        });
    }
  }

  void _addPaper(Map<dynamic, dynamic> args) {
    final id = args['p_id'];
    final like = [
      for (final name in const ['my_books', 'my_paper_books'])
        for (final rows in _told(name))
          for (final r in rows)
            if (r is Map && r['id'] == args['p_book']) r,
    ].firstOrNull;
    final authors = args['p_authors'] as List?;
    for (final rows in _told('my_paper_books')) {
      rows.add(<String, dynamic>{
        ...?like?.cast<String, dynamic>(),
        'id': id,
        // a story of its own, until the server says which
        'work_id': like?['work_id'] ?? args['p_work'] ?? id,
        'owner_id': _user,
        'is_paper': true,
        'title': args['p_title'] ?? like?['title'] ?? '',
        'page_count': args['p_pages'],
        'isbn': args['p_isbn'],
        'duration_ms': null,
        'page_estimate': null,
        'media_files': <Object?>[],
        'created_at': DateTime.now().toUtc().toIso8601String(),
        if (authors != null)
          'book_people': [
            for (final name in authors)
              {
                'role': 'author',
                'people': {'name': name},
              },
          ],
      });
    }
    final page = args['p_page'], pages = args['p_pages'];
    final percent = page is num && pages is num && pages > 0
        ? (page * 100 / pages).clamp(0, 99.9)
        : args['p_percent'];
    if (percent is num && percent > 0) {
      _putPaper(id, {
        'percent': percent,
        'locator': page?.toString(),
        'recorded_at': args['p_at'],
        'finished_at': null,
      });
    }
  }
}
