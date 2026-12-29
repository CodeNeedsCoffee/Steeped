import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_handler_provider.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_player.dart';
import 'percolate_providers.dart';
import 'percolate_widgets.dart';

/// What this device is doing at one moment.
typedef JamLocal = ({
  bool playing,
  bool ready,
  Duration position,
  double rate,
  DateTime at,
});

enum JamAction { nothing, follow, send }

/// Decides what one check of a listen-together session should do: move this
/// device to where everyone is ([JamAction.follow]), or tell everyone what
/// was just done here ([JamAction.send]).
///
/// [seen] is the last version followed and [before] the device at the previous
/// check, null right after it was moved.
JamAction jamStep({
  required PercolateJamState shared,
  required int? seen,
  required JamLocal? before,
  required JamLocal now,
  required DateTime serverNow,
}) {
  if (shared.version != seen) return JamAction.follow;
  // still loading or buffering: wait, then catch up
  if (!now.ready) return JamAction.nothing;
  if (shared.canControl && before != null && before.ready) {
    final pressed =
        now.playing != before.playing && now.playing != shared.playing;
    final speed = now.rate != before.rate && now.rate != shared.rate;
    final ran = before.playing
        ? now.at.difference(before.at) * before.rate
        : Duration.zero;
    final jumped =
        (now.position - before.position - ran).abs() >
        const Duration(seconds: 3);
    if (pressed || speed || jumped) return JamAction.send;
  }
  final adrift =
      shared.playing &&
      !serverNow.isBefore(shared.anchoredAt) &&
      (now.position - shared.positionAt(serverNow)).abs() >
          const Duration(seconds: 2);
  return now.playing != shared.playing || adrift
      ? JamAction.follow
      : JamAction.nothing;
}

/// Keeps this device in step with a listen-together session by looking at it
/// every second.
class PercolateJam {
  PercolateJam(this._ref);

  final Ref _ref;

  /// The session being followed, or null.
  final id = ValueNotifier<String?>(null);

  /// Who is in it, and whether they have joined.
  final people = ValueNotifier<List<(String, bool)>>(const []);

  bool hosting = false;

  /// Set when the host ended the session, until the next one starts.
  bool endedByHost = false;

  Timer? _timer;
  Duration _clock = Duration.zero;
  int? _seen;
  JamLocal? _before;
  bool _busy = false;
  int _checks = 0;

  PercolateApi get _api => _ref.read(percolateApiProvider);
  PercolatePlayer get _player => _ref.read(percolatePlayerProvider);

  /// Starts a session for the book playing now, from where it is.
  Future<void> start({required bool hostOnly}) async {
    final book = _player.book.value!;
    final jam = await _api.startJam(book.id, hostOnly: hostOnly);
    final handler = _ref.read(audioHandlerProvider);
    await _api.controlJam(
      jam,
      0,
      playing: handler.player.playing,
      position: _player.position,
      rate: _player.speed,
    );
    await follow(jam, hosting: true);
  }

  /// Leads a session the server made when a friend joined what I'm playing.
  Future<void> adopt(String jam) async {
    final shared = await _api.jam(jam);
    if (shared == null || !shared.hosting) return;
    final player = _ref.read(audioHandlerProvider).player;
    await _api.controlJam(
      jam,
      shared.version,
      playing: player.playing,
      position: _player.position,
      rate: _player.speed,
    );
    await follow(jam, hosting: true);
  }

  /// Follows a session whose book is already loaded.
  Future<void> follow(String jam, {required bool hosting}) async {
    final sent = DateTime.now();
    final server = await _api.serverTime();
    final back = DateTime.now();
    // the server read its clock about halfway through the round trip
    _clock = server.difference(sent.add(back.difference(sent) ~/ 2));
    this.hosting = hosting;
    endedByHost = false;
    _seen = null;
    _before = null;
    _checks = 0;
    id.value = jam;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => check());
  }

  JamLocal _local() {
    final player = _ref.read(audioHandlerProvider).player;
    final state = player.processingState.name;
    return (
      playing: player.playing,
      ready: state == 'ready' || state == 'completed',
      position: _player.position,
      rate: player.speed,
      at: DateTime.now(),
    );
  }

  /// One look at the session. Public so tests can drive it.
  Future<void> check() async {
    final jam = id.value;
    if (jam == null || _busy) return;
    _busy = true;
    try {
      final shared = await _api.jam(jam);
      if (id.value != jam) return;
      if (shared == null) {
        endedByHost = !hosting;
        _clear();
        return;
      }
      // another book was opened here
      if (!_player.isLoaded || _player.book.value?.id != shared.bookId) {
        await leave();
        return;
      }
      if (_checks++ % 5 == 0) people.value = await _api.jamPeople(jam);
      final now = _local();
      final action = jamStep(
        shared: shared,
        seen: _seen,
        before: _before,
        now: now,
        serverNow: now.at.add(_clock),
      );
      switch (action) {
        case JamAction.nothing:
          _before = now;
        case JamAction.follow:
          await _apply(shared);
          _seen = shared.version;
          _before = null;
        case JamAction.send:
          await _api.controlJam(
            jam,
            shared.version,
            playing: now.playing,
            position: now.position,
            rate: now.rate,
          );
          // whether or not it was taken, the next look follows the result
          _before = null;
      }
    } on PercolateException {
      // try again in a second
    } finally {
      _busy = false;
    }
  }

  Future<void> _apply(PercolateJamState shared) async {
    final handler = _ref.read(audioHandlerProvider);
    if (handler.player.speed != shared.rate) {
      await _player.setSpeed(shared.rate, shared: true);
    }
    await _player.seek(shared.positionAt(DateTime.now().add(_clock)));
    if (!shared.playing) {
      await handler.pause();
      return;
    }
    final wait = shared.anchoredAt.difference(DateTime.now().add(_clock));
    if (wait > Duration.zero) {
      await handler.pause();
      await Future<void>.delayed(wait);
    }
    unawaited(handler.play());
  }

  Future<void> leave() async {
    final jam = id.value;
    if (jam == null) return;
    _clear();
    try {
      await _api.leaveJam(jam, host: hosting);
    } on PercolateException {
      // an unreachable session lapses by itself
    }
  }

  /// Says something, or reacts, to everyone listening.
  Future<void> say({String? body, String? reaction}) => _api.sendJamMessage(
    id.value!,
    body: body,
    reaction: reaction,
    position: _player.position,
  );

  void _clear() {
    _timer?.cancel();
    people.value = const [];
    id.value = null;
  }

  void dispose() {
    _timer?.cancel();
    id.dispose();
    people.dispose();
  }
}

