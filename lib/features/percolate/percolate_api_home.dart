part of 'percolate_api.dart';

/// Where someone is in a book: me, or a friend who shares it.
typedef PercolateReading = ({
  String who,
  String userId,
  String book,
  String title,
  double percent,
  bool finished,
});

/// A named list of books someone keeps.
typedef PercolateShelf = ({
  String id,
  String name,
  String scope,
  List<String> books,
});

/// Home, shelves, shared collections and other people's profiles.
extension PercolateHomeApi on PercolateApi {
  /// My places, most recently moved first.
  Future<List<PercolateReading>> myReading() async => [
    for (final r in await _rows(
      'progress?select=user_id,book_id,percent,finished_at'
      '&user_id=eq.$_me&order=updated_at.desc&limit=100',
    ))
      _reading(r, ''),
  ];

  /// Which chapter of an audiobook I'm in, and how many there are; null when
  /// the server can't say.
  Future<(int, int)?> chapterNow(String book) async {
    try {
      final all = await chapters(book);
      final place = await savedPlace(book);
      if (all.isEmpty || place == null) return null;
      final now = all.lastIndexWhere((c) => c.$2 <= place.$1);
      return (now < 0 ? 1 : now + 1, all.length);
    } on PercolateException {
      return null;
    }
  }

  /// What people who share their place with me are reading.
  Future<List<PercolateReading>> friendsReading({String? person}) async {
    final rows = await _rows(
      'progress?select=user_id,book_id,percent,finished_at,works(title)'
      '&user_id=${person == null ? 'neq.$_me' : 'eq.$person'}'
      '&order=updated_at.desc&limit=50',
    );
    final names = await _names(rows.map((r) => r['user_id'] as String));
    return [for (final r in rows) _reading(r, names[r['user_id']] ?? '')];
  }

  static PercolateReading _reading(Map<String, dynamic> r, String who) => (
    who: who,
    userId: r['user_id'] as String,
    book: r['book_id'] as String,
    title: (r['works'] as Map?)?['title'] as String? ?? '',
    percent: (r['percent'] as num).toDouble(),
    finished: r['finished_at'] != null,
  );

  /// The order of Home's sections, and the ones hidden.
  Future<({List<String> order, Set<String> hidden})> homeChoices() async {
    final rows = await _rows(
      'preferences?select=home_order,home_hidden&user_id=eq.$_me',
    );
    final r = rows.firstOrNull;
    return (
      order: [...?(r?['home_order'] as List?)?.cast<String>()],
      hidden: {...?(r?['home_hidden'] as List?)?.cast<String>()},
    );
  }

  Future<void> saveHomeChoices(List<String> order, Set<String> hidden) =>
      _upsert('preferences?on_conflict=user_id', {
        'user_id': _me,
        'home_order': order,
        'home_hidden': hidden.toList(),
      });

  /// Collections I can see, mine or shared with me: (name, book ids).
  Future<List<(String, Set<String>)>> sharedCollections() async => [
    for (final r in await _rows(
      'libraries?select=name,library_books(book_id)&all_books=is.false'
      '&order=name',
    ))
      (
        r['name'] as String,
        {
          for (final b in r['library_books'] as List? ?? const [])
            (b as Map)['book_id'] as String,
        },
      ),
  ];

  // -- shelves ---------------------------------------------------------------

  /// The shelves of [person] that I may see; my own by default.
  Future<List<PercolateShelf>> shelves([String? person]) async => [
    for (final r in await _rows(
      'playlists?select=id,name,scope,playlist_items(book_id,ordinal)'
      '&user_id=eq.${person ?? _me}&order=name',
    ))
      (
        id: r['id'] as String,
        name: r['name'] as String,
        scope: r['scope'] as String,
        books: [
          for (final i in (r['playlist_items'] as List? ?? const []))
            (i as Map)['book_id'] as String,
        ],
      ),
  ];

  Future<void> addShelf(String name) =>
      _write('POST', 'playlists', {'user_id': _me, 'name': name});

  Future<void> removeShelf(String id) =>
      _write('DELETE', 'playlists?id=eq.$id');

  Future<void> setShelfScope(String id, String scope) =>
      _write('PATCH', 'playlists?id=eq.$id', {'scope': scope});

  Future<void> setOnShelf(PercolateShelf shelf, String book, bool on) => on
      ? _write('POST', 'playlist_items', {
          'playlist_id': shelf.id,
          'book_id': book,
          'ordinal': shelf.books.length,
        })
      : _write(
          'DELETE',
          'playlist_items?playlist_id=eq.${shelf.id}&book_id=eq.$book',
        );

  // -- profiles --------------------------------------------------------------

  /// Someone's reviews that I may see: (title, stars, words, spoils).
  Future<List<(String, double, String, bool)>> reviewsBy(String person) async =>
      [
        for (final r in await _rows(
          'reviews?select=rating,body,spoiler,works(title)&user_id=eq.$person'
          '&order=updated_at.desc&limit=50',
        ))
          (
            (r['works'] as Map?)?['title'] as String? ?? '',
            (r['rating'] as num).toDouble(),
            (r['body'] as String?) ?? '',
            r['spoiler'] as bool,
          ),
      ];

  /// What someone wishes for, if they share it: (title, author).
  Future<List<(String, String)>> wishesOf(String person) async => [
    for (final r in await _rows(
      'wishlist_items?select=title,author&user_id=eq.$person&got_at=is.null'
      '&order=created_at.desc&limit=50',
    ))
      (r['title'] as String, (r['author'] as String?) ?? ''),
  ];
}
