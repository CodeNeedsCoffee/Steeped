import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/patch_icons.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_book.dart';
import 'percolate_desk.dart';
import 'percolate_have.dart';
import 'percolate_releases.dart';
import 'percolate_social.dart';
import 'percolate_widgets.dart';

/// What a form of a book is called.
String percolateFormName(AppLocalizations l10n, String form) => switch (form) {
  'paperback' => l10n.percolatePaperback,
  'hardcover' => l10n.percolateHardcover,
  _ => percolateFormat(l10n, form),
};

/// The forms a wish is for, in words.
String percolateWishForms(AppLocalizations l10n, PercolateWish w) =>
    switch (w.forms) {
      null => percolateFormat(l10n, w.format),
      [] => l10n.percolateAnyForm,
      final forms => [
        for (final f in forms) percolateFormName(l10n, f),
      ].join(', '),
    };

/// The one format [forms] come down to, for whoever knows only formats. With
/// none picked, that of a form the [book] is listed in.
String _format(PercolateFind book, List<String> forms) {
  if (book.comic) return 'comic';
  final form =
      forms.firstOrNull ?? book.forms.firstOrNull ?? percolateForms.first;
  return form == 'paperback' || form == 'hardcover' ? 'print' : form;
}

/// The forms picked in a wish, whichever app made it.
List<String> _picked(PercolateWish w) =>
    w.forms ??
    switch (w.format) {
      'print' => const ['paperback', 'hardcover'],
      'audiobook' || 'ebook' => [w.format],
      _ => const [],
    };

/// My own open wishes, so every page can mark what is on the list.
class PercolateWished extends ChangeNotifier {
  PercolateWished(this.api);

  final PercolateApi api;
  List<PercolateWish> _mine = const [];
  var _gone = false;

  /// Marks are only missing when it can't be read.
  Future<void> read() async {
    try {
      final all = await api.wishes();
      _mine = [
        for (final w in all)
          if (w.owner == null && !w.got) w,
      ];
      if (!_gone) notifyListeners();
    } on PercolateException {
      // what was known stays
    }
  }

  PercolateWish? of(PercolateFind b) =>
      _mine.where((w) => w.ref == b.ref).firstOrNull ??
      _mine
          .where((w) => percolateSameBook(w.title, w.author, b.title, b.author))
          .firstOrNull;

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

/// The book of mine that [b] is; null when I have none.
PercolateBook? _have(BuildContext context, PercolateFind b) =>
    percolateDesk(context)?.have(b.title, author: b.author);

/// A cover from a shop, whole, over its own colours; a coloured one stands in
/// when there is none.
class PercolateFindCover extends StatelessWidget {
  const PercolateFindCover({
    required this.api,
    required this.title,
    required this.cover,
    this.label = true,
    super.key,
  });

  final PercolateApi api;
  final String title;
  final String? cover;

  /// Whether a stand-in carries the title; not when it is very small.
  final bool label;

  @override
  Widget build(BuildContext context) {
    final none = PercolateNoCover(title: title, label: label);
    final cover = this.cover;
    if (cover == null || cover.isEmpty || api.server == null) return none;
    final picture = ResizeImage(
      CachedNetworkImageProvider(
        api.findCoverUrl(cover),
        cacheManager: percolateCoverCache,
        headers: api.authHeaders,
      ),
      width: 480,
    );
    Widget image(BoxFit fit, {Color? shade}) => Image(
      image: picture,
      fit: fit,
      color: shade,
      colorBlendMode: BlendMode.srcATop,
      excludeFromSemantics: true,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        none,
        image(BoxFit.cover, shade: const Color(0x8C000000)),
        image(BoxFit.contain),
      ],
    );
  }
}

/// Says that a book is mine already, or on my list.
class PercolateFindMark extends StatelessWidget {
  const PercolateFindMark({required this.mine, super.key});

