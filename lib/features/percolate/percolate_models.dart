import 'dart:convert';
import 'dart:math';

/// What a Percolate server says about itself before anyone signs in.
class PercolateServer {
  const PercolateServer({
    required this.url,
    required this.name,
    required this.supabaseUrl,
    required this.anonKey,
    required this.authUrl,
    this.googleClientId,
  });

  final String url;
  final String name;
  final String supabaseUrl;
  final String anonKey;
  final String authUrl;

  /// Set when the server's Google sign-in can be done without a browser.
  final String? googleClientId;

  Map<String, dynamic> toJson() => {
    'url': url,
    'name': name,
    'supabase_url': supabaseUrl,
    'supabase_anon_key': anonKey,
    'auth_url': authUrl,
    'google_client_id': ?googleClientId,
  };

  factory PercolateServer.fromJson(Map<String, dynamic> j) {
    final supabase = j['supabase_url'] as String;
    return PercolateServer(
      url: j['url'] as String,
      name: j['name'] as String,
      supabaseUrl: supabase,
      anonKey: j['supabase_anon_key'] as String,
      authUrl: (j['auth_url'] as String?) ?? '$supabase/auth/v1',
      googleClientId: j['google_client_id'] as String?,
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

/// An id made here, so that what is sent twice is still one thing.
String percolateUuid() {
  final random = Random.secure();
  final b = [for (var i = 0; i < 16; i++) random.nextInt(256)];
  b[6] = b[6] & 0x0f | 0x40;
  b[8] = b[8] & 0x3f | 0x80;
  final h = [for (final v in b) v.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
      '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// What a copy of a book is: heard, read on a screen, or on paper.
enum PercolateFormat { audio, ebook, comic, paper }

class PercolateBook {
  const PercolateBook({
    required this.id,
    required this.title,
    required this.authors,
    this.workId,
    this.series,
    this.sequence,
    this.ownerId,
    this.hasAudio = false,
    this.hasEbook = false,
    this.isComic = false,
    this.isPaper = false,
    this.isbn,
    this.addedAt,
    this.duration = Duration.zero,
    this.audience,
    this.spice,
    this.preferredAt,
    this.narrators = '',
    this.tags = const [],
    this.pages,
    this.pagesGuessed = false,
  });

  /// How long it is in pages, if that can be said, and whether it is a guess.
  final int? pages;
  final bool pagesGuessed;

  /// What it is about, for searching.
  final List<String> tags;

  /// Who reads the audiobook, when the library says.
  final String narrators;

  /// Who it is for and how spicy, when someone has said.
  final String? audience;
  final int? spice;

  /// When this was chosen as the main one of the copies in its format.
  final DateTime? preferredAt;

  /// How long the audiobook is; zero when that isn't known.
  final Duration duration;

  /// Which kinds of file it has, and when it arrived.
  final bool hasAudio;
  final bool hasEbook;
  final bool isComic;

  /// My own printed copy: it has no files, and I say how far I am.
  final bool isPaper;
  final String? isbn;
  final DateTime? addedAt;

  /// Every way this copy can be read. An ebook beside a recording is one copy.
  Set<PercolateFormat> get formats => {
    if (hasAudio) PercolateFormat.audio,
    if (hasEbook) PercolateFormat.ebook,
    if (isComic) PercolateFormat.comic,
    if (isPaper) PercolateFormat.paper,
  };

  /// Pages read in an hour of listening, to weigh one against the other.
  static const pagesAnHour = 31;

  /// How long it is to get through, for sorting: a book to read counts as the
  /// time it would take to hear.
  Duration get length => duration > Duration.zero
      ? duration
      : Duration(minutes: (pages ?? 0) * 60 ~/ pagesAnHour);

  final String id;
  final String title;
  final String authors;

  /// Whose copy it is; unknown for a downloaded book.
  final String? ownerId;

  /// The series it belongs to and its place in it, if any.
  final String? series;
  final num? sequence;

  /// What reviews and circles refer to: the story, whichever copy is read.
  final String? workId;

  /// Such as "Saga #2", or null outside a series.
  String? get seriesLabel {
    final name = series, n = sequence;
    if (name == null) return null;
    if (n == null) return name;
    return '$name #${n == n.roundToDouble() ? n.round() : n}';
  }

  /// Keeps a series together and in order among the other titles.
  static int inOrder(PercolateBook a, PercolateBook b) {
    var c = (a.series ?? a.title).toLowerCase().compareTo(
      (b.series ?? b.title).toLowerCase(),
    );
    if (c == 0) c = (a.sequence ?? 0).compareTo(b.sequence ?? 0);
    return c != 0 ? c : a.title.compareTo(b.title);
  }

  /// The owner's count, else the ebook's, else about 31 pages an hour of audio.
  static int? _pages(Map<String, dynamic> j) {
    final counted = j['page_count'] ?? j['page_estimate'];
    if (counted is num) return counted.toInt();
    final ms = j['duration_ms'] as num?;
    final guess = ms == null ? 0 : (ms / 3600000 * pagesAnHour).round();
    return guess == 0 ? null : guess;
  }

  factory PercolateBook.fromJson(Map<String, dynamic> j) => PercolateBook(
    pages: _pages(j),
    pagesGuessed: j['page_count'] == null,
    id: j['id'] as String,
    series: _series(j)?['series']?['name'] as String?,
    sequence: _series(j)?['sequence'] as num?,
    title: j['title'] as String,
    workId: j['work_id'] as String?,
    ownerId: j['owner_id'] as String?,
    addedAt: DateTime.tryParse((j['created_at'] as String?) ?? ''),
    duration: Duration(milliseconds: (j['duration_ms'] as num?)?.toInt() ?? 0),
    audience: j['audience'] as String?,
    spice: (j['spice'] as num?)?.toInt(),
    preferredAt: DateTime.tryParse((j['preferred_at'] as String?) ?? ''),
    hasAudio: _mimes(j, 'audio').isNotEmpty,
    // comics are ebook files too, listed apart
    isComic: _mimes(j, 'ebook').any((m) => m.contains('comicbook')),
    hasEbook: _mimes(j, 'ebook').any((m) => !m.contains('comicbook')),
    isPaper: j['is_paper'] == true,
    isbn: j['isbn'] as String?,
    authors: [
      for (final p in (j['book_people'] as List? ?? const []))
        // a name the server won't show is null
        if (p['role'] == 'author')
          if ((p['people'] as Map?)?['name'] case final String name) name,
    ].join(', '),
    narrators: [
      for (final p in (j['book_people'] as List? ?? const []))
        if (p['role'] == 'narrator')
          if ((p['people'] as Map?)?['name'] case final String name) name,
    ].join(', '),
    tags: [
      for (final t in (j['book_tags'] as List? ?? const []))
        if ((t as Map)['tag'] case final String tag) tag,
    ],
  );

  static Iterable<String> _mimes(Map<String, dynamic> j, String kind) => [
    for (final f in j['media_files'] as List? ?? const [])
      if ((f as Map)['kind'] == kind) (f['mime_type'] as String?) ?? '',
  ];

  static Map<dynamic, dynamic>? _series(Map<String, dynamic> j) =>
      (j['book_series'] as List?)?.firstOrNull as Map?;
}

class PercolateFile {
  const PercolateFile({
    required this.id,
    required this.kind,
    required this.duration,
    this.mime = '',
    this.size = 0,
    this.lent = false,
  });

  /// Lent by whoever is listening with me: streaming only, never kept.
  final bool lent;

  final String id;
  final String kind;
  final Duration duration;
  final String mime;
  final int size;

  /// The reader a file needs, or null when the app has none for it.
  String? get ebookFormat => switch (mime) {
    'application/epub+zip' => 'epub',
    'application/pdf' => 'pdf',
    'application/vnd.comicbook+zip' => 'cbz',
    _ => null,
  };
}

/// Where someone is in an ebook, as the server keeps it.
class PercolatePlace {
  const PercolatePlace(this.locator, this.percent, this.at);
  final String locator;
  final double percent;
  final DateTime at;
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

/// The "aal" claim of a sign-in token: aal2 once a second factor was used.
String assuranceLevel(String token) {
  try {
    final part = token.split('.')[1];
    final claims = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(part))),
    );
    return (claims as Map)['aal'] as String? ?? 'aal1';
  } catch (_) {
    return 'aal1';
  }
}

class PercolateFriend {
  const PercolateFriend({
    required this.id,
    required this.name,
    required this.accepted,
    required this.askedByMe,
  });
  final String id;
  final String name;
  final bool accepted;
  final bool askedByMe;
}

class PercolateCircle {
  const PercolateCircle({
    required this.id,
    required this.name,
    required this.open,
    required this.owned,
    required this.joined,
  });
  final String id;
  final String name;
  final bool open;
  final bool owned;
  final bool joined;
}

class PercolatePost {
  const PercolatePost({
    required this.id,
    required this.author,
    required this.body,
    required this.mine,
    this.spoilerAt,
    this.authorId = '',
    this.workId,
  });
  final String authorId;
  final String id;
  final String author;
  final String body;

  /// The book it was written about, if it says.
  final String? workId;
  final bool mine;

  /// How far into the circle's book a reader must be to see it unasked.
  final double? spoilerAt;
}

class PercolateReview {
  const PercolateReview({
    this.id = '',
    this.authorId = '',
    required this.author,
    required this.rating,
    required this.body,
    required this.spoiler,
    required this.mine,
    required this.scope,
  });
  final String id;
  final String authorId;
  final String author;
  final double rating;
  final String body;
  final bool spoiler;
  final bool mine;
  final String scope;
}

class PercolateWish {
  const PercolateWish({
    required this.id,
    required this.title,
    required this.author,
    required this.format,
    required this.shared,
    required this.got,
    this.owner,
    this.forms,
    this.isbn = '',
    this.ref,
    this.year,
    this.cover,
  });
  final String id;
  final String title;
  final String author;
  final String format;
  final bool shared;
  final bool got;

  /// Whose list it is on; null for my own.
  final String? owner;

  /// The forms wanted, any when empty. Null for a wish that only says its
  /// [format].
  final List<String>? forms;

  /// Of the edition picked, or empty.
  final String isbn;

  /// The page of the book it is for, when it was found by looking.
  final String? ref;
  final int? year;
  final String? cover;
}

/// The shared state of a listen-together session.
class PercolateJamState {
  const PercolateJamState({
    required this.bookId,
    required this.hosting,
    required this.everyoneControls,
    required this.playing,
    required this.position,
    required this.rate,
    required this.anchoredAt,
    required this.version,
  });
  final String bookId;
  final bool hosting;
  final bool everyoneControls;
  final bool playing;

  /// Where the book was at [anchoredAt], by the server's clock.
  final Duration position;
  final double rate;
  final DateTime anchoredAt;
  final int version;

  bool get canControl => hosting || everyoneControls;

  /// Where listeners should be at [serverNow].
  Duration positionAt(DateTime serverNow) {
    final since = serverNow.difference(anchoredAt);
    if (!playing || since.isNegative) return position;
    return position + since * rate;
  }
}

/// Two or more people reading the same book at their own pace.
class PercolateTandem {
  const PercolateTandem({
    required this.id,
    required this.workId,
    required this.title,
    required this.invited,
    required this.readers,
  });
  final String id;
  final String workId;
  final String title;

  /// Whether I still have to accept.
  final bool invited;

  /// (name, percent read, has joined).
  final List<(String, PercolateHowFar?, bool)> readers;
}

class PercolateNotice {
  const PercolateNotice({
    required this.event,
    required this.data,
    required this.at,
    required this.read,
  });
  final String event;
  final Map<String, dynamic> data;
  final DateTime at;
  final bool read;
}

class PercolateStats {
  const PercolateStats({
    required this.total,
    required this.thisYear,
    required this.days,
    required this.finished,
    this.goal,
  });
  final Duration total;
  final Duration thisYear;

  /// The days with listening, newest first.
  final List<DateTime> days;

  /// Books finished this year.
  final int finished;
  final int? goal;
}

typedef PercolateSharingChoices = ({
  String stats,
  String reviews,
  String shelves,
  String wishes,
});

/// Who someone says they are, at the top of their page.
class PercolateProfileCard {
  const PercolateProfileCard({
    required this.username,
    required this.name,
    required this.joined,
    this.bio = '',
    this.emoji,
    this.color,
    this.hidden = const {},
    this.stats,
    this.picks = const ['time', 'pages', 'finished'],
    this.range = 'year',
  });

  factory PercolateProfileCard.fromJson(Map<String, dynamic> j) {
    final stats = j['stats'] as Map?;
    return PercolateProfileCard(
      username: j['username'] as String,
      name: j['display_name'] as String,
      joined: DateTime.parse(j['joined'] as String).toLocal(),
      bio: (j['bio'] as String?) ?? '',
      emoji: j['avatar_emoji'] as String?,
      color: (j['avatar_color'] as num?)?.toInt(),
      hidden: {...?(j['hidden'] as List?)?.cast<String>()},
      picks: [...?(j['picks'] as List?)?.cast<String>()],
      range: (j['range'] as String?) ?? 'year',
      stats: stats == null
          ? null
          : {
              for (final e in stats.entries)
                e.key as String: (e.value as num).round(),
            },
    );
  }

  final String username;
  final String name;
  final DateTime joined;
  final String bio;
  final String? emoji;
  final int? color;

  /// Sections left off the page.
  final Set<String> hidden;

  /// Null when they aren't shared with whoever is looking.
  final Map<String, int>? stats;

  /// The three shown on the page, and how far back they look.
  final List<String> picks;
  final String range;
}

/// How far into a book someone is.
typedef PercolateHowFar = ({
  double percent,
  bool audio,

  /// Read in a printed copy.
  bool paper,
  int? positionMs,
  int? durationMs,
  int? page,
  int? pages,
});
