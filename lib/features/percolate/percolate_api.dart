import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;

import 'percolate_models.dart';
import 'percolate_offline.dart';
import 'percolate_words.dart';

export 'percolate_models.dart';

part 'percolate_api_account.dart';
part 'percolate_api_book.dart';
part 'percolate_api_browse.dart';
part 'percolate_api_circles.dart';
part 'percolate_api_features.dart';
part 'percolate_api_follow.dart';
part 'percolate_api_guardian.dart';
part 'percolate_api_services.dart';
part 'percolate_api_upload.dart';
part 'percolate_api_home.dart';
part 'percolate_api_lists.dart';
part 'percolate_api_paper.dart';
part 'percolate_api_sharing.dart';

class PercolateException implements Exception {
  PercolateException(this.message, [this.status]);
  final String message;
  final int? status;
  @override
  String toString() => message;
}

/// The oldest server this app can work with.
const percolateApiNeeded = 1;

/// Talks to Supabase for sign-in and data, and to the Percolate server for
/// files, as the server's API describes.
class PercolateApi {
  PercolateApi({Dio? dio, this.onSession})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              // between two pieces of an answer, so a long download is fine
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

  final Dio _dio;

  /// Called whenever the session changes, so it can be saved.
  final void Function(PercolateSession?)? onSession;

  PercolateServer? server;
  PercolateSession? session;

  /// Whether the server keeps to-be-read lists; null until it has been asked.
  bool? hasToBeRead;

  /// Whether members can keep paper books here; null until it has been asked.
  bool? hasPaper;

  /// Whether wishes keep the book they are for; null until lists are read.
  bool? hasWishDetails;

  /// Whether shelves can have icons here; null until lists are first read.
  bool? hasShelfIcons;

