import 'package:dio/dio.dart';

/// What a Percolate server says about itself before anyone signs in.
class PercolateServer {
  const PercolateServer({
    required this.url,
    required this.name,
    required this.supabaseUrl,
    required this.anonKey,
    required this.authUrl,
  });

  final String url;
  final String name;
  final String supabaseUrl;
  final String anonKey;
  final String authUrl;

  Map<String, dynamic> toJson() => {
    'url': url,
    'name': name,
    'supabase_url': supabaseUrl,
    'supabase_anon_key': anonKey,
    'auth_url': authUrl,
  };

  factory PercolateServer.fromJson(Map<String, dynamic> j) {
    final supabase = j['supabase_url'] as String;
    return PercolateServer(
      url: j['url'] as String,
      name: j['name'] as String,
      supabaseUrl: supabase,
      anonKey: j['supabase_anon_key'] as String,
      authUrl: (j['auth_url'] as String?) ?? '$supabase/auth/v1',
    );
  }
}

class PercolateSession {
  const PercolateSession({
    required this.userId,
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
  });

  final String userId;
  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'expires_at': expiresAt.toIso8601String(),
  };

  factory PercolateSession.fromJson(Map<String, dynamic> j) => PercolateSession(
    userId: j['user_id'] as String,
    accessToken: j['access_token'] as String,
    refreshToken: j['refresh_token'] as String,
    expiresAt: DateTime.parse(j['expires_at'] as String),
  );

  /// Reads the sign-in service's answer.
  factory PercolateSession.fromAuth(Map<String, dynamic> j) => PercolateSession(
    userId: (j['user'] as Map)['id'] as String,
    accessToken: j['access_token'] as String,
    refreshToken: j['refresh_token'] as String,
    expiresAt: DateTime.now().add(Duration(seconds: j['expires_in'] as int)),
  );
}

class PercolateBook {
  const PercolateBook({
    required this.id,
    required this.title,
    required this.authors,
  });

  final String id;
  final String title;
  final String authors;

  factory PercolateBook.fromJson(Map<String, dynamic> j) => PercolateBook(
    id: j['id'] as String,
    title: j['title'] as String,
    authors: [
      for (final p in (j['book_people'] as List? ?? const []))
        if (p['role'] == 'author') (p['people'] as Map)['name'] as String,
    ].join(', '),
  );
}

class PercolateFile {
  const PercolateFile({
    required this.id,
    required this.kind,
    required this.duration,
  });

  final String id;
  final String kind;
  final Duration duration;
}

/// A place in a book made of several files.
class TrackPosition {
  const TrackPosition(this.index, this.offset);
  final int index;
  final Duration offset;
}

/// Splits a position in the whole book into a file and a place within it.
/// Unknown lengths stop the search, so the place is never guessed past them.
TrackPosition trackAt(List<Duration> lengths, Duration position) {
  var left = position;
  for (var i = 0; i < lengths.length; i++) {
    if (i == lengths.length - 1 ||
        lengths[i] == Duration.zero ||
        left < lengths[i]) {
      return TrackPosition(i, left);
    }
    left -= lengths[i];
  }
  return const TrackPosition(0, Duration.zero);
}

/// The position in the whole book, from a file and a place within it.
Duration bookPosition(List<Duration> lengths, int index, Duration offset) =>
    lengths.take(index).fold(offset, (sum, d) => sum + d);

class PercolateException implements Exception {
  PercolateException(this.message, [this.status]);
  final String message;
  final int? status;
  @override
  String toString() => message;
}

/// Talks to Supabase for sign-in and data, and to the Percolate server for
/// files, as the server's API describes.
class PercolateApi {
  PercolateApi({Dio? dio, this.onSession}) : _dio = dio ?? Dio();

  final Dio _dio;

  /// Called whenever the session changes, so it can be saved.
  final void Function(PercolateSession?)? onSession;

  PercolateServer? server;
  PercolateSession? session;

  Future<dynamic> _send(
    String method,
    String url, {
    Object? data,
    bool auth = true,
  }) async {
    if (auth) await _freshen();
    try {
      final res = await _dio.request<dynamic>(
        url,
        data: data,
        options: Options(
          method: method,
          headers: {
            if (server != null) 'apikey': server!.anonKey,
            if (auth && session != null)
              'Authorization': 'Bearer ${session!.accessToken}',
          },
        ),
      );
      return res.data;
    } on DioException catch (e) {
      final body = e.response?.data;
      final message = body is Map
          ? (body['error'] ?? body['msg'] ?? body['message'])?.toString()
          : null;
      throw PercolateException(
        message ?? "Couldn't reach the server.",
        e.response?.statusCode,
      );
    }
  }

  void _setSession(PercolateSession? s) {
    session = s;
    onSession?.call(s);
  }

