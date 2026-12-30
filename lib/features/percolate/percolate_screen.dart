import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/patch_icons.dart';
import '../../l10n/l10n.dart';
import '../auth/data/server_profile_repository.dart';
import '../auth/state/profile_switcher.dart';
import '../auth/state/session_controller.dart';
import '../../core/storage/app_database.dart';
import 'percolate_alerts.dart';
import 'percolate_logos.dart';
import 'percolate_api.dart';
import 'percolate_actions.dart';
import 'percolate_book.dart';
import 'percolate_controls.dart';
import 'percolate_desk.dart';
import 'percolate_downloads.dart';
import 'percolate_finished.dart';
import 'percolate_home.dart';
import 'percolate_icons.dart';
import 'percolate_jam.dart';
import 'percolate_library.dart';
import 'percolate_notices.dart';
import 'percolate_outbox.dart';
import 'percolate_paper_add.dart';
import 'percolate_player.dart';
import 'percolate_providers.dart';
import 'percolate_push.dart';
import 'percolate_social.dart';
import 'percolate_stats.dart';
import 'percolate_signin.dart';
import 'percolate_upload.dart';
import 'percolate_widgets.dart';
import 'percolate_you.dart';

/// A Percolate server in Steeped: signing in, then Home, the library and
/// Together, with the player beneath them.
class PercolateScreen extends ConsumerStatefulWidget {
  const PercolateScreen({
    this.adding = false,
    this.found,
    this.server,
    this.invite,
    this.code,
    this.failed,
    this.pair,
    super.key,
  });

  /// A guardian's code from their QR, for setting up a child's phone.
  final String? pair;

  /// Signing in to another account, leaving the open one alone until it works.
  final bool adding;

  /// The server already found at the address typed.
  final PercolateServer? found;

  /// From an invite link: they only fill in the sign-in form.
  final String? server;
  final String? invite;

  /// What Apple or Google sign-in was sent back with.
  final String? code;
  final String? failed;

  @override
  ConsumerState<PercolateScreen> createState() => _PercolateScreenState();
}

enum _Step { loading, server, email, code, factor, library }

class _PercolateScreenState extends ConsumerState<PercolateScreen> {
  /// The open account's connection, or one of its own while signing in: that
  /// is saved only once the sign-in has worked.
  late PercolateApi _api;
  bool _draft = false;

  void _useDraft(PercolateServer? server) {
    _api = PercolateApi(dio: ref.read(percolateDioProvider))..server = server;
    _draft = true;
  }

  final _address = TextEditingController();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _invite = TextEditingController();
  final _username = TextEditingController();

  _Step _step = _Step.loading;
  String? _error;
  String? _notice;
  bool _busy = false;

  /// Whether the fields for an invite are open.
  bool _invited = false;
  List<PercolateBook> _books = const [];

  /// Whether the books have been read, from the server or from downloads.
  bool _loaded = false;

  /// Whether only the downloaded books are there.
  bool _offline = false;
  String? _factor;
  int _tab = 0;

  /// The tabs opened so far, which keep their place.
  final _opened = {0};
  bool _finding = false;
  int _unread = 0;
  bool _hasReports = false;
  bool _mayUpload = false;
  String _name = '';

  /// Days in a row with listening, and whether today is one of them.
  int _streak = 0;
  bool _heardToday = false;
  Set<String> _downloaded = const {};

  /// The pages of the tabs, under the dock or beside the rail.
  final _pages = GlobalKey<NavigatorState>();
  final _together = GlobalKey<PercolateTogetherState>();

  PercolateDownloads get _downloads => ref.read(percolateDownloadsProvider);

  /// The open account's desk, once its library is open.
  PercolateDesk? _desk;
  late final _player = ref.read(percolatePlayerProvider);
  StreamSubscription<Map<String, dynamic>>? _taps;

  @override
  void initState() {
    super.initState();
    _player.finished.addListener(_onFinished);
    _player.stopped.addListener(_onCheckpoint);
    _retry = Timer.periodic(const Duration(seconds: 10), (_) => _comeBack());
    _resumed = AppLifecycleListener(onResume: _comeBack);
    _restore();
  }

  @override
  void dispose() {
    _retry?.cancel();
    _resumed?.dispose();
    _desk?.books.removeListener(_onBooks);
    _desk?.show = null;
    _desk?.player = null;
    unawaited(_taps?.cancel());
    _player.finished.removeListener(_onFinished);
    _player.stopped.removeListener(_onCheckpoint);
    for (final c in [_address, _email, _code, _invite, _username]) {
      c.dispose();
    }
    super.dispose();
  }

