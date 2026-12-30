part of 'percolate_api.dart';

/// The forms a book can be wished for in, as wishes keep them.
const percolateForms = ['audiobook', 'ebook', 'paperback', 'hardcover'];

/// A book found in shops and libraries, that may not be on this server.
class PercolateFind {
  const PercolateFind({
    required this.ref,
    required this.title,
    this.author = '',
    this.series = '',
    this.genre = '',
    this.year,
    this.cover,
    this.comic = false,
    this.forms = const [],
  });

  factory PercolateFind.fromJson(Map<String, dynamic> j) => PercolateFind(
    ref: j['ref'] as String,
    title: j['title'] as String,
    author: j['author'] as String? ?? '',
    series: j['series'] as String? ?? '',
    genre: j['genre'] as String? ?? '',
    year: j['year'] as int?,
    cover: j['cover'] as String?,
    comic: j['comic'] == true,
    forms: [...(j['formats'] as List? ?? const []).cast<String>()],
  );

  /// Its page there.
  final String ref;
  final String title;
  final String author;
  final String series;
  final String genre;
  final int? year;
  final String? cover;
  final bool comic;

  /// The forms somebody lists; others may still exist.
  final List<String> forms;
}

/// What is known of one form of a book.
typedef PercolateFindEdition = ({
  String form,
  int? year,
  String publisher,
  String isbn,
  int? pages,

  /// Its page in a shop, or empty.
  String store,
});

typedef PercolateFindPage = ({
  PercolateFind book,
  String about,
  List<PercolateFindEdition> editions,

  /// The sources that didn't answer in time.
  List<String> missing,
});

typedef PercolateFindShelf = ({String id, String title});

typedef PercolateFinds = ({List<PercolateFind> books, List<String> missing});

/// Looking through books to wish for. None of it is kept for later or says
/// anything about whether this server can be reached: the answers come from
/// beyond it.
extension PercolateBrowseApi on PercolateApi {
  Future<dynamic> _browse(String path) =>
      _ask('GET', '$_api/browse/$path', null, true, const {});

  Future<Map<String, dynamic>> _browseMap(String path) async {
    final answer = await _browse(path);
    if (answer is Map<String, dynamic>) return answer;
    throw PercolateException(percolateWords().percolateWentWrong);
  }

  static List<PercolateFind> _finds(Object? list) => [
    for (final b in list as List? ?? const [])
      PercolateFind.fromJson(b as Map<String, dynamic>),
  ];

  static List<String> _missing(Map<dynamic, dynamic> j) => [
    ...(j['missing'] as List? ?? const []).cast<String>(),
  ];

  /// What there is to look through, by section.
  Future<Map<String, List<PercolateFindShelf>>> findShelves() async => {
    for (final MapEntry(:key, :value) in (await _browseMap('shelves')).entries)
      key: [
        for (final s in value as List)
          (id: (s as Map)['id'] as String, title: s['title'] as String),
      ],
  };

  Future<List<PercolateFind>> findShelf(String id) async =>
      _finds(await _browse('shelves/${Uri.encodeComponent(id)}'));

  /// By title, person or ISBN.
  Future<PercolateFinds> findBooks(String words) async {
    final j = await _browseMap('search?q=${Uri.encodeQueryComponent(words)}');
    return (books: _finds(j['books']), missing: _missing(j));
  }

  Future<PercolateFinds> findBy(String author) async {
    final j = await _browseMap('by?author=${Uri.encodeQueryComponent(author)}');
    return (books: _finds(j['books']), missing: _missing(j));
  }

  /// One book's page; [quick] with only what can be told at once.
  Future<PercolateFindPage> findPage(String ref, {bool quick = false}) async {
    final j = await _browseMap(
      'books/${Uri.encodeComponent(ref)}${quick ? '?quick=1' : ''}',
    );
    return (
      book: PercolateFind.fromJson(j),
      about: j['about'] as String? ?? '',
      editions: [
        for (final e in j['editions'] as List? ?? const [])
          (
            form: (e as Map)['format'] as String,
            year: e['year'] as int?,
            publisher: e['publisher'] as String? ?? '',
            isbn: e['isbn'] as String? ?? '',
            pages: e['pages'] as int?,
            store: e['store'] as String? ?? '',
          ),
      ],
      missing: _missing(j),
    );
  }

  /// Where this server passes a [cover] on, so its shop never sees the phone.
  String findCoverUrl(String cover) =>
      '$_api/browse/cover?url=${Uri.encodeQueryComponent(cover)}';
}
