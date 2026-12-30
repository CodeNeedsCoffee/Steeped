part of 'percolate_api.dart';

/// Audiences from youngest to oldest, as the database names them.
const percolateAudiences = [
  'children',
  'middle_grade',
  'young_adult',
  'new_adult',
  'adult',
];

/// Everything about one copy of a book that its page shows.
class PercolateBookDetails {
  const PercolateBookDetails({
    required this.row,
    required this.age,
    required this.warnings,
    required this.warningNames,
    required this.tags,
    required this.outside,
    required this.suggestions,
  });

  /// The book's own row.
  final Map<String, dynamic> row;

  /// The age the server suggests or the owner set; null when unrated.
  final int? age;
  final Set<String> warnings;

  /// Every warning there is: slug to label.
  final Map<String, String> warningNames;
  final Set<String> tags;

  /// Ratings from other sites: (source, average, votes).
  final List<(String, double, int)> outside;

  /// Readers' open suggestions: (id, warning, spice). Only the owner sees
  /// other people's.
  final List<(String, String?, int?)> suggestions;

  String text(String column) => (row[column] as String?) ?? '';
  int? get spice => row['spice'] as int?;
}

/// Another reader's highlight or bookmark, or one of mine.
typedef PercolateShared = ({
  String table,
  String id,
  String who,
  bool mine,
  String quote,
  String note,
  String scope,
  String? group,
  // where in the recording an audio bookmark of mine is
  Duration? at,
});

typedef PercolateCredits = ({
  List<String> authors,
  List<String> narrators,
  String series,
  num? sequence,
});

/// The book page: details, ratings, warnings and what's shared about it.
extension PercolateBookApi on PercolateApi {
  Future<PercolateBookDetails> bookDetails(String book, String? work) async {
    // asked together: one after another, each waits out its own round trip
    final got = await Future.wait<Object?>([
      _rows(
        'books?select=title,subtitle,description,language,audience,spice,'
        'min_age,lendable,kindle_allowed,owner_id,duration_ms,word_count'
        '&id=eq.$book',
      ),
      _rpc('book_age', {'p_book': book}),
      _rows('book_warnings?select=warning&book_id=eq.$book'),
      warningNames(),
      _rows('book_tags?select=tag&book_id=eq.$book'),
      work == null
          ? Future.value(const <Map<String, dynamic>>[])
          : _rows(
              'external_ratings?select=source,average,votes&work_id=eq.$work',
            ),
      _rows(
        'rating_suggestions?select=id,warning,spice&book_id=eq.$book'
        '&status=eq.pending',
      ),
    ]);
    List<Map<String, dynamic>> rows(int i) =>
        got[i]! as List<Map<String, dynamic>>;
    if (rows(0).isEmpty) throw PercolateException('not found', 404);
    final age = got[1]! as List;
    return PercolateBookDetails(
      row: rows(0).first,
      age: age.isEmpty ? null : (age.first as Map)['effective'] as int?,
      warnings: {for (final r in rows(2)) r['warning'] as String},
      warningNames: got[3]! as Map<String, String>,
      tags: {for (final r in rows(4)) r['tag'] as String},
      outside: [
        for (final r in rows(5))
          (
            r['source'] as String,
            (r['average'] as num).toDouble(),
            r['votes'] as int,
          ),
      ],
      suggestions: [
        for (final r in rows(6))
          (r['id'] as String, r['warning'] as String?, r['spice'] as int?),
      ],
    );
  }

  /// Every content warning there is: slug to label.
  Future<Map<String, String>> warningNames() async => {
    for (final r in await _rows('content_warnings?select=slug,label'))
      r['slug'] as String: r['label'] as String,
  };

  /// Who wrote and reads a book, and its series.
  Future<PercolateCredits> bookCredits(String book) async {
    final row = (await _rows(
      'books?select=book_people(role,ordinal,people(name)),'
      'book_series(sequence,series(name))&id=eq.$book',
    )).firstOrNull;
    final people = [...row?['book_people'] as List? ?? const []]
      ..sort(
        (a, b) => ((a as Map)['ordinal'] as int? ?? 0).compareTo(
          (b as Map)['ordinal'] as int? ?? 0,
        ),
      );
    List<String> named(String role) => [
      for (final p in people)
        if ((p as Map)['role'] == role)
          if ((p['people'] as Map?)?['name'] case final String name) name,
    ];
    final series = (row?['book_series'] as List?)?.firstOrNull as Map?;
    return (
      authors: named('author'),
      narrators: named('narrator'),
      series: (series?['series'] as Map?)?['name'] as String? ?? '',
      sequence: series?['sequence'] as num?,
    );
  }

  /// A null leaves that part alone; an empty list or series name clears it.
  Future<void> setBookCredits(
    String book, {
    List<String>? authors,
    List<String>? narrators,
    String? series,
    num? sequence,
  }) => _rpc('set_book_credits', {
    'p_book': book,
    'p_authors': ?authors,
    'p_narrators': ?narrators,
    'p_series': ?series,
    'p_sequence': ?sequence,
  });

  /// Only the columns given change.
  Future<void> editBook(String book, Map<String, Object?> columns) =>
      _write('PATCH', 'books?id=eq.$book', columns);

  Future<void> setWarning(String book, String warning, bool on) => on
      ? _write('POST', 'book_warnings', {'book_id': book, 'warning': warning})
      : _write('DELETE', 'book_warnings?book_id=eq.$book&warning=eq.$warning');

  Future<void> setTags(String book, Set<String> tags) async {
    await _write('DELETE', 'book_tags?book_id=eq.$book');
    if (tags.isNotEmpty) {
      await _write('POST', 'book_tags', [
        for (final t in tags) {'book_id': book, 'tag': t},
      ]);
    }
  }

