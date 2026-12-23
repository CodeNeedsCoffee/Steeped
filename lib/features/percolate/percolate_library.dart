import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_actions.dart';
import 'percolate_api.dart';
import 'percolate_widgets.dart';

/// Ways to narrow the library down.
enum PercolateFilter {
  started,
  fresh,
  audio,
  ebook,
  downloaded,
  young,
  mild;

  /// Those of one group widen each other; groups narrow each other.
  int get group => switch (this) {
    started || fresh => 0,
    audio || ebook => 1,
    downloaded => 2,
    young => 3,
    mild => 4,
  };
}

/// What the library is looked at by.
enum PercolateKind { books, series, authors, collections, comics }

enum PercolateOrder { title, author, added, length }

/// The books matching a search and any filters.
List<PercolateBook> percolateFiltered(
  List<PercolateBook> books, {
  String search = '',
  Set<PercolateFilter> filters = const {},
  Set<String> downloaded = const {},
  Map<String, double> percents = const {},
}) {
  final q = search.trim().toLowerCase();
  final groups = {for (final f in filters) f.group};
  bool passes(PercolateBook b, PercolateFilter f) => switch (f) {
    PercolateFilter.started => switch (percents[b.id] ?? 0) {
      > 0 && < 100 => true,
      _ => false,
    },
    PercolateFilter.fresh => (percents[b.id] ?? 0) == 0,
    PercolateFilter.audio => b.hasAudio,
    PercolateFilter.ebook => b.hasEbook,
    PercolateFilter.downloaded => downloaded.contains(b.id),
    PercolateFilter.young => const {
      'children',
      'middle_grade',
      'young_adult',
    }.contains(b.audience),
    PercolateFilter.mild => (b.spice ?? 9) <= 1,
  };
  return [
    for (final b in books)
      if ('${b.title} ${b.authors} ${b.series ?? ''}'.toLowerCase().contains(
            q,
          ) &&
          groups.every((g) => filters.any((f) => f.group == g && passes(b, f))))
        b,
  ];
}

/// Books gathered under each series or author, names in order. A book with
/// two authors is listed under both; one outside any series is left out.
Map<String, List<PercolateBook>> percolateGathered(
  List<PercolateBook> books, {
  required bool series,
}) {
  final out = <String, List<PercolateBook>>{};
  for (final b in books) {
    for (final name in series ? [?b.series] : b.authors.split(', ')) {
      if (name.isNotEmpty) out.putIfAbsent(name, () => []).add(b);
    }
  }
  return {
    for (final key
        in out.keys.toList()..sort((a, b) {
          return a.toLowerCase().compareTo(b.toLowerCase());
        }))
      key: out[key]!,
  };
}

/// The library: every book I can open, as covers or a list, or gathered by
/// series, author or collection.
class PercolateLibrary extends StatefulWidget {
  const PercolateLibrary({
    required this.api,
    required this.books,
    required this.downloaded,
    required this.onOpen,
    this.onRefresh,
    this.onUpload,
    this.playing,
    this.searching = false,
    this.offline = false,
    super.key,
  });

  final PercolateApi api;
  final List<PercolateBook> books;
  final Set<String> downloaded;

  /// Opens a book's page, and ends when it closes.
  final FutureOr<void> Function(PercolateBook) onOpen;
  final Future<void> Function()? onRefresh;

  /// Adds a book; null when not allowed.
  final VoidCallback? onUpload;

  /// The id of the book in the player.
  final String? playing;

  /// Whether the search field is open.
  final bool searching;

  /// Only downloaded books are there.
  final bool offline;

  @override
  State<PercolateLibrary> createState() => _PercolateLibraryState();
}

class _PercolateLibraryState extends State<PercolateLibrary> {
  String _search = '';
  Set<PercolateFilter> _filters = const {};
  PercolateKind _kind = PercolateKind.books;
  PercolateOrder _order = PercolateOrder.title;
  bool _asList = false;

  /// How far I am in each book.
  Map<String, double> _percents = const {};

