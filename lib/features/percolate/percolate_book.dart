import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_handler_provider.dart';
import '../../core/patch_icons.dart';
import '../../core/utils/format_duration.dart';
import '../../l10n/l10n.dart';
import 'percolate_actions.dart';
import 'percolate_api.dart';
import 'percolate_book_edit.dart';
import 'percolate_book_menu.dart';
import 'percolate_controls.dart';
import 'percolate_desk.dart';
import 'percolate_home.dart';
import 'percolate_icons.dart';
import 'percolate_library.dart';
import 'percolate_paper.dart';
import 'percolate_paper_add.dart';
import 'percolate_reviews.dart';
import 'percolate_player.dart';
import 'percolate_sharing.dart';
import 'percolate_social.dart' show percolateWishFor;
import 'percolate_titles.dart';
import 'percolate_upload.dart' show percolateSize;
import 'percolate_widgets.dart';

/// What each spice level means.
String percolateSpice(AppLocalizations l10n, int level) => switch (level) {
  0 => l10n.percolateSpice0,
  1 => l10n.percolateSpice1,
  2 => l10n.percolateSpice2,
  3 => l10n.percolateSpice3,
  4 => l10n.percolateSpice4,
  _ => l10n.percolateSpice5,
};

String percolateAudience(AppLocalizations l10n, String audience) =>
    switch (audience) {
      'children' => l10n.percolateAudienceChildren,
      'middle_grade' => l10n.percolateAudienceMiddle,
      'young_adult' => l10n.percolateAudienceYoung,
      'new_adult' => l10n.percolateAudienceNew,
      _ => l10n.percolateAudienceAdult,
    };

String _sourceName(String source) => switch (source) {
  'openlibrary' => 'Open Library',
  'hardcover' => 'Hardcover',
  'googlebooks' => 'Google Books',
  _ => source,
};

class _Data {
  PercolateBookDetails? details;
  PercolateParts? parts;
  List<PercolateReview> reviews = const [];
  List<PercolateShared> notes = const [];
  ({bool own, bool others}) choices = (own: true, others: true);
  List<PercolateCircle> circles = const [];
  List<String> narrators = const [];
  int chapters = 0;
  int? published;
  double percent = 0;
  bool admin = false;
  PercolateFeatures? can;
}

enum _Tab { about, notes, reviews }

/// A book's own page: listen, read, what it is, and what people shared.
class PercolateBookScreen extends ConsumerStatefulWidget {
  const PercolateBookScreen({
    required this.api,
    required this.book,
    this.books = const [],
    super.key,
  });

  final PercolateApi api;
  final PercolateBook book;

  /// The rest of the library, for what else is in the series.
  final List<PercolateBook> books;

  @override
  ConsumerState<PercolateBookScreen> createState() =>
      _PercolateBookScreenState();
}

typedef _Act = Future<void> Function(Future<void> Function());

class _PercolateBookScreenState extends ConsumerState<PercolateBookScreen> {
  bool _warningsShown = false;
  _Tab _tab = _Tab.about;

  /// What was loaded last, and how to load it again: for the bar's buttons.
  _Data? _data;
  _Act? _act;

  PercolateApi get api => widget.api;
  PercolateBook get book => widget.book;

  late final _marked = ref.read(percolatePlayerProvider).marked;

  @override
  void initState() {
    super.initState();
    _marked.addListener(_readNotes);
  }

  @override
  void dispose() {
    _marked.removeListener(_readNotes);
    super.dispose();
  }

  /// Bookmarks are made and removed while this page is already open.
  Future<void> _readNotes() async {
    try {
      final notes = await api.sharedNotes(book.id);
      if (mounted) setState(() => _data?.notes = notes);
    } on PercolateException {
      // what was shown stays
    }
  }

  String get _title => switch (_data?.details?.text('title')) {
    final t? when t.isNotEmpty => t,
    _ => book.title,
  };

  /// The page itself has to load; what is around it may be missing. All of it
  /// is asked for at once. [remembered] is the page as last seen, shown only
  /// while nothing newer is here.
  Future<_Data> _load({bool remembered = false}) async {
    final d = _Data();
    Future<void> extra(Future<void> Function() read) async {
      try {
        await read();
      } on PercolateException {
        // that part is left out
      }
    }

    PercolateException? failed;
    await Future.wait([
      () async {
        try {
          if (!book.isPaper) d.parts = await percolateParts(ref, book);
        } catch (_) {
          // listening asks again, and says what is wrong
        }
      }(),
      () async {
        try {
          d.details = await api.bookDetails(book.id, book.workId);
        } on PercolateException catch (e) {
          failed = e;
        }
      }(),
      if (book.workId case final work?)
        extra(() async => d.reviews = await api.reviews(work)),
      extra(() async => d.notes = await api.sharedNotes(book.id)),
      extra(() async => d.choices = await api.highlightChoices()),
      extra(() async {
        d.circles = [
          for (final c in await api.circles())
            if (c.joined) c,
        ];
      }),
      extra(
        () async => d.narrators = (await api.bookCredits(book.id)).narrators,
      ),
      extra(() async => d.chapters = (await api.chapters(book.id)).length),
      extra(() async => d.published = await api.publishedYear(book.id)),
      extra(() async {
        final here = (await api.myReading()).where((r) => r.book == book.id);
        if (here.firstOrNull case final r?) {
          d.percent = r.finished ? 100 : r.percent;
        }
      }),
      extra(() async => d.admin = await api.isAdmin()),
      extra(() async => d.can = await api.features()),
    ]);
    if (failed case final e?) {
      // a downloaded book still opens without a connection
      if (e.status != null || d.parts?.kept != true) throw e;
    }
    return remembered && _data != null ? d : _keep(d);
  }

