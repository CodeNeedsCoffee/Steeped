import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/utils/format_duration.dart';
import '../../l10n/l10n.dart';
import 'percolate_profile.dart';
import 'percolate_api.dart';
import 'percolate_browse.dart';
import 'percolate_book_menu.dart';
import 'percolate_desk.dart';
import 'percolate_hero.dart';
import 'percolate_list.dart';
import 'percolate_paper.dart';
import 'percolate_releases.dart';
import 'percolate_social.dart';
import 'percolate_titles.dart';
import 'percolate_widgets.dart';

/// Home's sections, in their usual order.
const percolateSections = [
  'continue',
  'next',
  'new',
  'recent',
  'wishes',
  'friends',
];

/// The chosen order, with any section not mentioned keeping its usual place
/// at the end. What to read next follows what to carry on with, wherever an
/// order from before there was a list put that.
List<String> percolateSectionOrder(List<String> chosen) {
  final order = [
    ...chosen.where(percolateSections.contains),
    ...percolateSections.where((s) => !chosen.contains(s)),
  ];
  if (!chosen.contains('next')) {
    order.remove('next');
    order.insert(order.indexOf('continue') + 1, 'next');
  }
  return order;
}

String _sectionName(AppLocalizations l10n, String section) => switch (section) {
  'continue' => l10n.percolateContinue,
  'next' => l10n.percolateNextUp,
  'new' => l10n.percolateNewForYou,
  'recent' => l10n.percolateRecentlyAdded,
  'wishes' => l10n.percolateWishes,
  _ => l10n.percolateFriendsReading,
};

/// How much of a book is left, or how far in when its length isn't known.
String percolateLeft(
  AppLocalizations l10n,
  PercolateBook book,
  double percent,
) => percolatePaperPages(book) != null
    ? l10n.percolatePageOf(
        percolatePageAt(percent, percolatePaperPages(book)!),
        percolatePaperPages(book)!,
      )
    : book.duration == Duration.zero
    ? l10n.percolatePercent(percent.round())
    : l10n.percolateTimeLeft(
        formatDurationText(
          l10n,
          book.duration.inSeconds * (1 - percent / 100).clamp(0.0, 1.0),
        ),
      );

typedef _Home = ({
  ({List<String> order, Set<String> hidden}) choices,
  List<PercolateReading> mine,
  List<String> next,
  List<PercolateReading> friends,
  List<PercolateWish> wishes,
  List<PercolateRelease> releases,
  (int, int)? chapter,
});

/// What to carry on with, and what's new.
class PercolateHome extends StatelessWidget {
  const PercolateHome({
    required this.api,
    required this.books,
    required this.onOpen,
    this.onRefresh,
    this.onBrowse,
    this.above = const [],
    this.offline = false,
    this.kept,
    this.keep,
    super.key,
  });

  /// The server's answers from last time, and where to note them for next.
  final Future<Map<String, Object?>> Function()? kept;
  final void Function(Map<String, Object?>)? keep;

  final PercolateApi api;
  final List<PercolateBook> books;

  /// Opens a book's page, and ends when it closes.
  final FutureOr<void> Function(PercolateBook) onOpen;

  /// Reads the books again when Home is pulled down.
  final Future<void> Function()? onRefresh;

  /// Goes to the library.
  final VoidCallback? onBrowse;

  /// Notes shown before anything else.
  final List<Widget> above;

  /// Only downloaded books are there, and nothing can be asked of the server.
  final bool offline;

  Future<_Home> _load() async {
    final mine = <PercolateReading>[];
    for (final r in await api.myReading()) {
      // listening and reading are kept apart: the latest is where I am
      if (!mine.any((m) => m.book == r.book)) mine.add(r);
    }
    final byId = {for (final b in books) b.id: b};
    final top = _going(mine, byId).firstOrNull;
    final follows = await api.follows();
    return (
      choices: await api.homeChoices(),
      mine: mine,
      next: await _next(),
      friends: await api.friendsReading(),
      wishes: await api.wishes(),
      releases: await api.releases(follows),
      chapter: top != null && byId[top.book]!.hasAudio
          ? await api.chapterNow(top.book)
          : null,
    );
  }

