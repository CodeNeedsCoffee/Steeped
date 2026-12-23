import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_handler_provider.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_jam.dart';
import 'percolate_player.dart';
import 'percolate_providers.dart';
import 'percolate_reader.dart';
import 'percolate_readers.dart';
import 'percolate_switch.dart';
import 'percolate_widgets.dart';

/// Downloads under way: book id to how much of it has arrived.
final percolateDownloading = ValueNotifier<Map<String, double>>(const {});

void percolateSay(BuildContext context, String text) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// Runs one thing someone asked for, and says so if it goes wrong. Returns
/// whether it worked.
Future<bool> percolateTry(
  BuildContext context,
  Future<void> Function() action,
) async {
  final wentWrong = context.l10n.percolateWentWrong;
  try {
    await action();
    return true;
  } on PercolateException catch (e) {
    if (context.mounted) percolateSay(context, e.message);
  } catch (_) {
    if (context.mounted) percolateSay(context, wentWrong);
  }
  return false;
}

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

  /// Lent by whoever is listening with me: streaming only.
  late final lent = files.any((f) => f.lent);
}

/// A book's files, or the downloaded ones without a connection.
Future<PercolateParts> percolateParts(WidgetRef ref, PercolateBook book) async {
  final kept = await ref.read(percolateDownloadsProvider).find(book.id);
  try {
    return PercolateParts(
      await ref.read(percolateApiProvider).files(book.id),
      kept: kept != null,
    );
  } on PercolateException catch (e) {
    if (kept == null || e.status != null) rethrow;
    return PercolateParts(kept.files, kept: true);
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

Future<void> percolateDownload(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book,
  PercolateParts parts,
) async {
  if (percolateDownloading.value.containsKey(book.id)) return;
  final done = context.l10n.percolateDownloadDone(book.title);
  void at(double p) =>
      percolateDownloading.value = {...percolateDownloading.value, book.id: p};
  at(0);
  await percolateTry(context, () async {
    try {
      await ref
          .read(percolateDownloadsProvider)
          .download(book, parts.audio, onProgress: at);
      if (context.mounted) percolateSay(context, done);
    } finally {
      percolateDownloading.value = {...percolateDownloading.value}
        ..remove(book.id);
    }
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
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          title: Text(l10n.percolateListenTogether),
          content: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.percolateOnlyIControl),
            value: hostOnly,
            onChanged: (v) => set(() => hostOnly = v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.percolateStartTogether),
            ),
          ],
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
    await percolateListen(context, ref, widget.book, parts: widget.parts);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ValueListenableBuilder(
      valueListenable: ref.read(percolatePlayerProvider).book,
      builder: (context, loaded, _) {
        if (loaded?.id != widget.book.id) {
          return PercolateMainButton(
            icon: Icons.play_arrow,
            label: widget.started ? l10n.percolateResume : l10n.percolateListen,
            onPressed: _busy ? null : _play,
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
              onPressed: () =>
                  unawaited(playing ? handler.pause() : handler.play()),
            );
          },
        );
      },
    );
  }
}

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