  /// Collections, once asked for: (name, book ids).
  Future<List<(String, Set<String>)>>? _collections;

  @override
  void initState() {
    super.initState();
    unawaited(_readPercents());
  }

  @override
  void didUpdateWidget(PercolateLibrary old) {
    super.didUpdateWidget(old);
    if (!widget.searching) _search = '';
  }

  /// Without them the covers just have no bars.
  Future<void> _readPercents() async {
    if (widget.offline) return;
    try {
      final found = <String, double>{};
      for (final r in await widget.api.myReading()) {
        found.putIfAbsent(r.book, () => r.finished ? 100 : r.percent);
      }
      if (mounted) setState(() => _percents = found);
    } on PercolateException {
      // the books themselves are still there
    }
  }

  Future<void> _open(PercolateBook b) async {
    await widget.onOpen(b);
    if (mounted) await _readPercents();
  }

  void _openGroup(
    String name,
    List<PercolateBook> books, {
    bool series = false,
  }) => percolateOpen(
    context,
    PercolateGroupScreen(
      api: widget.api,
      name: name,
      books: books,
      percents: _percents,
      series: series,
      onOpen: _open,
    ),
  );

  String _filterName(AppLocalizations l10n, PercolateFilter f) => switch (f) {
    PercolateFilter.started => l10n.percolateInProgress,
    PercolateFilter.fresh => l10n.percolateNotStarted,
    PercolateFilter.audio => l10n.percolateAudiobooks,
    PercolateFilter.ebook => l10n.percolateEbooks,
    PercolateFilter.downloaded => l10n.percolateDownloaded,
    PercolateFilter.young => l10n.percolateYoungAndUnder,
    PercolateFilter.mild => l10n.percolateSpiceOne,
  };

