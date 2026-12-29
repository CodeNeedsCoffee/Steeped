import 'dart:async';

import 'package:audio_service/audio_service.dart'
    show AudioProcessingState, PlaybackState;
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_handler_provider.dart';
import '../../core/network/cellular_gate.dart';
import '../../l10n/l10n.dart';
import '../settings/state/settings_providers.dart';
import 'percolate_api.dart';
import 'percolate_downloads.dart';
import 'percolate_jam.dart';
import 'percolate_desk.dart';
import 'percolate_player.dart';
import 'percolate_providers.dart';
import 'percolate_reader.dart';
import 'percolate_readers.dart';
import 'percolate_switch.dart';
import 'percolate_widgets.dart';

/// Downloads under way: book id to how much of it has arrived.
final percolateDownloading = ValueNotifier<Map<String, double>>(const {});

/// What can be opened of a book.
class PercolateParts {
  PercolateParts(this.files, {this.kept = false});

  final List<PercolateFile> files;

  /// Whether it is downloaded.
  final bool kept;

  late final audio = [
    for (final f in files)
      if (f.kind == 'audio') f,
  ];
  late final ebook = files
      .where((f) => f.kind == 'ebook' && f.ebookFormat != null)
      .firstOrNull;

  /// A CBR comic, which the server can turn into one the app reads.
  late final packed = ebook != null
      ? null
      : files
            .where((f) => f.kind == 'ebook' && f.mime.contains('comicbook'))
            .firstOrNull;

  /// What a download holds: the audio, and the ebook the app reads.
  late final toKeep = [...audio, ?ebook];
  late final bytes = toKeep.fold(0, (sum, f) => sum + f.size);

  /// Lent by whoever is listening with me: streaming only.
  late final lent = files.any((f) => f.lent);
}

/// A book's files, or the downloaded ones without a connection.
Future<PercolateParts> percolateParts(WidgetRef ref, PercolateBook book) async {
  final kept = await ref.read(percolateDownloadsProvider).find(book.id);
  try {
    final asked = ref.read(percolateApiProvider).files(book.id);
    return PercolateParts(
      // a downloaded book doesn't wait long for a server that isn't answering
      await (kept == null ? asked : asked.timeout(const Duration(seconds: 4))),
      kept: kept != null,
    );
  } on TimeoutException {
    return PercolateParts(kept!.everything, kept: true);
  } on PercolateException catch (e) {
    if (kept == null || e.status != null) rethrow;
    return PercolateParts(kept.everything, kept: true);
  }
}

/// Plays a book from [from], or from where it was left.
Future<void> percolateListen(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book, {
  PercolateParts? parts,
  Duration? from,
}) => percolateTry(context, () async {
  final nothing = context.l10n.percolateNothingToOpen;
  final has = parts ?? await percolateParts(ref, book);
  if (has.audio.isEmpty) throw PercolateException(nothing);
  var at = from;
  if (at == null && has.ebook != null && context.mounted) {
    at = await offerListenFrom(context, ref, book, has.audio, has.ebook!);
  }
  await ref.read(percolatePlayerProvider).play(book, has.audio, from: at);
});

/// Opens a book's ebook, at about where listening got to if that is wanted.
Future<void> percolateRead(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book, {
  PercolateParts? parts,
}) => percolateTry(context, () async {
  final nothing = context.l10n.percolateNothingToOpen;
  final has = parts ?? await percolateParts(ref, book);
  final ebook = has.ebook;
  if (ebook == null) throw PercolateException(nothing);
  if (!context.mounted) return;
  await offerReadFrom(context, ref, book, has.audio, ebook);
  if (!context.mounted) return;
  await openPercolateReader(context, ref, book, ebook);
});

/// Fetches books one after another, and carries on with what was cut short.
class PercolateFetching {
  PercolateFetching(this._downloads, {required this.blocked});

  final PercolateDownloads _downloads;

  /// Whether mobile data may not be used for this; asks where that is the
  /// choice made.
  final Future<bool> Function() blocked;

  final _cancels = <String, CancelToken>{};
  Future<void> _turn = Future.value();

  static void _at(String book, double? part) {
    final now = {...percolateDownloading.value};
    part == null ? now.remove(book) : now[book] = part;
    percolateDownloading.value = now;
  }

  /// Whether it was kept; false when it was cancelled.
  Future<bool> fetch(PercolateBook book, List<PercolateFile> files) async {
    if (_cancels.containsKey(book.id)) return false;
    final cancel = _cancels[book.id] = CancelToken();
    _at(book.id, 0);
    final before = _turn;
    final done = Completer<void>();
    _turn = done.future;
    try {
      await before;
      if (cancel.isCancelled) return false;
      await _downloads.download(
        book,
        files,
        cancel: cancel,
        onProgress: (p) {
          if (!cancel.isCancelled) _at(book.id, p);
        },
      );
      return true;
    } catch (_) {
      if (!cancel.isCancelled) rethrow;
      await _downloads.remove(book.id);
      return false;
    } finally {
      _cancels.remove(book.id);
      _at(book.id, null);
      done.complete();
    }
  }

