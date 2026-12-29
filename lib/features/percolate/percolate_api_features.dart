part of 'percolate_api.dart';

/// A friend who shares what they are listening to, playing something now.
typedef PercolateListening = ({
  String userId,
  String name,
  String bookId,
  String title,
});

/// One stretch of listening.
typedef PercolateSitting = ({
  String book,
  String title,
  DateTime at,
  Duration listened,
});

/// What a server added after its first release. A server that hasn't been
/// updated refuses these, so what reads them leaves that part out.
extension PercolateFeatureApi on PercolateApi {
  Future<int?> publishedYear(String book) async {
    final rows = await _rows('books?select=published_year&id=eq.$book');
    return (rows.firstOrNull?['published_year'] as num?)?.toInt();
  }

  Future<int?> pageCount(String book) async {
    final rows = await _rows('books?select=page_count&id=eq.$book');
    return (rows.firstOrNull?['page_count'] as num?)?.toInt();
  }

  /// Posts by others since I last opened each circle.
  Future<Map<String, int>> newPosts() async => {
    for (final r in await _rpc('circle_new_posts') as List)
      (r as Map)['group_id'] as String: (r['posts'] as num).toInt(),
  };

  Future<void> seeCircle(String circle) =>
      _rpc('see_circle', {'p_group': circle});

  Future<bool> sharesListening() async {
    final rows = await _rows(
      'privacy_settings?select=share_listening&user_id=eq.$_me',
    );
    return rows.firstOrNull?['share_listening'] == true;
  }

  Future<void> setSharesListening(bool on) async {
    await _upsert('privacy_settings?on_conflict=user_id', {
      'user_id': _me,
      'share_listening': on,
    });
    if (!on) await listeningStop();
  }

  /// Says what is playing, which the server keeps only if I share it. Returns
  /// a listen-together session a friend has just joined me in.
  Future<String?> listeningBeat(
    String book,
    Duration position,
    double rate,
  ) async =>
      await _rpc('listening_beat', {
            'p_book': book,
            'p_position_ms': position.inMilliseconds,
            'p_rate': rate,
          })
          as String?;

  Future<void> listeningStop() => _rpc('listening_stop');

  Future<List<PercolateListening>> friendsListening() async => [
    for (final r in await _rpc('friends_listening') as List)
      (
        userId: (r as Map)['user_id'] as String,
        name: r['name'] as String,
        bookId: r['book_id'] as String,
        title: r['title'] as String,
      ),
  ];

  /// (session, book) for joining a friend who is listening.
  Future<(String, String)> joinListener(String friend) async {
    final rows = await _rpc('join_listener', {'p_user': friend}) as List;
    final r = rows.first as Map;
    return (r['jam'] as String, r['book'] as String);
  }

  /// My listening, newest first.
  Future<List<PercolateSitting>> listeningHistory() => _sittings('&limit=200');

  /// Everything listened to in [year], by this device's calendar.
  Future<List<PercolateSitting>> sessionsIn(int year) => _sittings(
    '&started_at=gte.${DateTime(year).toUtc().toIso8601String()}'
    '&started_at=lt.${DateTime(year + 1).toUtc().toIso8601String()}'
    '&limit=10000',
  );

  Future<List<PercolateSitting>> _sittings(String which) async => [
    for (final r in await _rows(
      'listening_sessions?select=book_id,started_at,listened_ms,books(title)'
      '&user_id=eq.$_me&order=started_at.desc$which',
    ))
      (
        book: (r['book_id'] as String?) ?? '',
        title: (r['books'] as Map?)?['title'] as String? ?? '',
        at: DateTime.parse(r['started_at'] as String).toLocal(),
        listened: Duration(milliseconds: (r['listened_ms'] as num).toInt()),
      ),
  ];
}
