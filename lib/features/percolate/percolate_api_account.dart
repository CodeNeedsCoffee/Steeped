part of 'percolate_api.dart';

/// Privacy settings, the account's own data, the second factor and recovery.
extension PercolateAccountApi on PercolateApi {
  Future<({bool discoverable, bool requests})> privacy() async {
    final rows = await _rows(
      'privacy_settings?select=discoverable,accepts_friend_requests'
      '&user_id=eq.$_me',
    );
    final r = rows.firstOrNull;
    return (
      discoverable: r?['discoverable'] == true,
      requests: r?['accepts_friend_requests'] != false,
    );
  }

  Future<void> setFriendRequests(bool on) => _upsert(
    'privacy_settings?on_conflict=user_id',
    {'user_id': _me, 'accepts_friend_requests': on},
  );

  /// Creates or changes a row in one go.
  Future<void> _upsert(String query, Map<String, Object?> row) => _write(
    'POST',
    query,
    row,
    const {'Prefer': 'resolution=merge-duplicates'},
  );

  /// Everything kept about me, as text to save.
  Future<String> exportData() async =>
      const JsonEncoder.withIndent('  ').convert(await _rpc('export_my_data'));

  Future<void> eraseHistory() async {
    for (final table in [
      'progress',
      'progress_history',
      'listening_sessions',
      'manual_progress',
    ]) {
      await _write('DELETE', '$table?user_id=eq.$_me');
    }
  }

  /// How many of my books there are, and how many are offered to the admin.
  Future<(int, int)> offeredBooks() async {
    final rows = await _rows(
      'books?select=offered_to_admin&owner_id=eq.$_me&deleted_at=is.null',
    );
    return (
      rows.length,
      rows.where((r) => r['offered_to_admin'] == true).length,
    );
  }

  Future<void> offerBooks(bool on) =>
      _write('PATCH', 'books?owner_id=eq.$_me', {'offered_to_admin': on});

  /// The top of someone's page. Null when I may not see them, or when the
  /// server is too old to have profiles.
  Future<PercolateProfileCard?> profileCard(
    String person, {
    String? range,
  }) async {
    try {
      final j = await _rpc('profile_card', {
        'p_user': person,
        'p_utc_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
        'p_range': ?range,
      });
      return j is Map<String, dynamic>
          ? PercolateProfileCard.fromJson(j)
          : null;
    } on PercolateException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  Future<void> saveProfile({
    required String name,
    required String bio,
    required String? emoji,
    required int? color,
    required Set<String> hidden,
    String? username,
  }) async {
    try {
      await _write('PATCH', 'profiles?id=eq.$_me', {
        'display_name': name,
        'bio': bio.isEmpty ? null : bio,
        'avatar_emoji': emoji,
        'avatar_color': color,
        'profile_hidden': hidden.toList(),
        'username': ?username,
      });
    } on PercolateException catch (e) {
      if (username == null || e.status != 409) rethrow;
      throw PercolateException(percolateWords().percolateUsernameTaken, 409);
    }
  }

  /// Who sees my stats, and who new reviews, shelves and wishes start out
  /// shown to. The starting choices when nothing is saved or reachable.
  Future<void> saveStatPicks(List<String> picks, String range) => _write(
    'PATCH',
    'profiles?id=eq.$_me',
    {'stat_picks': picks, 'stat_range': range},
  );

  /// How long an ebook turned out to be. The first answer is kept.
  Future<void> setPageEstimate(String book, int pages) =>
      _rpc('set_page_estimate', {'p_book': book, 'p_pages': pages});

  Future<PercolateSharingChoices> sharingChoices() async {
    Map<String, dynamic>? r;
    try {
      r = (await _rows(
        'privacy_settings?select=share_stats,review_scope,shelf_scope,wish_scope'
        '&user_id=eq.$_me',
      )).firstOrNull;
    } on PercolateException {
      r = null;
    }
    return (
      stats: (r?['share_stats'] as String?) ?? 'private',
      reviews: (r?['review_scope'] as String?) ?? 'public',
      shelves: (r?['shelf_scope'] as String?) ?? 'private',
      wishes: (r?['wish_scope'] as String?) ?? 'private',
    );
  }

  Future<void> setSharingChoice(String column, String scope) => _upsert(
    'privacy_settings?on_conflict=user_id',
    {'user_id': _me, column: scope},
  );

  /// Moves everything I already have in [table] to [scope].
  Future<void> shareAll(String table, String scope) => _write(
    'PATCH',
    '$table?user_id=eq.$_me',
    {'scope': scope, if (table == 'wishlist_items') 'group_id': null},
  );

  Future<String> displayName() async {
    final rows = await _rows('profiles?select=display_name&id=eq.$_me');
    return rows.firstOrNull?['display_name'] as String? ?? '';
  }

  Future<void> setDisplayName(String name) =>
      _write('PATCH', 'profiles?id=eq.$_me', {'display_name': name});

  // -- the second factor -----------------------------------------------------

  /// The ids of the confirmed second factors.
  Future<List<String>> secondFactors() async {
    final user = await _send('GET', '${server!.authUrl}/user');
    return [
      for (final f in (user as Map)['factors'] as List? ?? const [])
        if (f['status'] == 'verified' && f['factor_type'] == 'totp')
          f['id'] as String,
    ];
  }

  /// Starts adding an authenticator: its id and the key to type into the app.
  /// Unfinished earlier attempts are cleared first.
  Future<({String id, String secret, String uri})> enrollFactor() async {
    final user = await _send('GET', '${server!.authUrl}/user');
    for (final f in (user as Map)['factors'] as List? ?? const []) {
      if (f['status'] != 'verified') await removeFactor(f['id'] as String);
    }
    final body =
        await _send(
              'POST',
              '${server!.authUrl}/factors',
              data: {
                'factor_type': 'totp',
                'friendly_name':
                    'Steeped ${DateTime.now().millisecondsSinceEpoch}',
              },
            )
            as Map;
    final totp = body['totp'] as Map;
    return (
      id: body['id'] as String,
      secret: totp['secret'] as String,
      uri: (totp['uri'] as String?) ?? '',
    );
  }

  Future<void> removeFactor(String id) async {
    await _send('DELETE', '${server!.authUrl}/factors/$id');
  }

  /// New one-time codes, replacing any earlier ones. Shown once.
  Future<List<String>> createRecoveryCodes() async => [
    for (final c in await _rpc('create_recovery_codes') as List) c as String,
  ];

  /// Spends a recovery code to remove a lost second factor.
  Future<void> useRecoveryCode(String code) async {
    await _send(
      'POST',
      '${server!.url}/api/v1/recover',
      data: {'code': code.replaceAll(RegExp(r'[\s-]'), '').toLowerCase()},
    );
  }
}