  Future<dynamic> _send(
    String method,
    String url, {
    Object? data,
    bool auth = true,
    Map<String, String> headers = const {},
  }) async {
    // what was asked, leaving out the moment it was asked
    final asked =
        '$method ${url.replaceAll(_moment, '')} ${data is Map ? jsonEncode(data) : ''}';
    if (Zone.current[#percolateReplay] case final Map<String, Object?> kept) {
      if (!kept.containsKey(asked)) throw PercolateException('not kept');
      return kept[asked];
    }
    final store = offlineStore;
    final reads = _reads(method, url);
    // a username can be refused, so it isn't held back to be sent later
    final waits =
        !reads &&
        _mayWait(method, url) &&
        !(data is Map && data.containsKey('username'));
    if (store != null) {
      await store.ready;
      if (session case final s?) store.belongsTo(s.userId);
      // known to be out of reach: no waiting to find that out again
      if (away.value) {
        if (reads && store.has(asked)) return store.answer(asked);
        if (waits) {
          store.wait((method: method, url: url, data: data, headers: headers));
          return null;
        }
      }
      // what was changed out of reach goes first, so an answer includes it
      if ((reads || waits) && store.waiting.isNotEmpty) await sendWaiting();
    }
    try {
      // behind changes still waiting, a new one waits its turn
      if (waits && store != null && store.waiting.isNotEmpty) {
        throw PercolateException(percolateWords().percolateNotReached);
      }
      final answer = await _ask(method, url, data, auth, headers);
      if (Zone.current[#percolateRecord] case final Map<String, Object?> into) {
        into[asked] = answer;
      }
      if (reads) store?.keep(asked, answer);
      away.value = false;
      return answer;
    } on PercolateException catch (e) {
      // only being out of reach is covered for; a no from the server stands
      if (store == null || !_outOfReach(e)) rethrow;
      away.value = true;
      if (reads && store.has(asked)) return store.answer(asked);
      if (waits) {
        store.wait((method: method, url: url, data: data, headers: headers));
        return null;
      }
      rethrow;
    }
  }

  Future<dynamic> _ask(
    String method,
    String url,
    Object? data,
    bool auth,
    Map<String, String> headers,
  ) async {
    if (auth) await _freshen();
    try {
      final res = await _dio.request<dynamic>(
        url,
        data: data,
        options: Options(
          method: method,
          headers: {
            ...headers,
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
        message ?? percolateWords().percolateNotReached,
        e.response?.statusCode,
      );
    }
  }

  static bool _outOfReach(PercolateException e) =>
      e.status == null || e.status! >= 500;

  /// Calls that only ask, though they are sent as if they changed something.
  static const _asking = {
    'my_books',
    'my_paper_books',
    'shelf_paper',
    'finished_paper',
    'my_stats',
    'my_storage',
    'book_age',
    'friends_listening',
    'circle_new_posts',
    'my_circle_asks',
    'places',
    'most_wanted',
  };

  /// Personal changes that lose nothing by arriving later, and need no answer.
  /// Listening places are not among them: the outbox has those.
  static const _laterTables = {
    'preferences',
    'privacy_settings',
    'profiles',
    'follows',
    'wishlist_items',
    'reviews',
    'playlists',
    'playlist_items',
    'reading_goals',
    'notifications',
    'progress',
  };
  static const _laterCalls = {
    'to_be_read',
    'reorder_playlist',
    'set_finished',
    'start_over',
    'add_paper_book',
    'log_paper',
  };

  bool _reads(String method, String url) => method == 'GET'
      ? !url.contains('/token')
      : url.contains('/rest/v1/rpc/') &&
            _asking.contains(Uri.parse(url).pathSegments.last);

  bool _mayWait(String method, String url) {
    if (method == 'GET' || !url.contains('/rest/v1/')) return false;
    final path = Uri.parse(url).path.split('/rest/v1/').last;
    if (path.startsWith('rpc/')) return _laterCalls.contains(path.substring(4));
    // a new playlist's id is needed at once
    if (path == 'playlists' && method == 'POST') return false;
    return _laterTables.contains(path);
  }

  /// Tries the server again, and sends what waited. True once it answers.
  Future<bool> reach() async {
    if (server == null || session == null) return false;
    try {
      await _ask('GET', '$_rest/books?select=id&limit=1', null, true, {});
    } on PercolateException catch (e) {
      if (_outOfReach(e)) return false;
    }
    away.value = false;
    await sendWaiting();
    return true;
  }

  Future<void>? _sending;

  /// Sends the changes made out of reach, in order. One the server refuses is
  /// dropped; the first that can't reach it stops the rest.
  Future<void> sendWaiting() =>
      _sending ??= _sendWaiting().whenComplete(() => _sending = null);

  Future<void> _sendWaiting() async {
    final store = offlineStore;
    if (store == null || session == null) return;
    await store.ready;
    store.belongsTo(session!.userId);
    while (store.waiting.isNotEmpty) {
      final w = store.waiting.first;
      try {
        await _ask(w.method, w.url, w.data, true, w.headers);
      } on PercolateException catch (e) {
        if (_outOfReach(e) || e.status == 401 || e.status == 429) return;
      }
      store.sent(w);
    }
  }

  void _setSession(PercolateSession? s) {
    session = s;
    onSession?.call(s);
  }

  Future<void>? _refresh;

  /// Requests made together wait for one renewal instead of each asking.
  Future<void> _freshen() =>
      _refresh ??= _renew().whenComplete(() => _refresh = null);

  Future<void> _renew() async {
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
      throw PercolateException(percolateWords().percolateNotAServer);
    }
    if (((body['api_version'] as num?) ?? 1) < percolateApiNeeded) {
      throw PercolateException(percolateWords().percolateServerOld);
    }
    return server = PercolateServer.fromJson({...body, 'url': url});
  }

  /// Emails a sign-in code. An [invite] also allows making a new account, and
  /// goes along for servers that check it first.
  Future<void> requestCode(String email, {String invite = ''}) => _send(
    'POST',
    '${server!.authUrl}/otp',
    data: {
      'email': email,
      'create_user': invite.isNotEmpty,
      if (invite.isNotEmpty) 'data': {'invite': invite},
    },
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

  /// Which of Apple and Google this server has set up.
  Future<Set<String>> signInProviders() async {
    final body = await _send('GET', '${server!.authUrl}/settings', auth: false);
    final external = body is Map ? body['external'] as Map? : null;
    return {
      for (final p in const ['apple', 'google'])
        if (external?[p] == true) p,
    };
  }

  /// Trades what Apple or Google sign-in came back with for a session.
  Future<void> exchangeCode(String code, String verifier) async {
    final body = await _send(
      'POST',
      '${server!.authUrl}/token?grant_type=pkce',
      data: {'auth_code': code, 'code_verifier': verifier},
      auth: false,
    );
    _setSession(PercolateSession.fromAuth(body as Map<String, dynamic>));
  }

  /// Trades the token from the phone's own Google sign-in for a session.
  Future<void> signInWithIdToken(String provider, String idToken) async {
    final body = await _send(
      'POST',
      '${server!.authUrl}/token?grant_type=id_token',
      data: {'provider': provider, 'id_token': idToken},
      auth: false,
    );
    _setSession(PercolateSession.fromAuth(body as Map<String, dynamic>));
  }

  /// Whether the signed-in account was ever invited here.
  Future<bool> isMember() async =>
      (await _rows('profiles?select=id&id=eq.$_me')).isNotEmpty;

  /// Drops a sign-in that led nowhere.
  void forget() => _setSession(null);

  Future<void> redeemInvite(String invite, String username, String name) =>
      _send(
        'POST',
        '${server!.url}/api/v1/invites/redeem',
        data: {'code': invite, 'username': username, 'display_name': name},
      );

  /// What the app reads and keeps changes in while the server is out of reach.
  PercolateOffline? offlineStore;

  /// Whether the last request couldn't reach the server.
  final away = ValueNotifier(false);

  static final _moment = RegExp(r'\d{4}-\d\d-\d\dT[\d:.]+Z?');

  /// Runs [read], noting what the server answered into [into].
  Future<T> remembering<T>(
    Map<String, Object?> into,
    Future<T> Function() read,
  ) => runZoned(read, zoneValues: {#percolateRecord: into});

  /// Runs [read] on answers noted before, without asking the server. Fails if
  /// it asks for something that wasn't noted.
  Future<T> replaying<T>(
    Map<String, Object?> kept,
    Future<T> Function() read,
  ) => runZoned(read, zoneValues: {#percolateReplay: kept});

  /// Books asked for at a time.
  static const _page = 500;

  /// The whole library. The server sends it in one answer; one from before it
  /// could is read a part at a time, and [soFar] gets what is there after each.
  /// [rows] gets the answer as it came, to be kept for next time.
  Future<List<PercolateBook>> books({
    void Function(List<PercolateBook>)? soFar,
    void Function(List<Object?>)? rows,
  }) async {
    try {
      // both at once; the library does without the second
      final paper = _myPaper();
      final list = [...await _rpc('my_books') as List, ...await paper];
      rows?.call(list);
      return [
        for (final b in list) PercolateBook.fromJson(b as Map<String, dynamic>),
      ]..sort(PercolateBook.inOrder);
    } on PercolateException catch (e) {
      if (e.status != 404) rethrow;
    }
    final raw = <Object?>[];
    final all = <String, PercolateBook>{};
    List<PercolateBook> sorted() =>
        [...all.values]..sort(PercolateBook.inOrder);
    for (var from = 0; ; from += _page) {
      final part = await _rows(
        'books?select=id,work_id,owner_id,title,duration_ms,audience,spice,'
        'page_count,page_estimate,'
        'book_people(role,people(name)),'
        'book_series(sequence,series(name)),created_at,media_files(kind,mime_type),'
        'book_tags(tag)'
        '&deleted_at=is.null&order=title,id&limit=$_page&offset=$from',
      );
      for (final b in part) {
        all[b['id'] as String] = PercolateBook.fromJson(b);
      }
      raw.addAll(part);
      if (part.length < _page) {
        rows?.call(raw);
        return sorted();
      }
      soFar?.call(sorted());
    }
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
          mime: (f['mime_type'] as String?) ?? '',
          size: (f['size_bytes'] as int?) ?? 0,
          lent: body['access'] == 'loan',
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

  /// The bytes from [start] up to [end] of a streaming address.
  Future<Uint8List> streamPiece(String url, int start, int end) async {
    try {
      final res = await _dio.get<List<int>>(
        url,
        options: Options(
          responseType: ResponseType.bytes,
          headers: {'Range': 'bytes=$start-${end - 1}'},
        ),
      );
      final data = Uint8List.fromList(res.data!);
      // a server that ignored the range sends everything
      return res.statusCode == 200 && start + data.length > end
          ? data.sublist(start, end)
          : data;
    } on DioException catch (e) {
      throw PercolateException(
        percolateWords().percolateNotReached,
        e.response?.statusCode,
      );
    }
  }

  /// The saved listening place and when it was reached, or null.
  Future<(Duration, DateTime)?> savedPlace(String bookId) async {
    final rows = await _rows(
      'progress?select=position_ms,recorded_at'
      '&medium=eq.audio&book_id=eq.$bookId&user_id=eq.$_me',
    );
    if (rows.isEmpty) return null;
    return (
      Duration(milliseconds: (rows.first['position_ms'] as int?) ?? 0),
      DateTime.parse(rows.first['recorded_at'] as String),
    );
  }

  /// [at] is when the place was reached; the newest wins on the server.
  Future<void> saveProgress(
    String bookId,
    Duration position,
    Duration total, {
    DateTime? at,
  }) => _send(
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
      'p_recorded_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
      'p_position_ms': position.inMilliseconds,
    },
  );

  // -- two-factor ------------------------------------------------------------

  /// The second factor this session still has to pass, or null.
  Future<String?> pendingFactor() async {
    if (assuranceLevel(session!.accessToken) == 'aal2') return null;
    final user = await _send('GET', '${server!.authUrl}/user');
    for (final f in (user as Map)['factors'] as List? ?? const []) {
      if (f['status'] == 'verified' && f['factor_type'] == 'totp') {
        return f['id'] as String;
      }
    }
    return null;
  }

  Future<void> passFactor(String factor, String code) async {
    final challenge = await _send(
      'POST',
      '${server!.authUrl}/factors/$factor/challenge',
    );
    final body = await _send(
      'POST',
      '${server!.authUrl}/factors/$factor/verify',
      data: {'challenge_id': (challenge as Map)['id'], 'code': code},
    );
    _setSession(PercolateSession.fromAuth(body as Map<String, dynamic>));
  }

  // -- covers and ebooks -----------------------------------------------------

  /// A cover at the size the app shows it; a server without thumbnails sends
  /// the whole picture.
  String coverUrl(String bookId) =>
      '${server!.url}/api/v1/books/$bookId/cover?size=small';

  Map<String, String> get authHeaders => {
    if (session != null) 'Authorization': 'Bearer ${session!.accessToken}',
  };

  /// Fetches a file, carrying on from what is already at [path].
  Future<void> download(
    String url,
    String path, {
    void Function(double)? onProgress,
    CancelToken? cancel,
  }) async {
    final part = File(path);
    var have = 0;
    if (await part.exists()) have = await part.length();
    try {
      await _dio.download(
        url,
        path,
        cancelToken: cancel,
        deleteOnError: false,
        fileAccessMode: have > 0 ? FileAccessMode.append : FileAccessMode.write,
        options: Options(
          headers: {if (have > 0) 'Range': 'bytes=$have-'},
          // the whole file again must not land behind the part
          validateStatus: (s) => have > 0 ? s == 206 : s == 200,
        ),
        onReceiveProgress: (got, total) {
          if (total > 0) onProgress?.call((have + got) / (have + total));
        },
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (have > 0 && status != null && status < 500 && status != 404) {
        // it can't be carried on with: start again
        await part.delete();
        return download(url, path, onProgress: onProgress, cancel: cancel);
      }
      throw PercolateException(
        percolateWords().percolateNotDownloaded,
        e.response?.statusCode,
      );
    }
  }

  Future<PercolatePlace?> ebookPlace(String bookId) async {
    final body = await _send(
      'GET',
      '$_rest/progress?select=locator,percent,recorded_at'
          '&medium=eq.ebook&book_id=eq.$bookId&user_id=eq.$_me',
    );
    final rows = body as List;
    if (rows.isEmpty) return null;
    final r = rows.first as Map;
    return PercolatePlace(
      (r['locator'] as String?) ?? '',
      (r['percent'] as num).toDouble(),
      DateTime.parse(r['recorded_at'] as String),
    );
  }

  Future<void> saveEbookPlace(
    String bookId,
    String locator,
    double percent, {
    DateTime? at,
  }) => _send(
    'POST',
    '$_rest/rpc/save_progress',
    data: {
      'p_book': bookId,
      'p_medium': 'ebook',
      'p_percent': percent.clamp(0, 100),
      'p_recorded_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
      'p_locator': locator,
    },
  );

  String get _rest => '${server!.supabaseUrl}/rest/v1';

  /// The signed-in person.
  String get me => _me;
  String get _me => session!.userId;

  Future<List<Map<String, dynamic>>> _rows(String query) async => [
    for (final r in await _send('GET', '$_rest/$query') as List)
      r as Map<String, dynamic>,
  ];

  Future<void> _write(
    String method,
    String query, [
    Object? data,
    Map<String, String> headers = const {},
  ]) => _send(method, '$_rest/$query', data: data, headers: headers);

  /// Chapter titles and where each starts, in order. Empty when unknown.
  Future<List<(String, Duration)>> chapters(String bookId) async => [
    for (final r in await _rows(
      'chapters?select=title,start_ms&book_id=eq.$bookId&order=ordinal',
    ))
      (r['title'] as String, Duration(milliseconds: r['start_ms'] as int)),
  ];

  // -- sharing ---------------------------------------------------------------

  /// The people who can see all my books, including ones added later.
  Future<Set<String>> sharingWith() async => {
    for (final r in await _rows(
      'library_access?select=person_id,libraries!inner(owner_id,all_books)'
      '&libraries.owner_id=eq.$_me&libraries.all_books=is.true',
    ))
      if (r['person_id'] case final String id) id,
  };

  Future<void> setSharing(String personId, {required bool on}) async {
    final query = 'libraries?select=id&owner_id=eq.$_me&all_books=is.true';
    var mine = await _rows(query);
    if (on && mine.isEmpty) {
      await _write('POST', 'libraries', {
        'owner_id': _me,
        'name': 'All my books',
        'all_books': true,
      });
      mine = await _rows(query);
    }
    if (mine.isEmpty) return;
    final library = mine.first['id'] as String;
    if (on) {
      await _write('POST', 'library_access', {
        'library_id': library,
        'person_id': personId,
      });
    } else {
      await _write(
        'DELETE',
        'library_access?library_id=eq.$library&person_id=eq.$personId',
      );
    }
  }

  // -- highlights and bookmarks ----------------------------------------------

  Future<List<Map<String, dynamic>>> notes(
    String table,
    String select,
    String bookId,
  ) => _rows('$table?select=$select&book_id=eq.$bookId&user_id=eq.$_me');

  Future<void> addNote(String table, String bookId, Map<String, Object?> row) =>
      _write('POST', table, {...row, 'user_id': _me, 'book_id': bookId});

  Future<void> changeNote(String table, String id, Map<String, Object?> row) =>
      _write('PATCH', '$table?id=eq.$id', row);

  Future<void> removeNote(String table, String id) =>
      _write('DELETE', '$table?id=eq.$id');

  // -- friends ---------------------------------------------------------------

  Future<Map<String, String>> _names(Iterable<String> ids) async {
    if (ids.isEmpty) return const {};
    final rows = await _rows(
      'profiles?select=id,display_name&id=in.(${ids.toSet().join(',')})',
    );
    return {
      for (final r in rows) r['id'] as String: r['display_name'] as String,
    };
  }

  Future<List<PercolateFriend>> friends() async {
    final rows = await _rows(
      'friendships?select=user_a,user_b,requested_by,accepted_at',
    );
    String other(Map r) =>
        (r['user_a'] == _me ? r['user_b'] : r['user_a']) as String;
    final names = await _names(rows.map(other));
    return [
      for (final r in rows)
        PercolateFriend(
          id: other(r),
          name: names[other(r)] ?? '',
          accepted: r['accepted_at'] != null,
          askedByMe: r['requested_by'] == _me,
        ),
    ];
  }

  /// Asks to be friends, or accepts their request.
  Future<void> requestFriend(String id) =>
      _write('POST', 'rpc/request_friend', {'p_other': id});

  /// Asks by exact username, which also reaches someone who can't be searched
  /// for. The server answers the same whether or not there is such a person.
  Future<void> requestFriendByName(String username) => _write(
    'POST',
    'rpc/request_friend_by_username',
    {'p_username': username},
  );

  Future<void> removeFriend(String id) => _write(
    'DELETE',
    'friendships?or=(and(user_a.eq.$_me,user_b.eq.$id),'
        'and(user_a.eq.$id,user_b.eq.$_me))',
  );

  Future<bool> discoverable() async {
    final rows = await _rows(
      'privacy_settings?select=discoverable&user_id=eq.$_me',
    );
    return rows.isNotEmpty && rows.first['discoverable'] == true;
  }

  Future<void> setDiscoverable(bool on) => _write(
    'POST',
    'privacy_settings?on_conflict=user_id',
    {'user_id': _me, 'discoverable': on},
    const {'Prefer': 'resolution=merge-duplicates'},
  );

  // -- listen together -------------------------------------------------------

  Future<dynamic> _rpc(String name, [Map<String, Object?> args = const {}]) =>
      _send('POST', '$_rest/rpc/$name', data: args);

  Future<String> startJam(String bookId, {required bool hostOnly}) async =>
      await _rpc('start_jam', {
            'p_book': bookId,
            'p_control': hostOnly ? 'host' : 'everyone',
          })
          as String;

  Future<void> inviteToJam(String jam, String friend) =>
      _rpc('invite_to_jam', {'p_jam': jam, 'p_friend': friend});

  Future<void> joinJam(String jam) => _rpc('join_jam', {'p_jam': jam});

  /// The host ends it for everyone; anyone else only leaves.
  Future<void> leaveJam(String jam, {required bool host}) => host
      ? _rpc('end_jam', {'p_jam': jam})
      : _write('DELETE', 'jam_participants?jam_id=eq.$jam&user_id=eq.$_me');

  /// Null once the session is gone.
  Future<PercolateJamState?> jam(String id) async {
    final rows = await _rows(
      'jam_sessions?select=host_id,book_id,control,playing,position_ms,rate,'
      'anchored_at,version,ended_at&id=eq.$id',
    );
    if (rows.isEmpty || rows.first['ended_at'] != null) return null;
    final r = rows.first;
    return PercolateJamState(
      bookId: r['book_id'] as String,
      hosting: r['host_id'] == _me,
      everyoneControls: r['control'] == 'everyone',
      playing: r['playing'] as bool,
      position: Duration(milliseconds: r['position_ms'] as int),
      rate: (r['rate'] as num).toDouble(),
      anchoredAt: DateTime.parse(r['anchored_at'] as String),
      version: r['version'] as int,
    );
  }

  /// Sessions I've been asked into and haven't joined: (session, book, host).
  Future<List<(String, String, String)>> jamInvites() async {
    final since = DateTime.now().toUtc().subtract(const Duration(hours: 12));
    final rows = await _rows(
      'jam_participants?select=jam_id,jam_sessions!inner(host_id,book_id)'
      '&user_id=eq.$_me&joined_at=is.null&jam_sessions.ended_at=is.null'
      '&jam_sessions.anchored_at=gt.${since.toIso8601String()}',
    );
    final names = await _names(
      rows.map((r) => (r['jam_sessions'] as Map)['host_id'] as String),
    );
    return [
      for (final r in rows)
        (
          r['jam_id'] as String,
          (r['jam_sessions'] as Map)['book_id'] as String,
          names[(r['jam_sessions'] as Map)['host_id']] ?? '',
        ),
    ];
  }

  /// Everyone in a session, and whether they have joined yet.
  Future<List<(String, bool)>> jamPeople(String jam) async {
    final rows = await _rows(
      'jam_participants?select=user_id,joined_at&jam_id=eq.$jam',
    );
    final names = await _names(rows.map((r) => r['user_id'] as String));
    return [
      for (final r in rows) (names[r['user_id']] ?? '', r['joined_at'] != null),
    ];
  }

  /// Returns null when someone else changed it first, or I may not.
  Future<int?> controlJam(
    String jam,
    int version, {
    required bool playing,
    required Duration position,
    required double rate,
  }) async =>
      await _rpc('control_jam', {
            'p_jam': jam,
            'p_version': version,
            'p_playing': playing,
            'p_position_ms': position.inMilliseconds,
            'p_rate': rate,
          })
          as int?;

  Future<DateTime> serverTime() async =>
      DateTime.parse(await _rpc('server_time') as String);

  /// Newest first: (who, words, reaction).
  Future<List<(String, String?, String?)>> jamMessages(String jam) async {
    final rows = await _rows(
      'jam_messages?select=user_id,body,reaction&jam_id=eq.$jam'
      '&order=created_at.desc&limit=100',
    );
    final names = await _names(rows.map((r) => r['user_id'] as String));
    return [
      for (final r in rows)
        (
          names[r['user_id']] ?? '',
          r['body'] as String?,
          r['reaction'] as String?,
        ),
    ];
  }

  Future<void> sendJamMessage(
    String jam, {
    String? body,
    String? reaction,
    Duration? position,
  }) => _write('POST', 'jam_messages', {
    'jam_id': jam,
    'user_id': _me,
    'body': ?body,
    'reaction': ?reaction,
    'position_ms': ?position?.inMilliseconds,
  });

  // -- reading together ------------------------------------------------------

  Future<void> startTandem(String bookId, String friend) =>
      _rpc('start_tandem', {'p_book': bookId, 'p_friend': friend});

  Future<void> acceptTandem(String tandem, String bookId) =>
      _rpc('accept_tandem', {'p_tandem': tandem, 'p_book': bookId});

  Future<void> leaveTandem(String tandem) =>
      _write('DELETE', 'tandem_members?tandem_id=eq.$tandem&user_id=eq.$_me');

  Future<List<PercolateTandem>> tandems() async {
    final rows = await _rows(
      'tandem_members?select=tandem_id,user_id,joined_at,'
      'tandems(work_id,works(title))',
    );
    if (rows.isEmpty) return const [];
    String work(Map r) => (r['tandems'] as Map)['work_id'] as String;
    final names = await _names(rows.map((r) => r['user_id'] as String));
    final at = await places(
      rows.map(work),
      rows.map((r) => r['user_id'] as String),
    );
    final ids = rows.map((r) => r['tandem_id'] as String).toSet();
    return [
      for (final id in ids)
        if (rows.where((r) => r['tandem_id'] == id).toList() case final group)
          PercolateTandem(
            id: id,
            workId: work(group.first),
            title:
                ((group.first['tandems'] as Map)['works'] as Map?)?['title']
                    as String? ??
                '',
            invited: group.any(
              (r) => r['user_id'] == _me && r['joined_at'] == null,
            ),
            readers: [
              for (final r in group)
                (
                  names[r['user_id']] ?? '',
                  at[(r['user_id'] as String, work(r))],
                  r['joined_at'] != null,
                ),
            ],
          ),
    ];
  }

  // -- a circle's book -------------------------------------------------------

  /// A circle's books as (work, title), in order.
  Future<List<(String, String)>> circleBooks(String circle) async => [
    for (final r in await _rows(
      'group_books?select=work_id,works(title)&group_id=eq.$circle'
      '&order=position,starts_on.asc.nullslast',
    ))
      (r['work_id'] as String, (r['works'] as Map?)?['title'] as String? ?? ''),
  ];

  /// The book a circle is on for me: the first I haven't finished.
  Future<(String, String)?> circleBook(String circle) async {
    final books = await circleBooks(circle);
    final me = session?.userId;
    if (books.length < 2 || me == null) return books.firstOrNull;
    final mine = await places(books.map((b) => b.$1), [me]);
    return books
            .where((b) => (mine[(me, b.$1)]?.percent ?? 0) < 99)
            .firstOrNull ??
        books.last;
  }

  /// Adds books after the ones the circle has, in the order given.
  Future<void> addCircleBooks(String circle, List<String> works) async {
    final rows = await _rows(
      'group_books?select=work_id,position&group_id=eq.$circle',
    );
    final have = {for (final r in rows) r['work_id'] as String};
    var at = 0;
    for (final r in rows) {
      final taken = (r['position'] as num?)?.toInt() ?? 0;
      if (taken >= at) at = taken + 1;
    }
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final added = [
      for (final work in works)
        if (have.add(work))
          {
            'group_id': circle,
            'work_id': work,
            'position': at++,
            'starts_on': today,
          },
    ];
    if (added.isNotEmpty) await _write('POST', 'group_books', added);
  }

  Future<void> removeCircleBook(String circle, String work) =>
      _write('DELETE', 'group_books?group_id=eq.$circle&work_id=eq.$work');

  /// When the circle means to have finished its book; null for no date.
  Future<void> setCircleEnd(String circle, String work, DateTime? day) =>
      _write('PATCH', 'group_books?group_id=eq.$circle&work_id=eq.$work', {
        'ends_on': day?.toIso8601String().substring(0, 10),
      });

  /// (id, label, how far into the book), in order.
  Future<List<(String, String, double)>> checkpoints(
    String circle,
    String work,
  ) async => [
    for (final r in await _rows(
      'group_checkpoints?select=id,label,pct'
      '&group_id=eq.$circle&work_id=eq.$work&order=pct',
    ))
      (r['id'] as String, r['label'] as String, (r['pct'] as num).toDouble()),
  ];

  /// (label, percent) of every checkpoint my circles have in a story.
  Future<List<(String, double)>> checkpointsIn(String work) async => [
    for (final r in await _rows(
      'group_checkpoints?select=label,pct&work_id=eq.$work&order=pct',
    ))
      (r['label'] as String, (r['pct'] as num).toDouble()),
  ];

  Future<void> addCheckpoint(
    String circle,
    String work,
    String label,
    double percent,
  ) => _write('POST', 'group_checkpoints', {
    'group_id': circle,
    'work_id': work,
    'label': label,
    'pct': percent.clamp(0, 100),
  });

  Future<void> removeCheckpoint(String id) =>
      _write('DELETE', 'group_checkpoints?id=eq.$id');

  /// How far I am into a work, by whichever copy or format is furthest.
  Future<double> myPercent(String work) async => [
    for (final rows in await Future.wait([
      for (final table in ['progress', 'manual_progress'])
        _rows('$table?select=percent&work_id=eq.$work&user_id=eq.$_me'),
    ]))
      for (final r in rows) (r['percent'] as num).toDouble(),
  ].fold<double>(0, (a, b) => a > b ? a : b);

  // -- notices ---------------------------------------------------------------

  Future<List<PercolateNotice>> notices() async => [
    for (final r in await _rows(
      'notifications?select=event,data,created_at,read_at'
      '&order=created_at.desc&limit=100',
    ))
      PercolateNotice(
        event: r['event'] as String,
        data: r['data'] as Map<String, dynamic>,
        at: DateTime.parse(r['created_at'] as String).toLocal(),
        read: r['read_at'] != null,
      ),
  ];

  /// The admin's message to members and where complaints go; empty when
  /// there is none, or the server is too old to say.
  Future<({String notice, String contact})> serverNotice() async {
    try {
      // it only reads, so it may be asked for with GET
      final j = await _send('GET', '$_rest/rpc/server_notice');
      String text(String key) => j is Map ? '${j[key] ?? ''}'.trim() : '';
      return (notice: text('notice'), contact: text('contact'));
    } on PercolateException {
      return (notice: '', contact: '');
    }
  }

  Future<int> unreadNotices() async =>
      (await _rows('notifications?select=id&read_at=is.null&limit=100')).length;

  Future<void> markNoticesRead() => _write(
    'PATCH',
    'notifications?read_at=is.null',
    {'read_at': DateTime.now().toUtc().toIso8601String()},
  );

  /// Checks the book may go to a Kindle, and records that it did.
  Future<void> sendToKindle(String fileId) =>
      _rpc('send_to_kindle', {'p_file': fileId});

  // -- stats -----------------------------------------------------------------

  Future<void> saveSitting(
    String id,
    String bookId,
    DateTime started,
    Duration listened,
  ) => _write(
    'POST',
    'listening_sessions?on_conflict=id',
    {
      'id': id,
      'user_id': _me,
      'book_id': bookId,
      'started_at': started.toUtc().toIso8601String(),
      'listened_ms': listened.inMilliseconds.clamp(0, 86400000),
    },
    const {'Prefer': 'resolution=merge-duplicates'},
  );

  Future<PercolateStats> stats(int year) async {
    final j =
        await _rpc('my_stats', {
              'p_year': year,
              'p_utc_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
            })
            as Map<String, dynamic>;
    return PercolateStats(
      total: Duration(milliseconds: (j['total_ms'] as num).toInt()),
      thisYear: Duration(milliseconds: (j['year_ms'] as num).toInt()),
      days: [for (final d in j['days'] as List) DateTime.parse(d as String)],
      finished: j['finished'] as int,
      goal: j['goal'] as int?,
    );
  }

  Future<void> setGoal(int year, int books) => _write(
    'POST',
    'reading_goals?on_conflict=user_id,year',
    {'user_id': _me, 'year': year, 'books': books},
    const {'Prefer': 'resolution=merge-duplicates'},
  );

  /// How far I've got on paper or somewhere else. Kept private.
  Future<void> setManualProgress(String work, double percent) => _write(
    'POST',
    'manual_progress?on_conflict=user_id,work_id',
    {
      'user_id': _me,
      'work_id': work,
      'percent': percent.clamp(0, 100),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    },
    const {'Prefer': 'resolution=merge-duplicates'},
  );

  // -- report and block ------------------------------------------------------

  Future<void> report(String kind, String subject, String reason) =>
      _write('POST', 'reports', {
        'reporter_id': _me,
        'subject_type': kind,
        'subject_id': subject,
        'reason': reason,
      });

  /// Also ends the friendship and anything shared with them.
  Future<void> block(String person) =>
      _write('POST', 'blocks', {'blocker': _me, 'blocked': person});

  /// The people I've blocked, with a name where the rules still show one.
  Future<List<(String, String)>> blocked() async {
    final ids = [
      for (final r in await _rows('blocks?select=blocked&blocker=eq.$_me'))
        r['blocked'] as String,
    ];
    final names = await _names(ids);
    return [for (final id in ids) (id, names[id] ?? '')];
  }

  Future<void> unblock(String person) =>
      _write('DELETE', 'blocks?blocker=eq.$_me&blocked=eq.$person');

  // -- circles ---------------------------------------------------------------

  Future<List<PercolateCircle>> circles() async {
    final [rows, members] = await Future.wait([
      _rows('groups?select=id,name,owner_id,is_public&order=name'),
      _rows('group_members?select=group_id&user_id=eq.$_me'),
    ]);
    final mine = {for (final m in members) m['group_id'] as String};
    return [
      for (final r in rows)
        PercolateCircle(
          id: r['id'] as String,
          name: r['name'] as String,
          open: r['is_public'] as bool,
          owned: r['owner_id'] == _me,
          joined: mine.contains(r['id']),
        ),
    ];
  }

  Future<void> createCircle(String name, {required bool open}) => _write(
    'POST',
    'groups',
    {'name': name, 'owner_id': _me, 'is_public': open},
  );

  Future<void> joinCircle(String id) =>
      _write('POST', 'rpc/join_open_group', {'p_group': id});

  /// The circle joined.
  Future<String> joinByCode(String code) async =>
      await _rpc('join_group', {'p_code': code}) as String;

  /// An invite code for a circle I own, good for a week.
  Future<String> circleInvite(String id) async {
    final body = await _send(
      'POST',
      '$_rest/group_invites?select=code',
      data: {'group_id': id},
      headers: const {'Prefer': 'return=representation'},
    );
    return (body as List).first['code'] as String;
  }

  Future<void> leaveCircle(String id) =>
      _write('DELETE', 'group_members?group_id=eq.$id&user_id=eq.$_me');

  Future<void> deleteCircle(String id) => _write('DELETE', 'groups?id=eq.$id');

  /// Whether I may remove other people's posts here.
  Future<bool> moderates(String circle) async => (await _rows(
    'group_members?select=role&group_id=eq.$circle&user_id=eq.$_me',
  )).any((r) => r['role'] == 'moderator' || r['role'] == 'owner');

  Future<List<PercolatePost>> posts(String circle) async {
    final rows = await _rows(
      'group_posts?select=id,body,author_id,created_at,spoiler_pct,work_id'
      '&group_id=eq.$circle&order=created_at.desc&limit=100',
    );
    final names = await _names(rows.map((r) => r['author_id'] as String));
    return [
      for (final r in rows)
        PercolatePost(
          id: r['id'] as String,
          author: names[r['author_id']] ?? '',
          body: r['body'] as String,
          mine: r['author_id'] == _me,
          spoilerAt: (r['spoiler_pct'] as num?)?.toDouble(),
          authorId: r['author_id'] as String,
          workId: r['work_id'] as String?,
        ),
    ];
  }

  Future<void> post(
    String circle,
    String body, {
    double? spoilerAt,
    String? work,
  }) => _write('POST', 'group_posts', {
    'group_id': circle,
    'work_id': ?work,
    'author_id': _me,
    'body': body,
    'spoiler_pct': ?spoilerAt,
  });

  Future<void> deletePost(String id) =>
      _write('DELETE', 'group_posts?id=eq.$id');

  // -- reviews ---------------------------------------------------------------

  Future<List<PercolateReview>> reviews(String work) async {
    final rows = await _rows(
      'reviews?select=id,user_id,rating,body,spoiler,scope'
      '&work_id=eq.$work&order=updated_at.desc',
    );
    final names = await _names(rows.map((r) => r['user_id'] as String));
    return [
      for (final r in rows)
        PercolateReview(
          id: r['id'] as String,
          authorId: r['user_id'] as String,
          author: names[r['user_id']] ?? '',
          rating: (r['rating'] as num).toDouble(),
          body: (r['body'] as String?) ?? '',
          spoiler: r['spoiler'] as bool,
          mine: r['user_id'] == _me,
          scope: r['scope'] as String,
        ),
    ];
  }

  Future<void> saveReview(
    String work, {
    required double rating,
    required String body,
    required bool spoiler,
    required String scope,
  }) => _write(
    'POST',
    'reviews?on_conflict=user_id,work_id',
    {
      'user_id': _me,
      'work_id': work,
      'rating': rating,
      'body': body,
      'spoiler': spoiler,
      'scope': scope,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    },
    const {'Prefer': 'resolution=merge-duplicates'},
  );

  Future<void> deleteReview(String work) =>
      _write('DELETE', 'reviews?work_id=eq.$work&user_id=eq.$_me');

  // -- wish list -------------------------------------------------------------

  Future<List<PercolateWish>> wishes() async {
    Future<List<Map<String, dynamic>>> read(String more) => _rows(
      'wishlist_items?select=id,user_id,title,author,format,scope,got_at$more'
      '&order=created_at.desc&limit=200',
    );
    List<Map<String, dynamic>> rows;
    if (hasWishDetails == false) {
      rows = await read('');
    } else {
      try {
        rows = await read(',formats,isbn,ref,year,cover');
        hasWishDetails = true;
      } on PercolateException catch (e) {
        if (e.status != 400) rethrow;
        // an older server
        hasWishDetails = false;
        rows = await read('');
      }
    }
    final names = await _names(rows.map((r) => r['user_id'] as String));
    return [
      for (final r in rows)
        PercolateWish(
          id: r['id'] as String,
          title: r['title'] as String,
          author: (r['author'] as String?) ?? '',
          format: r['format'] as String,
          shared: r['scope'] != 'private',
          got: r['got_at'] != null,
          owner: r['user_id'] == _me ? null : names[r['user_id']] ?? '',
          forms: (r['formats'] as List?)?.cast<String>(),
          isbn: r['isbn'] as String? ?? '',
          ref: r['ref'] as String?,
          year: r['year'] as int?,
          cover: r['cover'] as String?,
        ),
    ];
  }

  /// [forms], [isbn], [ref], [year] and [cover] only for a server that keeps
  /// them, which one with books to look through does.
  Future<void> addWish({
    required String title,
    required String author,
    required String format,
    required bool shared,
    List<String>? forms,
    String isbn = '',
    String? ref,
    int? year,
    String? cover,
  }) => _write('POST', 'wishlist_items', {
    'user_id': _me,
    'title': title,
    if (author.isNotEmpty) 'author': author,
    'format': format,
    'scope': shared ? 'friends' : 'private',
    'formats': ?forms,
    if (isbn.isNotEmpty) 'isbn': isbn,
    'ref': ?ref,
    'year': ?year,
    'cover': ?cover,
  });

  Future<void> markWish(String id, {required bool got}) => _write(
    'PATCH',
    'wishlist_items?id=eq.$id',
    {'got_at': got ? DateTime.now().toUtc().toIso8601String() : null},
  );

  Future<void> changeWish(
    String id, {
    required String title,
    required String author,
    required String format,
    required bool shared,
    List<String>? forms,
    String isbn = '',
  }) => _write('PATCH', 'wishlist_items?id=eq.$id', {
    'title': title,
    'author': author.isEmpty ? null : author,
    'format': format,
    'scope': shared ? 'friends' : 'private',
    if (forms != null) ...{
      'formats': forms,
      'isbn': isbn.isEmpty ? null : isbn,
    },
  });

  Future<void> deleteWish(String id) =>
      _write('DELETE', 'wishlist_items?id=eq.$id');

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
      throw PercolateException(percolateWords().percolateNotEveryChild);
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
