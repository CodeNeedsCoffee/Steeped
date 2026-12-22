import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';

/// A book's cover, or a book shape when it has none.
class PercolateCover extends StatelessWidget {
  const PercolateCover({required this.api, required this.book, super.key});

  final PercolateApi api;
  final PercolateBook book;

  @override
  Widget build(BuildContext context) => Image.network(
    api.coverUrl(book.id),
    headers: api.authHeaders,
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.menu_book)),
    ),
  );
}

/// Which books to show.
enum PercolateFilter { all, audio, ebook, comic, downloaded }

/// How they're laid out or gathered.
enum PercolateView { grid, list, series, authors, collections }

/// The books matching a search and a filter.
List<PercolateBook> percolateFiltered(
  List<PercolateBook> books, {
  String search = '',
  PercolateFilter filter = PercolateFilter.all,
  Set<String> downloaded = const {},
}) {
  final q = search.toLowerCase();
  return [
    for (final b in books)
      if ('${b.title} ${b.authors} ${b.series ?? ''}'.toLowerCase().contains(
            q,
          ) &&
          switch (filter) {
            PercolateFilter.all => true,
            PercolateFilter.audio => b.hasAudio,
            PercolateFilter.ebook => b.hasEbook,
            PercolateFilter.comic => b.isComic,
            PercolateFilter.downloaded => downloaded.contains(b.id),
          })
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

/// The library: every book I can open, as a cover grid, a list, or gathered
/// by series, author or collection.
class PercolateLibrary extends StatefulWidget {
  const PercolateLibrary({
    required this.api,
    required this.books,
    required this.downloaded,
    required this.onOpen,
    this.playing,
    super.key,
  });

  final PercolateApi api;
  final List<PercolateBook> books;
  final Set<String> downloaded;
  final void Function(PercolateBook) onOpen;

  /// The id of the book in the player.
  final String? playing;

  @override
  State<PercolateLibrary> createState() => _PercolateLibraryState();
}

class _PercolateLibraryState extends State<PercolateLibrary> {
  String _search = '';
  PercolateFilter _filter = PercolateFilter.all;
  PercolateView _view = PercolateView.grid;

  /// Collections, once asked for: (name, book ids).
  Future<List<(String, Set<String>)>>? _collections;

  String _filterName(AppLocalizations l10n, PercolateFilter f) => switch (f) {
    PercolateFilter.all => l10n.percolateAll,
    PercolateFilter.audio => l10n.percolateAudiobook,
    PercolateFilter.ebook => l10n.percolateEbook,
    PercolateFilter.comic => l10n.percolateComic,
    PercolateFilter.downloaded => l10n.percolateDownloaded,
  };

  String _viewName(AppLocalizations l10n, PercolateView v) => switch (v) {
    PercolateView.grid => l10n.percolateGrid,
    PercolateView.list => l10n.percolateList,
    PercolateView.series => l10n.percolateSeries,
    PercolateView.authors => l10n.percolateAuthors,
    PercolateView.collections => l10n.percolateCollections,
  };

  Widget _tile(PercolateBook b) => ListTile(
    leading: SizedBox.square(
      dimension: 48,
      child: PercolateCover(api: widget.api, book: b),
    ),
    title: Text(b.title),
    subtitle: b.authors.isEmpty && b.series == null
        ? null
        : Text(
            [if (b.authors.isNotEmpty) b.authors, ?b.seriesLabel].join(' · '),
          ),
    trailing: widget.downloaded.contains(b.id)
        ? Icon(
            Icons.download_done,
            semanticLabel: context.l10n.percolateDownloaded,
          )
        : null,
    selected: b.id == widget.playing,
    onTap: () => widget.onOpen(b),
  );

  Widget _grid(List<PercolateBook> books) => LayoutBuilder(
    builder: (context, box) {
      // fewer, larger covers when the text is large
      final large = MediaQuery.textScalerOf(context).scale(10) > 13;
      final across = (box.maxWidth / (large ? 180 : 120)).floor().clamp(2, 8);
      return GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: across,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: large ? 0.55 : 0.66,
        ),
        itemCount: books.length,
        itemBuilder: (context, i) {
          final b = books[i];
          return Semantics(
            button: true,
            label: [b.title, b.authors].where((s) => s.isNotEmpty).join(', '),
            excludeSemantics: true,
            onTap: () => widget.onOpen(b),
            child: InkWell(
              onTap: () => widget.onOpen(b),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: PercolateCover(api: widget.api, book: b),
                    ),
                  ),
                  Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  Widget _gathered(Map<String, List<PercolateBook>> groups) {
    if (groups.isEmpty) {
      return ListView(
        children: [ListTile(title: Text(context.l10n.percolateNoBooks))],
      );
    }
    return ListView(
      children: [
        for (final MapEntry(:key, :value) in groups.entries)
          ExpansionTile(
            title: Text(key),
            subtitle: Text(context.l10n.percolateBooksCount(value.length)),
            children: [for (final b in value) _tile(b)],
          ),
      ],
    );
  }

  Widget _body(List<PercolateBook> shown) {
    final none = ListView(
      children: [ListTile(title: Text(context.l10n.percolateNoBooks))],
    );
    return switch (_view) {
      PercolateView.series => _gathered(percolateGathered(shown, series: true)),
      PercolateView.authors => _gathered(
        percolateGathered(shown, series: false),
      ),
      PercolateView.collections => FutureBuilder(
        future: _collections ??= widget.api.sharedCollections(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ListView(
              children: [ListTile(title: Text('${snapshot.error}'))],
            );
          }
          final found = snapshot.data;
          if (found == null) {
            return Center(
              child: CircularProgressIndicator(
                semanticsLabel: context.l10n.percolateLoading,
              ),
            );
          }
          return _gathered({
            for (final (name, ids) in found)
              name: [
                for (final b in shown)
                  if (ids.contains(b.id)) b,
              ],
          });
        },
      ),
      _ when shown.isEmpty => none,
      PercolateView.grid => _grid(shown),
      PercolateView.list => ListView.builder(
        itemCount: shown.length,
        itemBuilder: (context, i) => _tile(shown[i]),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shown = percolateFiltered(
      widget.books,
      search: _search,
      filter: _filter,
      downloaded: widget.downloaded,
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            onChanged: (v) => setState(() => _search = v),
            decoration: InputDecoration(
              labelText: l10n.percolateSearch,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: PopupMenuButton<PercolateView>(
                tooltip: l10n.percolateViewAs,
                icon: const Icon(Icons.grid_view),
                onSelected: (v) => setState(() {
                  _view = v;
                  _collections = null;
                }),
                itemBuilder: (_) => [
                  for (final v in PercolateView.values)
                    CheckedPopupMenuItem(
                      value: v,
                      checked: v == _view,
                      child: Text(_viewName(l10n, v)),
                    ),
                ],
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              for (final f in PercolateFilter.values)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(_filterName(l10n, f)),
                    selected: f == _filter,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                ),
            ],
          ),
        ),
        Expanded(child: _body(shown)),
      ],
    );
  }
}