  Future<void> _freshen() async {
    final s = session;
    if (s == null ||
        s.expiresAt.difference(DateTime.now()) > const Duration(minutes: 1)) {
      return;
    }
    try {
      final body = await _send(
        'POST',
        '${server!.authUrl}/token?grant_type=refresh_token',
        data: {'refresh_token': s.refreshToken},
        auth: false,
      );
      _setSession(PercolateSession.fromAuth(body as Map<String, dynamic>));
    } on PercolateException catch (e) {
      // only a rejected token signs out; a dropped connection doesn't
      if (e.status == 400 || e.status == 401) _setSession(null);
      rethrow;
    }
  }

  /// Reads a server's public settings. Adds https:// when no scheme is given.
  Future<PercolateServer> discover(String address) async {
    var url = address.trim().replaceAll(RegExp(r'/+$'), '');
    if (!url.contains('://')) url = 'https://$url';
    final body = await _send('GET', '$url/api/v1/server', auth: false);
    if (body is! Map<String, dynamic> || body['supabase_url'] == null) {
      throw PercolateException("That address isn't a Percolate server.");
    }
    return server = PercolateServer.fromJson({...body, 'url': url});
  }

  /// Emails a sign-in code. [invited] also allows making a new account.
  Future<void> requestCode(String email, {required bool invited}) => _send(
    'POST',
    '${server!.authUrl}/otp',
    data: {'email': email, 'create_user': invited},
    auth: false,
  );

  Future<void> verifyCode(String email, String code) async {
    final body = await _send(
      'POST',
      '${server!.authUrl}/verify',
      data: {'type': 'email', 'email': email, 'token': code},
      auth: false,
    );
    _setSession(PercolateSession.fromAuth(body as Map<String, dynamic>));
  }

  Future<void> redeemInvite(String invite, String username, String name) =>
      _send(
        'POST',
        '${server!.url}/api/v1/invites/redeem',
        data: {'code': invite, 'username': username, 'display_name': name},
      );

  Future<List<PercolateBook>> books() async {
    final body = await _send(
      'GET',
      '${server!.supabaseUrl}/rest/v1/books'
          '?select=id,title,duration_ms,book_people(role,people(name))'
          '&deleted_at=is.null&order=title',
    );
    return [
      for (final b in body as List)
        PercolateBook.fromJson(b as Map<String, dynamic>),
    ];
  }

  Future<List<PercolateFile>> files(String bookId) async {
    final body = await _send(
      'GET',
      '${server!.url}/api/v1/books/$bookId/files',
    );
    return [
      for (final f in (body as Map)['files'] as List)
        PercolateFile(
          id: f['id'] as String,
          kind: f['kind'] as String,
          duration: Duration(milliseconds: (f['duration_ms'] as int?) ?? 0),
        ),
    ];
  }

  /// A short-lived address the player can stream from.
  Future<String> streamUrl(String fileId) async {
    final body = await _send(
      'POST',
      '${server!.url}/api/v1/files/$fileId/link',
    );
    return '${server!.url}${(body as Map)['url']}';
  }

  Future<Duration> savedPosition(String bookId) async {
    final body = await _send(
      'GET',
      '${server!.supabaseUrl}/rest/v1/progress?select=position_ms'
          '&medium=eq.audio&book_id=eq.$bookId&user_id=eq.${session!.userId}',
    );
    final rows = body as List;
    return Duration(
      milliseconds: rows.isEmpty ? 0 : (rows.first['position_ms'] as int?) ?? 0,
    );
  }

  /// The newest device time wins on the server.
  Future<void> saveProgress(String bookId, Duration position, Duration total) =>
      _send(
        'POST',
        '${server!.supabaseUrl}/rest/v1/rpc/save_progress',
        data: {
          'p_book': bookId,
          'p_medium': 'audio',
          'p_percent': total == Duration.zero
              ? 0
              : (position.inMilliseconds * 100 / total.inMilliseconds).clamp(
                  0,
                  100,
                ),
          'p_recorded_at': DateTime.now().toUtc().toIso8601String(),
          'p_position_ms': position.inMilliseconds,
        },
      );

  /// The names of the child accounts this person looks after.
  Future<List<String>> childNames() async {
    final rest = '${server!.supabaseUrl}/rest/v1';
    final limits = await _send(
      'GET',
      '$rest/account_limits?select=user_id&guardian_id=eq.${session!.userId}',
    );
    final ids = [for (final l in limits as List) l['user_id'] as String];
    if (ids.isEmpty) return const [];
    final profiles = await _send(
      'GET',
      '$rest/profiles?select=display_name&order=display_name'
          '&id=in.(${ids.join(',')})',
    );
    final names = [
      for (final p in profiles as List) p['display_name'] as String,
    ];
    // never ask someone to agree to less than will be removed
    if (names.length != ids.length) {
      throw PercolateException("Couldn't read every child account.");
    }
    return names;
  }

  /// Removes this account and the child accounts it looks after, for good.
  Future<void> deleteAccount() async {
    await _send(
      'DELETE',
      '${server!.url}/api/v1/account',
      data: {'confirm': 'DELETE'},
    );
    signOut();
  }

  void signOut() => _setSession(null);
}
