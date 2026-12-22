import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:just_audio/just_audio.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';

/// A first, self-contained way to use a Percolate server: sign in, browse and
/// listen. It does not yet share Steeped's library screens, downloads or
/// lock-screen controls.
class PercolateScreen extends StatefulWidget {
  const PercolateScreen({super.key, this.dio});

  /// Replaced in tests.
  final Dio? dio;

  @override
  State<PercolateScreen> createState() => _PercolateScreenState();
}

enum _Step { loading, server, email, code, library }

class _PercolateScreenState extends State<PercolateScreen> {
  static const _storage = FlutterSecureStorage();
  static const _serverKey = 'percolate_server';
  static const _sessionKey = 'percolate_session';

  late final PercolateApi _api = PercolateApi(
    dio: widget.dio,
    onSession: (s) => s == null
        ? _storage.delete(key: _sessionKey)
        : _storage.write(key: _sessionKey, value: jsonEncode(s.toJson())),
  );

  final _address = TextEditingController();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _invite = TextEditingController();
  final _username = TextEditingController();
  final _search = TextEditingController();

  _Step _step = _Step.loading;
  String? _error;
  String? _notice;
  bool _busy = false;
  List<PercolateBook> _books = const [];

  AudioPlayer? _player;
  PercolateBook? _playing;
  List<Duration> _lengths = const [];
  Timer? _saver;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  @override
  void dispose() {
    _saver?.cancel();
    unawaited(_save());
    _player?.dispose();
    for (final c in [_address, _email, _code, _invite, _username, _search]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _restore() async {
    try {
      final server = await _storage.read(key: _serverKey);
      final session = await _storage.read(key: _sessionKey);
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
        await _run(_loadBooks);
        return;
      }
    } catch (_) {
      // unreadable saved state: start over
    }
    if (mounted) {
      setState(() => _step = _api.server == null ? _Step.server : _Step.email);
    }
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
      if (_api.session == null && _step == _Step.library) _step = _Step.email;
    } catch (_) {
      _error = wentWrong;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _connect() => _run(() async {
    final server = await _api.discover(_address.text);
    await _storage.write(key: _serverKey, value: jsonEncode(server.toJson()));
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
    _step = _Step.library;
    await _loadBooks();
  });

  Future<void> _loadBooks() async => _books = await _api.books();

  Future<void> _play(PercolateBook book) {
    final noAudio = context.l10n.percolateNoAudio;
    return _run(() async {
      await _save();
      final files = (await _api.files(
        book.id,
      )).where((f) => f.kind == 'audio').toList();
      if (files.isEmpty) {
        throw PercolateException(noAudio);
      }
      final player = _player ??= AudioPlayer();
      final sources = [
        for (final f in files)
          AudioSource.uri(Uri.parse(await _api.streamUrl(f.id))),
      ];
      _lengths = [for (final f in files) f.duration];
      final at = trackAt(_lengths, await _api.savedPosition(book.id));
      await player.setAudioSources(
        sources,
        initialIndex: at.index,
        initialPosition: at.offset,
      );
      _playing = book;
      unawaited(player.play());
      _saver ??= Timer.periodic(const Duration(seconds: 15), (_) {
        if (_player?.playing ?? false) unawaited(_save());
      });
    });
  }

  /// Saves the place in the whole book; skipped while lengths are unknown.
  Future<void> _save() async {
    final player = _player;
    final book = _playing;
    if (player == null || book == null || _api.session == null) return;
    final index = player.currentIndex ?? 0;
    if (_lengths.take(index).any((d) => d == Duration.zero)) return;
    final total = _lengths.fold(Duration.zero, (a, b) => a + b);
    try {
      await _api.saveProgress(
        book.id,
        bookPosition(_lengths, index, player.position),
        total,
      );
    } catch (_) {
      // the next save will try again
    }
  }

  Future<void> _signOut() async {
    await _save();
    await _player?.stop();
    _api.signOut();
    setState(() {
      _playing = null;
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
      await _player?.stop();
      _playing = null;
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
    Future<void> Function() onPressed,
  ) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      if (_notice != null) ...[Text(_notice!), const SizedBox(height: 16)],
      Text(title, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 16),
      ...fields,
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy ? null : onPressed, child: Text(action)),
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

  Widget _library() {
    final q = _search.text.toLowerCase();
    final shown = _books
        .where((b) => '${b.title} ${b.authors}'.toLowerCase().contains(q))
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: context.l10n.percolateSearch,
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        if (_error != null)
          Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
        if (_busy) const LinearProgressIndicator(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _run(_loadBooks),
            child: ListView(
              children: [
                if (shown.isEmpty && !_busy)
                  ListTile(title: Text(context.l10n.percolateNoBooks)),
                for (final b in shown)
                  ListTile(
                    title: Text(b.title),
                    subtitle: b.authors.isEmpty ? null : Text(b.authors),
                    selected: b.id == _playing?.id,
                    onTap: _busy ? null : () => _play(b),
                  ),
              ],
            ),
          ),
        ),
        if (_playing != null) _controls(),
      ],
    );
  }

  Widget _controls() => SafeArea(
    top: false,
    child: StreamBuilder<PlayerState>(
      stream: _player!.playerStateStream,
      builder: (context, snapshot) {
        final playing = snapshot.data?.playing ?? false;
        Future<void> skip(int seconds) async {
          final to = _player!.position + Duration(seconds: seconds);
          await _player!.seek(to < Duration.zero ? Duration.zero : to);
        }

        return ListTile(
          title: Text(
            _playing!.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: context.l10n.percolateBack,
                icon: const Icon(Icons.replay),
                onPressed: () => skip(-30),
              ),
              IconButton(
                tooltip: playing
                    ? context.l10n.percolatePause
                    : context.l10n.percolatePlay,
                icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                onPressed: () async {
                  if (playing) {
                    await _player!.pause();
                    await _save();
                  } else {
                    unawaited(_player!.play());
                  }
                },
              ),
              IconButton(
                tooltip: context.l10n.percolateForward,
                icon: Transform.flip(
                  flipX: true,
                  child: const Icon(Icons.replay),
                ),
                onPressed: () => skip(30),
              ),
            ],
          ),
        );
      },
    ),
  );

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
      ),
      _Step.code => _form(
        context.l10n.percolateCheckEmail,
        [_field(_code, context.l10n.percolateCode, TextInputType.number)],
        context.l10n.percolateSignIn,
        _signIn,
      ),
      _Step.library => _library(),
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
              itemBuilder: (_) => [
                PopupMenuItem(
                  onTap: _deleteAccount,
                  child: Text(context.l10n.percolateDeleteAccount),
                ),
              ],
            ),
          ],
        ],
      ),
      body: body,
    );
  }
}
