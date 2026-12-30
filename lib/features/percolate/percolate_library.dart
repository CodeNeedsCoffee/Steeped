import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import 'percolate_paper.dart';
import 'percolate_api.dart';
import 'percolate_book_menu.dart';
import 'percolate_browse.dart';
import 'percolate_social.dart';
import 'percolate_desk.dart';
import 'percolate_kept.dart';
import 'percolate_ranges.dart';
import 'percolate_titles.dart';
import 'percolate_widgets.dart';

/// Ways to narrow the library down.
enum PercolateFilter {
  started,
  fresh,
  finished,
  toBeRead,
  downloaded,
  young;

  /// Those of one group widen each other; groups narrow each other.
  int get group => switch (this) {
    started || fresh || finished => 0,
    toBeRead => 5,
    downloaded => 2,
    young => 3,
  };
}

/// What the library is looked at by.
enum PercolateKind { books, series, authors, collections }

enum PercolateOrder { title, author, added, length, played }

/// The books matching a search and any filters, in the [formats] wanted.
List<PercolateBook> percolateFiltered(
  List<PercolateBook> books, {
  String search = '',
  Set<PercolateFilter> filters = const {},
  Set<String> downloaded = const {},
  Map<String, double> percents = const {},
  Iterable<String> toBeRead = const [],
  Set<PercolateFormat> formats = const {},
  PercolateSpan spice,
  PercolateSpan hours,
  bool unrated = false,
}) {
  final q = search.trim().toLowerCase();
  final groups = {for (final f in filters) f.group};
  bool passes(PercolateBook b, PercolateFilter f) => switch (f) {
    PercolateFilter.started => switch (percents[b.id] ?? 0) {
      > 0 && < 100 => true,
      _ => false,
    },
    PercolateFilter.fresh => (percents[b.id] ?? 0) == 0,
    PercolateFilter.finished => (percents[b.id] ?? 0) >= 100,
    PercolateFilter.toBeRead => toBeRead.contains(b.id),
    PercolateFilter.downloaded => downloaded.contains(b.id),
    PercolateFilter.young => const {
      'children',
      'middle_grade',
      'young_adult',
    }.contains(b.audience),
  };
  return [
    for (final b in books)
      if (percolateInFormat(b, formats) &&
          percolateInRange(b, spice: spice, hours: hours, unrated: unrated) &&
          [
            b.title,
            b.authors,
            b.series ?? '',
            b.narrators,
            ...b.tags,
          ].join(' ').toLowerCase().contains(q) &&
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
class PercolateLibrary extends ConsumerStatefulWidget {
  const PercolateLibrary({
    required this.api,
    required this.books,
    required this.downloaded,
    required this.onOpen,
    this.onRefresh,
    this.onChanged,
    this.onUpload,
    this.onPaper,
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

  /// Told when a book's menu changed something other pages show.
  final VoidCallback? onChanged;

  /// Adds a book; null when not allowed.
  final VoidCallback? onUpload;

  /// Adds a paper book; null where there are none.
  final VoidCallback? onPaper;

  /// The id of the book in the player.
  final String? playing;

  /// Whether the search field is open.
  final bool searching;

  /// Only downloaded books are there.
  final bool offline;

  @override
  ConsumerState<PercolateLibrary> createState() => _PercolateLibraryState();
}

class _PercolateLibraryState extends ConsumerState<PercolateLibrary> {
  String _search = '';
  Set<PercolateFilter> _filters = const {};

  /// The formats picked in the row; none for all of them.
  Set<PercolateFormat> _formats = const {};
  PercolateSpan _spice;
  PercolateSpan _hours;
  var _unrated = false;
  PercolateKind _kind = PercolateKind.books;
  PercolateOrder _order = PercolateOrder.title;
  bool _asList = false;
  bool _reversed = false;

  /// What is known of the library everywhere.
  late final _desk = ref.read(percolateDeskProvider);

  /// How far I am in each book.
  Map<String, double> get _percents => _desk.percents.value;
  List<String> get _toBeRead => _desk.toBeRead.value ?? const [];

  Future<void> _recall() async {
    final j = await ref.read(percolateKeptProvider).read('library');
    if (!mounted || j.isEmpty) return;
    T? named<T extends Enum>(List<T> all, Object? name) =>
        all.where((v) => v.name == name).firstOrNull;
    setState(() {
      _kind = named(PercolateKind.values, j['kind']) ?? _kind;
      _order = named(PercolateOrder.values, j['order']) ?? _order;
      _reversed = j['reversed'] == true;
      _asList = j['list'] == true;
      _filters = {
        for (final f in j['filters'] as List? ?? const [])
          ?named(PercolateFilter.values, f),
      };
      _formats = {
        for (final f in j['formats'] as List? ?? const [])
          ?named(PercolateFormat.values, f),
        // comics had a page of their own, and these two were among the filters
        if (j['kind'] == 'comics') PercolateFormat.comic,
        for (final f in j['filters'] as List? ?? const [])
          if (f == 'audio' || f == 'ebook') ?named(PercolateFormat.values, f),
      };
      _spice = percolateSpan(j['spice']);
      // there was one chip for the mildest, in place of the slider
      if ((j['filters'] as List? ?? const []).contains('mild')) {
        _spice = (0, 1);
      }
      _hours = percolateSpan(j['hours'], hours: true);
      _unrated = j['unrated'] == true;
    });
  }

  /// Changes how the library is shown, and keeps it for next time.
  void _choose(VoidCallback change) {
    setState(change);
    unawaited(
      ref.read(percolateKeptProvider).write('library', {
        'kind': _kind.name,
        'order': _order.name,
        'reversed': _reversed,
        'list': _asList,
        'filters': [for (final f in _filters) f.name],
        'formats': [for (final f in _formats) f.name],
        if (_spice case (final low, final high)) 'spice': [low, high],
        if (_hours case (final low, final high)) 'hours': [low, high],
        'unrated': _unrated,
      }),
    );
  }

  void _moved() {
    if (mounted) setState(() {});
  }

  /// Collections, once asked for: (name, book ids).
  Future<List<(String, Set<String>)>>? _collections;

  @override
  void initState() {
    super.initState();
    _desk.percents.addListener(_moved);
    _desk.toBeRead.addListener(_moved);
    unawaited(_recall());
    unawaited(_readPercents());
  }

  @override
  void dispose() {
    _desk.percents.removeListener(_moved);
    _desk.toBeRead.removeListener(_moved);
    super.dispose();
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
      await _desk.readPlaces(widget.api);
    } on PercolateException {
      // the books themselves are still there
    }
  }

  /// What the round button does: whatever may be added, or asks which.
  VoidCallback? get _add {
    final upload = widget.onUpload, paper = widget.onPaper;
    if (upload == null || paper == null) return upload ?? paper;
    final l10n = context.l10n;
    return () => percolateMenu(context, l10n.percolateAdd, [
      (l10n.percolateUpload, () async => upload()),
      (l10n.percolateAddPaper, () async => paper()),
    ]);
  }

  String? _addLabel(AppLocalizations l10n) => widget.onPaper == null
      ? (widget.onUpload == null ? null : l10n.percolateUpload)
      : widget.onUpload == null
      ? l10n.percolateAddPaper
      : l10n.percolateAdd;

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
      series: series,
      onOpen: _open,
    ),
  );

  String _filterName(AppLocalizations l10n, PercolateFilter f) => switch (f) {
    PercolateFilter.started => l10n.percolateInProgress,
    PercolateFilter.fresh => l10n.percolateNotStarted,
    PercolateFilter.finished => l10n.percolateFinished,
    PercolateFilter.toBeRead => l10n.percolateToBeRead,
    PercolateFilter.downloaded => l10n.percolateDownloaded,
    PercolateFilter.young => l10n.percolateYoungAndUnder,
  };

  /// How many ways the library is narrowed just now.
  int get _narrowing =>
      _filters.length +
      _wanted.length +
      (_spice == null ? 0 : 1) +
      (_hours == null ? 0 : 1);

  Future<void> _chooseFilters() => percolateSheet<void>(
    context,
    (context) => StatefulBuilder(
      builder: (context, set) {
        final l10n = context.l10n;
        void change(VoidCallback to) {
          _choose(to);
          set(() {});
        }

        return PercolateSheet(
          title: l10n.percolateFilter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_found.length > 1) ...[
                PercolateFormatChips(
                  found: _found,
                  selected: _wanted,
                  onChanged: (to) => change(() => _formats = to),
                ),
                const Divider(height: 24),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final f in PercolateFilter.values)
                    if (f != PercolateFilter.toBeRead ||
                        _desk.toBeRead.value != null)
                      PercolateChip(
                        label: _filterName(l10n, f),
                        selected: _filters.contains(f),
                        onSelected: (on) => change(
                          () => _filters = on
                              ? {..._filters, f}
                              : ({..._filters}..remove(f)),
                        ),
                      ),
                ],
              ),
              PercolateRanges(
                spice: _spice,
                hours: _hours,
                unrated: _unrated,
                onSpice: (to) => change(() => _spice = to),
                onHours: (to) => change(() => _hours = to),
                onUnrated: (to) => change(() => _unrated = to),
              ),
              const SizedBox(height: 16),
              Row(
                spacing: 10,
                children: [
                  PercolateSideButton(
                    label: l10n.percolateClear,
                    onPressed: _narrowing == 0
                        ? null
                        : () => change(() {
                            _filters = const {};
                            _formats = const {};
                            _spice = null;
                            _hours = null;
                          }),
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

  Future<void> _chooseOrder() => percolateSheet<void>(context, (context) {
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
            (PercolateOrder.played, l10n.percolateLastPlayed),
          ])
            PercolateRow(
              title: name,
              bold: order == _order,
              // chosen again, it turns round
              subtitle: order == _order ? l10n.percolateSortAgain : null,
              trailing: order == _order
                  ? Icon(
                      _reversed ? Icons.arrow_upward : Icons.arrow_downward,
                      semanticLabel: _reversed ? l10n.percolateReversed : null,
                    )
                  : null,
              onTap: () {
                _choose(() {
                  _reversed = order == _order && !_reversed;
                  _order = order;
                });
                Navigator.pop(context);
              },
            ),
          const Divider(),
          PercolateRow(
            title: _asList ? l10n.percolateShowCovers : l10n.percolateShowList,
            bold: false,
            onTap: () {
              _choose(() => _asList = !_asList);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  });

  List<PercolateBook> _sorted(List<PercolateBook> books) =>
      _reversed ? _inOrder(books).reversed.toList() : _inOrder(books);

  List<PercolateBook> _inOrder(List<PercolateBook> books) => switch (_order) {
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
    ]..sort((a, b) => b.length.compareTo(a.length)),
    PercolateOrder.played => () {
      final places = {for (final (i, id) in _desk.recent.indexed) id: i};
      // never opened: after the rest, in the usual order
      int place(PercolateBook b) => places[b.id] ?? places.length;
      return [
        for (final (_, b)
            in ([...books.indexed]..sort((a, b) {
              final c = place(a.$2).compareTo(place(b.$2));
              return c != 0 ? c : a.$1.compareTo(b.$1);
            })))
          b,
      ];
    }(),
  };

  /// Its cover or row, whose menu opens when it is held down.
  Widget _held(PercolateBook b, Widget child) => PercolateHold(
    book: b,
    onOpen: () => _open(b),
    after: () async => widget.onChanged?.call(),
    child: child,
  );

  /// The library by title, worked out afresh each time it is shown.
  late PercolateTitles _titles;

  /// The formats there are to pick from, and the ones that count now.
  Set<PercolateFormat> _found = const {};
  Set<PercolateFormat> get _wanted =>
      _found.length < 2 ? const {} : _formats.intersection(_found);

  Widget _row(PercolateBook b) => _held(
    b,
    PercolateRow(
      leading: PercolateThumb(
        child: PercolateCover(api: widget.api, book: b, label: false),
      ),
      title: b.title,
      subtitle: [
        if (b.authors.isNotEmpty) b.authors,
        ?b.seriesLabel,
      ].join(' · '),
      below: switch (_titles.percents[b.id]) {
        final p? when p > 0 => PercolateProgress(p),
        _ => null,
      },
      trailing: _found.length < 2 && !widget.downloaded.contains(b.id)
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                if (_found.length > 1)
                  PercolateFormatMarks(_titles.formats(b), size: 18),
                if (widget.downloaded.contains(b.id))
                  Icon(
                    Icons.download_done,
                    semanticLabel: context.l10n.percolateDownloaded,
                  ),
              ],
            ),
      onTap: () => _open(b),
    ),
  );

  Widget _note(String text) => SliverToBoxAdapter(child: PercolateNote(text));

  /// The books that pass the search and every filter, each copy on its own.
  List<PercolateBook> _narrowed(List<PercolateBook> all) => percolateFiltered(
    all,
    search: _search,
    filters: _filters,
    downloaded: widget.downloaded,
    percents: _titles.percents,
    toBeRead: _titles.withCopies(_toBeRead),
    formats: _wanted,
    spice: _spice,
    hours: _hours,
    unrated: _unrated,
  );

  /// The filter, after what [count] says, and for the books the order too.
  Widget _tools({Widget? count, bool sort = false}) {
    final l10n = context.l10n;
    return SliverToBoxAdapter(
      child: _Recessed(
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 8),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              count ?? const SizedBox.shrink(),
              Wrap(
                children: [
                  _Tool(
                    _narrowing == 0
                        ? l10n.percolateFilter
                        : l10n.percolateFilterOn(_narrowing),
                    _chooseFilters,
                  ),
                  if (sort) _Tool(l10n.percolateSort, _chooseOrder),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _books(List<PercolateBook> all) {
    final l10n = context.l10n;
    final listed = _titles.withCopies(_toBeRead);
    final shown = _sorted(_titles.once(_narrowed(all)));
    final narrowed = _narrowing > 0 || _search.trim().isNotEmpty;
    return [
      _tools(
        sort: true,
        count: Padding(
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
      ),
      if (shown.isEmpty) ...[
        _note(narrowed ? l10n.percolateNoMatches : l10n.percolateNoBooks),
        ?_wishFor,
      ] else if (_asList)
        PercolateSliverRows(count: shown.length, row: (i) => _row(shown[i]))
      else
        PercolateGrid(
          count: shown.length,
          caption: (i) => shown[i].title,
          cell: (context, i) => _held(
            shown[i],
            PercolateCell(
              api: widget.api,
              book: shown[i],
              percent: _titles.percents[shown[i].id] ?? 0,
              formats: _found.length > 1 ? _titles.formats(shown[i]) : const {},
              downloaded: widget.downloaded.contains(shown[i].id),
              toBeRead: listed.contains(shown[i].id),
              onTap: () => _open(shown[i]),
            ),
          ),
        ),
    ];
  }

  Widget _rows(List<Widget> rows) =>
      PercolateSliverRows(count: rows.length, row: (i) => rows[i]);

  Map<String, List<PercolateBook>> _once(
    Map<String, List<PercolateBook>> groups,
  ) => {
    for (final MapEntry(:key, :value) in groups.entries)
      key: _titles.once(value),
  };

  /// Under a search that found nothing here: a way to wish for what was
  /// typed, by looking for it in shops and libraries.
  Widget? get _wishFor {
    if (!_looking || widget.offline) return null;
    final words = _search.trim();
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: PercolateMainButton(
          icon: Icons.search,
          label: context.l10n.percolateFindToWish(words),
          onPressed: () => unawaited(_findToWish(words)),
        ),
      ),
    );
  }

  /// Where the server can't look books up, the wish is typed in.
  Future<void> _findToWish(String words) async {
    final can = await widget.api.features(); // which never fails
    if (!mounted) return;
    if (!can.browse) {
      await percolateTypeWish(context, widget.api, title: words);
      return;
    }
    await percolateOpen(
      context,
      PercolateBrowseScreen(api: widget.api, search: words),
    );
  }

  List<Widget> _gathered(Map<String, List<PercolateBook>> groups, bool series) {
    final l10n = context.l10n;
    if (groups.isEmpty) {
      return [
        _note(
          _looking || _narrowing > 0
              ? l10n.percolateNoMatches
              : l10n.percolateNoBooks,
        ),
        ?_wishFor,
      ];
    }
    final all = _once(groups).entries.toList();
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
      PercolateSliverRows(
        count: all.length,
        row: (i) {
          final MapEntry(:key, :value) = all[i];
          return PercolateRow(
            leading: PercolateAvatar(key),
            title: key,
            subtitle: l10n.percolateBookCount(value.length),
            onTap: () => _openGroup(key, value),
          );
        },
      ),
    ];
  }

  /// Under a search's books, the series, authors and narrators it names.
  List<Widget> _alsoFound(List<PercolateBook> books) {
    final l10n = context.l10n;
    final q = _search.trim().toLowerCase();
    final series = percolateGathered(books, series: true);
    final authors = percolateGathered(books, series: false);
    final narrators = <String, List<PercolateBook>>{};
    for (final b in books) {
      for (final name in b.narrators.split(', ')) {
        if (name.isNotEmpty) narrators.putIfAbsent(name, () => []).add(b);
      }
    }
    return [
      for (final (heading, groups, isSeries) in [
        (l10n.percolateSeries, series, true),
        (l10n.percolateAuthors, authors, false),
        (l10n.percolateNarrators, narrators, false),
      ])
        if ([
              for (final e in _once(groups).entries)
                if (e.key.toLowerCase().contains(q)) e,
            ]
            case final found when found.isNotEmpty) ...[
          SliverToBoxAdapter(child: PercolateHeading(heading)),
          PercolateSliverRows(
            count: found.length,
            row: (i) {
              final MapEntry(:key, :value) = found[i];
              return PercolateRow(
                leading: PercolateAvatar(key),
                title: key,
                subtitle: l10n.percolateBookCount(value.length),
                onTap: () => _openGroup(key, value, series: isSeries),
              );
            },
          ),
        ],
    ];
  }

  /// Whether something is typed in the search field.
  bool get _looking => widget.searching && _search.trim().isNotEmpty;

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
          if (_titles.once([
                for (final b in found)
                  if (ids.contains(b.id)) b,
              ])
              case final inside
              when inside.isNotEmpty || !(_looking || _narrowing > 0))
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
      return rows.isNotEmpty
          ? _rows(rows)
          : SliverMainAxisGroup(
              slivers: [
                _note(
                  _looking
                      ? l10n.percolateNoMatches
                      : l10n.percolateNoCollections,
                ),
                ?_wishFor,
              ],
            );
    },
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final edges = MediaQuery.paddingOf(context);
    final wide = MediaQuery.sizeOf(context).width >= percolateWide;
    _found = percolateFormatsIn(widget.books);
    _titles = PercolateTitles(
      widget.books,
      percents: _percents,
      recent: _desk.recent,
    );
    final kinds = [
      (PercolateKind.books, l10n.percolateBooksHeading),
      if (!widget.offline) ...[
        (PercolateKind.series, l10n.percolateSeries),
        (PercolateKind.authors, l10n.percolateAuthors),
        (PercolateKind.collections, l10n.percolateCollections),
      ],
    ];
    final kind = kinds.any((k) => k.$1 == _kind) ? _kind : PercolateKind.books;
    final searched = _narrowed(widget.books);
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
              action: _addLabel(l10n),
              onAction: _add,
            ),
          )
        else ...[
          SliverToBoxAdapter(
            child: _Recessed(
              child: PercolateKinds(
                values: kinds,
                selected: kind,
                onSelected: (k) => _choose(() {
                  _kind = k;
                  _collections = null;
                }),
              ),
            ),
          ),
          if (kind != PercolateKind.books) _tools(),
          ...switch (kind) {
            PercolateKind.books => [
              ..._books(widget.books),
              if (_looking && !widget.offline)
                ..._alsoFound([
                  for (final b in widget.books)
                    if (percolateInFormat(b, _wanted)) b,
                ]),
            ],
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
            bottom: edges.bottom + (_add == null ? 24 : 88),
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
        if (_add != null && !empty)
          PositionedDirectional(
            end: 16,
            bottom: edges.bottom + 16,
            child: PercolateRound(
              icon: Icons.add,
              label: _addLabel(l10n)!,
              size: 56,
              onPressed: _add!,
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
class PercolateGroupScreen extends ConsumerWidget {
  const PercolateGroupScreen({
    required this.api,
    required this.name,
    required this.books,
    required this.onOpen,
    this.series = false,
    super.key,
  });

  final PercolateApi api;
  final String name;
  final List<PercolateBook> books;
  final bool series;
  final FutureOr<void> Function(PercolateBook) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final desk = ref.read(percolateDeskProvider);
    return ListenableBuilder(
      listenable: Listenable.merge([desk.percents, desk.toBeRead]),
      builder: (context, _) => _page(context, ref, desk),
    );
  }

  /// Puts what isn't finished on the to-be-read list, in order.
  Future<void> _addRest(
    BuildContext context,
    PercolateDesk desk,
    List<PercolateBook> rest,
  ) => percolateTry(context, () async {
    final said = context.l10n.percolateToBeReadCount(rest.length);
    for (final b in rest) {
      await api.setToBeRead(b.id, true);
    }
    await desk.readList(api);
    desk.touch();
    if (!context.mounted) return;
    percolateSay(
      context,
      said,
      undo: () async {
        for (final b in rest) {
          await api.setToBeRead(b.id, false);
        }
        await desk.readList(api);
      },
    );
  });

  Widget _page(BuildContext context, WidgetRef ref, PercolateDesk desk) {
    final l10n = context.l10n;
    final titles = desk.titles;
    final percents = titles.percents;
    bool going(PercolateBook b) => (percents[b.id] ?? 0) < 100;
    final next = series ? books.where(going).firstOrNull : null;
    final listed = desk.toBeRead.value;
    final rest = [
      for (final b in books)
        if (listed != null &&
            going(b) &&
            !titles.copies(b).any((c) => listed.contains(c.id)))
          b,
    ];
    final done = books.where((b) => (percents[b.id] ?? 0) >= 100).length;
    String place(PercolateBook b) => switch (percents[b.id] ?? 0) {
      0 => l10n.percolateNotStarted,
      >= 100 => l10n.percolateFinished,
      final p => l10n.percolatePercent(p.round()),
    };
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PercolateBar(
        title: name,
        actions: [
          if (books.isNotEmpty)
            IconButton(
              tooltip: l10n.percolateMore,
              icon: const Icon(Icons.more_vert),
              onPressed: () => percolateMenu(context, name, [
                if (rest.isNotEmpty)
                  (
                    series
                        ? l10n.percolateAddSeriesRest
                        : l10n.percolateToBeReadAdd,
                    () => _addRest(context, desk, rest),
                  ),
                (
                  l10n.percolateDownloadAll,
                  () => percolateKeepAll(context, ref, api, books),
                ),
              ]),
            ),
        ],
      ),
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
              if (next != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: PercolateMainButton(
                    icon: percolateStartIcon(next),
                    label: (percents[next.id] ?? 0) > 0 || done > 0
                        ? l10n.percolateContinueWith(next.title)
                        : l10n.percolateStartWith(next.title),
                    onPressed: () => percolateStart(context, ref, next),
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
                    PercolateHold(
                      book: b,
                      onOpen: () => onOpen(b),
                      child: PercolateRow(
                        leading: PercolateThumb(
                          child: PercolateCover(
                            api: api,
                            book: b,
                            label: false,
                          ),
                        ),
                        title: series && b.sequence != null
                            ? '${b.seriesLabel!.split('#').last}. ${b.title}'
                            : b.title,
                        subtitle: place(b),
                        onTap: () => onOpen(b),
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
