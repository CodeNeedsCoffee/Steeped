import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/format_duration.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_book.dart';
import 'percolate_book_menu.dart';
import 'percolate_desk.dart';
import 'percolate_home.dart';
import 'percolate_library.dart';
import 'percolate_paper.dart';
import 'percolate_shelf_icons.dart';
import 'percolate_titles.dart';
import 'percolate_widgets.dart';

String percolateScopeName(AppLocalizations l10n, String scope) =>
    switch (scope) {
      'friends' => l10n.percolateScopeFriends,
      'public' => l10n.percolateScopeEveryone,
      _ => l10n.percolateScopeMe,
    };

/// Asks who should see a list; null when nothing is chosen.
Future<String?> percolatePickScope(BuildContext context, String current) {
  final l10n = context.l10n;
  return percolatePick<String>(
    context,
    [
      for (final v in const ['private', 'friends', 'public'])
        (v, percolateScopeName(l10n, v)),
    ],
    current: current,
    title: l10n.percolateWhoCanSee,
  );
}

/// A list's row button: who sees it now, and a tap to change that.
class PercolateScopeButton extends StatelessWidget {
  const PercolateScopeButton(this.scope, {required this.onPicked, super.key});

  final String scope;
  final void Function(String) onPicked;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () async {
      final next = await percolatePickScope(context, scope);
      if (next != null && next != scope) onPicked(next);
    },
    child: Text(percolateScopeName(context.l10n, scope)),
  );
}

typedef _Act = Future<void> Function(Future<void> Function());

/// One of my lists on a page of its own: a shelf, or what I mean to read next.
class PercolateListScreen extends ConsumerStatefulWidget {
  const PercolateListScreen.shelf({
    required this.api,
    required String this.id,
    super.key,
  });

  const PercolateListScreen.toBeRead({required this.api, super.key})
    : id = null;

  final PercolateApi api;

  /// The shelf; null for the to-be-read list, which the server finds.
  final String? id;

  @override
  ConsumerState<PercolateListScreen> createState() =>
      _PercolateListScreenState();
}

class _PercolateListScreenState extends ConsumerState<PercolateListScreen> {
  PercolateApi get api => widget.api;
  bool get _toBeRead => widget.id == null;
  late final _desk = ref.read(percolateDeskProvider);

  PercolateShelf? _shelf;
  bool _loaded = false;
  _Act? _act;

  /// The books in the order shown, ahead of the server while it is told.
  List<PercolateBook> _books = const [];
  List<PercolateBook> _library = const [];

  /// The formats shown, everything at first; and the library by title.
  Set<PercolateFormat> _formats = const {};
  late PercolateTitles _titles = _desk.titles;

  Set<PercolateFormat> get _found => {
    for (final f in PercolateFormat.values)
      if (_books.any((b) => _titles.formats(b).contains(f))) f,
  };
  Set<PercolateFormat> get _wanted => _formats.intersection(_found);

  /// What the picked formats leave, as (place on the list, book). A title
  /// counts in every format I have it in.
  List<(int, PercolateBook)> get _shown {
    final wanted = _wanted;
    return [
      for (final (i, b) in _books.indexed)
        if (wanted.isEmpty || _titles.formats(b).any(wanted.contains)) (i, b),
    ];
  }

  double _percent(PercolateBook b) =>
      _titles.percents[b.id] ?? _desk.percents.value[b.id] ?? 0;

  Future<bool> _load() async {
    _library = _desk.books.value.isEmpty
        ? await api.books()
        : _desk.books.value;
    final shelf = (await api.lists())
        .where((s) => _toBeRead ? s.toBeRead : s.id == widget.id)
        .firstOrNull;
    final mine = {for (final b in _library) b.id: b};
    if (mounted) {
      setState(() {
        _loaded = true;
        _shelf = shelf;
        _books = [for (final id in shelf?.books ?? const <String>[]) ?mine[id]];
      });
    }
    if (_toBeRead) _desk.toBeRead.value = shelf?.books ?? const [];
    return true;
  }

