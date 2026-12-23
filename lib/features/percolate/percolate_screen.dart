import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../l10n/l10n.dart';
import '../settings/appearance_screen.dart';
import 'percolate_alerts.dart';
import 'percolate_push.dart';
import 'percolate_api.dart';
import 'percolate_book.dart';
import 'percolate_circles.dart';
import 'percolate_controls.dart';
import 'percolate_downloads.dart';
import 'percolate_guardian.dart';
import 'percolate_upload.dart';
import 'percolate_home.dart';
import 'percolate_library.dart';
import 'percolate_shelves.dart';
import 'percolate_invites.dart';
import 'percolate_jam.dart';
import 'percolate_notices.dart';
import 'percolate_player.dart';
import 'percolate_privacy.dart';
import 'percolate_providers.dart';
import 'percolate_readers.dart';
import 'percolate_reader.dart';
import 'percolate_releases.dart';
import 'percolate_security.dart';
import 'percolate_sync.dart';
import 'percolate_sharing.dart';
import 'percolate_social.dart';
import 'percolate_stats.dart';
import 'percolate_switch.dart';
import 'percolate_widgets.dart';

/// A first, self-contained way to use a Percolate server: sign in, browse and
/// listen. It does not yet share Steeped's library screens, downloads or
/// lock-screen controls.
class PercolateScreen extends ConsumerStatefulWidget {
  const PercolateScreen({this.server, this.invite, super.key});

  /// From an invite link: they only fill in the sign-in form.
  final String? server;
  final String? invite;

  @override
  ConsumerState<PercolateScreen> createState() => _PercolateScreenState();
}

enum _Step { loading, server, email, code, factor, library }

class _PercolateScreenState extends ConsumerState<PercolateScreen> {
  static const _storage = FlutterSecureStorage();

  late final PercolateApi _api = ref.read(percolateApiProvider);

  final _address = TextEditingController();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _invite = TextEditingController();
  final _username = TextEditingController();

  _Step _step = _Step.loading;
  String? _error;
  String? _notice;
  bool _busy = false;
  List<PercolateBook> _books = const [];
  String? _factor;
  int _tab = 0;
  int _unread = 0;
  bool _hasReports = false;
  Set<String> _downloaded = const {};
  double? _downloading;

  PercolateDownloads get _downloads => ref.read(percolateDownloadsProvider);

  @override
  void initState() {
    super.initState();
    _restore();
  }