  /// A page opened from here read the library again.
  void _onBooks() {
    final books = _desk?.books.value;
    if (books == null || !mounted || identical(books, _books)) return;
    // never in the middle of a build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(books, _desk?.books.value)) {
        setState(() => _books = books);
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Shares what this screen knows with the pages opened from it.
  void _openDesk() {
    if (_desk != null || !mounted) return;
    final desk = ref.read(percolateDeskProvider);
    desk.books.addListener(_onBooks);
    _desk = desk
      ..player = (() => unawaited(_openPlayer()))
      ..show = (tab, {friends = false}) {
        _show(tab);
        if (tab != 2) return;
        // it may only now be built
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _together.currentState?.showFriends(friends),
        );
      };
    _taps = ref.read(percolatePushProvider).tapped().listen((data) {
      final context = _pages.currentContext;
      if (context == null || !context.mounted) return;
      unawaited(
        percolateNoticeOpens(
          _pages.currentState!.overlay!.context,
          _api,
          '${data['event']}',
          data,
        )?.call(),
      );
    }, onError: (Object _) {});
  }

  Timer? _retry;
  AppLifecycleListener? _resumed;
  bool _coming = false;

  /// While the server is out of reach it is tried now and then, and once it
  /// answers everything is read again without saying anything.
  Future<void> _comeBack() async {
    if (_coming || !mounted || _busy || !_loaded || _draft) return;
    if (_step != _Step.library || (!_offline && !_api.away.value)) return;
    _coming = true;
    try {
      if (!await _api.reach() || !mounted) return;
      await (_offline ? _enterOnline() : _loadBooks());
      // pages that read for themselves read again
      _desk?.changes.value++;
      if (mounted) setState(() {});
    } on PercolateException catch (_) {
      // gone again, or signed out elsewhere: the next thing tapped says so
    } finally {
      _coming = false;
    }
  }

  /// Listening paused at a circle's checkpoint.
  void _onCheckpoint() {
    final label = _player.stopped.value;
    if (label == null || !mounted) return;
    _player.stopped.value = null;
    unawaited(percolateAtCheckpoint(context, label));
  }

  /// A book played to its end: what to do next.
  Future<void> _onFinished() async {
    final book = _player.finished.value;
    if (book == null || !mounted || _offline || _desk == null) return;
    _player.finished.value = null;
    final desk = ref.read(percolateDeskProvider);
    try {
      await desk.readPlaces(_api);
      await desk.readList(_api);
    } catch (_) {
      // what is known already will do
    }
    desk.touch();
    if (mounted) await showPercolateFinished(context, _api, book, desk);
  }

  /// Apple and Google, where the server offers them.
  List<String> _providers = const [];

  Future<void> _findProviders() async {
    final api = _api;
    var found = const <String>[];
    try {
      found = percolateProviders(
        await api.signInProviders(),
        Theme.of(context).platform,
      );
    } catch (_) {
      // the email code always works
    }
    if (mounted && identical(api, _api)) setState(() => _providers = found);
  }

  /// Waits for the provider buttons, so they don't pop into a page already
  /// shown. A server slow to answer adds them when it does.
  Future<void> _loadProviders() =>
      _findProviders().timeout(const Duration(seconds: 5), onTimeout: () {});

  Future<void> _withProvider(String provider) => _run(() async {
    final clientId = _api.server!.googleClientId;
    if (provider == 'google' &&
        clientId != null &&
        Theme.of(context).platform == TargetPlatform.android) {
      final token = await ref
          .read(percolateNativeGoogleProvider)
          .idToken(clientId);
      if (!mounted || token == '') return;
      if (token != null) {
        await _api.signInWithIdToken('google', token);
        await _join(_invite.text.trim(), _username.text.trim().toLowerCase());
        return;
      }
    }
    final browser = ref.read(percolateBrowserSignInProvider);
    final back = await browser.start(
      _api.server!,
      provider,
      invite: _invite.text.trim(),
      username: _username.text.trim().toLowerCase(),
    );
    if (back == null) return;
    final sent = Uri.parse(back).queryParameters;
    final pending = await browser.take();
    if (pending != null) {
      await _finish(pending, sent['code'], sent['error_description']);
    }
  });

  /// Finishes a sign-in that came back from the browser.
  Future<void> _finish(
    PercolatePending pending,
    String? code,
    String? failed,
  ) async {
    final l10n = context.l10n;
    if (code == null) {
      throw PercolateException(failed ?? l10n.percolateWentWrong);
    }
    await _api.exchangeCode(code, pending.verifier);
    await _join(pending.invite, pending.username);
  }

  /// Lets a new session in: with its invite, or as someone already a member.
  Future<void> _join(String invite, String username) async {
    final l10n = context.l10n;
    if (invite.isNotEmpty) {
      await _api.redeemInvite(invite, username, username);
    } else if (await _api.pendingFactor() == null && !await _api.isMember()) {
      _api.forget();
      throw PercolateException(l10n.percolateNotMember);
    }
    _fresh = true;
    await _enter();
  }