  /// Exactly one of [warning] or [spice].
  Future<void> suggestRating(String book, {String? warning, int? spice}) =>
      _write('POST', 'rating_suggestions', {
        'book_id': book,
        'user_id': _me,
        'warning': ?warning,
        'spice': ?spice,
      });

  Future<void> decideSuggestion(String id, bool approve) async {
    await _rpc('decide_suggestion', {'p_id': id, 'p_approve': approve});
  }

  /// Hides a book for 30 days, or brings it back.
  Future<void> trashBook(String book, {bool restore = false}) async {
    await _rpc('trash_book', {'p_book': book, 'p_restore': restore});
  }

  /// My books waiting to be removed: (id, title, deleted on).
  Future<List<(String, String, DateTime)>> deletedBooks() async => [
    for (final r in await _rows(
      'books?select=id,title,deleted_at&owner_id=eq.$_me'
      '&deleted_at=not.is.null&order=deleted_at.desc',
    ))
      (
        r['id'] as String,
        r['title'] as String,
        DateTime.parse(r['deleted_at'] as String).toLocal(),
      ),
  ];

  // -- progress and notes shared about a book ---------------------------------

  /// The friends and circles that may see my place in a book.
  Future<Set<String>> progressShares(String book) async => {
    for (final r in await _rows(
      'progress_shares?select=with_user,with_group'
      '&user_id=eq.$_me&book_id=eq.$book',
    ))
      (r['with_user'] ?? r['with_group']) as String,
  };

  /// Whether all my friends, later ones too, may see my place in a book.
  Future<bool> progressSharedWithFriends(String book) async => (await _rows(
    'progress_friend_shares?select=book_id&user_id=eq.$_me&book_id=eq.$book',
  )).isNotEmpty;

  Future<void> setProgressFriendsShare(String book, {required bool on}) => on
      ? _write('POST', 'progress_friend_shares', {
          'user_id': _me,
          'book_id': book,
        })
      : _write(
          'DELETE',
          'progress_friend_shares?user_id=eq.$_me&book_id=eq.$book',
        );

  Future<void> setProgressShare(
    String book, {
    String? friend,
    String? circle,
    required bool on,
  }) {
    final column = friend != null ? 'with_user' : 'with_group';
    return on
        ? _write('POST', 'progress_shares', {
            'user_id': _me,
            'book_id': book,
            column: friend ?? circle,
          })
        : _write(
            'DELETE',
            'progress_shares?user_id=eq.$_me&book_id=eq.$book'
                '&$column=eq.${friend ?? circle}',
          );
  }

  Future<({bool own, bool others})> highlightChoices() async {
    final rows = await _rows(
      'preferences?select=show_own_highlights,show_others_highlights'
      '&user_id=eq.$_me',
    );
    final r = rows.firstOrNull;
    return (
      own: r?['show_own_highlights'] != false,
      others: r?['show_others_highlights'] != false,
    );
  }

  Future<void> setPreference(String column, Object? value) => _upsert(
    'preferences?on_conflict=user_id',
    {'user_id': _me, column: value},
  );

  /// What other people highlighted in a book and let me see.
  Future<List<({int paragraph, String text, String who, String note})>>
  othersHighlights(String book) async {
    final rows = await _rows(
      'highlights?select=user_id,locator,quote,note'
      '&book_id=eq.$book&user_id=neq.$_me&quote=not.is.null&limit=500',
    );
    final names = await _names(rows.map((r) => r['user_id'] as String));
    return [
      for (final r in rows)
        if (int.tryParse((r['locator'] as String).replaceFirst('p:', ''))
            case final paragraph?)
          (
            paragraph: paragraph,
            text: r['quote'] as String,
            who: names[r['user_id']] ?? '',
            note: (r['note'] as String?) ?? '',
          ),
    ];
  }

  /// Highlights and bookmarks with words in them that I may see for a book, and
  /// my own audio bookmarks whether or not anything was written.
  Future<List<PercolateShared>> sharedNotes(String book) async {
    final [highlights, bookmarks] = await Future.wait([
      _rows(
        'highlights?select=id,user_id,quote,note,scope,group_id'
        '&book_id=eq.$book&order=created_at.desc&limit=200',
      ),
      _rows(
        'bookmarks?select=id,user_id,note,scope,group_id,position_ms'
        '&book_id=eq.$book&order=created_at.desc&limit=200',
      ),
    ]);
    final rows = [
      for (final r in highlights) ('highlights', r),
      for (final r in bookmarks) ('bookmarks', r),
    ];
    final names = await _names(rows.map((r) => r.$2['user_id'] as String));
    return [
      for (final (table, r) in rows)
        if ((r['quote'] ?? r['note']) != null ||
            (r['user_id'] == _me && r['position_ms'] != null))
          (
            table: table,
            id: r['id'] as String,
            who: names[r['user_id']] ?? '',
            mine: r['user_id'] == _me,
            quote: (r['quote'] as String?) ?? '',
            note: (r['note'] as String?) ?? '',
            scope: (r['scope'] as String?) ?? 'private',
            group: r['group_id'] as String?,
            at: r['user_id'] == _me && r['position_ms'] != null
                ? Duration(milliseconds: r['position_ms'] as int)
                : null,
          ),
    ];
  }

  Future<void> shareNote(
    String table,
    String id, {
    required String scope,
    String? circle,
  }) =>
      _write('PATCH', '$table?id=eq.$id', {'scope': scope, 'group_id': circle});
}