  void cancel(String book) => _cancels[book]?.cancel();

  /// Finishes what was under way when the app was last closed.
  Future<void> carryOn() async {
    try {
      final left = await _downloads.unfinished();
      if (left.isEmpty || await blocked()) return;
      for (final (book, files) in left) {
        await fetch(book, files);
      }
    } catch (_) {
      // it can be started again by hand
    }
  }
}

final percolateFetchingProvider = Provider<PercolateFetching>(
  (ref) => PercolateFetching(
    ref.watch(percolateDownloadsProvider),
    blocked: () async {
      final no = await cellularBlocks(ref, CellularAction.download);
      // said here, not later by the other kind of server's player
      if (no) ref.read(cellularBlockNoticeProvider.notifier).state = null;
      return no;
    },
  ),
);

/// Keeps a book on this device, and says when it is there.
Future<void> percolateDownload(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book,
  PercolateParts parts,
) => percolateDownloadAll(context, ref, [(book, parts)]);

/// Keeps several books, one after another.
Future<void> percolateDownloadAll(
  BuildContext context,
  WidgetRef ref,
  List<(PercolateBook, PercolateParts?)> books,
) async {
  final l10n = context.l10n;
  final fetching = ref.read(percolateFetchingProvider);
  final api = ref.read(percolateApiProvider);
  if (await fetching.blocked()) {
    if (context.mounted) percolateSay(context, l10n.cellularDownloadBlocked);
    return;
  }
  if (!context.mounted) return;
  await percolateTry(context, () async {
    var kept = 0;
    for (final (book, known) in books) {
      final parts = known ?? PercolateParts(await api.files(book.id));
      if (parts.lent || parts.toKeep.isEmpty) continue;
      if (await fetching.fetch(book, parts.toKeep)) kept++;
    }
    if (kept == 0 || !context.mounted) return;
    percolateSay(
      context,
      books.length == 1
          ? l10n.percolateDownloadDone(books.single.$1.title)
          : l10n.percolateDownloadedCount(kept),
    );
  });
}

/// Emails a book to my Kindle, or saves a copy where the server can't.
Future<void> percolateToKindle(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book,
  PercolateFile ebook,
  String? kindleFrom,
) => percolateTry(context, () async {
  final l10n = context.l10n;
  final api = ref.read(percolateApiProvider);
  if (kindleFrom == null) {
    if (await saveForKindle(ref, book, ebook) && context.mounted) {
      percolateSay(context, l10n.percolateKindleSaved);
    }
    return;
  }
  if (await api.kindleAddress() == null) {
    if (!context.mounted || !await percolateAskKindle(context, api)) return;
  }
  await api.sendToKindle(ebook.id);
  if (context.mounted) {
    percolateSay(context, l10n.percolateKindleOnItsWay(kindleFrom));
  }
});

/// Asks a friend to read a book alongside me.
Future<void> percolateReadTogether(
  BuildContext context,
  PercolateApi api,
  PercolateBook book,
) => percolateTry(context, () async {
  final l10n = context.l10n;
  final friends = [
    for (final f in await api.friends())
      if (f.accepted) f,
  ];
  if (!context.mounted) return;
  if (friends.isEmpty) return percolateSay(context, l10n.percolateNoFriends);
  final friend = await percolatePick<String>(context, [
    for (final f in friends) (f.id, f.name),
  ], title: l10n.percolateReadTogether);
  if (friend == null) return;
  await api.startTandem(book.id, friend);
  if (context.mounted) percolateSay(context, l10n.percolateRequestSent);
});

/// Starts listening to the book playing now with others, or reopens the
/// session that is running.
Future<void> percolateListenTogether(
  BuildContext context,
  WidgetRef ref,
) async {
  final jam = ref.read(percolateJamProvider);
  if (jam.id.value == null) {
    final l10n = context.l10n;
    var hostOnly = false;
    final go = await percolateSheet<bool>(
      context,
      (context) => StatefulBuilder(
        builder: (context, set) => PercolateSheet(
          title: l10n.percolateListenTogether,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                title: Text(l10n.percolateOnlyIControl),
                value: hostOnly,
                onChanged: (v) => set(() => hostOnly = v),
              ),
              const SizedBox(height: 12),
              PercolateMainButton(
                label: l10n.percolateStartTogether,
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
          ),
        ),
      ),
    );
    if (go != true || !context.mounted) return;
    if (!await percolateTry(context, () => jam.start(hostOnly: hostOnly))) {
      return;
    }
  }
  if (context.mounted) await showPercolateJamSheet(context, ref);
}