  Future<void> _restore() async {
    if (widget.code != null || widget.failed != null) {
      final pending = await ref.read(percolateBrowserSignInProvider).take();
      if (!mounted) return;
      if (pending != null) {
        _useDraft(pending.server);
        _address.text = pending.server.url;
        _invite.text = pending.invite;
        _username.text = pending.username;
        _invited = pending.invite.isNotEmpty;
        await _loadProviders();
        if (!mounted) return;
        _step = _Step.email;
        await _run(() => _finish(pending, widget.code, widget.failed));
        return;
      }
    }
    _invite.text = widget.invite ?? '';
    _invited = _invite.text.isNotEmpty;
    final account = widget.adding ? null : ref.read(percolateAccountProvider);
    if (account != null) {
      _api = ref.read(percolateApiProvider);
      _name = account.name;
      _address.text = account.url;
      if (_api.session != null) {
        _step = _Step.library;
        // after the first frame, which the localizations need
        await Future<void>.value();
        if (mounted) await _run(_enter);
        return;
      }
    }
    _useDraft(widget.found ?? account?.server);
    final linked = widget.server;
    if (linked != null) _address.text = linked;
    if (_api.server != null) {
      // after the first frame, which the theme needs
      await Future<void>.value();
      if (!mounted) return;
      await _loadProviders();
      if (!mounted) return;
    }
    setState(() {
      _step = _api.server == null ? _Step.server : _Step.email;
    });
    if (widget.invite != null) await _warnOfAccount(linked);
    if (widget.pair case final code? when linked != null) {
      await _pairFromLink(code);
    }
  }

  /// A link only asks: any web page or app could send one.
  Future<void> _pairFromLink(String code) async {
    await Future<void>.value();
    if (!mounted) return;
    await _connect();
    if (!mounted || _step != _Step.email) return;
    final l10n = context.l10n;
    final yes = await percolateConfirm(
      context,
      title: l10n.percolatePairConfirm,
      body: l10n.percolatePairConfirmBody(_api.server!.url),
      action: l10n.percolatePairSetUp,
      danger: false,
    );
    if (!yes || !mounted) return;
    await _run(() async {
      await _api.pair(code);
      await _enter();
    });
  }

  /// An invite to a server already signed in to would add a second account.
  Future<void> _warnOfAccount(String? url) async {
    await Future<void>.value();
    if (!mounted) return;
    final said = context.l10n.percolateInviteSignedIn;
    try {
      final saved = await ref.read(serverProfileRepositoryProvider).all();
      if (mounted &&
          saved.any((p) => p.type == percolateType && p.serverUrl == url)) {
        setState(() => _notice = said);
      }
    } catch (_) {
      // only a warning
    }
  }

  /// Keeps the sign-in that has just worked, and opens it.
  Future<void> _save() async {
    var name = '';
    try {
      name = await _api.displayName();
    } catch (_) {
      // read again once it is open
    }
    if (!mounted) return;
    final router = GoRouter.maybeOf(context);
    final switcher = ref.read(profileSwitcherProvider);
    await ref
        .read(sessionControllerProvider.notifier)
        .addPercolate(
          server: _api.server!,
          session: _api.session!,
          name: name,
          beforeActivate: switcher.prepareForChange,
        );
    router?.go('/');
  }

  /// Asks for the second factor when one is due, otherwise opens the library.
  /// Without a connection, the downloaded books are shown instead.
  /// Puts up last time's library at once, while the server is asked who I am.
  Future<void> _showKept() async {
    if (_draft || _loaded) return;
    final downloads = _downloads;
    final books = await downloads.keptLibrary();
    if (books.isEmpty) return;
    final downloaded = {for (final d in await downloads.all()) d.book.id};
    if (!mounted || _loaded || _factor != null || _api.session == null) return;
    setState(() {
      _books = books;
      _downloaded = downloaded;
      _step = _Step.library;
      _loaded = true;
    });
  }

  Future<void> _enter() async {
    unawaited(_showKept());
    try {
      await _enterOnline();
    } on PercolateException catch (e) {
      // refused, rather than out of reach or broken
      if (e.status != null && e.status! < 500) rethrow;
      final kept = await _downloads.all();
      // still sends what is kept, once the server is back
      ref.read(percolateSenderProvider);
      if (kept.isEmpty) rethrow;
      _books = [for (final d in kept) d.book];
      _downloaded = {for (final d in kept) d.book.id};
      _step = _Step.library;
      _loaded = _offline = true;
      _openDesk();
      _desk?.books.value = _books;
    }
  }

  Future<void> _enterOnline() async {
    _factor = await _api.pendingFactor();
    if (_factor != null) {
      _code.clear();
      _step = _Step.factor;
      return;
    }
    if (_draft) {
      await _save();
      return;
    }
    _step = _Step.library;
    await _loadBooks();
    unawaited(percolateKeepPush(_api, ref.read(percolatePushProvider)));
    if (_fresh) {
      _fresh = false;
      unawaited(_askAlerts());
    }
  }

  /// Just signed in, and not asked on this phone before.
  bool _fresh = false;