  @override
  void dispose() {
    for (final c in [_address, _email, _code, _invite, _username]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _restore() async {
    _invite.text = widget.invite ?? '';
    try {
      final server = await _storage.read(key: percolateServerKey);
      final session = await _storage.read(key: percolateSessionKey);
      if (server != null) {
        _api.server = PercolateServer.fromJson(
          jsonDecode(server) as Map<String, dynamic>,
        );
        _address.text = _api.server!.url;
      }
      if (server != null && session != null) {
        _api.session = PercolateSession.fromJson(
          jsonDecode(session) as Map<String, dynamic>,
        );
        _step = _Step.library;
        if (!mounted) return;
        final already = context.l10n.percolateInviteSignedIn;
        await _run(_enter);
        if (widget.invite != null && mounted && _api.session != null) {
          setState(() => _notice = already);
        }
        return;
      }
    } catch (_) {
      // unreadable saved state: start over
    }
    // an invite to another server: show its address, to be accepted
    final linked = widget.server;
    if (linked != null && linked != _api.server?.url) {
      _api.server = null;
      _address.text = linked;
    }
    if (mounted) {
      setState(() => _step = _api.server == null ? _Step.server : _Step.email);
    }
  }

  /// Asks for the second factor when one is due, otherwise opens the library.
  /// Without a connection, the downloaded books are shown instead.
  Future<void> _enter() async {
    try {
      await _enterOnline();
    } on PercolateException catch (e) {
      if (e.status != null) rethrow;
      final kept = await _downloads.all();
      if (kept.isEmpty) rethrow;
      _books = [for (final d in kept) d.book];
      _downloaded = {for (final d in kept) d.book.id};
      _step = _Step.library;
      _error = e.message;
    }
  }

  Future<void> _enterOnline() async {
    _factor = await _api.pendingFactor();
    if (_factor != null) {
      _code.clear();
      _step = _Step.factor;
      return;
    }
    _step = _Step.library;
    await _loadBooks();
  }

  /// Runs one action, showing progress and any problem.
  Future<void> _run(Future<void> Function() action) async {
    final wentWrong = context.l10n.percolateWentWrong;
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
      }
    } catch (_) {
      _error = wentWrong;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _connect() => _run(() async {
    final server = await _api.discover(_address.text);
    await _storage.write(
      key: percolateServerKey,
      value: jsonEncode(server.toJson()),
    );
    _step = _Step.email;
  });

  Future<void> _sendCode() => _run(() async {
    await _api.requestCode(
      _email.text.trim(),
      invited: _invite.text.trim().isNotEmpty,
    );
    _step = _Step.code;
  });

  Future<void> _signIn() => _run(() async {
    await _api.verifyCode(_email.text.trim(), _code.text.trim());
    final invite = _invite.text.trim();
    if (invite.isNotEmpty) {
      final username = _username.text.trim().toLowerCase();
      await _api.redeemInvite(invite, username, username);
    }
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
    await _run(() async {
      await _api.useRecoveryCode(code);
      await _enter();
      _notice = removed;
    });
  }

  Future<void> _loadBooks() async {
    _books = await _api.books();
    _downloaded = {for (final d in await _downloads.all()) d.book.id};
    await _countNotices();
  }

  /// The admin's message to members.
  String _serverNotice = '';

  /// The count is a nicety: failing to read it shows nothing.
  Future<void> _countNotices() async {
    _serverNotice = (await _api.serverNotice()).notice;
    try {
      _hasReports = (await _api.reportsToHandle()).isNotEmpty;
      _unread = await _api.unreadNotices();
    } on PercolateException {
      _unread = 0;
    }
  }

  Future<void> _showNotices() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PercolateNoticesScreen(api: _api),
      ),
    );
    if (mounted) setState(() => _unread = 0);
  }

