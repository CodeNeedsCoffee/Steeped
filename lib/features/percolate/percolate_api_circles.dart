part of 'percolate_api.dart';

/// Something reported that I'm responsible for looking at.
typedef PercolateReport = ({
  String id,
  String kind,
  String reason,
  DateTime at,

  /// What was reported and who wrote it, when I may still read it.
  String? content,
  String? authorId,
  String? author,
});

/// A friend of a circle's owner, and where they stand with the circle.
typedef PercolateCircleFriend = ({
  String id,
  String name,
  bool member,
  bool asked,
});

/// An invite into a circle that is waiting for my answer.
typedef PercolateCircleAsk = ({
  String circleId,
  String circle,
  String from,
  int members,
});

/// Circle members and the reports moderators and admins deal with.
extension PercolateCircleApi on PercolateApi {
  /// (person, name, role) for a circle I belong to.
  Future<List<(String, String, String)>> circleMembers(String circle) async {
    final rows = await _rows(
      'group_members?select=user_id,role&group_id=eq.$circle&order=joined_at',
    );
    final names = await _names(rows.map((r) => r['user_id'] as String));
    return [
      for (final r in rows)
        (
          r['user_id'] as String,
          names[r['user_id']] ?? '',
          r['role'] as String,
        ),
    ];
  }

  /// My friends, for choosing whom to ask into a circle I own.
  Future<List<PercolateCircleFriend>> circleFriends(String circle) async => [
    for (final r in await _rpc('circle_friends', {'p_group': circle}) as List)
      (
        id: (r as Map)['user_id'] as String,
        name: r['name'] as String,
        member: r['member'] as bool,
        asked: r['asked'] as bool,
      ),
  ];

  /// Asks friends into my circle. Returns how many were newly asked.
  Future<int> askToCircle(String circle, List<String> people) async =>
      await _rpc('ask_to_circle', {'p_group': circle, 'p_people': people})
          as int;

  Future<List<PercolateCircleAsk>> circleAsks() async => [
    for (final r in await _rpc('my_circle_asks') as List)
      (
        circleId: (r as Map)['group_id'] as String,
        circle: r['circle'] as String,
        from: r['name'] as String,
        members: r['members'] as int,
      ),
  ];

  Future<void> answerCircleAsk(String circle, {required bool accept}) =>
      _rpc('answer_circle_ask', {'p_group': circle, 'p_accept': accept});

  /// When a circle started its book and hopes to finish it.
  Future<(DateTime?, DateTime?)> circleDates(String circle, String work) async {
    final r = (await _rows(
      'group_books?select=starts_on,ends_on'
      '&group_id=eq.$circle&work_id=eq.$work',
    )).firstOrNull;
    DateTime? day(String column) =>
        DateTime.tryParse((r?[column] as String?) ?? '');
    return (day('starts_on'), day('ends_on'));
  }

  /// How far the people who let me see it have got, by (person, work). The
  /// further of listening and reading counts.
  Future<Map<(String, String), PercolateHowFar>> places(
    Iterable<String> works,
    Iterable<String> people,
  ) async {
    if (works.isEmpty || people.isEmpty) return const {};
    final rows = await _rpc('places', {
      'p_works': works.toSet().toList(),
      'p_people': people.toSet().toList(),
    });
    return {
      for (final r in (rows as List? ?? const []).cast<Map<String, dynamic>>())
        (r['user_id'] as String, r['work_id'] as String): (
          percent: (r['percent'] as num).toDouble(),
          audio: r['medium'] == 'audio',
          paper: r['medium'] == 'paper',
          positionMs: (r['position_ms'] as num?)?.toInt(),
          durationMs: (r['duration_ms'] as num?)?.toInt(),
          page: (r['page'] as num?)?.toInt(),
          pages: (r['pages'] as num?)?.toInt(),
        ),
    };
  }

  /// Whether I have the circle's book without the circle seeing my place.
  Future<bool> circleNeedsShare(String circle) async =>
      await _rpc('circle_needs_share', {'p_group': circle}) == true;

  Future<void> shareCircleProgress(String circle) =>
      _rpc('share_circle_progress', {'p_group': circle});

  Future<void> removeMember(String circle, String person) =>
      _write('DELETE', 'group_members?group_id=eq.$circle&user_id=eq.$person');

  /// The circle's owner makes someone a moderator, or a plain member again.
  Future<void> setModerator(String circle, String person, bool on) =>
      _rpc('set_group_role', {
        'p_group': circle,
        'p_user': person,
        'p_role': on ? 'moderator' : 'member',
      });

  /// Deletes a reported review, post or note and closes its reports.
  Future<void> removeReported(String report) =>
      _rpc('remove_reported', {'p_report': report});

  /// My own copy of a circle's book, if I have one.
  Future<String?> myCopy(String work) async {
    final rows = await _rows(
      'books?select=id&work_id=eq.$work&deleted_at=is.null&limit=1',
    );
    return rows.firstOrNull?['id'] as String?;
  }

  /// Open reports the server lets me handle: a moderator gets their circle's
  /// posts, an admin everything.
  Future<List<PercolateReport>> reportsToHandle() async {
    const tables = {
      'post': ('group_posts', 'body', 'author_id'),
      'review': ('reviews', 'body', 'user_id'),
      'bookmark': ('bookmarks', 'note', 'user_id'),
      'problem': ('books', 'title', 'owner_id'),
    };
    final out = <PercolateReport>[];
    for (final r in await _rows(
      'reports?select=id,subject_type,subject_id,reason,created_at'
      '&resolved_at=is.null&order=created_at&limit=100',
    )) {
      final table = tables[r['subject_type']];
      final subject = table == null
          ? null
          : (await _rows(
              '${table.$1}?select=${table.$2},${table.$3}'
              '&id=eq.${r['subject_id']}',
            )).firstOrNull;
      final authorId = subject?[table!.$3] as String?;
      out.add((
        id: r['id'] as String,
        kind: r['subject_type'] as String,
        reason: r['reason'] as String,
        at: DateTime.parse(r['created_at'] as String).toLocal(),
        content: subject?[table!.$2] as String?,
        authorId: authorId,
        author: authorId == null ? null : (await _names([authorId]))[authorId],
      ));
    }
    return out;
  }

  Future<void> resolveReport(String id) async {
    await _rpc('resolve_report', {'p_id': id});
  }
}