  Future<_Home> _loadAndKeep() async {
    final answers = <String, Object?>{};
    final data = await api.remembering(answers, _load);
    keep?.call(answers);
    return data;
  }

  /// My to-be-read list. Home does without it when it can't be read.
  Future<List<String>> _next() async {
    try {
      return (await api.toBeRead())?.books ?? const [];
    } on PercolateException {
      return const [];
    }
  }

  /// The titles I am in, each once: in the copy I used last.
  static Iterable<PercolateReading> _going(
    List<PercolateReading> mine,
    Map<String, PercolateBook> books,
  ) {
    final seen = <String>{};
    return [
      for (final r in mine)
        if (books[r.book] case final b?
            when seen.add(b.workId ?? b.id) && !r.finished && r.percent > 0)
          r,
    ];
  }

  /// Each title once, where its latest copy came in.
  List<PercolateBook> _newest(PercolateTitles titles) => titles.once(
    [...books]..sort(
      (a, b) => (b.addedAt ?? DateTime(0)).compareTo(a.addedAt ?? DateTime(0)),
    ),
  );

  @override
  Widget build(BuildContext context) => offline
      ? RefreshIndicator(
          edgeOffset: MediaQuery.paddingOf(context).top,
          onRefresh: onRefresh ?? () async {},
          child: _offline(context),
        )
      : PercolateLoaded<_Home>(
          onPull: onRefresh,
          load: _loadAndKeep,
          kept: kept == null
              ? null
              : () async => api.replaying(await kept!(), _load),
          again: percolateDesk(context)?.changes,
          waiting: const PercolateSkeleton(shelves: true),
          builder: _page,
        );

  EdgeInsets _padding(BuildContext context) =>
      MediaQuery.paddingOf(context) +
      const EdgeInsets.only(top: 12, bottom: 24);