/// Plays a book, unless it is playing, and starts a session for it.
Future<void> percolateListenWithOthers(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book,
) async {
  final player = ref.read(percolatePlayerProvider);
  if (player.book.value?.id != book.id) {
    await percolateListen(context, ref, book);
  }
  if (context.mounted && player.book.value?.id == book.id) {
    await percolateListenTogether(context, ref);
  }
}

/// Listen or read with others. [playing] when this book is in the player.
Future<void> percolateTogetherMenu(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book, {
  bool playing = false,
}) {
  final l10n = context.l10n;
  return percolateMenu(context, l10n.percolateTogether, [
    if (book.hasAudio || playing)
      (
        l10n.percolateListenTogether,
        () => percolateListenWithOthers(context, ref, book),
      ),
    if (book.workId != null)
      (
        l10n.percolateReadTogether,
        () => percolateReadTogether(
          context,
          ref.read(percolateApiProvider),
          book,
        ),
      ),
  ]);
}

/// Resume, or Pause while this book is the one playing.
class PercolatePlayButton extends ConsumerStatefulWidget {
  const PercolatePlayButton({
    required this.book,
    required this.started,
    this.parts,
    super.key,
  });

  final PercolateBook book;

  /// Whether some of it has been heard already.
  final bool started;
  final PercolateParts? parts;

  @override
  ConsumerState<PercolatePlayButton> createState() =>
      _PercolatePlayButtonState();
}

class _PercolatePlayButtonState extends ConsumerState<PercolatePlayButton> {
  bool _busy = false;

  Future<void> _play() async {
    setState(() => _busy = true);
    final player = ref.read(percolatePlayerProvider);
    final desk = ref.read(percolateDeskProvider);
    await percolateListen(context, ref, widget.book, parts: widget.parts);
    // on to the player, once it has this book
    if (player.book.value?.id == widget.book.id) desk.player?.call();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final player = ref.read(percolatePlayerProvider);
    return ListenableBuilder(
      listenable: Listenable.merge([player.book, player.starting]),
      builder: (context, _) {
        final starting = _busy || player.starting.value == widget.book.id;
        if (player.book.value?.id != widget.book.id) {
          return PercolateMainButton(
            icon: Icons.play_arrow,
            label: widget.started ? l10n.percolateResume : l10n.percolateListen,
            busy: starting,
            onPressed: starting ? null : _play,
          );
        }
        final handler = ref.read(audioHandlerProvider);
        return StreamBuilder(
          stream: handler.playbackState,
          builder: (context, snapshot) {
            final playing = snapshot.data?.playing ?? false;
            return PercolateMainButton(
              icon: playing ? Icons.pause : Icons.play_arrow,
              label: playing ? l10n.percolatePause : l10n.percolateResume,
              busy: starting || percolateWaiting(snapshot.data),
              onPressed: () =>
                  unawaited(playing ? handler.pause() : handler.play()),
            );
          },
        );
      },
    );
  }
}

/// Whether sound has been asked for and isn't there yet.
bool percolateWaiting(PlaybackState? state) =>
    (state?.playing ?? false) &&
    (state!.processingState == AudioProcessingState.loading ||
        state.processingState == AudioProcessingState.buffering);

/// The books whose own play button is on screen now, so the mini player
/// doesn't show the same book twice.
// Not disposed: buttons still take themselves off it as the app closes.
final percolateOnScreen = Provider<ValueNotifier<Map<Object, String>>>(
  (ref) => ValueNotifier(const {}),
);

/// Wraps a book's own play button and notices when it scrolls away or another
/// page covers it.
class PercolateSpot extends ConsumerStatefulWidget {
  const PercolateSpot({required this.book, required this.child, super.key});

  final String book;
  final Widget child;

  @override
  ConsumerState<PercolateSpot> createState() => _PercolateSpotState();
}

class _PercolateSpotState extends ConsumerState<PercolateSpot> {
  final _key = Object();
  late final _shown = ref.read(percolateOnScreen);
  ScrollPosition? _scroll;
  bool _current = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the other tabs are kept, unseen
    _current =
        (ModalRoute.of(context)?.isCurrent ?? true) && Visibility.of(context);
    final scroll = Scrollable.maybeOf(context)?.position;
    if (scroll != _scroll) {
      _scroll?.removeListener(_check);
      _scroll = scroll?..addListener(_check);
    }
    _later();
  }

  @override
  void didUpdateWidget(PercolateSpot old) {
    super.didUpdateWidget(old);
    _later();
  }

  void _later() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());

  void _check() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    _set(_current && bottom > 90);
  }

  void _set(bool on) {
    if (on == (_shown.value[_key] == widget.book)) return;
    _shown.value = on
        ? {..._shown.value, _key: widget.book}
        : ({..._shown.value}..remove(_key));
  }

  @override
  void dispose() {
    _scroll?.removeListener(_check);
    // told after this frame: others may be building now
    final shown = _shown, key = _key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (shown.value.containsKey(key)) {
        shown.value = {...shown.value}..remove(key);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