  Future<void> _chooseFilters() => showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => StatefulBuilder(
      builder: (context, set) {
        final l10n = context.l10n;
        void change(Set<PercolateFilter> to) {
          setState(() => _filters = to);
          set(() {});
        }

        return PercolateSheet(
          title: l10n.percolateFilter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final f in PercolateFilter.values)
                    FilterChip(
                      label: Text(_filterName(l10n, f)),
                      selected: _filters.contains(f),
                      onSelected: (on) => change(
                        on ? {..._filters, f} : ({..._filters}..remove(f)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                spacing: 10,
                children: [
                  PercolateSideButton(
                    label: l10n.percolateClear,
                    onPressed: _filters.isEmpty ? null : () => change(const {}),
                  ),
                  Expanded(
                    child: PercolateMainButton(
                      label: l10n.percolateShowBooks,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );

  Future<void> _chooseOrder() => showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) {
      final l10n = context.l10n;
      return PercolateSheet(
        title: l10n.percolateSort,
        child: Column(
          children: [
            for (final (order, name) in [
              (PercolateOrder.title, l10n.percolateTitleField),
              (PercolateOrder.author, l10n.percolateWishAuthor),
              (PercolateOrder.added, l10n.percolateDateAdded),
              (PercolateOrder.length, l10n.percolateLength),
            ])
              PercolateRow(
                title: name,
                bold: order == _order,
                trailing: order == _order ? const Icon(Icons.check) : null,
                onTap: () {
                  setState(() => _order = order);
                  Navigator.pop(context);
                },
              ),
            const Divider(),
            PercolateRow(
              title: _asList
                  ? l10n.percolateShowCovers
                  : l10n.percolateShowList,
              bold: false,
              onTap: () {
                setState(() => _asList = !_asList);
                Navigator.pop(context);
              },
            ),
          ],
        ),
      );
    },
  );

  List<PercolateBook> _sorted(List<PercolateBook> books) => switch (_order) {
    // already in this order, with a series kept together
    PercolateOrder.title => books,
    PercolateOrder.author =>
      [...books]..sort(
        (a, b) => a.authors.toLowerCase().compareTo(b.authors.toLowerCase()),
      ),
    PercolateOrder.added =>
      [...books]..sort(
        (a, b) =>
            (b.addedAt ?? DateTime(0)).compareTo(a.addedAt ?? DateTime(0)),
      ),
    PercolateOrder.length => [
      ...books,
    ]..sort((a, b) => b.duration.compareTo(a.duration)),
  };

  Widget _row(PercolateBook b) => PercolateRow(
    leading: PercolateThumb(
      child: PercolateCover(api: widget.api, book: b, label: false),
    ),
    title: b.title,
    subtitle: [if (b.authors.isNotEmpty) b.authors, ?b.seriesLabel].join(' · '),
    below: switch (_percents[b.id]) {
      final p? when p > 0 => PercolateProgress(p),
      _ => null,
    },
    trailing: widget.downloaded.contains(b.id)
        ? Icon(
            Icons.download_done,
            semanticLabel: context.l10n.percolateDownloaded,
          )
        : null,
    onTap: () => _open(b),
  );

  Widget _note(String text) => SliverToBoxAdapter(child: PercolateNote(text));

  List<Widget> _books(List<PercolateBook> all) {
    final l10n = context.l10n;
    final shown = _sorted(
      percolateFiltered(
        all,
        search: _search,
        filters: _filters,
        downloaded: widget.downloaded,
        percents: _percents,
      ),
    );
    final narrowed = _filters.isNotEmpty || _search.trim().isNotEmpty;
    return [
      SliverToBoxAdapter(
        child: _Recessed(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 8),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Semantics(
                    liveRegion: narrowed,
                    child: Text(
                      narrowed
                          ? l10n.percolateMatches(shown.length)
                          : l10n.percolateBookCount(shown.length),
                      style: percolateSoft(context),
                    ),
                  ),
                ),
                Wrap(
                  children: [
                    _Tool(
                      _filters.isEmpty
                          ? l10n.percolateFilter
                          : l10n.percolateFilterOn(_filters.length),
                      _chooseFilters,
                    ),
                    _Tool(l10n.percolateSort, _chooseOrder),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      if (shown.isEmpty)
        _note(narrowed ? l10n.percolateNoMatches : l10n.percolateNoBooks)
      else if (_asList)
        _rows([for (final b in shown) _row(b)])
      else
        PercolateGrid(
          count: shown.length,
          caption: (i) => shown[i].title,
          cell: (context, i) => PercolateCell(
            api: widget.api,
            book: shown[i],
            percent: _percents[shown[i].id] ?? 0,
            downloaded: widget.downloaded.contains(shown[i].id),
            onTap: () => _open(shown[i]),
          ),
        ),
    ];
  }

  Widget _rows(List<Widget> rows) =>
      SliverToBoxAdapter(child: PercolateRows(children: rows));

  List<Widget> _gathered(Map<String, List<PercolateBook>> groups, bool series) {
    final l10n = context.l10n;
    if (groups.isEmpty) return [_note(l10n.percolateNoBooks)];
    final all = groups.entries.toList();
    if (series) {
      return [
        PercolateGrid(
          count: all.length,
          captions: true,
          caption: (i) => '${all[i].key}, ${all[i].value.length}',
          cell: (context, i) => PercolateStack(
            api: widget.api,
            books: all[i].value,
            label: [
              all[i].key,
              l10n.percolateBookCount(all[i].value.length),
            ].join(', '),
            onTap: () => _openGroup(all[i].key, all[i].value, series: true),
          ),
        ),
      ];
    }
    return [
      _rows([
        for (final MapEntry(:key, :value) in all)
          PercolateRow(
            leading: PercolateAvatar(key),
            title: key,
            subtitle: l10n.percolateBookCount(value.length),
            onTap: () => _openGroup(key, value),
          ),
      ]),
    ];
  }

  Widget _collectionRows(List<PercolateBook> found) => FutureBuilder(
    future: _collections ??= widget.api.sharedCollections(),
    builder: (context, snapshot) {
      final l10n = context.l10n;
      if (snapshot.error case final Object e) {
        return _note(
          e is PercolateException ? e.message : l10n.percolateWentWrong,
        );
      }
      final data = snapshot.data;
      if (data == null) {
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: l10n.percolateLoading,
              ),
            ),
          ),
        );
      }
      final rows = [
        for (final (name, ids) in data)
          if ([
                for (final b in found)
                  if (ids.contains(b.id)) b,
              ]
              case final inside)
            PercolateRow(
              leading: PercolateThumb(
                child: inside.isEmpty
                    ? PercolateNoCover(title: name, label: false)
                    : PercolateCover(
                        api: widget.api,
                        book: inside.first,
                        label: false,
                      ),
              ),
              title: name,
              subtitle: l10n.percolateBookCount(inside.length),
              onTap: () => _openGroup(name, inside),
            ),
      ];
      return rows.isEmpty ? _note(l10n.percolateNoCollections) : _rows(rows);
    },
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final edges = MediaQuery.paddingOf(context);
    final bookcase = percolateBookcase(context);
    final wide = MediaQuery.sizeOf(context).width >= percolateWide;
    final comics = [
      for (final b in widget.books)
        if (b.isComic) b,
    ];
    final books = [
      for (final b in widget.books)
        if (!b.isComic || b.hasAudio || b.hasEbook) b,
    ];
    final kinds = [
      (PercolateKind.books, l10n.percolateBooksHeading),
      if (!widget.offline) ...[
        (PercolateKind.series, l10n.percolateSeries),
        (PercolateKind.authors, l10n.percolateAuthors),
        (PercolateKind.collections, l10n.percolateCollections),
      ],
      if (comics.isNotEmpty) (PercolateKind.comics, l10n.percolateComics),
    ];
    final kind = kinds.any((k) => k.$1 == _kind) ? _kind : PercolateKind.books;
    final searched = percolateFiltered(widget.books, search: _search);
    final empty = widget.books.isEmpty;
    final page = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(padding: EdgeInsets.only(top: edges.top + 12)),
        if (wide)
          SliverToBoxAdapter(child: PercolatePageTitle(l10n.percolateLibrary)),
        if (widget.searching)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Material(
                type: MaterialType.transparency,
                child: TextField(
                  autofocus: !wide,
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() => _search = v),
                  decoration: InputDecoration(
                    hintText: l10n.percolateSearchHint,
                    prefixIcon: const Icon(Icons.search),
                  ),
                ),
              ),
            ),
          ),
        if (empty)
          SliverToBoxAdapter(
            child: PercolateWelcome(
              title: l10n.percolateNoBooksYet,
              body: l10n.percolateNoBooksBody,
              action: widget.onUpload == null ? null : l10n.percolateUpload,
              onAction: widget.onUpload,
            ),
          )
        else ...[
          if (widget.offline) _note(l10n.percolateOfflineLibrary),
          SliverToBoxAdapter(
            child: _Recessed(
              child: PercolateKinds(
                values: kinds,
                selected: kind,
                onSelected: (k) => setState(() {
                  _kind = k;
                  _collections = null;
                }),
              ),
            ),
          ),
          if (kind != PercolateKind.books && kind != PercolateKind.comics)
            SliverPadding(padding: EdgeInsets.only(top: bookcase ? 0 : 12)),
          ...switch (kind) {
            PercolateKind.books => _books(books),
            PercolateKind.comics => _books(comics),
            PercolateKind.series => _gathered(
              percolateGathered(searched, series: true),
              true,
            ),
            PercolateKind.authors => _gathered(
              percolateGathered(searched, series: false),
              false,
            ),
            PercolateKind.collections => [_collectionRows(searched)],
          },
        ],
        SliverPadding(
          // room for the button to float over nothing
          padding: EdgeInsets.only(
            bottom: edges.bottom + (widget.onUpload == null ? 24 : 88),
          ),
        ),
      ],
    );
    return Stack(
      children: [
        RefreshIndicator(
          edgeOffset: edges.top,
          onRefresh: () async {
            await widget.onRefresh?.call();
            _collections = null;
            await _readPercents();
          },
          child: page,
        ),
        if (widget.onUpload != null && !empty)
          PositionedDirectional(
            end: 16,
            bottom: edges.bottom + 16,
            child: PercolateRound(
              icon: Icons.add,
              label: l10n.percolateUpload,
              size: 56,
              onPressed: widget.onUpload!,
            ),
          ),
      ],
    );
  }
}

