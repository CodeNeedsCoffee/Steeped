part of 'percolate_api.dart';

/// A list of books someone keeps, in the order they put them.
typedef PercolateShelf = ({
  String id,
  String name,
  String scope,
  List<String> books,

  /// Whether it is their to-be-read list, which the app names itself.
  bool toBeRead,

  /// The icon picked for it; null for none.
  String? icon,

  /// The place after the last one.
  int next,
});

/// Shelves, the to-be-read list, and saying a book is or isn't finished.
extension PercolateListsApi on PercolateApi {
  static List<PercolateShelf> _shelves(List<Map<String, dynamic>> rows) => [
    for (final r in rows)
      if ([...?(r['playlist_items'] as List?)?.cast<Map<String, dynamic>>()]
            ..sort((a, b) => _place(a).compareTo(_place(b)))
          case final items)
        (
          id: r['id'] as String,
          name: r['name'] as String,
          scope: r['scope'] as String,
          books: [for (final i in items) i['book_id'] as String],
          toBeRead: r['kind'] == 'tbr',
          icon: r['icon'] as String?,
          next: items.isEmpty ? 0 : _place(items.last) + 1,
        ),
  ];

  static int _place(Map<String, dynamic> item) =>
      (item['ordinal'] as num?)?.toInt() ?? 0;

  /// The lists of [person] that I may see, to be read among them; my own by
  /// default.
  Future<List<PercolateShelf>> lists([String? person]) async {
    const items = 'playlist_items(book_id,ordinal)';
    final whose = 'user_id=eq.${person ?? _me}&order=name';
    if (hasShelfIcons != false) {
      try {
        final rows = await _rows(
          'playlists?select=id,name,scope,kind,icon,$items&$whose',
        );
        hasToBeRead = hasShelfIcons = true;
        return _shelves(rows);
      } on PercolateException catch (e) {
        // an older server has no icons
        if (e.status != 400) rethrow;
        hasShelfIcons = false;
      }
    }
    if (hasToBeRead != false) {
      try {
        final rows = await _rows(
          'playlists?select=id,name,scope,kind,$items&$whose',
        );
        hasToBeRead = true;
        return _shelves(rows);
      } on PercolateException catch (e) {
        // an older server has no kinds of list
        if (e.status != 400) rethrow;
        hasToBeRead = false;
      }
    }
    return _shelves(
      await _rows('playlists?select=id,name,scope,$items&$whose'),
    );
  }

  /// The shelves someone named themselves.
  Future<List<PercolateShelf>> shelves([String? person]) async => [
    for (final s in await lists(person))
      if (!s.toBeRead) s,
  ];

  /// My to-be-read list: null before the first book is put on it, or on a
  /// server without one, which [hasToBeRead] tells apart.
  Future<PercolateShelf?> toBeRead() async =>
      (await lists()).where((s) => s.toBeRead).firstOrNull;

  /// Puts a book on my to-be-read list, or takes it off.
  Future<void> setToBeRead(String book, bool on, {bool top = false}) =>
      _rpc('to_be_read', {'p_book': book, 'p_on': on, 'p_top': top});

  /// Keeps a list in the order of [books].
  Future<void> reorderList(String list, List<String> books) =>
      _rpc('reorder_playlist', {'p_playlist': list, 'p_books': books});

  /// The new shelf's id.
  Future<String> addShelf(String name) async {
    // only said when it differs from the server's own "only me"
    final chosen = (await sharingChoices()).shelves;
    final scope = chosen == 'private' ? null : chosen;
    final made = await _send(
      'POST',
      '$_rest/playlists?select=id',
      data: {'user_id': _me, 'name': name, 'scope': ?scope},
      headers: const {'Prefer': 'return=representation'},
    );
    return (made as List).firstOrNull?['id'] as String? ?? '';
  }

  Future<void> renameShelf(String id, String name) =>
      _write('PATCH', 'playlists?id=eq.$id', {'name': name});

  Future<void> removeShelf(String id) =>
      _write('DELETE', 'playlists?id=eq.$id');

  Future<void> setShelfIcon(String id, String icon) =>
      _write('PATCH', 'playlists?id=eq.$id', {'icon': icon});

