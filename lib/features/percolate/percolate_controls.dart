import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_handler_provider.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_jam.dart';
import 'percolate_player.dart';

/// The bar under the library while a Percolate book is loaded.
class PercolateControls extends ConsumerWidget {
  const PercolateControls({required this.player, super.key});

  final PercolatePlayer player;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ValueListenableBuilder(
    valueListenable: player.book,
    builder: (context, book, _) {
      if (book == null) return const SizedBox.shrink();
      final handler = ref.read(audioHandlerProvider);
      return StreamBuilder(
        stream: handler.playbackState,
        builder: (context, snapshot) {
          final playing = snapshot.data?.playing ?? false;
          final bar = ListTile(
            title: Text(
              book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: player.chapters.isEmpty
                ? null
                : StreamBuilder(
                    stream: handler.globalPositionStream,
                    builder: (context, _) {
                      final i = player.chapter;
                      return Text(
                        i < 0 ? '' : player.chapters[i].$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      );
                    },
                  ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: context.l10n.percolateBack,
                  icon: const Icon(Icons.replay),
                  onPressed: handler.rewind,
                ),
                IconButton(
                  tooltip: playing
                      ? context.l10n.percolatePause
                      : context.l10n.percolatePlay,
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                  onPressed: () =>
                      unawaited(playing ? handler.pause() : handler.play()),
                ),
                IconButton(
                  tooltip: context.l10n.percolateForward,
                  icon: Transform.flip(
                    flipX: true,
                    child: const Icon(Icons.replay),
                  ),
                  onPressed: handler.fastForward,
                ),
              ],
            ),
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const PercolateJamBar(),
              bar,
              _SeekBar(player: player),
              _Extras(player: player),
            ],
          );
        },
      );
    },
  );
}

/// 1:02:03, or 2:03 under an hour.
String percolateClock(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final seconds = two(d.inSeconds % 60);
  return d.inHours > 0
      ? '${d.inHours}:${two(d.inMinutes % 60)}:$seconds'
      : '${d.inMinutes}:$seconds';
}

class _SeekBar extends ConsumerStatefulWidget {
  const _SeekBar({required this.player});

  final PercolatePlayer player;

