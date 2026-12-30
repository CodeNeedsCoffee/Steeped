part of 'percolate_api.dart';

/// How far I am in a paper book, as I last said.
typedef PercolatePaperPlace = ({
  int? page,
  double percent,
  DateTime? at,
  bool finished,
});

/// A printed book found by title or ISBN, that may not be on this server.
typedef PercolateEdition = ({
  String work,
  String title,
  String subtitle,
  List<String> authors,
  int? year,
  String isbn,
  int? pages,

  /// The number of its picture, to ask this server for.
  int? cover,
});

/// What someone's list says of a book that only its owner has.
typedef PercolateListed = ({
  String id,
  String? work,
  String title,
  String authors,
});

/// Paper books: my own printed copies, which have no files.
extension PercolatePaperApi on PercolateApi {
  /// Empty when they can't be read: the rest of the library is still there.
  Future<List<Object?>> _myPaper() async {
    if (hasPaper == false) return const [];
    try {
      final rows = await _rpc('my_paper_books');
      hasPaper = true;
      return rows is List ? rows : const [];
    } on PercolateException catch (e) {
      // an older server has none
      if (e.status == 404) hasPaper = false;
      return const [];
    }
  }

  /// Adds a paper copy: of [book] in my library, of the story [work] one of my
  /// circles reads, or of what was found or typed in. [share] shows my place
  /// to those who see it in the title already, and to [circle]. Returns its id.
  Future<String> addPaper({
    String? title,
    List<String> authors = const [],
    int? pages,
    String isbn = '',
    String openLibrary = '',
    String? book,
    String? work,
    int? page,
    double? percent,
    bool share = false,
    String? circle,
  }) async {
    final id = percolateUuid();
    await _rpc('add_paper_book', {
      'p_id': id,
      'p_title': ?title,
      if (authors.isNotEmpty) 'p_authors': authors,
      'p_pages': ?pages,
      if (isbn.isNotEmpty) 'p_isbn': isbn,
      if (openLibrary.isNotEmpty) 'p_openlibrary': openLibrary,
      'p_book': ?book,
      'p_work': ?work,
      'p_page': ?page,
      'p_percent': ?percent,
      'p_at': DateTime.now().toUtc().toIso8601String(),
      'p_share': share,
      'p_circle': ?circle,
    });
    return id;
  }

  /// Says how far I have read. The [page] counts where the copy's length is
  /// known; it waits with its own time when the server is out of reach.
  Future<void> logPaper(
    String book, {
    required double percent,
    int? page,
    int? minutes,
  }) => _rpc('log_paper', {
    'p_book': book,
    'p_id': percolateUuid(),
    'p_percent': percent.clamp(0, 100),
    'p_page': ?page,
    'p_at': DateTime.now().toUtc().toIso8601String(),
    'p_minutes': ?minutes,
  });

  /// Null before anything was said.
  Future<PercolatePaperPlace?> paperPlace(String book) async {
    final r = (await _rows(
      'progress?select=book_id,percent,locator,recorded_at,finished_at'
      '&medium=eq.paper&book_id=eq.$book&user_id=eq.$_me',
    )).firstOrNull;
    return r == null
        ? null
        : (
            page: int.tryParse('${r['locator']}'),
            percent: (r['percent'] as num).toDouble(),
            at: DateTime.tryParse('${r['recorded_at']}')?.toLocal(),
            finished: r['finished_at'] != null,
          );
  }

  /// Says a book of mine is the same story as [like], or with null that it is
  /// one of its own. An older server does this for paper copies only.
  Future<void> setStory(String book, String? like) =>
      _rpc('set_paper_story', {'p_book': book, 'p_like': like});

  /// Makes [book] the one shown of the copies in its format.
  Future<void> setMainCopy(String book) =>
      _rpc('set_main_copy', {'p_book': book});

  /// The last page of the story in my copy.
  Future<void> setPages(String book, int pages) =>
      editBook(book, {'page_count': pages});

  /// The paper books on [shelves] I may see, which aren't in my library:
  /// (shelf, book, its place there).
  Future<List<(String, PercolateListed, int)>> paperOn(
    Iterable<String> shelves,
  ) async {
    if (shelves.isEmpty) return const [];
    return [
      for (final r in await _listed('shelf_paper', {
        'p_playlists': shelves.toList(),
      }))
        (
          r['playlist_id'] as String,
          _paperOf(r),
          (r['ordinal'] as num?)?.toInt() ?? 0,
        ),
    ];
  }

  /// The paper books someone finished, if they share their Read shelf.
  Future<List<(PercolateListed, DateTime)>> finishedPaper(
    String person,
  ) async => [
    for (final r in await _listed('finished_paper', {'p_user': person}))
      (_paperOf(r), DateTime.parse(r['finished_at'] as String)),
  ];

  Future<List<Map<String, dynamic>>> _listed(
    String call,
    Map<String, Object?> args,
  ) async {
    if (hasPaper == false) return const [];
    try {
      final rows = await _rpc(call, args);
      return rows is List ? rows.cast<Map<String, dynamic>>() : const [];
    } on PercolateException catch (e) {
      if (e.status != 404) rethrow;
      return const [];
    }
  }

  static PercolateListed _paperOf(Map<String, dynamic> r) => (
    id: r['book_id'] as String,
    work: r['work_id'] as String?,
    title: r['title'] as String,
    authors: r['authors'] as String? ?? '',
  );

  /// Asks Open Library, through the server, by title and author or by ISBN.
  Future<List<PercolateEdition>> findEditions({
    String title = '',
    String author = '',
    String isbn = '',
  }) async {
    final query = Uri(
      queryParameters: isbn.isNotEmpty
          ? {'isbn': isbn}
          : {'title': title, if (author.isNotEmpty) 'author': author},
    ).query;
    final j = await _send('GET', '$_api/lookup?$query') as Map;
    final results = j['results'] as List? ?? const [];
    final problems = j['problems'] as List? ?? const [];
    if (results.isEmpty && problems.isNotEmpty) {
      throw PercolateException(problems.join('\n'));
    }
    return [
      for (final r in results.cast<Map<String, dynamic>>())
        (
          work: r['id'] as String? ?? '',
          title: r['title'] as String? ?? '',
          subtitle: r['subtitle'] as String? ?? '',
          authors: [...(r['authors'] as List? ?? const []).cast<String>()],
          year: (r['year'] as num?)?.toInt(),
          isbn: r['isbn'] as String? ?? '',
          pages: (r['pages'] as num?)?.toInt(),
          cover: (r['cover_id'] as num?)?.toInt(),
        ),
    ];
  }

  /// Where the server passes on the picture of something found.
  String foundCoverUrl(int cover) => '$_api/lookup/covers/$cover';

  /// Gives my paper book the picture of what was found.
  Future<void> setPaperCover(String book, int cover) => _send(
    'PUT',
    '$_api/books/$book/cover',
    data: {'openlibrary_cover': cover},
  );
}
