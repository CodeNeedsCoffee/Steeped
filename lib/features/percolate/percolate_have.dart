import 'percolate_models.dart';

/// Which book in a library something found elsewhere is. Shops write titles
/// their own way: "Dune: A Novel (Unabridged)" is Dune, and "Saga: Volume 2"
/// is not "Saga: Volume 1".
class PercolateHave {
  PercolateHave(this.books) {
    for (final b in books) {
      final name = _Name(b.title);
      for (final key in {name.base, name.full}) {
        (_byName[key] ??= []).add((name, b));
      }
      if (b.isbn case final isbn?) _byIsbn[_digits(isbn)] = b;
    }
  }

  final List<PercolateBook> books;
  final _byName = <String, List<(_Name, PercolateBook)>>{};
  final _byIsbn = <String, PercolateBook>{};

  PercolateBook? find(String title, {String author = '', String isbn = ''}) {
    if (isbn.isNotEmpty) {
      if (_byIsbn[_digits(isbn)] case final book?) return book;
    }
    final name = _Name(title);
    for (final (n, b) in [...?_byName[name.base], ...?_byName[name.full]]) {
      if (n.same(name) && _sameAuthor(b.authors, author)) return b;
    }
    return null;
  }
}

/// Whether two entries are the same book.
bool percolateSameBook(
  String title,
  String author,
  String otherTitle,
  String otherAuthor,
) => _Name(title).same(_Name(otherTitle)) && _sameAuthor(author, otherAuthor);

String _digits(String isbn) {
  final s = isbn.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  // a ten digit number and its thirteen digit one share these
  return s.length == 13
      ? s.substring(3, 12)
      : s.substring(0, s.length ~/ 10 * 9);
}

const _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ç': 'c', //
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ì': 'i', 'í': 'i', 'î': 'i',
  'ï': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'ø': 'o', 'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', '&': ' and ',
};

String _plain(String s) => s
    .toLowerCase()
    .replaceAllMapped(RegExp('[à-ÿ&]'), (m) => _accents[m[0]] ?? m[0]!)
    .replaceAll(RegExp("['’]"), '')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

final _noise = RegExp(
  r'\s*[(\[][^)\]]*\b(unabridged|abridged)\b[^)\]]*[)\]]|:\s+an? (novel|memoir|thriller)\s*$|\s*\(an? novel\)',
  caseSensitive: false,
);
final _volume = RegExp(
  r'\b(?:book|volume|vol|part|no|number|episode)\b\.?\s*#?\s*(\d+|one|two|three|four|five|six|seven|eight|nine|ten)\b|#\s*(\d+)',
  caseSensitive: false,
);
final _variant = RegExp(
  r'\b(graphic novel|manga|screenplay|script|box(ed)? set|collection|trilogy|omnibus|adaptation|workbook|summary|study guide)\b',
  caseSensitive: false,
);
final _bracket = RegExp(r'\s*\([^)]*\)\s*$');
const _numbers = [
  'one', 'two', 'three', 'four', 'five', //
  'six', 'seven', 'eight', 'nine', 'ten',
];

String _volumeOf(String s) {
  final m = _volume.firstMatch(s);
  final v = (m?[1] ?? m?[2] ?? '').toLowerCase();
  final word = _numbers.indexOf(v);
  return word < 0 ? v : '${word + 1}';
}

/// A title taken apart. The number in "Carl's Doomsday Scenario: Dungeon
/// Crawler Carl, Book 2" is the series', not the title's.
class _Name {
  _Name(String title) {
    final clean = title.replaceAll(_noise, '').trim();
    final t = clean.isEmpty ? title : clean;
    var head = t, tail = '';
    if (_bracket.firstMatch(t) case final m? when m.start > 0) {
      head = t.substring(0, m.start);
      tail = t.substring(m.start);
    } else if (t.indexOf(': ') case final i when i > 0) {
      head = t.substring(0, i);
      tail = t.substring(i + 2);
    }
    full = _plain(t);
    base = _plain(head);
    variant = _variant.firstMatch(t)?[0]?.toLowerCase() ?? '';
    var v = _volumeOf(head);
    if (v.isEmpty) {
      final series = _plain(tail.replaceAll(_volume, ''));
      if (series.isEmpty || series == base) v = _volumeOf(tail);
    }
    volume = v.isEmpty ? '1' : v;
  }

  late final String full;
  late final String base;
  late final String volume;

  /// A retelling or a set: another book under the same title.
  late final String variant;

  /// One side may carry a subtitle the other lacks; two different subtitles
  /// are two books.
  bool same(_Name o) =>
      full.isNotEmpty &&
      (full == o.full ||
          variant == o.variant &&
              volume == o.volume &&
              (base == o.full || o.base == full));
}

String _surname(String author) {
  final words = _plain(author.split(RegExp('[&;,]')).first).split(' ');
  while (words.length > 1 &&
      const {'jr', 'sr', 'ii', 'iii', 'phd', 'md'}.contains(words.last)) {
    words.removeLast();
  }
  return words.last;
}

bool _sameAuthor(String a, String b) {
  final x = _surname(a), y = _surname(b);
  return x.isNotEmpty &&
      y.isNotEmpty &&
      (_plain(b).split(' ').contains(x) || _plain(a).split(' ').contains(y));
}