  Widget _offline(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: _padding(context),
      children: [
        PercolateHeading(l10n.percolateDownloadedHeading),
        PercolateShelfRow(
          children: [
            for (final b in books)
              PercolateTile(
                api: api,
                book: b,
                caption: b.duration == Duration.zero
                    ? b.title
                    : formatDurationText(l10n, b.duration.inSeconds.toDouble()),
                onTap: () => onOpen(b),
              ),
          ],
        ),
      ],
    );
  }

  Widget _page(
    BuildContext context,
    _Home data,
    Future<void> Function(Future<void> Function()) act,
  ) {
    final l10n = context.l10n;
    final byId = {for (final b in books) b.id: b};
    final titles = PercolateTitles(
      books,
      recent: [for (final r in data.mine) r.book],
    );
    final started = titles.withCopies([for (final r in data.mine) r.book]);
    final going = _going(data.mine, byId).toList();
    final top = going.firstOrNull;
    final dates = MaterialLocalizations.of(context);
    final wide = MediaQuery.sizeOf(context).width >= percolateWide;

    Future<void> open(PercolateBook b) async {
      await onOpen(b);
      // it may have been read on, renamed or deleted there
      if (context.mounted) await act(() async {});
    }

    /// Its menu opens when it is held down.
    Widget held(PercolateBook b, Widget child) =>
        PercolateHold(book: b, onOpen: () => open(b), child: child);

    Widget thumb(PercolateBook? b, [String title = '']) => PercolateThumb(
      child: b == null
          ? PercolateNoCover(title: title, label: false)
          : PercolateCover(api: api, book: b, label: false),
    );

    Widget? section(String name) {
      switch (name) {
        case 'continue':
          if (going.length < 2) return null;
          return PercolateShelfRow(
            children: [
              for (final r in going.skip(1).take(10))
                held(
                  byId[r.book]!,
                  PercolateTile(
                    api: api,
                    book: byId[r.book]!,
                    caption: percolateLeft(l10n, byId[r.book]!, r.percent),
                    onTap: () => open(byId[r.book]!),
                  ),
                ),
            ],
          );
        case 'next':
          // what is under way stands under Continue already
          final under = titles.withCopies([for (final r in going) r.book]);
          final next = titles.once([
            for (final id in data.next)
              if (byId[id] case final b? when !under.contains(id)) b,
          ]);
          if (next.isEmpty) return null;
          return PercolateShelfRow(
            children: [
              for (final b in next.take(10))
                held(
                  b,
                  PercolateTile(
                    api: api,
                    book: b,
                    caption: b.duration > Duration.zero
                        ? formatDurationText(
                            l10n,
                            b.duration.inSeconds.toDouble(),
                          )
                        : b.title,
                    onTap: () => open(b),
                  ),
                ),
            ],
          );
        case 'new':
          // shared with me and not yet opened, then what I follow
          final shared = _newest(titles).where(
            (b) =>
                b.ownerId != null &&
                b.ownerId != api.me &&
                !started.contains(b.id),
          );
          final rows = [
            for (final b in shared.take(3))
              held(
                b,
                PercolateRow(
                  leading: thumb(b),
                  title: b.title,
                  subtitle: [
                    if (b.authors.isNotEmpty) b.authors,
                    l10n.percolateSharedWithYou,
                  ].join(', '),
                  onTap: () => open(b),
                ),
              ),
            for (final r in data.releases.take(3))
              PercolateRow(
                leading: thumb(null, r.title),
                title: r.title,
                subtitle: [
                  percolateFormat(l10n, r.format),
                  r.date == null
                      ? l10n.percolateDateUnknown
                      : dates.formatMediumDate(r.date!),
                ].join(', '),
                onTap: () =>
                    percolateOpen(context, PercolateReleasesScreen(api: api)),
              ),
          ];
          return rows.isEmpty ? null : PercolateRows(children: rows);
        case 'recent':
          if (books.isEmpty) return null;
          return PercolateShelfRow(
            children: [
              for (final b in _newest(titles).take(10))
                held(
                  b,
                  PercolateTile(
                    api: api,
                    book: b,
                    caption: b.hasAudio
                        ? [
                            l10n.percolateAudio,
                            if (b.duration > Duration.zero)
                              formatDurationText(
                                l10n,
                                b.duration.inSeconds.toDouble(),
                              ),
                          ].join(', ')
                        : b.formats.isEmpty
                        ? b.title
                        : percolateFormatName(l10n, b.formats.first),
                    onTap: () => open(b),
                  ),
                ),
            ],
          );
        case 'wishes':
          final wanted = data.wishes.where((w) => w.owner == null && !w.got);
          if (wanted.isEmpty) return null;
          return PercolateRows(
            children: [
              for (final w in wanted.take(5))
                PercolateRow(
                  leading: w.cover == null
                      ? thumb(null, w.title)
                      : PercolateThumb(
                          child: PercolateFindCover(
                            api: api,
                            title: w.title,
                            cover: w.cover,
                            label: false,
                          ),
                        ),
                  title: w.title,
                  subtitle: w.author,
                  onTap: () =>
                      percolateOpen(context, PercolateWishesScreen(api: api)),
                ),
            ],
          );
        default:
          final others = data.friends.where((r) => !r.finished).take(8);
          if (others.isEmpty) return null;
          return PercolateRows(
            children: [
              for (final r in others)
                PercolateRow(
                  leading: PercolateAvatar(r.who),
                  title: r.who,
                  subtitle: l10n.percolateReadingAt(
                    byId[r.book]?.title ?? r.title,
                    r.percent.round(),
                  ),
                  onTap: () => percolateOpen(
                    context,
                    PercolateProfileScreen(
                      api: api,
                      person: r.userId,
                      name: r.who,
                    ),
                  ),
                ),
            ],
          );
      }
    }

    void seeAll(String name) => switch (name) {
      'next' => percolateOpen(context, PercolateListScreen.toBeRead(api: api)),
      'new' => percolateOpen(context, PercolateReleasesScreen(api: api)),
      'recent' => onBrowse?.call(),
      _ => percolateOpen(context, PercolateWishesScreen(api: api)),
    };

    final shown = <Column>[
      for (final s in percolateSectionOrder(data.choices.order))
        if (!data.choices.hidden.contains(s))
          if (section(s) case final body?)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                PercolateHeading(
                  _sectionName(l10n, s),
                  action: switch (s) {
                    'next' || 'new' || 'wishes' => l10n.percolateSeeAll,
                    'recent' when onBrowse != null => l10n.percolateSeeAll,
                    _ => null,
                  },
                  onAction: () => seeAll(s),
                ),
                body,
              ],
            ),
    ];
    // lists sit side by side where there is room
    final lists = <Widget>[], shelves = <Widget>[];
    if (wide) {
      for (final s in shown) {
        final body = s.children.last;
        (body is PercolateRows ? lists : shelves).add(s);
      }
    }
    return ListView(
      padding: _padding(context),
      children: [
        if (wide) PercolatePageTitle(l10n.percolateHome),
        ...above,
        if (top != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 672),
              child: PercolateHero(
                api: api,
                book: byId[top.book]!,
                percent: top.percent,
                chapter: data.chapter,
                left: percolateLeft(l10n, byId[top.book]!, top.percent),
                onOpen: () => open(byId[top.book]!),
              ),
            ),
          )
        else
          PercolateWelcome(
            title: books.isEmpty
                ? l10n.percolateNoBooksYet
                : l10n.percolatePickFirst,
            body: books.isEmpty
                ? l10n.percolateNoBooksBody
                : l10n.percolatePickFirstBody,
            action: books.isEmpty || onBrowse == null
                ? null
                : l10n.percolateBrowse,
            onAction: onBrowse,
          ),
        if (wide) ...[
          ...shelves,
          for (var i = 0; i < lists.length; i += 2)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: lists[i]),
                Expanded(
                  child: i + 1 < lists.length
                      ? lists[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
        ] else
          ...shown,
        const SizedBox(height: 20),
        Center(
          child: PercolateSideButton(
            label: l10n.percolateArrange,
            onPressed: () async {
              await showPercolateArrange(context, api);
              await act(() async {});
            },
          ),
        ),
      ],
    );
  }
}