  /// In my library, and not only on my list.
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Icon(
          mine ? Icons.check_circle : Icons.bookmark,
          size: 16,
          color: scheme.primary,
        ),
        Flexible(
          child: Text(
            mine
                ? context.l10n.percolateInYourLibrary
                : context.l10n.percolateOnYourWishes,
            style: percolateSoft(
              context,
            ).copyWith(color: scheme.onSurface, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

void _open(
  BuildContext context,
  PercolateApi api,
  PercolateWished wished,
  PercolateFind book,
) => unawaited(
  percolateOpen(
    context,
    PercolateFindScreen(api: api, wished: wished, book: book),
  ),
);

/// A book on a shelf.
class _Tile extends StatelessWidget {
  const _Tile({required this.api, required this.wished, required this.book});

  final PercolateApi api;
  final PercolateWished wished;
  final PercolateFind book;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final size = percolateTileSize(context);
    final text = Theme.of(
      context,
    ).textTheme.bodyMedium!.copyWith(fontSize: 13.5, height: 1.35);
    final mine = _have(context, book) != null;
    final listed = wished.of(book) != null;
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: [
        book.title,
        if (book.author.isNotEmpty) book.author,
        if (mine) l10n.percolateInYourLibrary,
        if (listed) l10n.percolateOnYourWishes,
      ].join(', '),
      onTap: () => _open(context, api, wished, book),
      child: InkWell(
        onTap: () => _open(context, api, wished, book),
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: size,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox.square(
                dimension: size,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PercolateBound(
                      child: PercolateFindCover(
                        api: api,
                        title: book.title,
                        cover: book.cover,
                      ),
                    ),
                    if (mine || listed)
                      PositionedDirectional(
                        top: 6,
                        end: 6,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              mine ? Icons.check : Icons.bookmark,
                              size: 14,
                              color: scheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: percolateBookcase(context) ? 28 : 6),
              Text(
                book.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text,
              ),
              if (book.author.isNotEmpty)
                Text(
                  book.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: percolateSoft(context),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Books one under the other.
class _Rows extends StatelessWidget {
  const _Rows({required this.api, required this.wished, required this.books});

  final PercolateApi api;
  final PercolateWished wished;
  final List<PercolateFind> books;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: wished,
    builder: (context, _) => PercolateRows(
      children: [
        for (final b in books)
          PercolateRow(
            leading: PercolateThumb(
              size: 56,
              child: PercolateFindCover(
                api: api,
                title: b.title,
                cover: b.cover,
                label: false,
              ),
            ),
            title: b.title,
            subtitle: [
              if (b.author.isNotEmpty) b.author,
              if (b.year case final year?) '$year',
              if (b.comic) context.l10n.percolateComic,
            ].join(', '),
            below: _have(context, b) != null
                ? const PercolateFindMark(mine: true)
                : wished.of(b) != null
                ? const PercolateFindMark(mine: false)
                : null,
            onTap: () => _open(context, api, wished, b),
          ),
      ],
    ),
  );
}

/// One shelf, read when it comes into view. A shelf that can't be read says
/// so in its own place, and the others go on.
class _Shelf extends StatefulWidget {
  const _Shelf({
    required this.api,
    required this.wished,
    required this.shelf,
    super.key,
  });

  final PercolateApi api;
  final PercolateWished wished;
  final PercolateFindShelf shelf;

  @override
  State<_Shelf> createState() => _ShelfState();
}

class _ShelfState extends State<_Shelf> with AutomaticKeepAliveClientMixin {
  /// More than this many are on the shelf's own page.
  static const _most = 20;

  List<PercolateFind>? _books;
  String? _problem;

  @override
  bool get wantKeepAlive => _books != null;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    try {
      _books = await widget.api.findShelf(widget.shelf.id);
      _problem = null;
    } on PercolateException catch (e) {
      _problem = e.message;
    }
    if (!mounted) return;
    setState(() {});
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = context.l10n;
    final books = _books, problem = _problem;
    if (books != null && books.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PercolateHeading(
          widget.shelf.title,
          action: (books?.length ?? 0) > _most ? l10n.percolateSeeAll : null,
          onAction: () => percolateOpen(
            context,
            PercolateFindListScreen(
              api: widget.api,
              wished: widget.wished,
              title: widget.shelf.title,
              load: () async => (books: books!, missing: const <String>[]),
            ),
          ),
        ),
        if (books != null)
          ListenableBuilder(
            listenable: widget.wished,
            builder: (context, _) => PercolateShelfRow(
              children: [
                for (final b in books.take(_most))
                  _Tile(api: widget.api, wished: widget.wished, book: b),
              ],
            ),
          )
        else if (problem != null) ...[
          PercolateNote(problem),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextButton(
                style: percolateFlush,
                onPressed: () {
                  setState(() => _problem = null);
                  unawaited(_read());
                },
                child: Text(l10n.percolateTryAgain),
              ),
            ),
          ),
        ] else
          // as high as the shelf will be, so what is below doesn't jump
          SizedBox(
            height: percolateTileSize(context) + 60,
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: l10n.percolateLoading,
              ),
            ),
          ),
      ],
    );
  }
}

/// A list of books: a whole shelf, or all by one author.
class PercolateFindListScreen extends StatelessWidget {
  const PercolateFindListScreen({
    required this.api,
    required this.wished,
    required this.title,
    required this.load,
    super.key,
  });