final percolateJamProvider = Provider<PercolateJam>((ref) {
  final jam = PercolateJam(ref);
  ref.onDispose(jam.dispose);
  return jam;
});

const percolateReactions = ['❤️', '😮', '😂', '😢', '👏'];

const _moreReactions = [
  '👍', '👎', '🙌', '🤝', '🙏', '💯', '🔥', '✨', //
  '😀', '😅', '🤣', '😊', '😍', '🥰', '😘', '😜',
  '🤔', '🤨', '😏', '🙄', '😬', '😳', '🥺', '😭',
  '😱', '😨', '😡', '🤯', '🤢', '😴', '🥱', '🤐',
  '💀', '👻', '🤡', '🐉', '🗡️', '👑', '💔', '💖',
  '🎉', '🥳', '🍿', '☕', '📖', '🎧', '⏸️', '▶️',
];

/// The "+" beside the reactions: any of a longer list.
class PercolateMoreReactions extends StatelessWidget {
  const PercolateMoreReactions({required this.onPicked, super.key});

  final ValueChanged<String> onPicked;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    onPressed: () async {
      final picked = await percolateSheet<String>(
        context,
        (context) => PercolateSheet(
          title: context.l10n.percolateMoreReactions,
          child: Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (final r in _moreReactions)
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => Navigator.pop(context, r),
                  child: Text(r, style: const TextStyle(fontSize: 24)),
                ),
            ],
          ),
        ),
      );
      if (picked != null) onPicked(picked);
    },
    child: Semantics(
      label: context.l10n.percolateMoreReactions,
      child: const Text('+', style: TextStyle(fontSize: 24)),
    ),
  );
}

/// Invite friends, react, chat, leave.
Future<void> showPercolateJamSheet(BuildContext context, WidgetRef ref) =>
    percolateSheet<void>(context, (context) => const _JamSheet());

class _JamSheet extends ConsumerStatefulWidget {
  const _JamSheet();

  @override
  ConsumerState<_JamSheet> createState() => _JamSheetState();
}

class _JamSheetState extends ConsumerState<_JamSheet> {
  final _words = TextEditingController();
  List<(String, String?, String?)> _messages = const [];
  List<PercolateFriend> _friends = const [];
  String? _error;
  Timer? _timer;

  PercolateApi get _api => ref.read(percolateApiProvider);
  PercolateJam get _jam => ref.read(percolateJamProvider);

  @override
  void initState() {
    super.initState();
    _run(() async {
      final friends = await _api.friends();
      _friends = [
        for (final f in friends)
          if (f.accepted) f,
      ];
    });
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _run(null));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _words.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function()? action) async {
    final jam = _jam.id.value;
    if (jam == null) return;
    String? error;
    try {
      await action?.call();
      _messages = await _api.jamMessages(jam);
    } on PercolateException catch (e) {
      error = e.message;
    }
    if (mounted) setState(() => _error = error);
  }

  Future<void> _send({String? body, String? reaction}) =>
      _run(() => _jam.say(body: body, reaction: reaction));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolateSheet(
      title: l10n.percolateTogetherNow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null)
            PercolateNote(_error!, error: true, margin: EdgeInsets.zero),
          for (final (who, body, reaction) in _messages)
            PercolateRow(title: who, subtitle: body ?? reaction),
          TextField(
            controller: _words,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: l10n.percolateMessage,
              counterText: '',
            ),
            onSubmitted: (v) {
              if (v.trim().isEmpty) return;
              _words.clear();
              _send(body: v.trim());
            },
          ),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (final r in percolateReactions)
                TextButton(
                  onPressed: () => _send(reaction: r),
                  child: Text(r, style: const TextStyle(fontSize: 24)),
                ),
              PercolateMoreReactions(onPicked: (r) => _send(reaction: r)),
            ],
          ),
          if (_jam.hosting)
            for (final f in _friends)
              PercolateRow(
                leading: PercolateAvatar(f.name),
                title: f.name,
                trailing: TextButton(
                  onPressed: () =>
                      _run(() => _api.inviteToJam(_jam.id.value!, f.id)),
                  child: Text(l10n.percolateInviteListen),
                ),
              ),
          PercolateRow(
            title: _jam.hosting
                ? l10n.percolateEndTogether
                : l10n.percolateLeave,
            bold: false,
            danger: _jam.hosting,
            onTap: () {
              _jam.leave();
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
