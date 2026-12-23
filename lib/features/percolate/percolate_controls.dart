import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_handler_provider.dart';
import '../../core/patch_icons.dart';
import '../../core/theme/bookcase.dart';
import '../../core/utils/format_duration.dart';
import '../../l10n/l10n.dart';
import 'percolate_actions.dart';
import 'percolate_api.dart';
import 'percolate_icons.dart';
import 'percolate_jam.dart';
import 'percolate_player.dart';
import 'percolate_providers.dart';
import 'percolate_widgets.dart';

/// 1:02:03, or 2:03 under an hour.
String percolateClock(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final seconds = two(d.inSeconds % 60);
  return d.inHours > 0
      ? '${d.inHours}:${two(d.inMinutes % 60)}:$seconds'
      : '${d.inMinutes}:$seconds';
}

/// 1.0×, 1.25×.
String _times(double v) =>
    '${v * 10 == (v * 10).roundToDouble() ? v.toStringAsFixed(1) : v}×';

/// Rebuilds as the place in the book moves.
class _Place extends ConsumerWidget {
  const _Place(this.builder);

  final Widget Function(BuildContext context, PercolatePlayer player) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) => StreamBuilder(
    stream: ref.read(audioHandlerProvider).globalPositionStream,
    builder: (context, _) =>
        builder(context, ref.read(percolatePlayerProvider)),
  );
}

/// Rebuilds when playing starts or stops.
class _Playing extends ConsumerWidget {
  const _Playing(this.builder);

  final Widget Function(bool playing, VoidCallback toggle) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final handler = ref.read(audioHandlerProvider);
    return StreamBuilder(
      stream: handler.playbackState,
      builder: (context, snapshot) {
        final playing = snapshot.data?.playing ?? false;
        return builder(
          playing,
          () => unawaited(playing ? handler.pause() : handler.play()),
        );
      },
    );
  }
}

Widget _skip(BuildContext context, WidgetRef ref, {required bool back}) =>
    IconButton(
      tooltip: back
          ? context.l10n.percolateBack
          : context.l10n.percolateForward,
      iconSize: 28,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: Transform.flip(flipX: !back, child: const Icon(Icons.replay)),
      onPressed: back
          ? ref.read(audioHandlerProvider).rewind
          : ref.read(audioHandlerProvider).fastForward,
    );

/// The cover, title and chapter of the book playing.
class _Now extends StatelessWidget {
  const _Now({required this.api, required this.book, required this.onTap});

