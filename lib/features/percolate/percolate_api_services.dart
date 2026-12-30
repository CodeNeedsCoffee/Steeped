part of 'percolate_api.dart';

/// What this server can do beyond the basics, so only that is offered.
typedef PercolateFeatures = ({
  /// The address books are emailed from, or null when the server can't.
  String? kindleFrom,

  /// What people add after the server's address in KOReader, or null.
  String? koreaderPath,
  bool lookup,

  /// Members can keep paper books.
  bool paper,
  bool convert,

  /// Books from shops and libraries can be looked through and wished for.
  bool browse,

  /// The server has a web page that invite links can point at.
  bool invitePage,
});

typedef PercolateReader = ({String device, String name, String username});

typedef PercolateDelivery = ({String title, String status, String? error});

/// One match from a book details source.
typedef PercolateFound = ({
  String source,
  String id,
  String title,
  String subtitle,
  List<String> authors,
  int? year,
  String isbn,
  String description,
});

const _noFeatures = (
  kindleFrom: null,
  koreaderPath: null,
  lookup: false,
  paper: false,
  convert: false,
  browse: false,
  invitePage: false,
);

/// Kindle, KOReader, book details lookup and comic conversion.
extension PercolateServicesApi on PercolateApi {
  String get _api => '${server!.url}/api/v1';

  /// Nothing extra for a server that is older or can't be asked.
  Future<PercolateFeatures> features() async {
    try {
      final j = await _send('GET', '$_api/features');
      if (j is! Map) return _noFeatures;
      final kindle = j['kindle'] as Map?;
      return (
        kindleFrom: kindle?['available'] == true
            ? kindle!['from_address'] as String?
            : null,
        koreaderPath: (j['koreader'] as Map?)?['server_path'] as String?,
        lookup: j['lookup'] == true,
        paper: j['paper'] == true,
        convert: j['convert'] == true,
        browse: j['browse'] == true,
        invitePage: j['invite_page'] == true,
      );
    } on PercolateException {
      return _noFeatures;
    }
  }

  Future<String?> kindleAddress() async =>
      (await _rows(
            'kindle_targets?select=kindle_email&user_id=eq.$_me',
          )).firstOrNull?['kindle_email']
          as String?;

  Future<void> setKindleAddress(String email) => _write(
    'POST',
    'kindle_targets?on_conflict=user_id',
    {'user_id': _me, 'kindle_email': email},
    {'Prefer': 'resolution=merge-duplicates'},
  );

  /// The latest books emailed to my Kindle.
  Future<List<PercolateDelivery>> deliveries() async => [
    for (final r in await _rows(
      'ebook_deliveries?select=status,error,media_files(books(title))'
      '&user_id=eq.$_me&order=created_at.desc&limit=10',
    ))
      (
        title: (r['media_files'] as Map?)?['books']?['title'] as String? ?? '',
        status: r['status'] as String,
        error: r['error'] as String?,
      ),
  ];

  Future<List<PercolateReader>> readers() async {
    final j = await _send('GET', '$_api/koreader') as Map;
    return [
      for (final r in j['readers'] as List? ?? const [])
        (
          device: (r as Map)['device_id'] as String,
          name: r['name'] as String? ?? '',
          username: r['username'] as String,
        ),
    ];
  }

  /// A new login for an e-reader. The password is only ever told here.
  Future<(String, String)> addReader(String name) async {
    final j =
        await _send('POST', '$_api/koreader', data: {'name': name}) as Map;
    return (j['username'] as String, j['password'] as String);
  }

  Future<void> removeReader(String device) =>
      _send('DELETE', '$_api/koreader/$device');

  /// Makes a CBR comic readable. True when it already is.
  Future<bool> convertFile(String file) async {
    final j = await _send('POST', '$_api/files/$file/convert') as Map;
    return j['status'] == 'ready';
  }

  Future<List<PercolateFound>> lookup(
    String book, {
    required String title,
    String author = '',
  }) async {
    final query = Uri(
      queryParameters: {'title': title, 'author': author},
    ).query;
    final j = await _send('GET', '$_api/books/$book/lookup?$query') as Map;
    final results = j['results'] as List? ?? const [];
    final problems = j['problems'] as List? ?? const [];
    if (results.isEmpty && problems.isNotEmpty) {
      throw PercolateException(problems.join('\n'));
    }
    return [
      for (final r in results)
        (
          source: (r as Map)['source'] as String? ?? '',
          id: r['id'] as String? ?? '',
          title: r['title'] as String? ?? '',
          subtitle: r['subtitle'] as String? ?? '',
          authors: [...(r['authors'] as List? ?? const []).cast<String>()],
          year: r['year'] as int?,
          isbn: r['isbn'] as String? ?? '',
          description: r['description'] as String? ?? '',
        ),
    ];
  }

  /// The description Open Library has for one of its works.
  Future<String> workDescription(String work) async =>
      (await _send('GET', '$_api/lookup/works/$work') as Map)['description']
          as String? ??
      '';

  /// Saves what a lookup knows beyond the fields I edit: the ISBN, and which
  /// Open Library work this is, for its ratings.
  Future<void> linkDetails(String book, {String isbn = '', String work = ''}) =>
      _send(
        'PUT',
        '$_api/books/$book/details',
        data: {'isbn': isbn, 'openlibrary_work': work},
      );
}

/// Where notifications go, and which kinds are wanted.
extension PercolatePushApi on PercolateApi {
  Future<void> registerPush({
    required String device,
    required String token,
    required String platform,
  }) async {
    await _upsert('devices?on_conflict=id', {
      'id': device,
      'user_id': _me,
      'name': platform == 'ios' ? 'iPhone' : 'Android phone',
      'platform': platform,
      'last_seen_at': DateTime.now().toUtc().toIso8601String(),
    });
    await _upsert('push_tokens?on_conflict=device_id', {
      'device_id': device,
      'user_id': _me,
      'token': token,
    });
  }

  /// Also removes the device's address.
  Future<void> removeDevice(String device) =>
      _write('DELETE', 'devices?id=eq.$device');

  /// The kinds this person chose. None until they choose.
  Future<Set<String>> notifyChoices() async {
    final rows = await _rows('preferences?select=notify&user_id=eq.$_me');
    final chosen = rows.firstOrNull?['notify'] as List?;
    return {...?chosen?.cast<String>()};
  }

  Future<void> setNotifyChoices(Set<String> kinds) =>
      setPreference('notify', kinds.toList()..sort());
}