  /// The menu in the bar waits for this: before it there is nothing to act on.
  _Data _keep(_Data d) {
    if (mounted) setState(() => _data = d);
    return d;
  }

  bool get _hasAudio =>
      _data?.parts == null ? book.hasAudio : _data!.parts!.audio.isNotEmpty;
  bool get _hasEbook =>
      _data?.parts == null ? book.hasEbook : _data!.parts!.ebook != null;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PercolateBar(
        actions: [
          IconButton(
            tooltip: l10n.percolateTogether,
            icon: const PatchIcon(PercolateIcons.people),
            onPressed: () => percolateTogetherMenu(context, ref, book),
          ),
          IconButton(
            tooltip: l10n.percolateMore,
            icon: const Icon(Icons.more_vert),
            onPressed: _data == null ? null : _more,
          ),
        ],
      ),
      body: PercolateLoaded<_Data>(
        load: _load,
        // a book opened before shows as it was, at once
        kept: switch (api.offlineStore) {
          final store? => () async {
            await store.ready;
            return api.replaying(store.answers, () => _load(remembered: true));
          },
          null => null,
        },
        // everything already known is there while the rest loads
        waiting: _page(context, null, (_) async {}),
        builder: (context, data, act) {
          _act = act;
          return _page(context, data, act);
        },
      ),
    );
  }

  Widget _page(BuildContext context, _Data? data, _Act act) => LayoutBuilder(
    builder: (context, box) {
      final edges =
          MediaQuery.paddingOf(context) +
          const EdgeInsets.only(top: 12, bottom: 24);
      final top = PercolateSpot(book: book.id, child: _top(context, data));
      final rest = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: data == null
            ? const [PercolateSkeleton(section: true)]
            : _tabs(context, data, act),
      );
      if (box.maxWidth < 860 || percolateLargeText(context)) {
        return ListView(
          padding: edges,
          children: [percolateMeasure(top), percolateMeasure(rest)],
        );
      }
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: edges + const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 320, child: top),
            const SizedBox(width: 24),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: rest,
              ),
            ),
          ],
        ),
      );
    },
  );

  /// The cover, what it is, and the way in.
  Widget _top(BuildContext context, _Data? data) {
    final l10n = context.l10n;
    final d = data?.details;
    final soft = percolateSoft(context).copyWith(fontSize: 15);
    final percent = data?.percent ?? 0;
    final started = percent > 0 && percent < 100;
    return Column(
      children: [
        SizedBox.square(
          dimension: MediaQuery.sizeOf(context).width >= percolateWide
              ? 240
              : 168,
          child: GestureDetector(
            // while it plays, the cover opens the player
            onTap: () {
              if (ref.read(percolatePlayerProvider).book.value?.id == book.id) {
                _desk.player?.call();
              }
            },
            child: PercolateBound(
              child: PercolateCover(api: api, book: book),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(
            children: [
              Semantics(
                header: true,
                child: Text(
                  _title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge!.copyWith(
                    fontSize: 22,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (d != null && d.text('subtitle').isNotEmpty)
                Text(
                  d.text('subtitle'),
                  textAlign: TextAlign.center,
                  style: soft,
                ),
              Text(
                [
                  if (book.authors.isNotEmpty) book.authors,
                  ?book.seriesLabel,
                ].join(' · '),
                textAlign: TextAlign.center,
                style: soft,
              ),
              if (d != null) _facts(context, data!, d),
              if (_warningsShown && d != null)
                PercolateNote(
                  d.warnings.isEmpty
                      ? l10n.percolateNoWarnings
                      : [
                          for (final w in d.warnings) d.warningNames[w] ?? w,
                        ].join(', '),
                  margin: const EdgeInsets.only(top: 4),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _formats(context),
        PercolatePad(
          child: Builder(
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._ways(context, data, started: started),
                if (started) ...[
                  const SizedBox(height: 12),
                  PercolateProgress(percent),
                ],
                const SizedBox(height: 10),
                _left(
                  context,
                  data,
                  [
                    if (percent >= 100)
                      l10n.percolateFinished
                    else if (started)
                      percolateLeft(l10n, book, percent)
                    else if (book.duration > Duration.zero)
                      formatDurationText(
                        l10n,
                        book.duration.inSeconds.toDouble(),
                      ),
                    // a paper book under way has said so just before
                    if (book.pages case final pages?
                        when !started || !book.isPaper)
                      book.pagesGuessed
                          ? l10n.percolateAboutPages(pages)
                          : l10n.percolatePageCount(pages),
                    if (data?.parts?.kept ?? false)
                      l10n.percolateDownloaded.toLowerCase(),
                  ].join(', '),
                ),
                if (percent < 100) _toBeRead(),
                ValueListenableBuilder(
                  valueListenable: percolateDownloading,
                  builder: (context, all, _) => switch (all[book.id]) {
                    null => const SizedBox.shrink(),
                    final p => Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        spacing: 6,
                        children: [
                          PercolateProgress(p * 100),
                          Text(
                            l10n.percolateDownloading((p * 100).round()),
                            style: percolateSoft(context),
                          ),
                          TextButton(
                            onPressed: () => ref
                                .read(percolateFetchingProvider)
                                .cancel(book.id),
                            child: Text(l10n.percolateCancelDownload),
                          ),
                        ],
                      ),
                    ),
                  },
                ),
                if (data?.parts?.lent ?? false)
                  PercolateNote(
                    l10n.percolateLent,
                    margin: const EdgeInsets.only(top: 10),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  late final _desk = ref.read(percolateDeskProvider);

  /// Puts the book on my to-be-read list or takes it off, where the server
  /// has one.
  Widget _toBeRead() => ValueListenableBuilder(
    valueListenable: _desk.toBeRead,
    builder: (context, list, _) {
      if (list == null) return const SizedBox.shrink();
      final listed = _desk.listed(book), on = listed != null;
      return Center(
        child: TextButton.icon(
          icon: Icon(on ? Icons.bookmark : Icons.bookmark_border),
          label: Text(
            on
                ? context.l10n.percolateToBeReadAdded
                : context.l10n.percolateToBeReadAdd,
          ),
          onPressed: () =>
              percolateSetToBeRead(context, ref, listed ?? book, on: !on),
        ),
      );
    },
  );

  /// My copies of this title, this one among them.
  List<PercolateBook> get _copies {
    final books = _desk.books.value.isEmpty ? widget.books : _desk.books.value;
    final copies = _desk.titles.copies(book);
    return copies.length > 1 || book.workId == null
        ? copies
        : [
            book,
            for (final b in books)
              if (b.id != book.id && b.workId == book.workId) b,
          ];
  }

  PercolateBook? get _paperCopy => _copies.where((b) => b.isPaper).firstOrNull;

  /// Turns to the copy in another format, where there is one.
  Widget _formats(BuildContext context) {
    final l10n = context.l10n;
    final kinds = <String, List<PercolateBook>>{};
    String kind(PercolateBook b) =>
        [for (final f in b.formats) percolateFormatName(l10n, f)].join(' + ');
    for (final b in _copies) {
      if (b.formats.isNotEmpty) (kinds[kind(b)] ??= []).add(b);
    }
    if (kinds.length < 2) return const SizedBox.shrink();
    return PercolateSeg<String>(
      values: [for (final k in kinds.keys) (k, k)],
      selected: kind(book),
      onSelected: (k) {
        if (k != kind(book)) _turnTo(_desk.titles.once(kinds[k]!).first);
      },
    );
  }

  /// Another copy's page, in place of this one.
  Future<void> _turnTo(PercolateBook copy) =>
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              PercolateBookScreen(api: api, book: copy, books: widget.books),
        ),
      );

  Future<void> _log() => percolateLogPages(
    context,
    ref,
    book,
    after: () async => _act?.call(() async {}),
  );

  /// Logs my paper copy, or adds one first. An older server keeps only a
  /// percentage.
  Future<void> _paper(_Act act) async {
    if (api.hasPaper != true) return _onPaper(book.workId!, act);
    if (_paperCopy case final copy?) {
      return percolateLogPages(context, ref, copy);
    }
    final id = await percolateAddPaperOf(context, ref, api, book: book);
    if (id == null || !mounted) return;
    if (_desk.book(id) case final copy?) await _turnTo(copy);
  }

  /// Says this copy is of the same book as another in my library.
  Future<void> _join() async {
    final l10n = context.l10n;
    // the likeliest first: a title that begins the same, then the same writer
    String bare(PercolateBook b) =>
        b.title.toLowerCase().split(RegExp(r'\s*[(\[:]')).first;
    int unlikely(PercolateBook b) => bare(b) == bare(book)
        ? 0
        : b.authors.isNotEmpty && b.authors == book.authors
        ? 1
        : 2;
    final others = [
      for (final b in _desk.titles.once(_desk.books.value))
        if (b.id != book.id && (b.workId == null || b.workId != book.workId)) b,
    ];
    // gathered in turn, as a sort would not keep the library's order
    final like = await percolatePick<PercolateBook>(context, [
      for (var n = 0; n < 3; n++)
        for (final b in others)
          if (unlikely(b) == n)
            (b, [b.title, if (b.authors.isNotEmpty) b.authors].join(', ')),
    ], title: l10n.percolateJoinTitle);
    if (like != null) await _restory(like.id);
  }

  Future<void> _separate() async {
    final l10n = context.l10n;
    if (await percolateConfirm(
      context,
      title: l10n.percolateSplitTitle,
      body: l10n.percolateSplitTitleBody,
      action: l10n.percolateSplit,
      danger: false,
    )) {
      await _restory(null);
    }
  }

  /// My copies in the same format as this one, this one among them.
  List<PercolateBook> get _alike => [
    for (final b in _copies)
      if (setEquals(b.formats, book.formats)) b,
  ];

  /// Which of the copies alike is the main one; null when given up.
  Future<PercolateBook?> _askMain(List<PercolateBook> alike) {
    final l10n = context.l10n;
    final chosen = [
      for (final b in alike)
        if (b.preferredAt != null) b,
    ]..sort((a, b) => b.preferredAt!.compareTo(a.preferredAt!));
    String about(PercolateBook b) => [
      b.title,
      if (b.duration > Duration.zero)
        formatDurationText(l10n, b.duration.inSeconds.toDouble())
      else if (b.pages case final pages?)
        l10n.percolatePageCount(pages),
      if (b.addedAt case final added?)
        MaterialLocalizations.of(context).formatMediumDate(added),
    ].join(' · ');
    return percolatePick<PercolateBook>(
      context,
      [for (final b in alike) (b, about(b))],
      current: chosen.firstOrNull,
      title: l10n.percolateMainCopy,
    );
  }

  /// Makes [copy] the main one and turns to it.
  Future<void> _makeMain(PercolateBook copy) async {
    await api.setMainCopy(copy.id);
    _desk.books.value = await api.books();
    await percolateNoteChange(ref);
    if (!mounted) return;
    if (_desk.book(copy.id) case final now?) await _turnTo(now);
  }

  Future<void> _pickMain() async {
    final copy = await _askMain(_alike);
    if (copy == null || !mounted) return;
    await percolateTry(context, () => _makeMain(copy));
  }

  Future<void> _restory(String? like) async {
    if (!mounted) return;
    await percolateTry(context, () async {
      await api.setStory(book.id, like);
      _desk.books.value = await api.books();
      await percolateNoteChange(ref);
      if (!mounted) return;
      final now = _desk.book(book.id);
      if (now == null) return;
      // two of one kind: say which is shown
      final alike = [
        for (final b in _desk.books.value)
          if (b.workId != null &&
              b.workId == now.workId &&
              setEquals(b.formats, now.formats))
            b,
      ];
      if (like != null && alike.length > 1) {
        final main = await _askMain(alike);
        if (!mounted) return;
        if (main != null) return _makeMain(main);
      }
      await _turnTo(now);
    });
  }

  Future<void> _pagesInCopy() async {
    final typed = await percolateAsk(
      context,
      context.l10n.percolateLastPage,
      initial: '${percolatePaperPages(book) ?? ''}',
      keyboard: TextInputType.number,
    );
    final pages = int.tryParse(typed?.trim() ?? '');
    if (pages == null || pages < 1 || !mounted) return;
    await percolateTry(context, () async {
      await api.setPages(book.id, pages);
      _desk.books.value = await api.books();
      _desk.touch();
      if (!mounted) return;
      if (_desk.book(book.id) case final now?) await _turnTo(now);
    });
  }

  /// Listen and read, or whichever there is.
  List<Widget> _ways(
    BuildContext context,
    _Data? data, {
    required bool started,
  }) {
    final l10n = context.l10n;
    final parts = data?.parts;
    void read() => percolateRead(context, ref, book, parts: parts);
    final packed = parts?.packed;
    final listen = _hasAudio
        ? PercolatePlayButton(book: book, started: started, parts: parts)
        : null;
    final Widget? open = _hasEbook || (book.isComic && parts == null)
        ? (listen == null
              ? PercolateMainButton(
                  icon: Icons.menu_book,
                  label: l10n.percolateRead,
                  onPressed: read,
                )
              : PercolateSideButton(
                  icon: Icons.menu_book,
                  label: l10n.percolateRead,
                  onPressed: read,
                ))
        : packed != null && (data?.can?.convert ?? false)
        ? PercolateMainButton(
            icon: Icons.menu_book,
            label: l10n.percolateConvert,
            onPressed: () => percolateTry(context, () async {
              final ready = await api.convertFile(packed.id);
              if (context.mounted) {
                percolateSay(
                  context,
                  ready ? l10n.percolateConverted : l10n.percolateConverting,
                );
              }
            }),
          )
        : null;
    if (book.isPaper) {
      return [
        PercolateMainButton(
          icon: percolateStartIcon(book),
          label: l10n.percolateLogPages,
          onPressed: _log,
        ),
      ];
    }
    if (listen == null && open == null) {
      return [
        if (data != null)
          Text(l10n.percolateNothingToOpen, textAlign: TextAlign.center),
      ];
    }
    if (listen == null || open == null) return [listen ?? open!];
    return percolateLargeText(context)
        ? [listen, const SizedBox(height: 10), open]
        : [
            Row(
              spacing: 10,
              children: [
                Expanded(child: listen),
                open,
              ],
            ),
          ];
  }

  /// "★ 4.5 · 16+ · Spice 2 · Warnings". Warnings can spoil the story, so
  /// they wait to be asked for.
  Widget _facts(BuildContext context, _Data data, PercolateBookDetails d) {
    final l10n = context.l10n;
    final soft = percolateSoft(context).copyWith(fontSize: 14.5);
    final stars = data.reviews.isNotEmpty
        ? _average(data.reviews)
        : d.outside.firstOrNull?.$2;
    Widget link(String text, VoidCallback onTap, {bool? open, String? say}) =>
        Semantics(
          button: true,
          expanded: open,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  text,
                  semanticsLabel: say,
                  style: soft.copyWith(
                    decoration: TextDecoration.underline,
                    decorationColor: soft.color,
                  ),
                ),
              ),
            ),
          ),
        );
    final facts = [
      if (stars != null)
        link(
          '★ ${stars.toStringAsFixed(1)}',
          () => setState(() => _tab = _Tab.reviews),
          say: l10n.percolateRating(stars.toStringAsFixed(1)),
        ),
      if (d.age case final age?)
        Text(
          l10n.percolateAgeShort(age),
          semanticsLabel: l10n.percolateAge(age),
          style: soft,
        ),
      if (d.spice case final spice?)
        Text(
          l10n.percolateSpiceLevel(spice),
          semanticsLabel: percolateSpice(l10n, spice),
          style: soft,
        ),
      link(
        l10n.percolateWarningsShort,
        () => setState(() => _warningsShown = !_warningsShown),
        open: _warningsShown,
      ),
    ];
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (i, f) in facts.indexed) ...[
          if (i > 0) ExcludeSemantics(child: Text('  ·  ', style: soft)),
          f,
        ],
      ],
    );
  }

  static double _average(List<PercolateReview> reviews) =>
      reviews.fold(0.0, (sum, r) => sum + r.rating) / reviews.length;

  List<Widget> _tabs(BuildContext context, _Data data, _Act act) {
    final l10n = context.l10n;
    final d = data.details;
    if (d == null) {
      return [PercolateNote(l10n.percolateOfflineBook)];
    }
    final tab = book.workId == null && _tab == _Tab.reviews ? _Tab.about : _tab;
    final others = [
      for (final b in widget.books)
        if (b.series != null && b.series == book.series && b.id != book.id) b,
    ];
    return [
      PercolateSeg(
        values: [
          (_Tab.about, l10n.percolateAbout),
          (_Tab.notes, l10n.percolateNotes),
          if (book.workId != null) (_Tab.reviews, l10n.percolateReviews),
        ],
        selected: tab,
        onSelected: (t) => setState(() => _tab = t),
      ),
      PercolatePad(
        child: Builder(
          builder: (context) => switch (tab) {
            _Tab.about => _about(context, data, d, act),
            _Tab.notes => _notes(context, data, act),
            _Tab.reviews => _reviews(context, data, d, act),
          },
        ),
      ),
      if (tab == _Tab.about && others.isNotEmpty) ...[
        PercolateHeading(l10n.percolateMoreIn(book.series!)),
        PercolateShelfRow(
          children: [
            for (final b in others)
              PercolateTile(
                api: api,
                book: b,
                caption: b.sequence == null
                    ? b.title
                    : l10n.percolateBookNumber(b.seriesLabel!.split('#').last),
                onTap: () => percolateOpen(
                  context,
                  PercolateBookScreen(api: api, book: b, books: widget.books),
                ),
              ),
          ],
        ),
      ],
      if (tab == _Tab.about && book.series != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: PercolateFollowButton(
            api: api,
            book: book.id,
            name: book.series!,
          ),
        ),
    ];
  }

  /// Other copies of the same story that can be listened to.
  List<PercolateBook> get _recordings => [
    for (final b in widget.books)
      if (b.id != book.id &&
          b.hasAudio &&
          book.workId != null &&
          b.workId == book.workId)
        b,
  ];

  /// How much is left, and who reads it; with more than one recording, the
  /// name opens the others.
  Widget _left(BuildContext context, _Data? data, String left) {
    final l10n = context.l10n;
    final soft = percolateSoft(context).copyWith(fontSize: 14);
    final loaded = data?.narrators.join(', ') ?? '';
    final names = loaded.isEmpty ? book.narrators : loaded;
    if (_recordings.isEmpty || !_hasAudio) {
      return Text(
        [left, names].where((s) => s.isNotEmpty).join(' · '),
        textAlign: TextAlign.center,
        style: soft,
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (left.isNotEmpty) Text('$left · ', style: soft),
        TextButton(
          onPressed: () => _pickRecording(names),
          child: Semantics(
            hint: l10n.percolateChangeNarrator,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(names.isEmpty ? l10n.percolateNarrator : names),
                ),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickRecording(String names) async {
    final l10n = context.l10n;
    String line(String who, Duration length) => [
      who.isEmpty ? l10n.percolateNarrator : who,
      if (length > Duration.zero)
        formatDurationText(l10n, length.inSeconds.toDouble()),
    ].join(', ');
    final pick = await percolatePick<PercolateBook>(
      context,
      [
        (book, line(names, book.duration)),
        for (final b in _recordings) (b, line(b.narrators, b.duration)),
      ],
      current: book,
      title: l10n.percolateChangeNarrator,
    );
    if (pick == null || pick.id == book.id || !mounted) return;
    await _turnTo(pick);
  }

  Widget _about(
    BuildContext context,
    _Data data,
    PercolateBookDetails d,
    _Act act,
  ) {
    final l10n = context.l10n;
    final audience = d.row['audience'] as String?;
    final kinds = [
      if (_hasAudio) l10n.percolateAudiobook,
      if (_hasEbook) l10n.percolateEbook,
      if (book.isComic) l10n.percolateComic,
      if (book.isPaper) l10n.percolatePaperBook,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (d.text('description').isNotEmpty) ...[
          Text(
            d.text('description'),
            style: Theme.of(
              context,
            ).textTheme.bodyLarge!.copyWith(fontSize: 15, height: 1.45),
          ),
          const SizedBox(height: 10),
        ],
        Text(
          [
            if (data.chapters > 0) l10n.percolateChapterCount(data.chapters),
            if (data.published case final year?)
              l10n.percolatePublished('$year'),
            if (kinds.isNotEmpty) kinds.join(', '),
            if (audience != null) percolateAudience(l10n, audience),
            if (d.tags.isNotEmpty) d.tags.join(', '),
          ].join('. '),
          style: percolateSoft(context).copyWith(fontSize: 14.5),
        ),
        const SizedBox(height: 10),
        if (d.row['owner_id'] == api.me)
          for (final (id, warning, spice) in d.suggestions)
            PercolateQuote(
              children: [
                Text(
                  l10n.percolateSuggested(
                    warning != null
                        ? d.warningNames[warning] ?? warning
                        : percolateSpice(l10n, spice ?? 0),
                  ),
                ),
                Wrap(
                  children: [
                    TextButton(
                      style: percolateFlush,
                      onPressed: () =>
                          act(() => api.decideSuggestion(id, true)),
                      child: Text(l10n.percolateAccept),
                    ),
                    TextButton(
                      style: percolateFlush,
                      onPressed: () =>
                          act(() => api.decideSuggestion(id, false)),
                      child: Text(l10n.percolateDecline),
                    ),
                  ],
                ),
              ],
            ),
      ],
    );
  }

  Widget _reviews(
    BuildContext context,
    _Data data,
    PercolateBookDetails d,
    _Act act,
  ) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          [
            if (data.reviews.isNotEmpty)
              l10n.percolateFromHere(
                _average(data.reviews).toStringAsFixed(1),
                data.reviews.length,
              ),
            for (final (source, average, votes) in d.outside)
              l10n.percolateFromSource(
                _sourceName(source),
                average.toStringAsFixed(1),
                votes,
              ),
            if (data.reviews.isEmpty && d.outside.isEmpty)
              l10n.percolateNoRatings,
          ].join(' '),
          style: percolateSoft(context).copyWith(fontSize: 14.5),
        ),
        PercolateReviews(
          api: api,
          work: book.workId!,
          reviews: data.reviews,
          act: act,
        ),
      ],
    );
  }

  Widget _notes(BuildContext context, _Data data, _Act act) {
    final l10n = context.l10n;
    String scope(PercolateShared n) => switch (n.scope) {
      'friends' => l10n.percolateScopeFriends,
      'public' => l10n.percolateScopeEveryone,
      'group' =>
        data.circles.where((c) => c.id == n.group).firstOrNull?.name ??
            l10n.percolateCircles,
      _ => l10n.percolateScopeMe,
    };
    final shown = [
      for (final n in data.notes)
        if (n.mine ? data.choices.own : data.choices.others) n,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            PercolateChip(
              label: l10n.percolateMine,
              selected: data.choices.own,
              onSelected: (v) =>
                  act(() => api.setPreference('show_own_highlights', v)),
            ),
            PercolateChip(
              label: l10n.percolateOthers,
              selected: data.choices.others,
              onSelected: (v) =>
                  act(() => api.setPreference('show_others_highlights', v)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (shown.isEmpty)
          Text(
            data.choices.own || data.choices.others
                ? l10n.percolateNoNotes
                : l10n.percolateBothHidden,
            style: percolateSoft(context).copyWith(fontSize: 14.5),
          ),
        for (final n in shown)
          PercolateQuote(
            // a bare bookmark has nothing for anyone else to read
            trailing: !n.mine || (n.quote.isEmpty && n.note.isEmpty)
                ? null
                : TextButton(
                    onPressed: () => _share(context, data, n, act),
                    child: Text(l10n.percolateShare),
                  ),
            children: [
              if (n.quote.isNotEmpty)
                Text.rich(
                  TextSpan(text: '“${n.quote}”'),
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
              if (n.note.isNotEmpty) Text(n.note),
              if (n.at case final at?)
                TextButton(
                  style: percolateFlush,
                  onPressed: () => _playFrom(at),
                  child: Text(l10n.percolateBookmarkAt(percolateClock(at))),
                ),
              Text(
                n.mine ? l10n.percolateYours(scope(n)) : n.who,
                style: percolateSoft(context),
              ),
            ],
          ),
      ],
    );
  }

  Future<void> _share(
    BuildContext context,
    _Data data,
    PercolateShared n,
    _Act act,
  ) async {
    final l10n = context.l10n;
    final choice = await percolatePick<(String, String?)>(
      context,
      [
        (('private', null), l10n.percolateScopeMe),
        (('friends', null), l10n.percolateScopeFriends),
        for (final c in data.circles) (('group', c.id), c.name),
        (('public', null), l10n.percolateScopeEveryone),
      ],
      current: (n.scope, n.group),
      title: l10n.percolateWhoCanSee,
    );
    if (choice == null) return;
    await act(
      () => api.shareNote(n.table, n.id, scope: choice.$1, circle: choice.$2),
    );
  }

  /// Everything else that can be done with this book.
  void _more() {
    final l10n = context.l10n;
    final data = _data, act = _act;
    final d = data?.details, parts = data?.parts;
    if (data == null || act == null) return;
    final mine = d?.row['owner_id'] == api.me && d != null;
    final audio = parts?.audio ?? const [], ebook = parts?.ebook;
    final lent = parts?.lent ?? false, kept = parts?.kept ?? false;
    final kindleFrom = const ['epub', 'pdf'].contains(ebook?.ebookFormat)
        ? data.can?.kindleFrom
        : null;
    String onOff(String what, bool on) =>
        '$what: ${on ? l10n.percolateOn : l10n.percolateOff}';
    final percent = data.percent;
    final fetching = percolateDownloading.value.containsKey(book.id);
    Future<void> again() => act(() async {});
    // what only its owner or an admin does, a step further in
    final manage = <PercolateDo>[
      if (d != null) ...[
        if (mine || data.admin)
          (
            l10n.percolateEditDetails,
            () async {
              await percolateOpen(
                context,
                PercolateEditBookScreen(
                  api: api,
                  book: book.id,
                  details: d,
                  owner: mine,
                ),
              );
              _desk.touch();
              await again();
            },
          ),
        if (book.isPaper && mine) (l10n.percolatePagesInCopy, _pagesInCopy),
        if (mine || data.admin) ...[
          (l10n.percolateJoinTitle, _join),
          if (_alike.length > 1) (l10n.percolateMainCopy, _pickMain),
          if (_copies.length > 1) (l10n.percolateSplitTitle, _separate),
        ],
        // a printed copy is seen where its place or shelf is shared
        if (mine && !book.isPaper) ...[
          (
            l10n.percolateWhoCanSee,
            () => percolateOpen(
              context,
              PercolateBookAccessScreen(api: api, book: book),
            ),
          ),
          (
            onOff(l10n.percolateLending, d.row['lendable'] != false),
            () => act(
              () => api.editBook(book.id, {
                'lendable': d.row['lendable'] == false,
              }),
            ),
          ),
          (
            onOff(l10n.percolateKindleAllowed, d.row['kindle_allowed'] == true),
            () => act(
              () => api.editBook(book.id, {
                'kindle_allowed': d.row['kindle_allowed'] != true,
              }),
            ),
          ),
        ],
        if (mine || data.admin) (l10n.percolateDeleteBook, _delete),
      ],
    ];
    unawaited(
      percolateGroups(
        context,
        l10n.percolateThisBook,
        top: [
          if (fetching)
            (
              Icons.close,
              l10n.percolateCancelDownload,
              () => ref.read(percolateFetchingProvider).cancel(book.id),
            )
          else if (kept)
            (
              Icons.delete_outline,
              l10n.percolateRemoveDownload,
              () async {
                if (await percolateRemoveDownload(context, ref, book)) {
                  await again();
                }
              },
            )
          else if (parts != null && parts.toKeep.isNotEmpty && !lent)
            (
              Icons.download_outlined,
              parts.bytes > 0
                  ? l10n.percolateDownloadOf(percolateSize(parts.bytes))
                  : l10n.percolateDownload,
              () async {
                await percolateDownload(context, ref, book, parts);
                _desk.touch();
                await again();
              },
            ),
          if (d != null) ...[
            (
              Icons.playlist_add,
              l10n.percolateAddToShelf,
              () => percolateShelve(context, api, book),
            ),
            if (ebook != null && ebook.ebookFormat != 'cbz' && !lent)
              (
                Icons.upload_outlined,
                kindleFrom != null
                    ? l10n.percolateKindleEmail
                    : l10n.percolateKindle,
                () => percolateToKindle(context, ref, book, ebook, kindleFrom),
              ),
            (
              percent < 100 ? Icons.check_circle_outline : Icons.replay,
              percent < 100
                  ? l10n.percolateMarkFinished
                  : l10n.percolateMarkUnfinished,
              () => percolateSetFinished(
                context,
                ref,
                book,
                on: percent < 100,
                after: again,
              ),
            ),
          ],
        ],
        [
          (
            l10n.percolateYourReading,
            [
              if (audio.isNotEmpty) (l10n.bookmarks, _bookmarks),
              if (d != null) ...[
                if (_desk.toBeRead.value case final list?
                    when list.firstOrNull != (_desk.listed(book) ?? book).id)
                  (
                    l10n.percolateToBeReadTop,
                    () => percolateSetToBeRead(
                      context,
                      ref,
                      _desk.listed(book) ?? book,
                      on: true,
                      top: true,
                    ),
                  ),
                if (percent > 0)
                  (
                    l10n.percolateStartOver,
                    () => percolateStartOver(context, ref, book, after: again),
                  ),
                if (book.workId != null && !book.isPaper)
                  (
                    api.hasPaper != true
                        ? l10n.percolateReadElsewhere
                        : _paperCopy == null
                        ? l10n.percolateAddPaperCopy
                        : l10n.percolateLogPages,
                    () => _paper(act),
                  ),
                // a book held here is wished for on paper
                if (_paperCopy == null)
                  (
                    l10n.percolateNewWish,
                    () => percolateTry(
                      context,
                      () => percolateWishFor(
                        context,
                        api,
                        title: book.title,
                        author: book.authors,
                        format: 'print',
                      ),
                    ),
                  ),
                (
                  l10n.percolateNewReleases,
                  () => percolateOpen(
                    context,
                    PercolateFollowScreen(api: api, book: book),
                  ),
                ),
              ],
            ],
          ),
          if (d != null)
            (
              l10n.percolateWithOthers,
              [
                (
                  l10n.percolateShareMyProgress,
                  () => percolateOpen(
                    context,
                    PercolateProgressSharesScreen(api: api, book: book),
                  ),
                ),
                if (!mine) (l10n.percolateSuggest, () => _suggest(d, act)),
                (l10n.percolateReportProblem, _reportProblem),
              ],
            ),
          if (manage.isNotEmpty)
            (
              null,
              [
                (
                  l10n.percolateManageBook,
                  () =>
                      percolateMenu(context, l10n.percolateManageBook, manage),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _bookmarks() async {
    final at = await Navigator.of(context).push(
      MaterialPageRoute<Duration>(
        builder: (_) => PercolateBookmarksScreen(api: api, book: book),
      ),
    );
    if (!mounted) return;
    // some may have been removed or written on
    unawaited(_readNotes());
    if (at != null) await _playFrom(at);
  }

  Future<void> _playFrom(Duration at) async {
    final player = ref.read(percolatePlayerProvider);
    // the book in the player only has to move there
    if (player.book.value?.id == book.id && player.isLoaded) {
      await player.seek(at);
      await ref.read(audioHandlerProvider).play();
    } else {
      await percolateListen(context, ref, book, parts: _data?.parts, from: at);
    }
    if (player.book.value?.id == book.id) _desk.player?.call();
  }

  /// Tells the server's admin about something wrong with this book.
  Future<void> _reportProblem() async {
    final l10n = context.l10n;
    final what = await percolateAsk(
      context,
      l10n.percolateProblemWhat,
      action: l10n.percolateTellAdmin,
      lines: 4,
    );
    if (what == null || !mounted) return;
    await _act?.call(() async {
      await api.report('problem', book.id, what);
      if (mounted) percolateSay(context, l10n.percolateProblemSent);
    });
  }

  Future<void> _suggest(PercolateBookDetails d, _Act act) async {
    final l10n = context.l10n;
    final choice = await percolatePick<String>(context, [
      for (final MapEntry(:key, :value) in d.warningNames.entries)
        if (!d.warnings.contains(key)) (key, value),
      for (var i = 0; i <= 5; i++) ('$i', percolateSpice(l10n, i)),
    ], title: l10n.percolateSuggest);
    if (choice == null) return;
    final level = int.tryParse(choice);
    await act(() async {
      await api.suggestRating(
        book.id,
        warning: level == null ? choice : null,
        spice: level,
      );
      if (mounted) percolateSay(context, l10n.percolateSuggestionSent);
    });
  }

  Future<void> _onPaper(String work, _Act act) async {
    final percent = await percolateSheet<double>(
      context,
      (_) => _Paper(start: _data?.percent ?? 0),
    );
    if (percent == null) return;
    await act(() => api.setManualProgress(work, percent.clamp(0, 100)));
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    if (!await percolateConfirm(
          context,
          title: l10n.percolateDeleteBook,
          body: l10n.percolateDeleteBookBody,
          action: l10n.percolateDelete,
        ) ||
        !mounted) {
      return;
    }
    final gone = await percolateTry(context, () => api.trashBook(book.id));
    if (gone) _desk.touch();
    if (gone && mounted) Navigator.pop(context);
  }
}

/// How far I have read on paper.
class _Paper extends StatefulWidget {
  const _Paper({required this.start});

  final double start;

  @override
  State<_Paper> createState() => _PaperState();
}

class _PaperState extends State<_Paper> {
  late double _percent = widget.start.roundToDouble().clamp(0, 100);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final said = l10n.percolatePercent(_percent.round());
    return PercolateSheet(
      title: l10n.percolateReadElsewhere,
      body: said,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Slider(
            value: _percent,
            max: 100,
            divisions: 100,
            label: said,
            semanticFormatterCallback: (v) => l10n.percolatePercent(v.round()),
            onChanged: (v) => setState(() => _percent = v),
          ),
          const SizedBox(height: 12),
          PercolateMainButton(
            label: l10n.percolateSave,
            onPressed: () => Navigator.pop(context, _percent),
          ),
        ],
      ),
    );
  }
}