  final PercolateApi api;
  final PercolateBook book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    hint: context.l10n.percolateOpenPlayer,
    child: InkWell(
      onTap: onTap,
      child: Row(
        children: [
          PercolateThumb(
            size: 44,
            child: PercolateCover(api: api, book: book, label: false),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                _Place((context, player) {
                  final i = player.chapter;
                  return i < 0
                      ? const SizedBox.shrink()
                      : Text(
                          player.chapters[i].$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: percolateSoft(context),
                        );
                }),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The book playing, above the tabs. It stays away while the same book's own
/// play button is on screen.
class PercolateMini extends ConsumerWidget {
  const PercolateMini({required this.onOpen, super.key});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.read(percolatePlayerProvider);
    final shown = ref.read(percolateOnScreen);
    return ListenableBuilder(
      listenable: Listenable.merge([player.book, shown]),
      builder: (context, _) {
        final book = player.book.value;
        if (book == null || shown.value.containsValue(book.id)) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 2),
          child: Row(
            children: [
              Expanded(
                child: _Now(
                  api: ref.read(percolateApiProvider),
                  book: book,
                  onTap: onOpen,
                ),
              ),
              _skip(context, ref, back: true),
              _Playing(
                (playing, toggle) => IconButton(
                  tooltip: playing
                      ? context.l10n.percolatePause
                      : context.l10n.percolatePlay,
                  iconSize: 28,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                  onPressed: toggle,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The player along the bottom of a tablet.
class PercolatePlayerBar extends ConsumerWidget {
  const PercolatePlayerBar({required this.onOpen, super.key});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.read(percolatePlayerProvider);
    return ValueListenableBuilder(
      valueListenable: player.book,
      builder: (context, book, _) {
        if (book == null) return const SizedBox.shrink();
        return PercolateDock(
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: LayoutBuilder(
                builder: (context, box) {
                  final now = _Now(
                    api: ref.read(percolateApiProvider),
                    book: book,
                    onTap: onOpen,
                  );
                  final roomy =
                      box.maxWidth > 660 && !percolateLargeText(context);
                  return Row(
                    children: [
                      if (roomy)
                        SizedBox(width: 240, child: now)
                      else
                        Expanded(child: now),
                      const SizedBox(width: 8),
                      _skip(context, ref, back: true),
                      _Playing(
                        (playing, toggle) => IconButton(
                          tooltip: playing
                              ? context.l10n.percolatePause
                              : context.l10n.percolatePlay,
                          iconSize: 30,
                          icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                          onPressed: toggle,
                        ),
                      ),
                      _skip(context, ref, back: false),
                      if (roomy) ...[
                        const SizedBox(width: 8),
                        const Expanded(child: _Scrubber(inline: true)),
                        _SpeedButton(
                          (label, choose) => TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: Theme.of(
                                context,
                              ).colorScheme.onSurface,
                            ),
                            onPressed: choose,
                            child: Text(label),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Where in the chapter, to drag, with the times around it.
class _Scrubber extends ConsumerStatefulWidget {
  const _Scrubber({this.inline = false});

  /// Times at the ends of the line instead of under it.
  final bool inline;

  @override
  ConsumerState<_Scrubber> createState() => _ScrubberState();
}

class _ScrubberState extends ConsumerState<_Scrubber> {
  /// Where the thumb is while being dragged, and the chapter it is in.
  double? _drag;
  (Duration, Duration)? _held;

  @override
  Widget build(BuildContext context) => _Place((context, player) {
    final stretch = _held ?? player.stretch;
    if (stretch == null) return const SizedBox(height: 48);
    final (from, to) = stretch;
    final length = (to - from).inMilliseconds.toDouble();
    final at = (_drag ?? (player.position - from).inMilliseconds.toDouble())
        .clamp(0.0, length);
    Duration ms(double v) => Duration(milliseconds: v.round());
    final theme = Theme.of(context);
    final bookcase = percolateBookcase(context);
    final numbers = percolateSoft(
      context,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final passed = Text(percolateClock(ms(at)), style: numbers);
    final toGo = '-${percolateClock(ms(length - at))}';
    final left = Text(toGo, style: numbers);
    final slider = SliderTheme(
      data: SliderThemeData(
        trackHeight: bookcase ? 9 : 6,
        activeTrackColor: bookcase
            ? const Color(0xFFCFA251)
            : theme.colorScheme.primary,
        inactiveTrackColor: bookcase
            ? const Color(0x73000000)
            : theme.colorScheme.onSurface.withValues(alpha: 0.14),
        thumbColor: bookcase ? Bookcase.brassLight : theme.colorScheme.primary,
        overlayColor: theme.colorScheme.primary.withValues(alpha: 0.12),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
        trackShape: const _FullTrack(),
      ),
      child: Slider(
        value: at,
        max: length,
        semanticFormatterCallback: (v) => percolateClock(ms(v)),
        onChangeStart: (_) => _held = stretch,
        onChanged: (v) => setState(() => _drag = v),
        onChangeEnd: (v) async {
          await player.seek(from + ms(v));
          if (mounted) setState(() => _held = _drag = null);
        },
      ),
    );
    if (widget.inline) {
      return Row(
        spacing: 10,
        children: [
          passed,
          // a slider takes all the height it is offered
          Expanded(child: SizedBox(height: 48, child: slider)),
          left,
        ],
      );
    }
    final rest = player.total! - from - ms(at);
    final large = percolateLargeText(context);
    final inBook = Text(
      context.l10n.percolateLeftInBook(
        formatDurationText(context.l10n, rest.inSeconds.toDouble()),
      ),
      textAlign: TextAlign.center,
      style: numbers,
    );
    return Column(
      children: [
        slider,
        Row(
          children: [
            passed,
            Expanded(child: large ? const SizedBox.shrink() : inBook),
            left,
          ],
        ),
        if (large) inBook,
      ],
    );
  });
}

/// A track as wide as the slider itself, in line with the text under it.
class _FullTrack extends RoundedRectSliderTrackShape {
  const _FullTrack();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final height = sliderTheme.trackHeight ?? 6;
    return Rect.fromLTWH(
      offset.dx,
      offset.dy + (parentBox.size.height - height) / 2,
      parentBox.size.width,
      height,
    );
  }
}

/// Shows the speed and chooses another.
class _SpeedButton extends ConsumerStatefulWidget {
  const _SpeedButton(this.builder);

  final Widget Function(String label, VoidCallback choose) builder;

  @override
  ConsumerState<_SpeedButton> createState() => _SpeedButtonState();
}

class _SpeedButtonState extends ConsumerState<_SpeedButton> {
  static const _speeds = [0.8, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0];

  @override
  Widget build(BuildContext context) {
    final player = ref.read(percolatePlayerProvider);
    return widget.builder(_times(player.speed), () async {
      final to = await percolatePick<double>(
        context,
        [for (final v in _speeds) (v, _times(v))],
        current: player.speed,
        title: context.l10n.playbackSpeed,
      );
      if (to == null) return;
      await player.setSpeed(to);
      if (mounted) setState(() {});
    });
  }
}

/// The book playing, on a page of its own.
class PercolatePlayerScreen extends ConsumerStatefulWidget {
  const PercolatePlayerScreen({required this.onBook, super.key});

  /// Opens the page of the book playing.
  final void Function(PercolateBook) onBook;

  @override
  ConsumerState<PercolatePlayerScreen> createState() =>
      _PercolatePlayerScreenState();
}

class _PercolatePlayerScreenState extends ConsumerState<PercolatePlayerScreen> {
  PercolatePlayer get _player => ref.read(percolatePlayerProvider);

  Future<void> _chapters() async {
    final now = _player.chapter;
    final at = await showModalBottomSheet<Duration>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _ChapterList(chapters: _player.chapters, now: now),
    );
    if (at != null) await _player.seek(at);
  }

  Future<void> _bookmark() async {
    final l10n = context.l10n;
    try {
      await _player.addBookmark();
      if (mounted) percolateSay(context, l10n.bookmarkAdded);
    } on PercolateException {
      if (mounted) percolateSay(context, l10n.failedToAddBookmark);
    }
  }

  Future<void> _sleep(int? minutes) async {
    final l10n = context.l10n;
    final to = await percolatePick<int>(
      context,
      [
        for (final m in const [15, 30, 45, 60]) (m, l10n.minutes(m)),
        if (minutes != null) (0, l10n.cancelTimer),
      ],
      current: minutes,
      title: l10n.sleepTimer,
    );
    if (to != null) _player.sleep(to == 0 ? null : to);
  }

  void _more(PercolateBook book, {required bool together}) {
    final l10n = context.l10n;
    unawaited(
      percolateMenu(context, book.title, [
        (
          l10n.percolateAboutBook,
          () {
            Navigator.pop(context);
            widget.onBook(book);
          },
        ),
        if (together) (l10n.addBookmarkAtCurrentPosition, _bookmark),
        (
          l10n.bookmarks,
          () async {
            final at = await Navigator.of(context).push(
              MaterialPageRoute<Duration>(
                builder: (_) => PercolateBookmarksScreen(
                  api: ref.read(percolateApiProvider),
                  book: book,
                ),
              ),
            );
            if (at != null) await _player.seek(at);
          },
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final jam = ref.read(percolateJamProvider);
    return ListenableBuilder(
      listenable: Listenable.merge([
        _player.book,
        _player.trouble,
        _player.sleepMinutes,
        jam.id,
        jam.people,
      ]),
      builder: (context, _) {
        final book = _player.book.value;
        if (book == null) return const Scaffold(appBar: PercolateBar());
        final together = jam.id.value != null;
        final minutes = _player.sleepMinutes.value;
        return Scaffold(
          appBar: PercolateBar(
            actions: [
              if (!_player.lent)
                IconButton(
                  tooltip: l10n.percolateTogether,
                  icon: const PatchIcon(PercolateIcons.people),
                  onPressed: () =>
                      percolateTogetherMenu(context, ref, book, playing: true),
                ),
              IconButton(
                tooltip: l10n.percolateMore,
                icon: const Icon(Icons.more_vert),
                onPressed: () => _more(book, together: together),
              ),
            ],
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                final side = [
                  box.maxWidth - 52,
                  box.maxHeight * 0.44,
                  380.0,
                ].reduce((a, b) => a < b ? a : b);
                return SingleChildScrollView(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: box.maxHeight,
                        maxWidth: 520,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          spacing: 14,
                          children: [
                            if (together) _Company(jam: jam),
                            SizedBox.square(
                              dimension: side < 120 ? 120 : side,
                              child: PercolateBound(
                                child: PercolateCover(
                                  api: ref.read(percolateApiProvider),
                                  book: book,
                                ),
                              ),
                            ),
                            Column(
                              children: [
                                _Place((context, player) {
                                  final i = player.chapter;
                                  return Column(
                                    children: [
                                      Text(
                                        i < 0
                                            ? book.title
                                            : player.chapters[i].$1,
                                        textAlign: TextAlign.center,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge!
                                            .copyWith(
                                              fontSize: 19,
                                              height: 1.25,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      Text(
                                        i < 0 ? book.authors : book.title,
                                        textAlign: TextAlign.center,
                                        style: percolateSoft(
                                          context,
                                        ).copyWith(fontSize: 15),
                                      ),
                                    ],
                                  );
                                }),
                                const SizedBox(height: 8),
                                const _Scrubber(),
                              ],
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _skip(context, ref, back: true),
                                _Playing(
                                  (playing, toggle) => PercolateRound(
                                    icon: playing
                                        ? Icons.pause
                                        : Icons.play_arrow,
                                    label: playing
                                        ? l10n.percolatePause
                                        : l10n.percolatePlay,
                                    onPressed: toggle,
                                  ),
                                ),
                                _skip(context, ref, back: false),
                              ],
                            ),
                            if (together) const _Reactions(),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _SpeedButton(
                                    (label, choose) => PercolateControl(
                                      words: label,
                                      label: l10n.percolateSpeed,
                                      semantics:
                                          '${l10n.playbackSpeed}, $label',
                                      onTap: choose,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: PercolateControl(
                                    icon: minutes == null
                                        ? Icons.bedtime_outlined
                                        : Icons.bedtime,
                                    label: minutes == null
                                        ? l10n.percolateSleep
                                        : l10n.minutes(minutes),
                                    semantics: [
                                      l10n.sleepTimer,
                                      if (minutes != null)
                                        l10n.minutes(minutes),
                                    ].join(', '),
                                    onTap: () => _sleep(minutes),
                                  ),
                                ),
                                if (_player.chapters.isNotEmpty)
                                  Expanded(
                                    child: PercolateControl(
                                      icon: Icons.list,
                                      label: l10n.chapters,
                                      onTap: _chapters,
                                    ),
                                  ),
                                Expanded(
                                  child: together
                                      ? _Chat(jam: jam)
                                      : PercolateControl(
                                          icon: Icons.bookmark_border,
                                          label: l10n.percolateBookmark,
                                          semantics:
                                              l10n.addBookmarkAtCurrentPosition,
                                          onTap: _bookmark,
                                        ),
                                ),
                              ],
                            ),
                            if (_player.trouble.value case final trouble?)
                              _Trouble(
                                trouble: trouble,
                                onRetry: _player.retry,
                              ),
                            if (_player.lent)
                              PercolateNote(
                                l10n.percolateLent,
                                margin: EdgeInsets.zero,
                              ),
                            if (_player.offline)
                              PercolateNote(
                                l10n.percolateOfflinePlaying,
                                margin: EdgeInsets.zero,
                              ),
                            if (!together && jam.endedByHost)
                              PercolateNote(
                                l10n.percolateHostEnded,
                                margin: EdgeInsets.zero,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _Trouble extends StatelessWidget {
  const _Trouble({required this.trouble, required this.onRetry});

  final PercolateTrouble trouble;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final full = trouble == PercolateTrouble.full;
    return PercolateCard(
      margin: EdgeInsets.zero,
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                full ? l10n.percolateFull : l10n.percolateStopped,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              full ? l10n.percolateFullBody : l10n.percolateStoppedBody,
              style: percolateSoft(context),
            ),
            TextButton(
              onPressed: () => percolateTry(context, onRetry),
              child: Text(l10n.percolateTryAgain),
            ),
          ],
        ),
      ),
    );
  }
}

/// Who is listening along.
class _Company extends ConsumerWidget {
  const _Company({required this.jam});

  final PercolateJam jam;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final here = [
      for (final (name, joined) in jam.people.value)
        if (joined) name,
    ];
    return MergeSemantics(
      child: InkWell(
        onTap: () => showPercolateJamSheet(context, ref),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final name in here.take(5))
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 4),
                  child: PercolateAvatar(name, size: 32),
                ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  context.l10n.percolateTogetherNow,
                  semanticsLabel: [
                    context.l10n.percolateTogetherNow,
                    ...here,
                  ].join(', '),
                  style: percolateSoft(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Reactions extends ConsumerWidget {
  const _Reactions();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      for (final r in percolateReactions)
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => percolateTry(
            context,
            () => ref.read(percolateJamProvider).say(reaction: r),
          ),
          child: Text(r, style: const TextStyle(fontSize: 24)),
        ),
    ],
  );
}

/// Opens the chat, counting what was said since it was last open.
class _Chat extends ConsumerStatefulWidget {
  const _Chat({required this.jam});

  final PercolateJam jam;

  @override
  ConsumerState<_Chat> createState() => _ChatState();
}

class _ChatState extends ConsumerState<_Chat> {
  Timer? _timer;
  int _count = 0;
  int? _seen;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _read());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    final jam = widget.jam.id.value;
    if (jam == null) return;
    try {
      final all = await ref.read(percolateApiProvider).jamMessages(jam);
      if (!mounted) return;
      setState(() {
        _count = all.length;
        _seen ??= _count;
      });
    } on PercolateException {
      // counted again in a moment
    }
  }

  @override
  Widget build(BuildContext context) => PercolateControl(
    patch: PercolateIcons.chat,
    label: context.l10n.percolateChat,
    count: (_count - (_seen ?? _count)).clamp(0, 99),
    onTap: () async {
      await showPercolateJamSheet(context, ref);
      await _read();
      if (mounted) setState(() => _seen = _count);
    },
  );
}

/// The chapters, opened at the one playing.
class _ChapterList extends StatelessWidget {
  const _ChapterList({required this.chapters, required this.now});

  final List<(String, Duration)> chapters;
  final int now;

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.6,
    maxChildSize: 0.95,
    builder: (context, scroll) => ListView.builder(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      itemCount: chapters.length + 1,
      itemBuilder: (context, row) {
        if (row == 0) {
          return PercolateHeading(
            context.l10n.chapters,
            padding: const EdgeInsets.only(bottom: 8),
          );
        }
        final i = row - 1;
        final (name, at) = chapters[i];
        return Semantics(
          selected: i == now,
          child: PercolateRow(
            title: name,
            bold: i == now,
            trailing: Text(percolateClock(at)),
            onTap: () => Navigator.pop(context, at),
          ),
        );
      },
    ),
  );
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
      appBar: PercolateBar(title: l10n.bookmarks),
      body: SafeArea(
        child: marks == null && _error == null
            ? const PercolateSkeleton()
            : percolateMeasure(
                ListView(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  children: [
                    if (_error != null) PercolateNote(_error!, error: true),
                    if (marks != null && marks.isEmpty)
                      PercolateNote(l10n.noBookmarksYet),
                    if (marks != null && marks.isNotEmpty)
                      PercolateRows(
                        children: [
                          for (final (id, at) in marks)
                            PercolateRow(
                              title: percolateClock(at),
                              onTap: () => Navigator.pop(context, at),
                              trailing: IconButton(
                                tooltip: l10n.deleteBookmarkTooltip,
                                icon: const Icon(Icons.close),
                                onPressed: () => _load(id),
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
}
