part of 'percolate_api.dart';

/// What the admin lets this person do.
class PercolatePermissions {
  const PercolatePermissions({
    this.admin = false,
    this.upload = false,
    this.share = false,
    this.invites = 0,
  });
  final bool admin;
  final bool upload;
  final bool share;
  final int invites;

  bool get mayUpload => admin || upload;
  bool get mayShare => admin || share;
}

class PercolateInvite {
  const PercolateInvite({
    required this.id,
    required this.expiresAt,
    required this.used,
    required this.cancelled,
  });
  final String id;
  final DateTime expiresAt;
  final bool used;
  final bool cancelled;

  bool get open => !used && !cancelled && expiresAt.isAfter(DateTime.now());

  /// Whether it takes up one of my invites.
  bool get counts => used || open;
}

/// A named list of people, or of my books, with who it holds.
typedef PercolateSet = ({String id, String name, Set<String> members});

/// A collection, its books, and the people and groups it is shared with.
typedef PercolateCollection = ({
  String id,
  String name,
  Set<String> books,
  Set<String> people,
  Set<String> groups,
});

/// Invites, permission groups, collections and rules for single books.
extension PercolateSharingApi on PercolateApi {
  /// Admin screens answer only admins with a second factor.
  Future<bool> isAdmin() async {
    if (assuranceLevel(session!.accessToken) != 'aal2') return false;
    try {
      await _send('GET', '${server!.url}/api/v1/admin/overview');
      return true;
    } on PercolateException catch (e) {
      if (e.status == null) rethrow;
      return false;
    }
  }

  Future<PercolatePermissions> permissions() async {
    final rows = await _rows(
      'member_permissions?select=can_upload,can_share,invite_limit'
      '&user_id=eq.$_me',
    );
    final r = rows.firstOrNull;
    return PercolatePermissions(
      admin: await isAdmin(),
      upload: r?['can_upload'] == true,
      share: r?['can_share'] == true,
      invites: (r?['invite_limit'] as int?) ?? 0,
    );
  }

  // -- invites ---------------------------------------------------------------

  /// The code, which the server can't show again.
  Future<String> createInvite() async => await _rpc('create_invite') as String;

  Future<List<PercolateInvite>> invites() async => [
    for (final r in await _rows(
      'invites?select=id,expires_at,used_at,revoked_at'
      '&created_by=eq.$_me&order=created_at.desc&limit=100',
    ))
      PercolateInvite(
        id: r['id'] as String,
        expiresAt: DateTime.parse(r['expires_at'] as String).toLocal(),
        used: r['used_at'] != null,
        cancelled: r['revoked_at'] != null,
      ),
  ];

  Future<void> cancelInvite(String id) async {
    await _rpc('cancel_invite', {'p_id': id});
  }

  // -- groups of people ------------------------------------------------------

  Future<List<PercolateSet>> peopleGroups() async => [
    for (final r in await _rows(
      'access_groups?select=id,name,access_group_members(member_id)'
      '&owner_id=eq.$_me&order=name',
    ))
      (
        id: r['id'] as String,
        name: r['name'] as String,
        members: {
          for (final m in r['access_group_members'] as List? ?? const [])
            (m as Map)['member_id'] as String,
        },
      ),
  ];

  Future<void> addPeopleGroup(String name) =>
      _write('POST', 'access_groups', {'owner_id': _me, 'name': name});

  Future<void> removePeopleGroup(String id) =>
      _write('DELETE', 'access_groups?id=eq.$id');

  Future<void> setGroupMember(String group, String person, bool on) => on
      ? _write('POST', 'access_group_members', {
          'group_id': group,
          'member_id': person,
        })
      : _write(
          'DELETE',
          'access_group_members?group_id=eq.$group&member_id=eq.$person',
        );

  // -- collections -----------------------------------------------------------

  Future<List<PercolateCollection>> collections() async => [
    for (final r in await _rows(
      'libraries?select=id,name,library_books(book_id),'
      'library_access(person_id,group_id)'
      '&owner_id=eq.$_me&all_books=is.false&order=name',
    ))
      (
        id: r['id'] as String,
        name: r['name'] as String,
        books: _ids(r['library_books'], 'book_id'),
        people: _ids(r['library_access'], 'person_id'),
        groups: _ids(r['library_access'], 'group_id'),
      ),
  ];

  static Set<String> _ids(Object? rows, String column) => {
    for (final r in rows as List? ?? const [])
      if ((r as Map)[column] case final String id) id,
  };

  Future<void> addCollection(String name) =>
      _write('POST', 'libraries', {'owner_id': _me, 'name': name});

  Future<void> removeCollection(String id) =>
      _write('DELETE', 'libraries?id=eq.$id');

  Future<void> setCollectionBook(String library, String book, bool on) => on
      ? _write('POST', 'library_books', {
          'library_id': library,
          'book_id': book,
        })
      : _write(
          'DELETE',
          'library_books?library_id=eq.$library&book_id=eq.$book',
        );

  /// Shares a collection with one person or one group.
  Future<void> setCollectionAccess(
    String library, {
    String? person,
    String? group,
    required bool on,
  }) {
    assert((person == null) != (group == null));
    final column = person != null ? 'person_id' : 'group_id';
    return on
        ? _write('POST', 'library_access', {
            'library_id': library,
            column: person ?? group,
          })
        : _write(
            'DELETE',
            'library_access?library_id=eq.$library'
                '&$column=eq.${person ?? group}',
          );
  }

  // -- one book --------------------------------------------------------------

  /// My books, as (id, title).
  Future<List<(String, String)>> myBooks() async => [
    for (final r in await _rows(
      'books?select=id,title&owner_id=eq.$_me&deleted_at=is.null&order=title',
    ))
      (r['id'] as String, r['title'] as String),
  ];

  /// Allow or block, by person or group id. Absent means no rule.
  Future<Map<String, bool>> bookRules(String book) async => {
    for (final r in await _rows(
      'book_rules?select=person_id,group_id,allow&book_id=eq.$book',
    ))
      (r['person_id'] ?? r['group_id']) as String: r['allow'] as bool,
  };

  Future<void> setBookRule(
    String book, {
    String? person,
    String? group,
    required bool? allow,
  }) async {
    final column = person != null ? 'person_id' : 'group_id';
    await _write(
      'DELETE',
      'book_rules?book_id=eq.$book&$column=eq.${person ?? group}',
    );
    if (allow != null) {
      await _write('POST', 'book_rules', {
        'book_id': book,
        column: person ?? group,
        'allow': allow,
      });
    }
  }
}