  final PercolateApi api;
  final PercolateWished wished;
  final String title;
  final Future<PercolateFinds> Function() load;

  @override
  Widget build(BuildContext context) => PercolatePage<PercolateFinds>(
    title: title,
    load: load,
    builder: (context, found, act) => [..._found(context, api, wished, found)],
  );
}

List<Widget> _found(
  BuildContext context,
  PercolateApi api,
  PercolateWished wished,
  PercolateFinds found,
) => [
  if (found.missing.isNotEmpty)
    PercolateNote(context.l10n.percolateDidntAnswer(found.missing.join(', ')))
  else if (found.books.isEmpty)
    PercolateNote(context.l10n.percolateNothingFound),
  if (found.books.isNotEmpty)
    _Rows(api: api, wished: wished, books: found.books),
];

/// Shelves of books from shops and libraries, and a search over all of them.
class PercolateBrowseScreen extends StatefulWidget {
  const PercolateBrowseScreen({required this.api, this.search = '', super.key});

  final PercolateApi api;

  /// What to look for straight away, if anything.
  final String search;

  @override
  State<PercolateBrowseScreen> createState() => _PercolateBrowseScreenState();
}

class _PercolateBrowseScreenState extends State<PercolateBrowseScreen> {
  PercolateApi get api => widget.api;
  late final _wished = PercolateWished(api);
  final _search = TextEditingController();

  Map<String, List<PercolateFindShelf>>? _shelves;
  String? _problem;
  var _section = 'all';

  /// What was searched for, and what came of it; empty while looking around.
  String _asked = '';
  PercolateFinds? _results;
  String? _refused;