  Future<void> _open(PercolateBook book) async {
    var files = const <PercolateFile>[];
    final kept = await _downloads.find(book.id);
    await _run(() async {
      try {
        files = await _api.files(book.id);
      } on PercolateException catch (e) {
        if (kept == null || e.status != null) rethrow;
        files = kept.files;
      }
    });
    if (!mounted || _error != null) return;
    final lent = files.any((f) => f.lent);
    final audio = files.where((f) => f.kind == 'audio').toList();
    final ebook = files
        .where((f) => f.kind == 'ebook' && f.ebookFormat != null)
        .firstOrNull;
    // a CBR comic, which the server can turn into one the app reads
    final packed = ebook == null
        ? files
              .where((f) => f.kind == 'ebook' && f.mime.contains('comicbook'))
              .firstOrNull
        : null;
    final can = ebook != null || packed != null ? await _api.features() : null;
    if (!mounted) return;
    final kindleFrom = const ['epub', 'pdf'].contains(ebook?.ebookFormat)
        ? can?.kindleFrom
        : null;
    final choice = await showModalBottomSheet<String>(
      context: context,
      // tall enough for every choice on a small phone
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(book.title),
              subtitle: book.authors.isEmpty ? null : Text(book.authors),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(context.l10n.percolateAboutBook),
              onTap: () => Navigator.pop(context, 'about'),
            ),
            if (audio.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.play_arrow),
                title: Text(context.l10n.percolateListen),
                onTap: () => Navigator.pop(context, 'listen'),
              ),
            if (audio.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.collections_bookmark_outlined),
                title: Text(context.l10n.bookmarks),
                onTap: () => Navigator.pop(context, 'bookmarks'),
              ),
            if (audio.isNotEmpty && kept == null && !lent)
              ListTile(
                leading: const Icon(Icons.download_outlined),
                title: Text(context.l10n.percolateDownload),
                onTap: () => Navigator.pop(context, 'download'),
              ),
            if (kept != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(context.l10n.percolateRemoveDownload),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
            if (ebook != null)
              ListTile(
                leading: const Icon(Icons.menu_book),
                title: Text(context.l10n.percolateRead),
                onTap: () => Navigator.pop(context, 'read'),
              ),
            if (ebook != null && ebook.ebookFormat != 'cbz' && !lent)
              ListTile(
                leading: const Icon(Icons.upload_outlined),
                title: Text(
                  kindleFrom != null
                      ? context.l10n.percolateKindleEmail
                      : context.l10n.percolateKindle,
                ),
                onTap: () => Navigator.pop(context, 'kindle'),
              ),
            if (packed != null && can!.convert)
              ListTile(
                leading: const Icon(Icons.menu_book),
                title: Text(context.l10n.percolateConvert),
                onTap: () => Navigator.pop(context, 'convert'),
              ),
            if (book.workId != null)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(context.l10n.percolateReadElsewhere),
                onTap: () => Navigator.pop(context, 'manual'),
              ),
            if (book.workId != null)
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(context.l10n.percolateReadTogether),
                onTap: () => Navigator.pop(context, 'tandem'),
              ),
            if (book.workId != null)
              ListTile(
                leading: const Icon(Icons.bookmark_border),
                title: Text(context.l10n.percolateReviews),
                onTap: () => Navigator.pop(context, 'reviews'),
              ),
            if (lent) ListTile(title: Text(context.l10n.percolateLent)),
            if (audio.isEmpty && ebook == null)
              ListTile(title: Text(context.l10n.percolateNothingToOpen)),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'about':
        await percolateOpen(
          context,
          PercolateBookScreen(api: _api, book: book),
        );
        // it may have been renamed or deleted there
        await _run(_loadBooks);
      case 'bookmarks':
        final at = await Navigator.of(context).push(
          MaterialPageRoute<Duration>(
            builder: (_) => PercolateBookmarksScreen(api: _api, book: book),
          ),
        );
        if (at != null && mounted) {
          await _run(
            () => ref.read(percolatePlayerProvider).play(book, audio, from: at),
          );
        }
      case 'listen':
        final from = ebook == null
            ? null
            : await offerListenFrom(context, ref, book, audio, ebook);
        await _run(
          () => ref.read(percolatePlayerProvider).play(book, audio, from: from),
        );
      case 'convert':
        final l10n = context.l10n;
        await _run(() async {
          _notice = await _api.convertFile(packed!.id)
              ? l10n.percolateConverted
              : l10n.percolateConverting;
        });
      case 'kindle' when kindleFrom != null:
        final sent = context.l10n.percolateKindleOnItsWay(kindleFrom);
        await _run(() async {
          if (await _api.kindleAddress() == null) {
            if (!mounted || !await percolateAskKindle(context, _api)) return;
          }
          await _api.sendToKindle(ebook!.id);
          _notice = sent;
        });
      case 'kindle':
        final saved = context.l10n.percolateKindleSaved;
        await _run(() async {
          if (await saveForKindle(ref, book, ebook!)) _notice = saved;
        });
      case 'download':
        await _run(() async {
          try {
            await _downloads.download(
              book,
              audio,
              onProgress: (p) {
                if (mounted) setState(() => _downloading = p);
              },
            );
            _downloaded = {..._downloaded, book.id};
          } finally {
            _downloading = null;
          }
        });
      case 'remove':
        await _run(() async {
          await _downloads.remove(book.id);
          _downloaded = {..._downloaded}..remove(book.id);
        });
      case 'read':
        await offerReadFrom(context, ref, book, audio, ebook!);
        if (!mounted) return;
        await openPercolateReader(context, ref, book, ebook);
      case 'manual':
        await _enterProgress(book.workId!);
      case 'tandem':
        await _readTogether(book);
      case 'reviews':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PercolateReviewsScreen(api: _api, book: book),
          ),
        );
    }
  }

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
    await ref.read(percolatePlayerProvider).play(book, audio);
    await ref.read(percolateJamProvider).follow(jam, hosting: false);
    _tab = 1;
  });

  String get _notYours => context.l10n.percolateNotYourBook;

  Future<void> _readTogether(PercolateBook book) async {
    var friends = const <PercolateFriend>[];
    await _run(() async {
      friends = [
        for (final f in await _api.friends())
          if (f.accepted) f,
      ];
    });
    if (!mounted || _error != null) return;
    final friend = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          if (friends.isEmpty)
            ListTile(title: Text(context.l10n.percolateNoFriends)),
          for (final f in friends)
            ListTile(
              title: Text(f.name),
              onTap: () => Navigator.pop(context, f.id),
            ),
        ],
      ),
    );
    if (friend == null || !mounted) return;
    final sent = context.l10n.percolateRequestSent;
    await _run(() async {
      await _api.startTandem(book.id, friend);
      _notice = sent;
    });
  }

  Future<void> _enterProgress(String work) async {
    var text = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: context.l10n.percolateCheckpointAt,
          ),
          onChanged: (v) => text = v,
          onSubmitted: (_) => Navigator.pop(context, true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      ),
    );
    final percent = double.tryParse(text.trim());
    if (ok != true || percent == null) return;
    await _run(() => _api.setManualProgress(work, percent));
  }

  Future<void> _signOut() async {
    await ref.read(percolateJamProvider).leave();
    await ref.read(percolatePlayerProvider).stop();
    await _downloads.removeAll();
    await percolateForgetPush(_api, ref.read(percolatePushProvider));
    _api.signOut();
    setState(() {
      _books = const [];
      _step = _Step.email;
    });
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
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.percolateDeleteTitle),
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
    await _run(() async {
      await _api.deleteAccount();
      await ref.read(percolatePlayerProvider).stop();
      await _downloads.removeAll();
      _books = const [];
      _email.clear();
      _code.clear();
      _invite.clear();
      _username.clear();
      _step = _Step.email;
      _notice = l10n.percolateDeleted;
    });
  }

  Widget _form(
    String title,
    List<Widget> fields,
    String action,
    Future<void> Function() onPressed, {
    Widget? other,
  }) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      if (_notice != null) ...[Text(_notice!), const SizedBox(height: 16)],
      Text(title, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 16),
      ...fields,
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy ? null : onPressed, child: Text(action)),
      ?other,
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String label, [
    TextInputType? keyboard,
  ]) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      controller: controller,
      keyboardType: keyboard,
      autocorrect: false,
      decoration: InputDecoration(labelText: label),
    ),
  );

  /// Home or the library, with the player's controls beneath.
  Widget _shelf(PercolatePlayer player, {required bool home}) {
    final tap = _busy ? (PercolateBook _) {} : _open;
    return Column(
      children: [
        if (_notice != null)
          Padding(padding: const EdgeInsets.all(12), child: Text(_notice!)),
        if (_error != null)
          Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
        if (_busy) LinearProgressIndicator(value: _downloading),
        if (home && _serverNotice.isNotEmpty)
          // a long one scrolls rather than pushing the books off screen
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 140),
            child: SingleChildScrollView(
              child: Card(
                margin: const EdgeInsets.all(12),
                child: ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(_serverNotice),
                ),
              ),
            ),
          ),
        Expanded(
          child: home
              ? PercolateHome(
                  api: _api,
                  books: _books,
                  onOpen: tap,
                  onRefresh: () => _run(_loadBooks),
                )
              : RefreshIndicator(
                  onRefresh: () => _run(_loadBooks),
                  notificationPredicate: (n) => n.metrics.axis == Axis.vertical,
                  child: ValueListenableBuilder(
                    valueListenable: player.book,
                    builder: (context, playing, _) => PercolateLibrary(
                      api: _api,
                      books: _books,
                      downloaded: _downloaded,
                      playing: playing?.id,
                      onOpen: tap,
                    ),
                  ),
                ),
        ),
        PercolateControls(player: player),
      ],
    );
  }

  Future<void> _upload() async {
    await percolateOpen(context, PercolateUploadScreen(api: _api));
    if (mounted) await _run(_loadBooks);
  }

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

  /// The entries of the overflow menu.
  List<(String, VoidCallback)> _menu() {
    final l10n = context.l10n;
    VoidCallback page(Widget screen) =>
        () => percolateOpen(context, screen);
    return [
      (l10n.percolateUpload, _upload),
      (l10n.percolateStats, page(PercolateStatsScreen(api: _api))),
      (l10n.percolateNotices, _showNotices),
      (l10n.percolateReleases, page(PercolateReleasesScreen(api: _api))),
      (l10n.percolateSharing, page(PercolateSharingScreen(api: _api))),
      (l10n.percolateInvites, page(PercolateInvitesScreen(api: _api))),
      (l10n.percolateShelves, page(PercolateShelvesScreen(api: _api))),
      (l10n.percolateEreaders, page(PercolateReadersScreen(api: _api))),
      (
        l10n.percolateAlerts,
        page(
          PercolateAlertsScreen(
            api: _api,
            push: ref.read(percolatePushProvider),
          ),
        ),
      ),
      (l10n.percolateDeletedBooks, page(PercolateDeletedScreen(api: _api))),
      if (_hasReports)
        (l10n.percolateReports, page(PercolateReportsScreen(api: _api))),
      (l10n.percolateGuardian, page(PercolateGuardianScreen(api: _api))),
      (l10n.percolatePrivacy, page(PercolatePrivacyScreen(api: _api))),
      (l10n.appearance, page(const AppearanceScreen())),
      (l10n.percolateSync, page(const PercolateSyncScreen())),
      (l10n.percolateSecurity, page(PercolateSecurityScreen(api: _api))),
      (l10n.percolateDeleteAccount, _deleteAccount),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (_step) {
      _Step.loading => const Center(child: CircularProgressIndicator()),
      _Step.server => _form(
        context.l10n.percolateWhere,
        [_field(_address, context.l10n.percolateAddress, TextInputType.url)],
        context.l10n.continueLabel,
        _connect,
      ),
      _Step.email => _form(
        context.l10n.percolateSignIn,
        [
          _field(
            _email,
            context.l10n.percolateEmail,
            TextInputType.emailAddress,
          ),
          _field(_invite, context.l10n.percolateInvite),
          _field(_username, context.l10n.percolateUsername),
        ],
        context.l10n.percolateEmailCode,
        _sendCode,
        other: TextButton(
          onPressed: _busy ? null : _pair,
          child: Text(context.l10n.percolateUseGuardianCode),
        ),
      ),
      _Step.code => _form(
        context.l10n.percolateCheckEmail,
        [_field(_code, context.l10n.percolateCode, TextInputType.number)],
        context.l10n.percolateSignIn,
        _signIn,
      ),
      _Step.factor => _form(
        context.l10n.percolateTwoFactor,
        [_field(_code, context.l10n.percolateCode, TextInputType.number)],
        context.l10n.continueLabel,
        _passFactor,
        other: TextButton(
          onPressed: _busy ? null : _useRecovery,
          child: Text(context.l10n.percolateUseRecovery),
        ),
      ),
      _Step.library => switch (_tab) {
        0 => _shelf(ref.read(percolatePlayerProvider), home: true),
        1 => _shelf(ref.read(percolatePlayerProvider), home: false),
        _ => PercolateTogether(api: _api, onJoinJam: _joinJam),
      },
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _step == _Step.library
              ? _api.server!.name
              : context.l10n.percolateTitle,
        ),
        actions: [
          if (_step == _Step.library) ...[
            IconButton(
              tooltip: context.l10n.percolateSignOut,
              icon: const Icon(Icons.logout),
              onPressed: _signOut,
            ),
            PopupMenuButton<void>(
              enabled: !_busy,
              icon: Badge(
                isLabelVisible: _unread > 0,
                label: Text('$_unread'),
                child: const Icon(Icons.more_vert),
              ),
              itemBuilder: (_) => [
                for (final (label, open) in _menu())
                  PopupMenuItem(onTap: open, child: Text(label)),
              ],
            ),
          ],
        ],
      ),
      body: body,
      bottomNavigationBar: _step != _Step.library
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.play_circle_outline),
                  label: context.l10n.percolateHome,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.menu_book),
                  label: context.l10n.percolateLibrary,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.person_outline),
                  label: context.l10n.percolateTogether,
                ),
              ],
            ),
    );
  }
}