  @override
  ConsumerState<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<_SeekBar> {
  /// Where the thumb is while being dragged.
  double? _drag;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: ref.read(audioHandlerProvider).globalPositionStream,
    builder: (context, _) {
      final total = widget.player.total;
      if (total == null) return const SizedBox.shrink();
      final end = total.inMilliseconds.toDouble();
      final at = (_drag ?? widget.player.position.inMilliseconds.toDouble())
          .clamp(0.0, end);
      Duration ms(double v) => Duration(milliseconds: v.round());
      return Column(
        children: [
          Slider(
            value: at,
            max: end,
            semanticFormatterCallback: (v) => percolateClock(ms(v)),
            onChanged: (v) => setState(() => _drag = v),
            onChangeEnd: (v) async {
              await widget.player.seek(ms(v));
              if (mounted) setState(() => _drag = null);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(percolateClock(ms(at))),
                Text(percolateClock(total)),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _Extras extends ConsumerStatefulWidget {
  const _Extras({required this.player});

  final PercolatePlayer player;

  @override
  ConsumerState<_Extras> createState() => _ExtrasState();
}

class _ExtrasState extends ConsumerState<_Extras> {
  static const _speeds = [0.8, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0];

  static String _times(double v) =>
      '${v == v.roundToDouble() ? v.round() : v}×';

  Future<void> _chapters() async {
    final player = widget.player;
    final now = player.chapter;
    final at = await showModalBottomSheet<Duration>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          for (final (i, c) in player.chapters.indexed)
            ListTile(
              selected: i == now,
              title: Text(c.$1),
              trailing: Text(percolateClock(c.$2)),
              onTap: () => Navigator.pop(context, c.$2),
            ),
        ],
      ),
    );
    if (at != null) await player.seek(at);
  }

  Future<void> _bookmark() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    try {
      await widget.player.addBookmark();
      messenger.showSnackBar(SnackBar(content: Text(l10n.bookmarkAdded)));
    } on PercolateException {
      messenger.showSnackBar(SnackBar(content: Text(l10n.failedToAddBookmark)));
    }
  }

  /// Starts a shared session, or reopens the one running.
  Future<void> _together() async {
    final jam = ref.read(percolateJamProvider);
    if (jam.id.value == null) {
      final l10n = context.l10n;
      final messenger = ScaffoldMessenger.of(context);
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
                child: Text(
                  MaterialLocalizations.of(context).cancelButtonLabel,
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l10n.percolateStartTogether),
              ),
            ],
          ),
        ),
      );
      if (go != true) return;
      try {
        await jam.start(hostOnly: hostOnly);
      } on PercolateException catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
        return;
      }
    }
    if (mounted) await showPercolateJamSheet(context, ref);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final player = widget.player;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        PopupMenuButton<double>(
          tooltip: l10n.playbackSpeed,
          onSelected: (v) async {
            await player.setSpeed(v);
            if (mounted) setState(() {});
          },
          itemBuilder: (_) => [
            for (final v in _speeds)
              PopupMenuItem(value: v, child: Text(_times(v))),
          ],
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(_times(player.speed)),
          ),
        ),
        ValueListenableBuilder(
          valueListenable: player.sleepMinutes,
          builder: (context, minutes, _) => PopupMenuButton<int>(
            tooltip: l10n.sleepTimer,
            icon: Icon(
              minutes == null ? Icons.bedtime_outlined : Icons.bedtime,
            ),
            onSelected: (v) => player.sleep(v == 0 ? null : v),
            itemBuilder: (_) => [
              for (final m in const [15, 30, 45, 60])
                PopupMenuItem(value: m, child: Text(l10n.minutes(m))),
              if (minutes != null)
                PopupMenuItem(value: 0, child: Text(l10n.cancelTimer)),
            ],
          ),
        ),
        if (player.chapters.isNotEmpty)
          IconButton(
            tooltip: l10n.chapters,
            icon: const Icon(Icons.list),
            onPressed: _chapters,
          ),
        IconButton(
          tooltip: l10n.percolateListenTogether,
          icon: const Icon(Icons.podcasts),
          onPressed: _together,
        ),
        IconButton(
          tooltip: l10n.addBookmarkAtCurrentPosition,
          icon: const Icon(Icons.bookmark_border),
          onPressed: _bookmark,
        ),
      ],
    );
  }
}

/// A book's audio bookmarks. Closes with the place chosen.
class PercolateBookmarksScreen extends StatefulWidget {
  const PercolateBookmarksScreen({
    required this.api,
    required this.book,
    super.key,
  });

  final PercolateApi api;
  final PercolateBook book;

  @override
  State<PercolateBookmarksScreen> createState() =>
      _PercolateBookmarksScreenState();
}

class _PercolateBookmarksScreenState extends State<PercolateBookmarksScreen> {
  List<(String, Duration)>? _marks;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load([String? remove]) async {
    try {
      if (remove != null) await widget.api.removeNote('bookmarks', remove);
      final rows = await widget.api.notes(
        'bookmarks',
        'id,position_ms',
        widget.book.id,
      );
      final marks = [
        for (final r in rows)
          if (r['position_ms'] case final int ms)
            (r['id'] as String, Duration(milliseconds: ms)),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
      if (mounted) {
        setState(() {
          _marks = marks;
          _error = null;
        });
      }
    } on PercolateException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final marks = _marks;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.bookmarks)),
      body: SafeArea(
        child: ListView(
          children: [
            if (_error != null) ListTile(title: Text(_error!)),
            if (marks == null && _error == null)
              const Center(child: CircularProgressIndicator()),
            if (marks != null && marks.isEmpty)
              ListTile(title: Text(l10n.noBookmarksYet)),
            for (final (id, at) in marks ?? const <(String, Duration)>[])
              ListTile(
                title: Text(percolateClock(at)),
                onTap: () => Navigator.pop(context, at),
                trailing: IconButton(
                  tooltip: l10n.deleteBookmarkTooltip,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _load(id),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