  @override
  void initState() {
    super.initState();
    unawaited(_wished.read());
    unawaited(_read());
    if (widget.search.isNotEmpty) {
      _search.text = widget.search;
      unawaited(_ask());
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _wished.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    Map<String, List<PercolateFindShelf>>? shelves;
    String? problem;
    try {
      shelves = await api.findShelves();
    } on PercolateException catch (e) {
      problem = e.message;
    }
    if (!mounted) return;
    setState(() {
      _shelves = shelves;
      _problem = problem;
    });
  }

  Future<void> _ask() async {
    final words = _search.text.trim();
    if (words.isEmpty) return _clear();
    setState(() {
      _asked = words;
      _results = null;
      _refused = null;
    });
    PercolateFinds? results;
    String? refused;
    try {
      results = await api.findBooks(words);
    } on PercolateException catch (e) {
      refused = e.message;
    }
    // another search may have been started since
    if (!mounted || _asked != words) return;
    setState(() {
      _results = results;
      _refused = refused;
    });
  }

  void _clear() {
    _search.clear();
    setState(() {
      _asked = '';
      _results = null;
      _refused = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sections = {
      'all': l10n.percolateEverything,
      'audiobooks': l10n.percolateAudio,
      'ebooks': l10n.percolateEbooks,
      'paper': l10n.percolatePaper,
      'comics': l10n.percolateComics,
    };
    final shelves = _shelves?[_section] ?? const <PercolateFindShelf>[];
    Widget again(String problem, VoidCallback retry) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PercolateNote(problem),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: PercolateSideButton(
            label: l10n.percolateTryAgain,
            onPressed: retry,
          ),
        ),
      ],
    );
    final waiting = Padding(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: CircularProgressIndicator(semanticsLabel: l10n.percolateLoading),
      ),
    );
    final top = [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          maxLength: 200,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            labelText: l10n.percolatePaperSearch,
            counterText: '',
            suffixIcon: _asked.isEmpty && _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: l10n.percolateCloseSearch,
                    icon: const Icon(Icons.close),
                    onPressed: _clear,
                  ),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _ask(),
        ),
      ),
      if (_asked.isEmpty)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            spacing: 8,
            children: [
              for (final MapEntry(:key, :value) in sections.entries)
                PercolateChip(
                  label: value,
                  selected: _section == key,
                  onSelected: (_) => setState(() => _section = key),
                ),
            ],
          ),
        ),
    ];
    final rest = _asked.isNotEmpty
        ? [
            if (_refused case final refused?)
              again(refused, _ask)
            else if (_results case final results?)
              ..._found(context, api, _wished, results)
            else
              waiting,
            if (_results != null || _refused != null)
              ListTile(
                leading: const PatchIcon(PatchIcons.favorite),
                title: Text(l10n.percolateNotListed),
                subtitle: Text(l10n.percolateTypeItIn),
                onTap: () async {
                  if (await percolateTypeWish(context, api, title: _asked)) {
                    await _wished.read();
                  }
                },
              ),
          ]
        : _problem != null
        ? [
            again(_problem!, () {
              setState(() => _problem = null);
              unawaited(_read());
            }),
          ]
        : _shelves == null
        ? [waiting]
        : null;
    final count = top.length + (rest?.length ?? shelves.length);
    return PopScope(
      // back leaves the search first
      canPop: _asked.isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _clear();
      },
      child: Scaffold(
        appBar: PercolateBar(title: l10n.percolateFindBooks),
        body: percolateMeasure(
          ListView.builder(
            key: ValueKey(_asked.isEmpty ? _section : 'found'),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: count,
            itemBuilder: (context, i) {
              if (i < top.length) return top[i];
              if (rest != null) return rest[i - top.length];
              final shelf = shelves[i - top.length];
              return _Shelf(
                key: ValueKey(shelf.id),
                api: api,
                wished: _wished,
                shelf: shelf,
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A book I may not have: what it is, and in which form I would like it.
class PercolateFindScreen extends StatefulWidget {
  const PercolateFindScreen({
    required this.api,
    required this.wished,
    required this.book,
    super.key,
  });

  final PercolateApi api;
  final PercolateWished wished;
  final PercolateFind book;

  @override
  State<PercolateFindScreen> createState() => _PercolateFindScreenState();
}

class _PercolateFindScreenState extends State<PercolateFindScreen> {
  PercolateApi get api => widget.api;

  PercolateFindPage? _page;
  String? _problem;
  var _reading = true;

  /// The wish as it was last read, and what is picked now.
  PercolateWish? _wish;
  var _forms = <String>{};
  var _isbn = '';
  var _shared = false;
  var _touched = false;
  var _busy = false;

  PercolateFind get _book => _page?.book ?? widget.book;

  @override
  void initState() {
    super.initState();
    if (widget.wished.of(widget.book) case final wish?) _take(wish);
    widget.wished.addListener(_match);
    unawaited(_read());
    unawaited(() async {
      final shared = (await api.sharingChoices()).wishes != 'private';
      if (mounted && _wish == null && !_touched) {
        setState(() => _shared = shared);
      }
    }());
  }

  @override
  void dispose() {
    widget.wished.removeListener(_match);
    super.dispose();
  }

  void _take(PercolateWish? wish) {
    _wish = wish;
    _touched = false;
    if (wish == null) return;
    _forms = {..._picked(wish)};
    _isbn = wish.isbn;
    _shared = wish.shared;
  }

  /// Takes over what the list says, unless something else was picked since.
  void _match() {
    final wish = widget.wished.of(widget.book);
    if (wish?.id == _wish?.id && _touched) return;
    setState(() => _take(wish));
  }

  /// What can be told at once first, then the rest.
  Future<void> _read() async {
    Future<void> one({required bool quick}) async {
      final page = await api.findPage(widget.book.ref, quick: quick);
      if (mounted) setState(() => _page = page);
    }

    try {
      await one(quick: true);
      await one(quick: false);
      _problem = null;
    } on PercolateException catch (e) {
      _problem = e.message;
    }
    if (mounted) setState(() => _reading = false);
  }

  void _pick(VoidCallback change) => setState(() {
    _touched = true;
    change();
  });

  Future<void> _save() async {
    final l10n = context.l10n;
    final book = _book, wish = _wish;
    final forms = [
      for (final f in percolateForms)
        if (_forms.contains(f)) f,
    ];
    setState(() => _busy = true);
    final saved = await percolateTry(context, () async {
      if (wish != null) {
        await api.changeWish(
          wish.id,
          title: wish.title,
          author: wish.author,
          format: _format(book, forms),
          shared: _shared,
          forms: forms,
          isbn: _isbn,
        );
      } else {
        await api.addWish(
          title: book.title,
          author: book.author,
          format: _format(book, forms),
          shared: _shared,
          forms: forms,
          isbn: _isbn,
          ref: book.ref,
          year: book.year,
          cover: book.cover,
        );
      }
      _touched = false;
      await widget.wished.read();
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) percolateSay(context, l10n.percolateOnWishList(book.title));
  }

  Future<void> _remove(PercolateWish wish) async {
    setState(() => _busy = true);
    final gone = await percolateTry(context, () async {
      await api.deleteWish(wish.id);
      _touched = false;
      await widget.wished.read();
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (!gone) return;
    percolateSay(
      context,
      context.l10n.percolateRemoved(wish.title),
      undo: () async {
        await percolateWishAgain(api, wish);
        await widget.wished.read();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final book = _book, page = _page, wish = _wish;
    final mine = _have(context, book);
    final cover = (MediaQuery.sizeOf(context).width * 0.5).clamp(160.0, 240.0);
    final shop = page?.editions
        .where((e) => e.store.isNotEmpty)
        .firstOrNull
        ?.store;
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: child,
    );
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: const PercolateBar(),
      body: Builder(
        builder: (context) => percolateList(context, [
          Center(
            child: ExcludeSemantics(
              child: SizedBox.square(
                dimension: cover,
                child: PercolateBound(
                  child: PercolateFindCover(
                    api: api,
                    title: book.title,
                    cover: book.cover,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          inset(
            Semantics(
              header: true,
              child: Text(
                book.title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (book.author.isNotEmpty)
            Center(
              child: TextButton(
                onPressed: () => percolateOpen(
                  context,
                  PercolateFindListScreen(
                    api: api,
                    wished: widget.wished,
                    title: book.author,
                    load: () => api.findBy(book.author),
                  ),
                ),
                child: Text(book.author, textAlign: TextAlign.center),
              ),
            ),
          inset(
            Text(
              [
                if (book.series.isNotEmpty) book.series,
                if (book.comic) l10n.percolateComic,
                if (book.genre.isNotEmpty) book.genre,
                if (book.year case final year?) '$year',
              ].join(', '),
              textAlign: TextAlign.center,
              style: percolateSoft(context),
            ),
          ),
          if (mine != null) ...[
            const SizedBox(height: 12),
            const Center(child: PercolateFindMark(mine: true)),
            const SizedBox(height: 8),
            Center(
              child: PercolateSideButton(
                label: l10n.percolateOpenMine,
                onPressed: () => percolateOpen(
                  context,
                  PercolateBookScreen(
                    api: api,
                    book: mine,
                    books: percolateDesk(context)!.books.value,
                  ),
                ),
              ),
            ),
          ],
          PercolateHeading(l10n.percolateWhichForm),
          inset(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final f in percolateForms)
                      PercolateChip(
                        label: percolateFormName(l10n, f),
                        selected: _forms.contains(f),
                        onSelected: (on) => _pick(() {
                          _forms = {..._forms};
                          on ? _forms.add(f) : _forms.remove(f);
                          // it was of the forms picked before
                          _isbn = '';
                        }),
                      ),
                  ],
                ),
                Text(
                  l10n.percolateWhichFormHint,
                  style: percolateSoft(context),
                ),
              ],
            ),
          ),
          percolateTiles(
            context,
            inset(
              SwitchListTile(
                title: Text(l10n.percolateShareWish),
                value: _shared,
                onChanged: (on) => _pick(() => _shared = on),
              ),
            ),
          ),
          const SizedBox(height: 8),
          inset(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                if (wish != null && !_touched)
                  const Center(child: PercolateFindMark(mine: false))
                else
                  PercolateMainButton(
                    label: wish == null
                        ? l10n.percolateAddToWishes
                        : l10n.percolateSave,
                    busy: _busy,
                    onPressed: _busy ? null : _save,
                  ),
                if (wish != null)
                  Center(
                    child: TextButton(
                      onPressed: _busy ? null : () => _remove(wish),
                      child: Text(l10n.percolateTakeOffWishes),
                    ),
                  ),
              ],
            ),
          ),
          if (page != null && page.editions.isNotEmpty) ...[
            PercolateHeading(l10n.percolateEditions),
            inset(
              Text(l10n.percolateEditionsHint, style: percolateSoft(context)),
            ),
            const SizedBox(height: 8),
            PercolateRows(
              children: [
                for (final e in page.editions)
                  Semantics(
                    selected: e.isbn.isNotEmpty && e.isbn == _isbn,
                    child: PercolateRow(
                      title: percolateFormName(l10n, e.form),
                      subtitle: [
                        if (e.publisher.isNotEmpty) e.publisher,
                        if (e.year case final year?) '$year',
                        if (e.pages case final pages?)
                          l10n.percolatePageCount(pages),
                        if (e.isbn.isNotEmpty) 'ISBN ${e.isbn}',
                      ].join(', '),
                      trailing: e.isbn.isNotEmpty && e.isbn == _isbn
                          ? const Icon(Icons.check)
                          : null,
                      onTap: e.isbn.isEmpty
                          ? null
                          : () => _pick(() {
                              final off = _isbn == e.isbn;
                              _isbn = off ? '' : e.isbn;
                              if (!off) _forms = {e.form};
                            }),
                    ),
                  ),
              ],
            ),
          ],
          if (page != null && page.about.isNotEmpty) ...[
            PercolateHeading(l10n.percolateAbout),
            inset(
              Text(
                page.about,
                style: theme.textTheme.bodyLarge!.copyWith(
                  fontSize: 15,
                  height: 1.45,
                ),
              ),
            ),
          ],
          if (_reading)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(
                  semanticsLabel: l10n.percolateLoading,
                ),
              ),
            )
          else if (_problem != null)
            PercolateNote(_problem!)
          else if (page != null && page.missing.isNotEmpty)
            PercolateNote(l10n.percolateDidntAnswer(page.missing.join(', '))),
          if (shop != null) inset(_ShopBadge(url: shop)),
        ]),
      ),
    );
  }
}

/// Puts back a wish that was taken off.
Future<void> percolateWishAgain(PercolateApi api, PercolateWish w) =>
    api.addWish(
      title: w.title,
      author: w.author,
      format: w.format,
      shared: w.shared,
      forms: w.forms,
      isbn: w.isbn,
      ref: w.ref,
      year: w.year,
      cover: w.cover,
    );

/// Apple's own badge, which its terms want beside what came from its store.
/// The artwork is theirs and is shown as it comes.
class _ShopBadge extends StatelessWidget {
  const _ShopBadge({required this.url});

  final String url;

  Future<void> _open(BuildContext context) async {
    final uri = Uri.tryParse(url);
    var opened = false;
    try {
      opened =
          uri != null &&
          uri.scheme == 'https' &&
          await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // nothing here opens links
    }
    if (!opened && context.mounted) await percolateCopy(context, url);
  }

  @override
  Widget build(BuildContext context) => Padding(
    // the clear space the badge is to have around it
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Semantics(
        button: true,
        label: context.l10n.percolateGetOnAppleBooks,
        excludeSemantics: true,
        onTap: () => _open(context),
        child: GestureDetector(
          onTap: () => _open(context),
          child: Image.asset(
            'assets/badges/get-it-on-apple-books.png',
            height: 43,
          ),
        ),
      ),
    ),
  );
}