  Future<void> _askAlerts() async {
    final db = ref.read(appDatabaseProvider);
    final push = ref.read(percolatePushProvider);
    final key = 'percolate_alerts_asked:${_api.session?.userId}';
    try {
      if (!await push.available()) return;
      final asked = await (db.select(
        db.keyValueEntries,
      )..where((t) => t.key.equals(key))).getSingleOrNull();
      if (asked != null || (await _api.notifyChoices()).isNotEmpty) return;
      final admin = await _api.isAdmin();
      if (!mounted) return;
      await db
          .into(db.keyValueEntries)
          .insertOnConflictUpdate(
            KeyValueEntriesCompanion.insert(key: key, value: '1'),
          );
      if (!mounted) return;
      await percolateSheet<void>(
        context,
        (_) => PercolateAlertsWelcome(api: _api, push: push, admin: admin),
      );
    } on PercolateException {
      // still in settings, under notifications
    }
  }

  /// Runs one action, showing progress and any problem.
  Future<void> _run(Future<void> Function() action) async {
    final wentWrong = context.l10n.percolateWentWrong;
    final signedOut = context.l10n.percolateSignedOut;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await action();
    } on PercolateException catch (e) {
      _error = e.message;
      if (_api.session == null &&
          (_step == _Step.library || _step == _Step.factor)) {
        _step = _Step.email;
        // say what happened, not what the server answered
        _error = null;
        _notice = signedOut;
        if (!_draft) _useDraft(_api.server);
        await _loadProviders();
      }
    } catch (_) {
      _error = wentWrong;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    // the sign-in steps have their own places for these
    if (_step == _Step.library && _loaded) {
      if (_error ?? _notice case final said?) percolateSay(context, said);
    }
  }

  Future<void> _connect() => _run(() async {
    if (percolateInviteLink(_address.text) case (:final server, :final code)) {
      _address.text = server;
      _invite.text = code;
      _invited = true;
    }
    await _api.discover(_address.text);
    await _loadProviders();
    _step = _Step.email;
  });

  /// When the last code was sent.
  DateTime? _sentAt;

  Future<void> _sendCode() => _run(() async {
    await _api.requestCode(_email.text.trim(), invite: _invite.text.trim());
    _sentAt = DateTime.now();
    if (_step == _Step.code) _notice = _resent;
    _step = _Step.code;
  });

  String get _resent => context.l10n.percolateCodeResent;

  Future<void> _signIn() => _run(() async {
    await _api.verifyCode(_email.text.trim(), _code.text.trim());
    final invite = _invite.text.trim();
    if (invite.isNotEmpty) {
      final username = _username.text.trim().toLowerCase();
      await _api.redeemInvite(invite, username, username);
    }
    _fresh = true;
    await _enter();
  });

  Future<void> _passFactor() => _run(() async {
    await _api.passFactor(_factor!, _code.text.trim());
    await _enter();
  });

  Future<void> _useRecovery() async {
    final code = await percolateAsk(
      context,
      context.l10n.percolateRecoveryCode,
    );
    if (code == null || !mounted) return;
    final removed = context.l10n.percolateRecoveryUsed;
    // outlives this screen, which signing in may replace
    final messenger = ScaffoldMessenger.of(context);
    await _run(() async {
      await _api.useRecoveryCode(code);
      await _enter();
      messenger.showSnackBar(SnackBar(content: Text(removed)));
    });
  }

  Future<void> _loadBooks() async {
    // whatever happened here while out of reach
    unawaited(ref.read(percolateSenderProvider).send());
    _openDesk();
    _desk?.books.value = _books;
    void show(List<PercolateBook> books) {
      _books = books;
      _desk?.books.value = books;
    }

    // shown until something newer is there
    void early(List<PercolateBook> books) {
      if (_loaded || !mounted || books.isEmpty) return;
      setState(() {
        show(books);
        _loaded = true;
      });
    }

    final downloads = _downloads;
    final asked = _api.books(
      // a large library shows what has come so far
      soFar: early,
      rows: (rows) => unawaited(downloads.keepLibrary(rows)),
    );
    // last time's list, alongside: it must never hold the request up
    if (!_loaded) unawaited(downloads.keptLibrary().then(early));
    show(await asked);
    _desk?.changed = false;
    // whatever a closed app left half fetched
    unawaited(ref.read(percolateFetchingProvider).carryOn());
    _downloaded = {for (final d in await _downloads.all()) d.book.id};
    _loaded = true;
    _offline = false;
    if (mounted) setState(() {});
    await _readAround();
  }

  /// The admin's message to members.
  String _serverNotice = '';

