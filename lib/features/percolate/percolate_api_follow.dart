part of 'percolate_api.dart';

class PercolateRelease {
  const PercolateRelease({
    required this.title,
    required this.format,
    this.date,
    this.publisher,
  });
  final String title;
  final String format;

  /// Null until a date is announced.
  final DateTime? date;
  final String? publisher;
}

/// Someone or something followed for new releases.
typedef PercolateFollow = ({
  String id,
  String? person,
  String? series,
  String name,
});

/// Following authors and series, what's coming out, and what people want.
extension PercolateFollowApi on PercolateApi {
  Future<List<PercolateFollow>> follows() async => [
    for (final r in await _rows(
      'follows?select=id,person_id,series_id,people(name),series(name)',
    ))
      (
        id: r['id'] as String,
        person: r['person_id'] as String?,
        series: r['series_id'] as String?,
        name: ((r['people'] ?? r['series']) as Map?)?['name'] as String? ?? '',
      ),
  ];

  /// The authors and series of a book, as (id, name, is a series).
  Future<List<(String, String, bool)>> followable(String book) async => [
    for (final r in await _rows(
      'book_people?select=role,people(id,name)&book_id=eq.$book&role=eq.author',
    ))
      // a name the server won't show is null
      if (r['people'] case {'id': final String id, 'name': final String name})
        (id, name, false),
    for (final r in await _rows(
      'book_series?select=series(id,name)&book_id=eq.$book',
    ))
      if (r['series'] case {'id': final String id, 'name': final String name})
        (id, name, true),
  ];

  Future<void> follow(String id, {required bool series}) => _write(
    'POST',
    'follows',
    {'user_id': _me, series ? 'series_id' : 'person_id': id},
  );

  Future<void> unfollow(String id) => _write('DELETE', 'follows?id=eq.$id');

  /// Releases for what I follow, coming ones and the last month's.
  Future<List<PercolateRelease>> releases(List<PercolateFollow> follows) async {
    final people = [for (final f in follows) ?f.person];
    final series = [for (final f in follows) ?f.series];
    if (people.isEmpty && series.isEmpty) return const [];
    final since = DateTime.now()
        .subtract(const Duration(days: 31))
        .toIso8601String()
        .substring(0, 10);
    final which = [
      if (people.isNotEmpty) 'person_id.in.(${people.join(',')})',
      if (series.isNotEmpty) 'series_id.in.(${series.join(',')})',
    ].join(',');
    return [
      for (final r in await _rows(
        'releases?select=title,format,release_date,publisher'
        '&and=(or($which),or(release_date.is.null,release_date.gte.$since))'
        '&order=release_date.asc.nullslast&limit=100',
      ))
        PercolateRelease(
          title: r['title'] as String,
          format: r['format'] as String,
          date: DateTime.tryParse((r['release_date'] as String?) ?? ''),
          publisher: r['publisher'] as String?,
        ),
    ];
  }

  /// What people are looking for: (title, author, format, how many).
  Future<List<(String, String, String, int)>> mostWanted() async => [
    for (final r in await _rpc('most_wanted') as List)
      (
        (r as Map)['title'] as String,
        (r['author'] as String?) ?? '',
        r['format'] as String,
        (r['people'] as num).toInt(),
      ),
  ];
}