/// Puts Home's sections in order and hides the ones not wanted.
Future<void> showPercolateArrange(BuildContext context, PercolateApi api) =>
    percolateSheet<void>(
      context,
      (context) => PercolateSheet(
        title: context.l10n.percolateArrange,
        body: context.l10n.percolateArrangeBody,
        child: PercolateArrange(api: api),
      ),
    );

class PercolateArrange extends StatefulWidget {
  const PercolateArrange({required this.api, super.key});

  final PercolateApi api;

  @override
  State<PercolateArrange> createState() => _PercolateArrangeState();
}

class _PercolateArrangeState extends State<PercolateArrange> {
  List<String>? _order;
  Set<String> _hidden = const {};

  @override
  void initState() {
    super.initState();
    unawaited(
      percolateTry(context, () async {
        final choices = await widget.api.homeChoices();
        if (!mounted) return;
        setState(() {
          _order = [
            for (final s in percolateSectionOrder(choices.order))
              // a server without the list has nothing to show there
              if (s != 'next' || (widget.api.hasToBeRead ?? true)) s,
          ];
          _hidden = choices.hidden;
        });
      }),
    );
  }

  /// Shows the change at once, and puts it back if it can't be saved.
  Future<void> _save(List<String> order, Set<String> hidden) async {
    final before = (_order, _hidden);
    setState(() {
      _order = order;
      _hidden = hidden;
    });
    final saved = await percolateTry(
      context,
      () => widget.api.saveHomeChoices(order, hidden),
    );
    if (!saved && mounted) {
      setState(() {
        _order = before.$1;
        _hidden = before.$2;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final order = _order;
    if (order == null) {
      return const SizedBox(height: 320, child: PercolateSkeleton());
    }
    void move(int i, int by) {
      final next = [...order];
      next.insert(i + by, next.removeAt(i));
      _save(next, _hidden);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, s) in order.indexed)
          PercolateRow(
            title: _sectionName(l10n, s),
            bold: false,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: l10n.percolateMoveUp,
                  icon: const Icon(Icons.keyboard_arrow_up),
                  onPressed: i == 0 ? null : () => move(i, -1),
                ),
                IconButton(
                  tooltip: l10n.percolateMoveDown,
                  icon: const Icon(Icons.keyboard_arrow_down),
                  onPressed: i == order.length - 1 ? null : () => move(i, 1),
                ),
                TextButton(
                  onPressed: () => _save(
                    order,
                    _hidden.contains(s)
                        ? ({..._hidden}..remove(s))
                        : {..._hidden, s},
                  ),
                  child: Text(
                    _hidden.contains(s)
                        ? l10n.percolateShow
                        : l10n.percolateHide,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