  /// Runs a change, loads again, and tells the other pages.
  Future<void> _change(Future<void> Function() change) async {
    await _act?.call(change);
    _desk.touch();
  }

  Future<void> _put(PercolateBook b, bool on) =>
      _toBeRead ? api.setToBeRead(b.id, on) : api.setOnShelf(_shelf!, b.id, on);

  Future<void> _move(int from, int to) async {
    if (from == to || _shelf == null) return;
    setState(() {
      _books = [..._books];
      _books.insert(to, _books.removeAt(from));
    });
    await _change(
      () => api.reorderList(_shelf!.id, [for (final b in _books) b.id]),
    );
  }

  Future<void> _takeOut(PercolateBook b) async {
    final before = [for (final x in _books) x.id];
    // gone at once: a swiped row may not come back
    setState(() => _books = [..._books]..remove(b));
    await _change(() async {
      await _put(b, false);
      if (!mounted) return;
      percolateSay(
        context,
        context.l10n.percolateRemoved(b.title),
        undo: () => _change(() async {
          await _put(b, true);
          if (api.hasToBeRead ?? false) {
            final list = _shelf;
            if (list != null) await api.reorderList(list.id, before);
          }
        }),
      );
    });
  }

  Future<void> _chooseFormats() => percolateSheet<void>(
    context,
    (context) => StatefulBuilder(
      builder: (context, set) {
        final l10n = context.l10n;
        void change(Set<PercolateFormat> to) {
          if (mounted) setState(() => _formats = to);
          set(() {});
        }

        return PercolateSheet(
          title: l10n.percolateFilter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PercolateFormatChips(
                found: _found,
                selected: _wanted,
                onChanged: change,
              ),
              const SizedBox(height: 16),
              Row(
                spacing: 10,
                children: [
                  PercolateSideButton(
                    label: l10n.percolateClear,
                    onPressed: _wanted.isEmpty ? null : () => change(const {}),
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

  Future<void> _add() async {
    final have = _desk.titles.withCopies([for (final b in _books) b.id]);
    final picked = await Navigator.of(context).push(
      MaterialPageRoute<List<PercolateBook>>(
        builder: (_) => PercolatePickBooks(
          api: api,
          books: _desk.titles.once([
            for (final b in _library)
              if (!have.contains(b.id)) b,
          ]),
        ),
      ),
    );
    if (picked == null || picked.isEmpty) return;
    await _change(() async {
      var place = _shelf?.next ?? 0;
      for (final b in picked) {
        _toBeRead
            ? await api.setToBeRead(b.id, true)
            : await api.putOnShelf(_shelf!.id, b.id, place++);
      }
    });
  }

  /// The copy of [b] to carry on with: in a format picked, or else the one
  /// used last, or the one on the list when none was.
  PercolateBook _copy(PercolateBook b) {
    final wanted = _wanted;
    if (wanted.isEmpty && _percent(b) == 0) return b;
    return _titles
            .once(_titles.copies(b).where((c) => percolateInFormat(c, wanted)))
            .firstOrNull ??
        b;
  }

  Future<void> _start(PercolateBook b) => percolateStart(context, ref, b);

  /// For evenings when choosing is the hard part.
  Future<void> _pickOne() async {
    final left = [..._waiting]..shuffle(Random());
    if (left.isEmpty) return;
    var i = 0;
    final chosen = await percolateSheet<PercolateBook>(
      context,
      (context) => StatefulBuilder(
        builder: (context, set) {
          final l10n = context.l10n;
          final b = left[i % left.length];
          return PercolateSheet(
            title: l10n.percolateHowAbout,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: SizedBox.square(
                    dimension: 160,
                    child: PercolateCover(api: api, book: b),
                  ),
                ),
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    b.title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (b.authors.isNotEmpty)
                  Text(
                    b.authors,
                    textAlign: TextAlign.center,
                    style: percolateSoft(context),
                  ),
                const SizedBox(height: 16),
                PercolateMainButton(
                  icon: percolateStartIcon(b),
                  label: b.hasAudio
                      ? l10n.percolateListen
                      : b.isPaper
                      ? l10n.percolateLogPages
                      : l10n.percolateRead,
                  onPressed: () => Navigator.pop(context, b),
                ),
                if (left.length > 1) ...[
                  const SizedBox(height: 8),
                  PercolateSideButton(
                    label: l10n.percolateAnotherOne,
                    onPressed: () => set(() => i++),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
    if (chosen != null && mounted) await _start(chosen);
  }

  /// What on the list isn't finished.
  Iterable<PercolateBook> get _waiting => [
    for (final (_, b) in _shown)
      if (_percent(b) < 100) _copy(b),
  ];

  void _more() {
    final l10n = context.l10n;
    final shelf = _shelf;
    unawaited(
      percolateMenu(context, _title, [
        (l10n.percolateAddBooks, _add),
        if (_books.isNotEmpty)
          (
            l10n.percolateDownloadAll,
            () => percolateKeepAll(context, ref, api, _books),
          ),
        if (shelf != null) ...[
          (l10n.percolateWhoCanSee, () => _share(shelf)),
          if (!_toBeRead) ...[
            (l10n.percolateRename, () => _rename(shelf)),
            if (api.hasShelfIcons ?? false)
              (l10n.percolateChangeIcon, () => _icon(shelf)),
            (l10n.percolateRemoveShelf, () => _delete(shelf)),
          ],
        ],
      ]),
    );
  }

  Future<void> _share(PercolateShelf shelf) async {
    final scope = await percolatePickScope(context, shelf.scope);
    if (scope != null) await _change(() => api.setShelfScope(shelf.id, scope));
  }

  Future<void> _icon(PercolateShelf shelf) async {
    final icon = await percolatePickShelfIcon(context, current: shelf.icon);
    if (icon != null) await _change(() => api.setShelfIcon(shelf.id, icon));
  }

  Future<void> _rename(PercolateShelf shelf) async {
    final name = await percolateAsk(
      context,
      context.l10n.percolateName,
      initial: shelf.name,
      maxLength: 100,
    );
    if (name != null) await _change(() => api.renameShelf(shelf.id, name));
  }

  Future<void> _delete(PercolateShelf shelf) async {
    final l10n = context.l10n;
    if (!await percolateConfirm(
          context,
          title: l10n.percolateRemoveShelf,
          body: l10n.percolateRemoveShelfBody(shelf.name),
          action: l10n.percolateDelete,
        ) ||
        !mounted) {
      return;
    }
    if (await percolateTry(context, () => api.removeShelf(shelf.id)) &&
        mounted) {
      Navigator.pop(context);
    }
  }

  String get _title =>
      _toBeRead ? context.l10n.percolateToBeRead : _shelf?.name ?? '';

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: PercolateBar(
      title: _title,
      actions: [
        IconButton(
          tooltip: context.l10n.percolateMore,
          icon: const Icon(Icons.more_vert),
          onPressed: !_loaded || (!_toBeRead && _shelf == null) ? null : _more,
        ),
      ],
    ),
    body: PercolateLoaded<bool>(
      load: _load,
      waiting: percolateMeasure(const PercolateSkeleton()),
      builder: (context, _, act) {
        _act = act;
        return percolateMeasure(
          ValueListenableBuilder(
            valueListenable: _desk.percents,
            builder: (context, _, _) => _page(context),
          ),
        );
      },
    ),
  );

  Widget _page(BuildContext context) {
    final l10n = context.l10n;
    final edges = MediaQuery.paddingOf(context);
    if (_books.isEmpty) {
      return ListView(
        padding: edges + const EdgeInsets.only(top: 12, bottom: 24),
        children: [
          PercolateWelcome(
            title: _toBeRead
                ? l10n.percolateToBeReadEmpty
                : l10n.percolateShelfEmpty,
            body: _toBeRead
                ? l10n.percolateToBeReadEmptyBody
                : l10n.percolateShelvesExplained,
            action: l10n.percolateAddFromLibrary,
            onAction: _shelf == null && !_toBeRead ? null : _add,
          ),
        ],
      );
    }
    _titles = _desk.titles;
    final shown = _shown;
    final waiting = _waiting.toList();
    final first = waiting.firstOrNull;
    final time = waiting.fold(Duration.zero, (sum, b) => sum + b.duration);
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, edges.top + 12, 16, 12),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  [
                    l10n.percolateBookCount(shown.length),
                    if (time > Duration.zero)
                      l10n.percolateToListenTo(
                        formatDurationText(l10n, time.inSeconds.toDouble()),
                      ),
                    if (_shelf case final s? when s.scope != 'private')
                      percolateScopeName(l10n, s.scope),
                  ].join(' · '),
                  style: percolateSoft(context).copyWith(fontSize: 15),
                ),
                if (first != null) ...[
                  const SizedBox(height: 12),
                  PercolateMainButton(
                    icon: percolateStartIcon(first),
                    label: _percent(first) > 0
                        ? l10n.percolateContinueWith(first.title)
                        : l10n.percolateStartWith(first.title),
                    onPressed: () => _start(first),
                  ),
                ],
                if (waiting.length > 1) ...[
                  const SizedBox(height: 8),
                  PercolateSideButton(
                    label: l10n.percolatePickForMe,
                    onPressed: _pickOne,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (_found.length > 1)
          SliverToBoxAdapter(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: TextButton(
                  onPressed: _chooseFormats,
                  child: Text(
                    _wanted.isEmpty
                        ? l10n.percolateFilter
                        : l10n.percolateFilterOn(_wanted.length),
                  ),
                ),
              ),
            ),
          ),
        SliverReorderableList(
          itemCount: shown.length,
          itemBuilder: (context, at) =>
              _row(context, at, shown[at].$1, shown[at].$2),
          onReorderItem: _move,
          proxyDecorator: (child, _, _) =>
              Material(type: MaterialType.transparency, child: child),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, edges.bottom + 24),
          sliver: SliverToBoxAdapter(
            child: PercolateSideButton(
              icon: Icons.add,
              label: l10n.percolateAddBooks,
              onPressed: _add,
            ),
          ),
        ),
      ],
    );
  }

  /// The row [at] of those shown, for the book in place [i] of the list.
  Widget _row(BuildContext context, int at, int i, PercolateBook b) {
    final l10n = context.l10n;
    final percent = _percent(b);
    // an older server keeps no order of its own, and among some of the books
    // there is no telling where one was put
    final ordered =
        (api.hasToBeRead ?? false) && _books.length > 1 && _wanted.isEmpty;
    void open() => unawaited(
      percolateOpen(
        context,
        PercolateBookScreen(api: api, book: _copy(b), books: _library),
      ),
    );
    return Dismissible(
      key: ValueKey(b.id),
      direction: DismissDirection.endToStart,
      background: const Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: Icon(Icons.delete_outline),
        ),
      ),
      onDismissed: (_) => _takeOut(b),
      child: PercolateRows(
        children: [
          PercolateHold(
            book: b,
            onOpen: open,
            after: () async => _act?.call(() async {}),
            child: PercolateRow(
              leading: PercolateThumb(
                child: PercolateCover(api: api, book: b, label: false),
              ),
              title: b.title,
              subtitle: [
                if (b.authors.isNotEmpty) b.authors,
                if (percent >= 100)
                  l10n.percolateFinished
                else if (percent > 0)
                  percolateLeft(l10n, _copy(b), percent)
                else if (b.duration > Duration.zero)
                  formatDurationText(l10n, b.duration.inSeconds.toDouble()),
                for (final f in _titles.formats(b))
                  percolateFormatName(l10n, f),
              ].join(' · '),
              below: percent > 0 && percent < 100
                  ? PercolateProgress(percent)
                  : null,
              onTap: open,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: l10n.percolateMore,
                    icon: const Icon(Icons.more_vert),
                    onPressed: () => percolateMenu(context, b.title, [
                      if (ordered && i > 0) ...[
                        (l10n.percolateMoveToTop, () => _move(i, 0)),
                        (l10n.percolateMoveUp, () => _move(i, i - 1)),
                      ],
                      if (ordered && i < _books.length - 1)
                        (l10n.percolateMoveDown, () => _move(i, i + 1)),
                      (l10n.percolateTakeOut, () => _takeOut(b)),
                    ]),
                  ),
                  if (ordered)
                    // the menu does the same without dragging
                    ExcludeSemantics(
                      child: ReorderableDragStartListener(
                        index: at,
                        child: const Padding(
                          padding: EdgeInsets.all(12),
                          child: Icon(Icons.drag_handle),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ticks any number of books, with a search. Closes with those ticked, in the
/// order they were ticked.
class PercolatePickBooks extends StatefulWidget {
  const PercolatePickBooks({required this.api, required this.books, super.key});

  final PercolateApi api;
  final List<PercolateBook> books;

  @override
  State<PercolatePickBooks> createState() => _PercolatePickBooksState();
}

class _PercolatePickBooksState extends State<PercolatePickBooks> {
  final _picked = <PercolateBook>[];
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shown = percolateFiltered(widget.books, search: _search);
    return Scaffold(
      appBar: PercolateBar(title: l10n.percolateAddBooks),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: PercolateMainButton(
            label: _picked.isEmpty
                ? l10n.percolateAdd
                : l10n.percolateAddCount(_picked.length),
            onPressed: _picked.isEmpty
                ? null
                : () => Navigator.pop(context, _picked),
          ),
        ),
      ),
      body: percolateMeasure(
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  labelText: l10n.percolateSearch,
                  hintText: l10n.percolateSearchHint,
                ),
                onChanged: (v) => setState(() => _search = v),
              ),
            ),
            if (shown.isEmpty) PercolateNote(l10n.percolateNothingFound),
            // a search for a series can be taken whole
            if (_search.isNotEmpty && shown.length > 1)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => setState(
                    () => _picked.addAll(
                      shown.where((b) => !_picked.contains(b)),
                    ),
                  ),
                  child: Text(l10n.percolateTickAll(shown.length)),
                ),
              ),
            Expanded(
              child: ListView.builder(
                itemCount: shown.length,
                itemBuilder: (context, i) => PercolateRows(
                  children: [
                    CheckboxListTile(
                      secondary: PercolateThumb(
                        child: PercolateCover(
                          api: widget.api,
                          book: shown[i],
                          label: false,
                        ),
                      ),
                      title: Text(shown[i].title),
                      subtitle: Text(
                        [
                          shown[i].authors,
                          ?shown[i].seriesLabel,
                        ].where((s) => s.isNotEmpty).join(' · '),
                      ),
                      value: _picked.contains(shown[i]),
                      onChanged: (on) => setState(
                        () => on ?? false
                            ? _picked.add(shown[i])
                            : _picked.remove(shown[i]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Picks one book, found by typing any part of what it is.
class PercolatePickBook extends StatefulWidget {
  const PercolatePickBook({
    required this.api,
    required this.books,
    required this.title,
    super.key,
  });

  final PercolateApi api;
  final List<PercolateBook> books;
  final String title;

  @override
  State<PercolatePickBook> createState() => _PercolatePickBookState();
}

class _PercolatePickBookState extends State<PercolatePickBook> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shown = percolateFiltered(widget.books, search: _search)
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return Scaffold(
      appBar: PercolateBar(title: widget.title),
      body: percolateMeasure(
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                autofocus: true,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  labelText: l10n.percolateSearch,
                  hintText: l10n.percolateSearchHint,
                ),
                onChanged: (v) => setState(() => _search = v),
              ),
            ),
            if (shown.isEmpty) PercolateNote(l10n.percolateNothingFound),
            Expanded(
              child: ListView.builder(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: shown.length,
                itemBuilder: (context, i) => PercolateRows(
                  children: [
                    PercolateRow(
                      leading: PercolateThumb(
                        child: PercolateCover(
                          api: widget.api,
                          book: shown[i],
                          label: false,
                        ),
                      ),
                      title: shown[i].title,
                      subtitle: [
                        shown[i].authors,
                        ?shown[i].seriesLabel,
                      ].where((s) => s.isNotEmpty).join(' · '),
                      onTap: () => Navigator.pop(context, shown[i]),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
