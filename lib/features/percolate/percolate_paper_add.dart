import 'dart:async';
import 'dart:io' show Platform;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_book.dart';
import 'percolate_desk.dart';
import 'percolate_library.dart';
import 'percolate_scan.dart';
import 'percolate_titles.dart';
import 'percolate_widgets.dart';

/// What a circle of mine reads.
typedef PercolateCircleStory = ({
  String circle,
  String name,
  String work,
  String title,
});

/// The digits of an ISBN typed any way, or null when it isn't one.
String? percolateIsbn(String typed) {
  final s = typed.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  int digit(int i) => s[i] == 'X' ? 10 : int.parse(s[i]);
  if (RegExp(r'^97[89]\d{10}$').hasMatch(s)) {
    var sum = 0;
    for (var i = 0; i < 13; i++) {
      sum += digit(i) * (i.isOdd ? 3 : 1);
    }
    return sum % 10 == 0 ? s : null;
  }
  if (RegExp(r'^\d{9}[\dX]$').hasMatch(s)) {
    var sum = 0;
    for (var i = 0; i < 10; i++) {
      sum += digit(i) * (10 - i);
    }
    return sum % 11 == 0 ? s : null;
  }
  return null;
}

String _plain(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

/// Adds a paper copy of [book], or of the [story] a circle reads. Returns its
/// id, or null when it was called off.
Future<String?> percolateAddPaperOf(
  BuildContext context,
  WidgetRef ref,
  PercolateApi api, {
  PercolateBook? book,
  PercolateCircleStory? story,
}) => _details(context, ref, api, (
  title: book?.title ?? story!.title,
  authors: [if (book != null && book.authors.isNotEmpty) book.authors],
  book: book,
  story: story,
  found: null,
  isbn: '',
));

/// What a paper copy is to be made of.
typedef _Pick = ({
  String title,
  List<String> authors,
  PercolateBook? book,
  PercolateCircleStory? story,
  PercolateEdition? found,
  String isbn,
});

typedef _Filled = ({
  String title,
  String author,
  int? pages,
  int? page,
  bool share,
  PercolateBook? link,
});

Future<String?> _details(
  BuildContext context,
  WidgetRef ref,
  PercolateApi api,
  _Pick pick, {
  bool typed = false,
  Future<_Pick?> Function(_Pick)? settle,
}) async {
  final desk = ref.read(percolateDeskProvider);
  // adding paper to a title I already share shouldn't hide where I am
  var shared = false;
  if (pick.book case final book?) {
    try {
      final answers = await Future.wait([
        for (final b in desk.titles.copies(book)) ...[
          api.progressShares(b.id).then((s) => s.isNotEmpty),
          api.progressSharedWithFriends(b.id),
        ],
      ]).timeout(const Duration(seconds: 4));
      shared = answers.contains(true);
    } catch (_) {
      // it starts private then, and can be shared from its page
    }
  }
  if (!context.mounted) return null;
  final filled = await percolateSheet<_Filled>(
    context,
    (_) => _DetailsSheet(
      pick: pick,
      typed: typed,
      shared: shared,
      // nothing to link where it is already a copy of a book or a story
      books: pick.book != null || pick.story != null
          ? const []
          : [
              for (final b in desk.titles.once(desk.books.value))
                if (!b.isPaper) b,
            ],
    ),
  );
  if (filled == null || !context.mounted) return null;
  final authors = [
    for (final a in filled.author.split(','))
      if (a.trim().isNotEmpty) a.trim(),
  ];
  if (filled.link case final link?) {
    pick = (
      title: link.title,
      authors: pick.authors,
      book: link,
      story: null,
      found: pick.found,
      isbn: pick.isbn,
    );
  } else if (settle != null) {
    // only now is it known what it is called
    final settled = await settle((
      title: filled.title,
      authors: authors,
      book: null,
      story: null,
      found: null,
      isbn: pick.isbn,
    ));
    if (settled == null || !context.mounted) return null;
    pick = settled;
  }
  final made = pick;
  String? id;
  await percolateTry(context, () async {
    final found = made.found;
    id = await api.addPaper(
      // a copy of mine lends its details
      title: made.book == null ? filled.title : null,
      // a linked book lends its own
      authors: filled.link != null
          ? const []
          : typed
          ? authors
          : found?.authors ?? const [],
      pages: filled.pages,
      isbn: found?.isbn ?? made.isbn,
      openLibrary: found?.work ?? '',
      book: made.book?.id,
      work: made.book == null ? made.story?.work : null,
      page: filled.page,
      share: filled.share,
      circle: filled.share ? made.story?.circle : null,
    );
    if (found?.cover case final cover?) {
      try {
        await api.setPaperCover(id!, cover);
      } on PercolateException {
        // it does without a picture
      }
    }
    try {
      desk.books.value = await api.books();
      await desk.readPlaces(api);
    } on PercolateException {
      // read again with the library
    }
    desk.touch();
    if (context.mounted) {
      percolateSay(context, context.l10n.percolatePaperAdded(filled.title));
    }
  });
  return id;
}

/// The last things to say about a paper book before it is added.
class _DetailsSheet extends StatefulWidget {
  const _DetailsSheet({
    required this.pick,
    required this.typed,
    required this.shared,
    required this.books,
  });

  /// The books in the library it may be said to be a copy of.
  final List<PercolateBook> books;

  final _Pick pick;
  final bool typed;
  final bool shared;

  @override
  State<_DetailsSheet> createState() => _DetailsSheetState();
}

class _DetailsSheetState extends State<_DetailsSheet> {
  late final _title = TextEditingController(text: widget.pick.title);
  late final _author = TextEditingController(
    text: widget.pick.authors.join(', '),
  );
  late final _pages = TextEditingController(
    text: '${widget.pick.found?.pages ?? ''}',
  );
  final _page = TextEditingController();
  late bool _share = _mayShare;
  PercolateBook? _link;

  Future<void> _chooseLink() async {
    final chosen = await percolatePick<PercolateBook>(
      context,
      [
        for (final b in widget.books)
          (b, [b.title, if (b.authors.isNotEmpty) b.authors].join(', ')),
      ],
      current: _link,
      title: context.l10n.percolateLinkBook,
    );
    if (chosen != null && mounted) setState(() => _link = chosen);
  }

  bool get _mayShare => widget.shared || widget.pick.story != null;

  @override
  void dispose() {
    for (final c in [_title, _author, _pages, _page]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _read(TextEditingController c) {
    final n = int.tryParse(c.text.trim());
    return n == null || n <= 0 ? null : n;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pages = _read(_pages), page = _read(_page);
    // a page says nothing without the last one
    final fits = page == null || (pages != null && page <= pages);
    Widget number(TextEditingController c, String label, [String? help]) =>
        TextField(
          controller: c,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(5),
          ],
          decoration: InputDecoration(labelText: label, helperText: help),
          onChanged: (_) => setState(() {}),
        );
    return PercolateSheet(
      title: widget.typed ? l10n.percolateAddPaper : widget.pick.title,
      body: widget.typed || widget.pick.authors.isEmpty
          ? null
          : widget.pick.authors.join(', '),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (widget.typed) ...[
            TextField(
              controller: _title,
              autofocus: true,
              maxLength: 500,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: l10n.percolateTitleField,
                counterText: '',
              ),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: _author,
              maxLength: 200,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: l10n.percolateWishAuthor,
                counterText: '',
              ),
            ),
          ],
          if (widget.books.isNotEmpty)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.menu_book),
              title: Text(_link?.title ?? l10n.percolateLinkBook),
              subtitle: Text(
                _link == null
                    ? l10n.percolateLinkBookHint
                    : l10n.percolateLinkBookChosen,
              ),
              trailing: _link == null
                  ? null
                  : IconButton(
                      tooltip: l10n.percolateRemove,
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _link = null),
                    ),
              onTap: _chooseLink,
            ),
          number(_pages, l10n.percolateLastPage, l10n.percolateLastPageHint),
          number(_page, l10n.percolatePageNow),
          if (_mayShare)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.percolateSharePlace),
              subtitle: Text(
                [
                  if (widget.shared) l10n.percolateSharePlaceSame,
                  if (widget.pick.story case final story?)
                    l10n.percolateSharePlaceCircle(story.name),
                ].join('\n'),
              ),
              value: _share,
              onChanged: (on) => setState(() => _share = on),
            ),
          PercolateMainButton(
            label: l10n.percolateAdd,
            onPressed: !fits || _title.text.trim().isEmpty
                ? null
                : () => Navigator.pop<_Filled>(context, (
                    title: _title.text.trim(),
                    author: _author.text.trim(),
                    pages: pages,
                    page: page,
                    share: _share,
                    link: _link,
                  )),
          ),
        ],
      ),
    );
  }
}