  Future<void> setShelfScope(String id, String scope) =>
      _write('PATCH', 'playlists?id=eq.$id', {'scope': scope});

  /// Who sees my to-be-read list, which may not have been made yet.
  Future<void> setToBeReadScope(PercolateShelf? list, String scope) =>
      list != null
      ? setShelfScope(list.id, scope)
      : _write('POST', 'playlists', {
          'user_id': _me,
          // the name the server gives it
          'name': 'To be read',
          'kind': 'tbr',
          'scope': scope,
        });

  /// Who sees my Read shelf; null on a server that can't share it.
  Future<String?> readScope() async {
    try {
      final rows = await _rows(
        'privacy_settings?select=read_scope&user_id=eq.$_me',
      );
      return (rows.firstOrNull?['read_scope'] as String?) ?? 'private';
    } on PercolateException catch (e) {
      if (e.status != 400) rethrow;
      return null;
    }
  }

  /// The books [person] has finished that I may see, latest first.
  Future<List<(String, DateTime?)>> finishedBooks(String person) async {
    try {
      final rows = await _rpc('finished_books', {'p_user': person});
      return [
        if (rows is List)
          for (final r in rows.cast<Map<String, dynamic>>())
            (r['book_id'] as String, DateTime.tryParse('${r['finished_at']}')),
      ];
    } on PercolateException catch (e) {
      if (e.status != 404) rethrow;
      return const [];
    }
  }

  Future<void> setOnShelf(PercolateShelf shelf, String book, bool on) =>
      on ? putOnShelf(shelf.id, book, shelf.next) : _takeOff(shelf.id, book);

  /// [place] is for an older server; a newer one chooses the end itself.
  Future<void> putOnShelf(String shelf, String book, int place) => _write(
    'POST',
    'playlist_items',
    {'playlist_id': shelf, 'book_id': book, 'ordinal': place},
  );

  Future<void> _takeOff(String shelf, String book) =>
      _write('DELETE', 'playlist_items?playlist_id=eq.$shelf&book_id=eq.$book');

  // -- finished --------------------------------------------------------------

  /// Runs [now], or [before] on a server that doesn't have it yet.
  Future<void> _orBefore(
    Future<void> Function() now,
    Future<void> Function() before,
  ) async {
    try {
      await now();
    } on PercolateException catch (e) {
      if (e.status != 404) rethrow;
      await before();
    }
  }

  /// Says a book is finished, or that it isn't after all. One that stood at
  /// its end goes back to the start then.
  Future<void> setFinished(String book, bool on) => _orBefore(
    () => _rpc('set_finished', {'p_book': book, 'p_finished': on}),
    () async {
      final rows = await _rows(
        'progress?select=medium,position_ms,locator,percent'
        '&book_id=eq.$book&user_id=eq.$_me',
      );
      if (on) {
        final audio = rows.isEmpty
            ? (await files(book)).any((f) => f.kind == 'audio')
            : rows.first['medium'] == 'audio';
        final r = rows.firstOrNull;
        return _savePlace(book, audio ? 'audio' : 'ebook', 100, r);
      }
      // an older server never takes the mark back by itself
      await _forgetPlace(book);
      for (final r in rows) {
        final percent = (r['percent'] as num).toDouble();
        // close to the end it would finish itself again
        if (percent > 0 && percent <= 90) {
          await _savePlace(book, r['medium'] as String, percent, r);
        }
      }
    },
  );

  /// Puts a book back to its start, not finished.
  Future<void> startOver(String book) => _orBefore(
    () => _rpc('start_over', {'p_book': book}),
    () => _forgetPlace(book),
  );

  Future<void> _forgetPlace(String book) =>
      _write('DELETE', 'progress?book_id=eq.$book&user_id=eq.$_me');

  Future<void> _savePlace(
    String book,
    String medium,
    double percent,
    Map<String, dynamic>? was,
  ) => _rpc('save_progress', {
    'p_book': book,
    'p_medium': medium,
    'p_percent': percent,
    'p_recorded_at': DateTime.now().toUtc().toIso8601String(),
    if (medium == 'audio') 'p_position_ms': was?['position_ms'] ?? 0,
    'p_locator': ?was?['locator'],
  });
}