  /// What stands around the books. All of it is a nicety: what can't be read
  /// isn't shown.
  Future<void> _readAround() async {
    Future<void> extra(Future<void> Function() read) async {
      try {
        await read();
      } catch (_) {
        // left as it was
      }
    }

    await Future.wait([
      extra(() async => _serverNotice = (await _api.serverNotice()).notice),
      extra(
        () async => _hasReports = (await _api.reportsToHandle()).isNotEmpty,
      ),
      extra(() async => _unread = await _api.unreadNotices()),
      extra(() async => _desk?.readPlaces(_api)),
      extra(() async => _desk?.readList(_api)),
      extra(() async => _mayUpload = (await _api.permissions()).mayUpload),
      extra(() async {
        _name = await _api.displayName();
        final account = ref.read(percolateAccountProvider);
        if (account != null && _name != account.name) {
          await ref
              .read(serverProfileRepositoryProvider)
              .rename(account.profileId, _name, _api.server!.name);
        }
      }),
      extra(() async {
        final now = DateTime.now();
        final days = (await _api.stats(now.year)).days;
        _streak = streakOf(days, now);
        _heardToday = days.any(
          (d) => d.year == now.year && d.month == now.month && d.day == now.day,
        );
      }),
    ]);
  }

  /// Tries again after starting without a connection.
  Future<void> _refresh() => _run(_offline ? _enter : _loadBooks);

  /// Opens a page under the dock, or [over] everything on a phone.
  Future<void> _push(Widget page, {bool over = false}) {
    final full = over && MediaQuery.sizeOf(context).width < percolateWide;
    return (full ? Navigator.of(context) : _pages.currentState!).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  void _show(int tab) {
    _pages.currentState?.popUntil((r) => r.isFirst);
    setState(() {
      _tab = tab;
      _opened.add(tab);
      _finding = false;
    });
  }

  Future<void> _showNotices() async {
    await _push(PercolateNoticesScreen(api: _api));
    if (mounted) setState(() => _unread = 0);
  }

  Future<void> _open(PercolateBook book) async {
    await _push(PercolateBookScreen(api: _api, book: book, books: _books));
    if (!mounted || _offline) return;
    // it may have been renamed, downloaded or deleted there
    if (_desk?.changed ?? true) return _run(_loadBooks);
    try {
      await _desk!.readPlaces(_api);
    } catch (_) {
      // as it was
    }
  }

  /// Whether the whole player is open, which needs no bar beneath it.
  bool _playerOpen = false;

  Future<void> _openPlayer() async {
    if (_playerOpen) return;
    setState(() => _playerOpen = true);
    await _push(PercolatePlayerScreen(onBook: _open), over: true);
    if (mounted) setState(() => _playerOpen = false);
  }

  void _openYou() => unawaited(
    _push(
      PercolateYouScreen(
        api: _api,
        name: _name,
        streak: _streak,
        downloads: _downloaded.length,
        reports: _hasReports,
        mayUpload: _mayUpload,
        onSignOut: _askSignOut,
        onDelete: _deleteAccount,
      ),
      over: true,
    ),
  );

  /// Opens the shared book and keeps step with the others.
  Future<void> _joinJam(String jam, String bookId) => _run(() async {
    // joining first: whoever is listening may lend me a book I don't have
    await _api.joinJam(jam);
    var book = _books.where((b) => b.id == bookId).firstOrNull;
    if (book == null) {
      await _loadBooks();
      book = _books.where((b) => b.id == bookId).firstOrNull;
    }
    if (book == null) {
      await _api.leaveJam(jam, host: false);
      throw PercolateException(_notYours);
    }
    final audio = [
      for (final f in await _api.files(bookId))
        if (f.kind == 'audio') f,
    ];
    try {
      await ref.read(percolatePlayerProvider).play(book, audio);
    } catch (_) {
      // not left there as if listening
      await _api.leaveJam(jam, host: false);
      rethrow;
    }
    await ref.read(percolateJamProvider).follow(jam, hosting: false);
    unawaited(_openPlayer());
  });

  String get _notYours => context.l10n.percolateNotYourBook;

  /// Asks before signing out, and what to do with the books kept here.
  Future<void> _askSignOut() async {
    final books = _downloaded.length;
    // true = keep them, false = delete them
    final keep = await percolateDialog<bool>(context, (context) {
      final l10n = context.l10n;
      return AlertDialog(
        title: PercolateSheetTitle(
          l10n.percolateSignOutTitle(_api.server?.name ?? ''),
        ),
        content: SingleChildScrollView(
          child: Text(
            [
              if (books > 0) l10n.percolateSignOutBooks(books),
              l10n.percolateSignOutBody,
            ].join('\n\n'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          if (books > 0)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.percolateSignOutDelete),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              books > 0 ? l10n.percolateSignOutKeep : l10n.percolateSignOut,
            ),
          ),
        ],
      );
    });
    if (keep != null && mounted) await _signOut(keepDownloads: keep);
  }

  /// Forgets this account; the app moves on to another saved one, if any.
  Future<void> _signOut({bool keepDownloads = false}) async {
    final account = ref.read(percolateAccountProvider);
    if (account == null) return;
    await ref
        .read(profileSwitcherProvider)
        .removePercolate(account.profileId, keepDownloads: keepDownloads);
  }