/// Finds the paper book I have in my hands: among what is here first, since
/// that joins the right story with no guessing, then at Open Library.
class PercolateAddPaperScreen extends ConsumerStatefulWidget {
  const PercolateAddPaperScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  ConsumerState<PercolateAddPaperScreen> createState() =>
      _PercolateAddPaperScreenState();
}

class _PercolateAddPaperScreenState
    extends ConsumerState<PercolateAddPaperScreen> {
  PercolateApi get api => widget.api;
  late final _desk = ref.read(percolateDeskProvider);
  final _search = TextEditingController();
  final _focus = FocusNode();

  List<PercolateCircleStory> _stories = const [];
  bool _lookup = false;
  bool _limited = false;
  bool _canScan = false;

  /// What Open Library answered, to which words; null before it was asked.
  List<PercolateEdition>? _found;
  String _asked = '';
  String? _problem;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_readAround());
  }

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// What can't be read is only not offered.
  Future<void> _readAround() async {
    await Future.wait([
      () async {
        final can = await api.features();
        if (mounted) setState(() => _lookup = can.lookup);
      }(),
      () async {
        final can = await PercolateScan.available();
        if (mounted) setState(() => _canScan = can);
      }(),
      () async {
        try {
          final joined = (await api.circles()).where((c) => c.joined);
          final read = await Future.wait([
            for (final c in joined)
              api
                  .circleBooks(c.id)
                  .then(
                    (books) => [
                      for (final (work, title) in books)
                        (circle: c.id, name: c.name, work: work, title: title),
                    ],
                  ),
          ]);
          if (mounted) {
            setState(() => _stories = [for (final s in read) ...s]);
          }
        } on PercolateException {
          // no circles then
        }
      }(),
    ]);
  }

  String get _words => _search.text.trim();

  Future<void> _ask() async {
    final words = _words, isbn = percolateIsbn(words);
    if (words.isEmpty || !_lookup || _busy) return;
    setState(() => _busy = true);
    List<PercolateEdition>? found;
    String? problem;
    var limited = false;
    try {
      found = await api.findEditions(title: words, isbn: isbn ?? '');
    } on PercolateException catch (e) {
      limited = e.status == 403;
      problem = e.message;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _asked = words;
      _found = found;
      _limited = limited;
      _problem = problem;
    });
  }

  Future<void> _scan() async {
    if (Platform.isIOS) _focus.requestFocus();
    await percolateTry(context, () async {
      final code = await PercolateScan.isbn();
      if (code == null || !mounted) return;
      setState(() => _search.text = code);
      await _ask();
    });
  }

  /// Joins what was found or typed to a title here of the same name, if I say
  /// so. Null when that was called off.
  Future<_Pick?> _settle(_Pick pick) async {
    final title = _plain(pick.title), author = _plain(pick.authors.join(' '));
    final book = _desk.books.value
        .where(
          (b) =>
              _plain(b.title) == title &&
              (author.isEmpty ||
                  b.authors.isEmpty ||
                  _plain(b.authors).split(' ').last == author.split(' ').last ||
                  _plain(b.authors).contains(author)),
        )
        .firstOrNull;
    final story = book != null
        ? null
        : _stories.where((s) => _plain(s.title) == title).firstOrNull;
    if (book == null && story == null) return pick;
    final l10n = context.l10n;
    final same = await percolatePick<bool>(context, [
      (
        true,
        l10n.percolateSameStoryYes(
          [
            book?.title ?? story!.title,
            if (book != null && book.authors.isNotEmpty) book.authors,
            ?story?.name,
          ].join(', '),
        ),
      ),
      (false, l10n.percolateSameStoryNo),
    ], title: l10n.percolateSameStory);
    if (same == null) return null;
    return !same
        ? pick
        : (
            title: pick.title,
            authors: pick.authors,
            book: book,
            story: story,
            found: pick.found,
            isbn: pick.isbn,
          );
  }

  Future<void> _add(
    _Pick pick, {
    bool typed = false,
    bool settled = true,
  }) async {
    final chosen = settled ? pick : await _settle(pick);
    if (chosen == null || !mounted) return;
    await _open(
      await _details(
        context,
        ref,
        api,
        chosen,
        typed: typed,
        settle: typed ? _settle : null,
      ),
    );
  }

  /// On to its page, in place of this one.
  Future<void> _open(String? id) async {
    if (id == null || !mounted) return;
    final navigator = Navigator.of(context);
    final book = _desk.book(id);
    if (book == null) return navigator.pop();
    await navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            PercolateBookScreen(api: api, book: book, books: _desk.books.value),
      ),
    );
  }

  /// Asks for the title first: what was typed may join a story already here.
  Future<void> _type() async {
    final words = _words, isbn = percolateIsbn(words);
    await _add((
      title: isbn == null ? words : '',
      authors: const [],
      book: null,
      story: null,
      found: null,
      isbn: isbn ?? '',
    ), typed: true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final words = _words;
    final titles = _desk.titles;
    final isbn = percolateIsbn(words);
    final mine = words.length < 2
        ? const <PercolateBook>[]
        : titles
              .once(
                isbn != null
                    ? _desk.books.value.where(
                        (b) => percolateIsbn(b.isbn ?? '') == isbn,
                      )
                    : percolateFiltered(_desk.books.value, search: words),
              )
              .take(8)
              .toList();
    final plain = _plain(words);
    final stories = [
      for (final s in _stories)
        if ((plain.isEmpty || _plain(s.title).contains(plain)) &&
            _desk.book(null, work: s.work) == null)
          s,
    ].take(8);
    Widget thumb(Widget child) => PercolateThumb(child: child);
    return Scaffold(
      appBar: PercolateBar(title: l10n.percolateAddPaper),
      body: percolateMeasure(
        ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _search,
                focusNode: _focus,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  labelText: l10n.percolatePaperSearch,
                  suffixIcon: _canScan
                      ? IconButton(
                          tooltip: l10n.percolateScanIsbn,
                          icon: const PercolateBarcode(),
                          onPressed: _scan,
                        )
                      : null,
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _ask(),
              ),
            ),
            if (words.isEmpty) PercolateNote(l10n.percolatePaperSearchHint),
            if (mine.isNotEmpty) ...[
              PercolateHeading(l10n.percolateInYourLibrary),
              PercolateRows(
                children: [
                  for (final b in mine)
                    if (titles.copies(b).where((c) => c.isPaper).firstOrNull
                        case final paper)
                      PercolateRow(
                        leading: thumb(
                          PercolateCover(api: api, book: b, label: false),
                        ),
                        title: b.title,
                        subtitle: [
                          if (b.authors.isNotEmpty) b.authors,
                          if (paper != null)
                            l10n.percolateHaveOnPaper
                          else
                            l10n.percolateYouHaveThe(
                              [
                                for (final f in titles.formats(b))
                                  percolateFormatName(l10n, f).toLowerCase(),
                              ].join(', '),
                            ),
                        ].join(' · '),
                        onTap: () => paper != null
                            ? _open(paper.id)
                            : _add((
                                title: b.title,
                                authors: [if (b.authors.isNotEmpty) b.authors],
                                book: b,
                                story: null,
                                found: null,
                                isbn: '',
                              )),
                      ),
                ],
              ),
            ],
            if (stories.isNotEmpty) ...[
              PercolateHeading(l10n.percolateCirclesRead),
              PercolateRows(
                children: [
                  for (final s in stories)
                    PercolateRow(
                      leading: thumb(
                        PercolateNoCover(title: s.title, label: false),
                      ),
                      title: s.title,
                      subtitle: s.name,
                      onTap: () => _add((
                        title: s.title,
                        authors: const [],
                        book: null,
                        story: s,
                        found: null,
                        isbn: '',
                      )),
                    ),
                ],
              ),
            ],
            if (words.isNotEmpty) ...[
              if (_lookup) PercolateHeading(l10n.percolateOpenLibrary),
              if (_limited)
                PercolateNote(l10n.percolateLookupLimited)
              else if (_busy)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: l10n.percolateLoading,
                    ),
                  ),
                )
              else if (_lookup && _asked != words)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: PercolateSideButton(
                    icon: Icons.search,
                    label: l10n.percolateSearchOpenLibrary,
                    onPressed: _ask,
                  ),
                )
              else if (_lookup && _problem != null)
                PercolateNote(_problem!, error: true)
              else if (_lookup && (_found?.isEmpty ?? false))
                PercolateNote(l10n.percolateNothingFound)
              else if (_lookup && _found != null)
                PercolateRows(
                  children: [
                    for (final f in _found!)
                      PercolateRow(
                        leading: thumb(
                          Stack(
                            fit: StackFit.expand,
                            children: [
                              PercolateNoCover(title: f.title, label: false),
                              if (f.cover case final cover?)
                                Image(
                                  image: CachedNetworkImageProvider(
                                    api.foundCoverUrl(cover),
                                    cacheManager: percolateCoverCache,
                                    headers: api.authHeaders,
                                  ),
                                  fit: BoxFit.cover,
                                  excludeFromSemantics: true,
                                  errorBuilder: (_, _, _) =>
                                      const SizedBox.shrink(),
                                ),
                            ],
                          ),
                        ),
                        title: f.title,
                        subtitle: [
                          if (f.authors.isNotEmpty) f.authors.join(', '),
                          if (f.year case final year?) '$year',
                          if (f.pages case final pages?)
                            l10n.percolatePageCount(pages),
                        ].join(', '),
                        onTap: () => _add((
                          title: f.title,
                          authors: f.authors,
                          book: null,
                          story: null,
                          found: f,
                          isbn: isbn ?? '',
                        ), settled: false),
                      ),
                  ],
                ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: PercolateSideButton(
                  icon: Icons.edit_outlined,
                  label: l10n.percolateTypeItIn,
                  onPressed: _type,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