/// In the bookcase, the tools sit in the shade above the first shelf.
class _Recessed extends StatelessWidget {
  const _Recessed({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => percolateBookcase(context)
      ? Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: ColoredBox(
            color: const Color(0x8C140800),
            child: Material(type: MaterialType.transparency, child: child),
          ),
        )
      : Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: child,
        );
}

class _Tool extends StatelessWidget {
  const _Tool(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.onSurface,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      textStyle: Theme.of(context).textTheme.bodyMedium!.copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
      ),
    ),
    onPressed: onTap,
    child: Text(label),
  );
}

/// One series, author or collection: its books, and following a series.
class PercolateGroupScreen extends StatelessWidget {
  const PercolateGroupScreen({
    required this.api,
    required this.name,
    required this.books,
    required this.percents,
    required this.onOpen,
    this.series = false,
    super.key,
  });

  final PercolateApi api;
  final String name;
  final List<PercolateBook> books;
  final Map<String, double> percents;
  final bool series;
  final FutureOr<void> Function(PercolateBook) onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final done = books.where((b) => (percents[b.id] ?? 0) >= 100).length;
    String place(PercolateBook b) => switch (percents[b.id] ?? 0) {
      0 => l10n.percolateNotStarted,
      >= 100 => l10n.percolateFinished,
      final p => l10n.percolatePercent(p.round()),
    };
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PercolateBar(title: name),
      body: Builder(
        builder: (context) => percolateMeasure(
          ListView(
            padding:
                MediaQuery.paddingOf(context) +
                const EdgeInsets.symmetric(vertical: 12),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Text(
                  [
                    l10n.percolateBookCount(books.length),
                    if (done > 0) l10n.percolateFinishedCount(done),
                  ].join(', '),
                  style: percolateSoft(context).copyWith(fontSize: 15),
                ),
              ),
              if (books.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: PercolateFollowButton(
                    api: api,
                    book: books.first.id,
                    name: name,
                  ),
                ),
              PercolateRows(
                children: [
                  for (final b in books)
                    PercolateRow(
                      leading: PercolateThumb(
                        child: PercolateCover(api: api, book: b, label: false),
                      ),
                      title: series && b.sequence != null
                          ? '${b.seriesLabel!.split('#').last}. ${b.title}'
                          : b.title,
                      subtitle: place(b),
                      onTap: () => onOpen(b),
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

/// Follows a series or author by name, or stops. Shows nothing until it is
/// known to be something that can be followed.
class PercolateFollowButton extends StatefulWidget {
  const PercolateFollowButton({
    required this.api,
    required this.book,
    required this.name,
    super.key,
  });

  final PercolateApi api;

  /// Any of its books.
  final String book;
  final String name;

  @override
  State<PercolateFollowButton> createState() => _PercolateFollowButtonState();
}

class _PercolateFollowButtonState extends State<PercolateFollowButton> {
  /// Its id, and whether it is a series.
  (String, bool)? _what;
  String? _follow;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    try {
      final can = (await widget.api.followable(
        widget.book,
      )).where((f) => f.$2 == widget.name).firstOrNull;
      if (can == null) return;
      final mine = (await widget.api.follows())
          .where((f) => f.person == can.$1 || f.series == can.$1)
          .firstOrNull;
      if (mounted) {
        setState(() {
          _what = (can.$1, can.$3);
          _follow = mine?.id;
        });
      }
    } on PercolateException {
      // nothing to offer then
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final what = _what;
    if (what == null) return const SizedBox.shrink();
    return PercolateSideButton(
      label: _follow == null
          ? l10n.percolateFollow(widget.name)
          : l10n.percolateUnfollow,
      onPressed: () async {
        await percolateTry(
          context,
          () => _follow == null
              ? widget.api.follow(what.$1, series: what.$2)
              : widget.api.unfollow(_follow!),
        );
        await _read();
      },
    );
  }
}