  Future<void> _deleteAccount() async {
    var children = const <String>[];
    var read = false;
    await _run(() async {
      children = await _api.childNames();
      read = true;
    });
    if (!read || !mounted) return;
    final l10n = context.l10n;
    final agreed = await percolateDialog<bool>(
      context,
      (context) => AlertDialog(
        title: PercolateSheetTitle(l10n.percolateDeleteTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.percolateDeleteBody),
              if (children.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(l10n.percolateDeleteChildren),
                for (final name in children)
                  Text(name, style: Theme.of(context).textTheme.titleMedium),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.percolateDelete),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    var deleted = false;
    await _run(() async {
      await _api.deleteAccount();
      deleted = true;
    });
    if (!deleted || !mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(l10n.percolateDeleted)));
    await ref.read(percolateOutboxProvider).forget();
    if (!mounted) return;
    await _signOut();
  }

  /// One step of signing in.
  Widget _form(
    String title,
    String? body,
    List<Widget> fields,
    String action,
    Future<void> Function() onPressed, {
    String? other,
    VoidCallback? onOther,
    Widget? top,
    Widget? last,
  }) => PercolateFlow(
    title: title,
    body: body,
    top: top,
    action: action,
    busy: _busy,
    // a second tap can land before the button is drawn disabled
    onAction: _busy
        ? null
        : () {
            if (!_busy) onPressed();
          },
    other: other,
    onOther: _busy ? null : onOther,
    last: last,
    children: [
      if (_notice != null)
        PercolateNote(_notice!, margin: const EdgeInsets.only(bottom: 12)),
      ...fields,
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Semantics(
            liveRegion: true,
            child: Builder(
              builder: (context) => Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
    Iterable<String>? fills,
    VoidCallback? onDone,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      keyboardType: keyboard,
      autofillHints: fills,
      autocorrect: false,
      onSubmitted: onDone == null
          ? null
          : (_) {
              if (!_busy) onDone();
            },
      decoration: InputDecoration(labelText: label),
    ),
  );

  Future<void> _pair() async {
    final code = await percolateAsk(
      context,
      context.l10n.percolateGuardianCode,
    );
    if (code == null || !mounted) return;
    await _run(() async {
      await _api.pair(code);
      await _enter();
    });
  }

  /// Apple's and Google's buttons, above the email.
  Widget _otherWaysIn() {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // spaced by padding: Column.spacing is short-measured in a page
        // that sizes itself to its content
        for (final p in _providers)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PercolateProviderButton(
              provider: p,
              label: p == 'apple'
                  ? l10n.percolateWithApple
                  : l10n.percolateWithGoogle,
              onPressed: _busy ? null : () => _withProvider(p),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  l10n.percolateOrEmail,
                  style: percolateSoft(context),
                ),
              ),
              const Expanded(child: Divider()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _signingIn() {
    final l10n = context.l10n;
    return switch (_step) {
      _Step.server => _form(
        l10n.percolateWhere,
        l10n.percolateWhereBody,
        [
          _field(
            _address,
            l10n.percolateAddress,
            keyboard: TextInputType.url,
            onDone: _connect,
          ),
        ],
        l10n.continueLabel,
        _connect,
      ),
      _Step.email => _form(
        l10n.percolateSignIn,
        _providers.isEmpty ? l10n.percolateSignInBody : null,
        [
          _field(
            _email,
            l10n.percolateEmail,
            keyboard: TextInputType.emailAddress,
            fills: const [AutofillHints.email],
          ),
          if (_invited) ...[
            _field(_invite, l10n.percolateInviteAsk),
            _field(_username, l10n.percolateUsernameAsk),
          ],
        ],
        l10n.percolateEmailCode,
        _sendCode,
        other: _invited ? null : l10n.percolateHaveInvite,
        onOther: () => setState(() => _invited = true),
        top: _providers.isEmpty ? null : _otherWaysIn(),
        last: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextButton(
              onPressed: _busy ? null : _pair,
              child: Text(
                l10n.percolateUseGuardianCode,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
      _Step.code => _form(
        l10n.percolateCheckEmail,
        l10n.percolateCheckEmailBody(_email.text.trim()),
        [
          _field(
            _code,
            l10n.percolateCode,
            keyboard: TextInputType.number,
            fills: const [AutofillHints.oneTimeCode],
            onDone: _signIn,
          ),
        ],
        l10n.percolateSignIn,
        _signIn,
        other: l10n.percolateOtherEmail,
        onOther: () => setState(() => _step = _Step.email),
        last: _Resend(
          key: ValueKey(_sentAt),
          sent: _sentAt ?? DateTime.now(),
          onAgain: _busy ? null : _sendCode,
        ),
      ),
      _ => _form(
        l10n.percolateTwoFactor,
        null,
        [
          _field(
            _code,
            l10n.percolateCode,
            keyboard: TextInputType.number,
            fills: const [AutofillHints.oneTimeCode],
            onDone: _passFactor,
          ),
        ],
        l10n.continueLabel,
        _passFactor,
        other: l10n.percolateUseRecovery,
        onOther: _useRecovery,
      ),
    };
  }

  Widget _avatar() => IconButton(
    tooltip: context.l10n.percolateYou,
    icon: PercolateAvatar(_name, size: 32),
    onPressed: _openYou,
  );

  Widget _bell() => IconButton(
    tooltip: _unread > 0
        ? context.l10n.percolateNoticesNew(_unread)
        : context.l10n.percolateNotices,
    icon: Badge(
      isLabelVisible: _unread > 0,
      smallSize: 10,
      backgroundColor: Theme.of(context).colorScheme.primary,
      child: const PatchIcon(PercolateIcons.bell),
    ),
    onPressed: _showNotices,
  );

  /// Days in a row, dim until today counts.
  Widget _flame() {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final color = _heardToday
        ? scheme.brightness == Brightness.light
              ? const Color(0xFFA84300)
              : const Color(0xFFFF9E57)
        : _streak == 0
        ? scheme.onSurfaceVariant.withValues(alpha: 0.7)
        : scheme.onSurface;
    return Semantics(
      button: true,
      label: _streak == 0
          ? l10n.percolateNoStreak
          : _heardToday
          ? l10n.percolateDayStreak(_streak)
          : l10n.percolateStreakNotToday(_streak),
      excludeSemantics: true,
      onTap: () => _push(PercolateStatsScreen(api: _api)),
      child: TextButton(
        style: TextButton.styleFrom(
          foregroundColor: color,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
        onPressed: () => _push(PercolateStatsScreen(api: _api)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            PatchIcon(
              PatchIcons.localFireDepartmentOutlined,
              size: 20,
              color: color,
            ),
            Text(
              '$_streak',
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.4),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  /// The server's name, which opens the other servers and accounts.
  /// With only one saved it is just its name.
  Widget _switcher() {
    final several =
        (ref.watch(serverProfilesProvider).valueOrNull?.length ?? 0) > 1;
    if (!several) {
      return Text(
        _api.server!.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    return Semantics(
      button: true,
      hint: context.l10n.percolateSwitchServer,
      child: InkWell(
        onTap: () => _push(const PercolateAccountsScreen(canAdd: false)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  _api.server!.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wishList() => IconButton(
    tooltip: context.l10n.percolateWishes,
    icon: const PatchIcon(PatchIcons.favorite),
    onPressed: () => _push(PercolateWishesScreen(api: _api)),
  );

  PercolateBar _bar() {
    final l10n = context.l10n;
    return switch (_tab) {
      0 => PercolateBar(
        root: true,
        titleWidget: _switcher(),
        actions: [
          if (!_offline) ...[_flame(), _bell()],
          _avatar(),
        ],
      ),
      1 => PercolateBar(
        root: true,
        titleWidget: _switcher(),
        actions: [
          if (_books.isNotEmpty)
            IconButton(
              tooltip: _finding
                  ? l10n.percolateCloseSearch
                  : l10n.percolateSearch,
              icon: Icon(_finding ? Icons.close : Icons.search),
              onPressed: () => setState(() => _finding = !_finding),
            ),
          if (!_offline) _wishList(),
          _avatar(),
        ],
      ),
      _ => PercolateBar(
        root: true,
        title: l10n.percolateTogether,
        actions: [
          IconButton(
            tooltip: l10n.percolateAdd,
            icon: const Icon(Icons.add),
            onPressed: () => _together.currentState?.add(),
          ),
          if (!_offline) _wishList(),
          _avatar(),
        ],
      ),
    };
  }

  Widget _tabPage(int tab, {required bool wide}) {
    if (!_opened.contains(tab)) return const SizedBox.shrink();
    return switch (tab) {
      0 => PercolateHome(
        api: _api,
        books: _books,
        offline: _offline,
        kept: _downloads.keptHome,
        keep: (answers) => unawaited(_downloads.keepHome(answers)),
        onOpen: _open,
        onRefresh: _refresh,
        onBrowse: () => _show(1),
        above: [if (_serverNotice.isNotEmpty) PercolateNote(_serverNotice)],
      ),
      1 => ValueListenableBuilder(
        valueListenable: ref.read(percolatePlayerProvider).book,
        builder: (context, playing, _) => PercolateLibrary(
          api: _api,
          books: _books,
          downloaded: _downloaded,
          offline: _offline,
          searching: _finding || wide,
          playing: playing?.id,
          onOpen: _open,
          onRefresh: _refresh,
          onUpload: !_mayUpload || _offline
              ? null
              : () async {
                  await _push(PercolateUploadScreen(api: _api));
                  if (mounted) await _run(_loadBooks);
                },
          onPaper: _api.hasPaper != true || _offline
              ? null
              : () => _push(PercolateAddPaperScreen(api: _api)),
        ),
      ),
      _ => PercolateTogether(
        key: _together,
        api: _api,
        books: _books,
        onJoinJam: _joinJam,
      ),
    };
  }

  /// The page under everything opened from it: the tab chosen.
  Widget _root({required bool wide}) {
    final l10n = context.l10n;
    final Widget body;
    if (_loaded) {
      body = IndexedStack(
        index: _tab,
        children: [for (var i = 0; i < 3; i++) _tabPage(i, wide: wide)],
      );
    } else if (_busy) {
      body = const PercolateSkeleton(shelves: true);
    } else {
      body = PercolateFlow(
        title: l10n.percolateUnreachable,
        body: _error,
        action: l10n.percolateTryAgain,
        onAction: _busy ? null : () => _run(_enter),
        other: l10n.percolateSignOut,
        onOther: _askSignOut,
      );
    }
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: wide ? null : _bar(),
      body: body,
    );
  }

  Widget _tabsPages({required bool wide}) => NavigatorPopHandler(
    onPopWithResult: (_) => _pages.currentState?.maybePop(),
    child: Navigator(
      key: _pages,
      pages: [
        MaterialPage<void>(
          key: const ValueKey('tabs'),
          child: _root(wide: wide),
        ),
      ],
      onDidRemovePage: (_) {},
    ),
  );

  Widget _phone() {
    final l10n = context.l10n;
    return Scaffold(
      extendBody: true,
      body: _tabsPages(wide: false),
      bottomNavigationBar: PercolateDock(
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PercolateMini(onOpen: _openPlayer),
              Row(
                children: [
                  for (final (i, (icon, label)) in _tabs(l10n).indexed)
                    Expanded(
                      child: PercolateDestination(
                        icon: icon,
                        label: label,
                        selected: i == _tab,
                        onTap: () => _show(i),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static List<(PatchIconData, String)> _tabs(AppLocalizations l10n) => [
    (PercolateIcons.home, l10n.percolateHome),
    (PercolateIcons.books, l10n.percolateLibrary),
    (PercolateIcons.people, l10n.percolateTogether),
  ];

  Widget _tablet() {
    final l10n = context.l10n;
    final large = percolateLargeText(context);
    return Scaffold(
      body: Row(
        children: [
          SizedBox(
            width: large ? 280 : 200,
            child: PercolateDock(
              stitched: false,
              child: SafeArea(
                right: false,
                child: CustomScrollView(
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 18,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 4,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                              child: Text(
                                'Steeped',
                                style: Theme.of(context).textTheme.titleLarge!
                                    .copyWith(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                            for (final (i, (icon, label)) in _tabs(
                              l10n,
                            ).indexed)
                              PercolateDestination(
                                rail: true,
                                icon: icon,
                                label: label,
                                selected: i == _tab,
                                onTap: () => _show(i),
                              ),
                            const Spacer(),
                            PercolateDestination(
                              rail: true,
                              icon: PercolateIcons.bell,
                              label: l10n.percolateNotices,
                              count: _unread,
                              selected: false,
                              onTap: _showNotices,
                            ),
                            PercolateDestination(
                              rail: true,
                              icon: PercolateIcons.person,
                              label: l10n.percolateYou,
                              selected: false,
                              onTap: _openYou,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              child: Scaffold(
                extendBody: true,
                body: _tabsPages(wide: true),
                bottomNavigationBar: _playerOpen
                    ? null
                    : PercolatePlayerBar(onOpen: _openPlayer),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_step == _Step.library) {
      return MediaQuery.sizeOf(context).width >= percolateWide
          ? _tablet()
          : _phone();
    }
    // opened by a link with nothing under it, there is still a way out
    final router = GoRouter.maybeOf(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PercolateBar(
        leading: widget.adding && router != null && !router.canPop()
            ? CloseButton(onPressed: () => router.go('/'))
            : null,
        actions: [
          // signed out of this one: the others are still within reach
          if (!widget.adding &&
              ref.watch(percolateAccountProvider) != null &&
              _step != _Step.loading)
            IconButton(
              tooltip: context.l10n.percolateAccounts,
              icon: const Icon(Icons.account_circle_outlined),
              onPressed: () =>
                  percolateOpen(context, const PercolateAccountsScreen()),
            ),
        ],
      ),
      body: _step == _Step.loading
          ? const PercolateSkeleton(shelves: true)
          : _signingIn(),
    );
  }
}

/// Sends the code again, once a minute has gone by: the server sends no more
/// often than that.
class _Resend extends StatefulWidget {
  const _Resend({required this.sent, required this.onAgain, super.key});

  final DateTime sent;
  final VoidCallback? onAgain;

  @override
  State<_Resend> createState() => _ResendState();
}

class _ResendState extends State<_Resend> {
  late final Timer _tick;
  int get _left => 60 - DateTime.now().difference(widget.sent).inSeconds;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {});
      if (_left <= 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final left = _left;
    return TextButton(
      onPressed: left > 0 ? null : widget.onAgain,
      child: Text(
        left > 0 ? l10n.percolateCodeAgainIn(left) : l10n.percolateCodeAgain,
        textAlign: TextAlign.center,
      ),
    );
  }
}
