part of 'percolate_api.dart';

/// A child I look after, and their limits.
typedef PercolateChild = ({
  String id,
  String name,
  int? maxAge,
  int maxSpice,
  bool hideUnrated,
  Set<String> blocked,
  bool socialOpen,
  Set<String> contacts,
  Set<String> circles,
  Set<String> allowedBooks,
});

/// Guardians' limits, approvals and device codes.
extension PercolateGuardianApi on PercolateApi {
  Future<List<PercolateChild>> children() async {
    final rows = await _rows(
      'account_limits?select=user_id,max_age,max_spice,hide_unrated,'
      'blocked_tags,social_open,approved_contacts(contact_id),'
      'approved_groups(group_id),limit_exceptions(book_id)'
      '&guardian_id=eq.$_me',
    );
    final names = await _names(rows.map((r) => r['user_id'] as String));
    Set<String> ids(Object? list, String column) => {
      for (final x in list as List? ?? const []) (x as Map)[column] as String,
    };
    return [
      for (final r in rows)
        (
          id: r['user_id'] as String,
          name: names[r['user_id']] ?? '',
          maxAge: r['max_age'] as int?,
          maxSpice: (r['max_spice'] as int?) ?? 0,
          hideUnrated: r['hide_unrated'] != false,
          blocked: {...?(r['blocked_tags'] as List?)?.cast<String>()},
          socialOpen: r['social_open'] == true,
          contacts: ids(r['approved_contacts'], 'contact_id'),
          circles: ids(r['approved_groups'], 'group_id'),
          allowedBooks: ids(r['limit_exceptions'], 'book_id'),
        ),
    ];
  }

  Future<void> setLimits(String child, Map<String, Object?> columns) =>
      _write('PATCH', 'account_limits?user_id=eq.$child', columns);

  Future<void> _approve(
    String table,
    String column,
    String child,
    String id,
    bool on,
  ) => on
      ? _write('POST', table, {'user_id': child, column: id})
      : _write('DELETE', '$table?user_id=eq.$child&$column=eq.$id');

  Future<void> approveContact(String child, String person, bool on) =>
      _approve('approved_contacts', 'contact_id', child, person, on);

  Future<void> approveCircle(String child, String circle, bool on) =>
      _approve('approved_groups', 'group_id', child, circle, on);

  Future<void> approveBook(String child, String book, bool on) =>
      _approve('limit_exceptions', 'book_id', child, book, on);

  /// A code for the child's device, good once for ten minutes.
  Future<String> createPairing(String child) async =>
      await _rpc('create_pairing', {'p_child': child}) as String;

  /// Signs this device in as a child, with their guardian's code.
  Future<void> pair(String code) async {
    final got =
        await _send(
              'POST',
              '${server!.url}/api/v1/pair',
              data: {'code': code.trim()},
              auth: false,
            )
            as Map;
    final body = await _send(
      'POST',
      '${server!.authUrl}/verify',
      data: {'type': got['type'], 'token_hash': got['token_hash']},
      auth: false,
    );
    _setSession(PercolateSession.fromAuth(body as Map<String, dynamic>));
  }
}
