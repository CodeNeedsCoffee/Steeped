import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/patch_icons.dart';
import '../../core/utils/format_duration.dart';
import '../../l10n/l10n.dart';
import 'percolate_actions.dart';
import 'percolate_api.dart';
import 'percolate_book_menu.dart';
import 'percolate_controls.dart';
import 'percolate_desk.dart';
import 'percolate_home.dart';
import 'percolate_icons.dart';
import 'percolate_library.dart';
import 'percolate_reviews.dart';
import 'percolate_sharing.dart';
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
  String get _title => switch (_data?.details?.text('title')) {
    final t? when t.isNotEmpty => t,
    _ => book.title,
  };

  /// The page itself has to load; what is around it may be missing.
  Future<_Data> _load() async {
    final d = _Data();
    Future<void> extra(Future<void> Function() read) async {
      try {
        await read();
      } on PercolateException {
        // that part is left out
      }
    }

    try {
      d.parts = await percolateParts(ref, book);
    } catch (_) {
      // listening asks again, and says what is wrong
    }
    try {
      d.details = await api.bookDetails(book.id, book.workId);
    } on PercolateException catch (e) {
      // a downloaded book still opens without a connection
      if (e.status != null || d.parts?.kept != true) rethrow;
      return _keep(d);
    }
    await Future.wait([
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
    return _keep(d);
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
        children: data == null ? const [] : _tabs(context, data, act),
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
          child: PercolateBound(
            child: PercolateCover(api: api, book: book),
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
      final on = list.contains(book.id);
      return Center(
        child: TextButton.icon(
          icon: Icon(on ? Icons.bookmark : Icons.bookmark_border),
          label: Text(
            on
                ? context.l10n.percolateToBeReadAdded
                : context.l10n.percolateToBeReadAdd,
          ),
          onPressed: () => percolateSetToBeRead(context, ref, book, on: !on),
        ),
      );
    },
  );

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
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            PercolateBookScreen(api: api, book: pick, books: widget.books),
      ),
    );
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
            trailing: !n.mine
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
    unawaited(
      percolateGroups(context, l10n.percolateThisBook, [
        (
          l10n.percolateForYou,
          [
            if (fetching)
              (
                l10n.percolateCancelDownload,
                () => ref.read(percolateFetchingProvider).cancel(book.id),
              )
            else if (kept)
              (
                l10n.percolateRemoveDownload,
                () async {
                  if (await percolateRemoveDownload(context, ref, book)) {
                    await again();
                  }
                },
              )
            else if (parts != null && parts.toKeep.isNotEmpty && !lent)
              (
                parts.bytes > 0
                    ? l10n.percolateDownloadOf(percolateSize(parts.bytes))
                    : l10n.percolateDownload,
                () async {
                  await percolateDownload(context, ref, book, parts);
                  _desk.touch();
                  await again();
                },
              ),
            if (audio.isNotEmpty) (l10n.bookmarks, _bookmarks),
            if (d != null) ...[
              if (_desk.toBeRead.value case final list?
                  when list.firstOrNull != book.id)
                (
                  l10n.percolateToBeReadTop,
                  () => percolateSetToBeRead(
                    context,
                    ref,
                    book,
                    on: true,
                    top: true,
                  ),
                ),
              (
                l10n.percolateAddToShelf,
                () => percolateShelve(context, api, book),
              ),
              if (ebook != null && ebook.ebookFormat != 'cbz' && !lent)
                (
                  kindleFrom != null
                      ? l10n.percolateKindleEmail
                      : l10n.percolateKindle,
                  () =>
                      percolateToKindle(context, ref, book, ebook, kindleFrom),
                ),
              (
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
              if (percent > 0)
                (
                  l10n.percolateStartOver,
                  () => percolateStartOver(context, ref, book, after: again),
                ),
              if (book.workId case final work?)
                (l10n.percolateReadElsewhere, () => _onPaper(work, act)),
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
        if (d != null) ...[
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
          (
            l10n.percolateLookingAfter,
            [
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
              if (mine) ...[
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
                  onOff(
                    l10n.percolateKindleAllowed,
                    d.row['kindle_allowed'] == true,
                  ),
                  () => act(
                    () => api.editBook(book.id, {
                      'kindle_allowed': d.row['kindle_allowed'] != true,
                    }),
                  ),
                ),
              ],
              if (mine || data.admin) (l10n.percolateDeleteBook, _delete),
            ],
          ),
        ],
      ]),
    );
  }

  Future<void> _bookmarks() async {
    final at = await Navigator.of(context).push(
      MaterialPageRoute<Duration>(
        builder: (_) => PercolateBookmarksScreen(api: api, book: book),
      ),
    );
    if (at != null && mounted) {
      await percolateListen(context, ref, book, parts: _data?.parts, from: at);
    }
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

/// Who may see how far I am in a book.
class PercolateProgressSharesScreen extends StatelessWidget {
  const PercolateProgressSharesScreen({
    required this.api,
    required this.book,
    super.key,
  });

  final PercolateApi api;
  final PercolateBook book;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<
      (Set<String>, List<PercolateFriend>, List<PercolateCircle>)
    >(
      title: l10n.percolateShareProgress,
      load: () async => (
        await api.progressShares(book.id),
        [
          for (final f in await api.friends())
            if (f.accepted) f,
        ],
        [
          for (final c in await api.circles())
            if (c.joined) c,
        ],
      ),
      builder: (context, data, act) {
        final (shares, friends, circles) = data;
        if (friends.isEmpty && circles.isEmpty) {
          return [PercolateNote(l10n.percolateNoFriends)];
        }
        return [
          PercolateRows(
            children: [
              for (final f in friends)
                SwitchListTile(
                  secondary: PercolateAvatar(f.name, size: 32),
                  title: Text(f.name),
                  value: shares.contains(f.id),
                  onChanged: (v) => act(
                    () => api.setProgressShare(book.id, friend: f.id, on: v),
                  ),
                ),
              for (final c in circles)
                SwitchListTile(
                  secondary: PercolateAvatar(c.name, size: 32),
                  title: Text(c.name),
                  value: shares.contains(c.id),
                  onChanged: (v) => act(
                    () => api.setProgressShare(book.id, circle: c.id, on: v),
                  ),
                ),
            ],
          ),
        ];
      },
    );
  }
}

/// Follows a book's authors and series, to hear about new books.
class PercolateFollowScreen extends StatelessWidget {
  const PercolateFollowScreen({
    required this.api,
    required this.book,
    super.key,
  });

  final PercolateApi api;
  final PercolateBook book;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<(List<(String, String, bool)>, List<PercolateFollow>)>(
      title: l10n.percolateNewReleases,
      load: () async => (await api.followable(book.id), await api.follows()),
      builder: (context, data, act) => [
        if (data.$1.isEmpty) PercolateNote(l10n.percolateNoneToFollow),
        PercolateRows(
          children: [
            for (final (id, name, series) in data.$1)
              if (data.$2
                      .where((f) => f.person == id || f.series == id)
                      .firstOrNull
                  case final follow)
                SwitchListTile(
                  title: Text(l10n.percolateFollow(name)),
                  value: follow != null,
                  onChanged: (v) => act(
                    () => v
                        ? api.follow(id, series: series)
                        : api.unfollow(follow!.id),
                  ),
                ),
          ],
        ),
      ],
    );
  }
}

/// Changes a book's details, rating and warnings. Only its owner may change
/// the warnings and tags.
class PercolateEditBookScreen extends StatefulWidget {
  const PercolateEditBookScreen({
    required this.api,
    required this.book,
    required this.details,
    required this.owner,
    super.key,
  });

  final PercolateApi api;
  final String book;
  final PercolateBookDetails details;
  final bool owner;

  @override
  State<PercolateEditBookScreen> createState() =>
      _PercolateEditBookScreenState();
}

class _PercolateEditBookScreenState extends State<PercolateEditBookScreen> {
  late final d = widget.details;
  late final _title = TextEditingController(text: d.text('title'));
  late final _subtitle = TextEditingController(text: d.text('subtitle'));
  late final _description = TextEditingController(text: d.text('description'));
  late final _language = TextEditingController(text: d.text('language'));
  late final _age = TextEditingController(
    text: d.row['min_age']?.toString() ?? '',
  );
  late final _tags = TextEditingController(text: d.tags.join(', '));
  late String? _audience = d.row['audience'] as String?;
  late int? _spice = d.spice;
  late final _warnings = {...d.warnings};
  String? _error;
  bool _busy = false;

  /// The match picked from a lookup, for its ISBN and ratings.
  PercolateFound? _found;
  bool _canLookUp = false;

  /// Null until loaded; only the owner edits who wrote the book.
  PercolateCredits? _credits;
  final _authors = TextEditingController();
  final _narrators = TextEditingController();
  final _series = TextEditingController();
  final _number = TextEditingController();

  /// The year field shows once the server has said it keeps one.
  final _year = TextEditingController();
  bool _keepsYear = false;
  int? _wasYear;

  @override
  void initState() {
    super.initState();
    if (widget.owner) _loadCredits();
    _loadYear();
    widget.api.features().then((can) {
      if (mounted && can.lookup) setState(() => _canLookUp = true);
    });
  }

  Future<void> _loadYear() async {
    try {
      final year = await widget.api.publishedYear(widget.book);
      if (!mounted) return;
      _wasYear = year;
      _year.text = year?.toString() ?? '';
      setState(() => _keepsYear = true);
    } on PercolateException {
      // an older server: no year to edit
    }
  }

  /// Fills the fields from a match, for checking before saving.
  Future<void> _lookUp() async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final found = await widget.api.lookup(
        widget.book,
        title: _title.text.trim(),
        author: _authors.text.split('\n').first.trim(),
      );
      if (!mounted) return;
      if (found.isEmpty) {
        setState(() => _error = l10n.percolateNothingFound);
        return;
      }
      final pick = await percolatePick<PercolateFound>(context, [
        for (final f in found)
          (
            f,
            [
              f.title,
              f.authors.join(', '),
              ?f.year?.toString(),
            ].where((s) => s.isNotEmpty).join(' · '),
          ),
      ], title: l10n.percolateLookUp);
      if (pick == null) return;
      var about = pick.description;
      if (about.isEmpty && pick.source == 'openlibrary') {
        about = await widget.api.workDescription(pick.id);
      }
      if (!mounted) return;
      setState(() {
        _found = pick;
        if (pick.title.isNotEmpty) _title.text = pick.title;
        if (pick.subtitle.isNotEmpty) _subtitle.text = pick.subtitle;
        if (about.isNotEmpty) _description.text = about;
        if (pick.year case final year? when _keepsYear) {
          _year.text = '$year';
        }
        if (_credits != null && pick.authors.isNotEmpty) {
          _authors.text = pick.authors.join('\n');
        }
      });
    } on PercolateException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadCredits() async {
    try {
      final c = await widget.api.bookCredits(widget.book);
      if (!mounted) return;
      _authors.text = c.authors.join('\n');
      _narrators.text = c.narrators.join('\n');
      _series.text = c.series;
      _number.text = _numbered(c.sequence);
      setState(() => _credits = c);
    } on PercolateException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  static String _numbered(num? n) => n == null
      ? ''
      : n == n.roundToDouble()
      ? '${n.round()}'
      : '$n';

  Future<void> _saveCredits() async {
    final c = _credits;
    if (c == null) return;
    List<String>? changed(TextEditingController field, List<String> was) {
      final now = [
        for (final line in field.text.split('\n'))
          if (line.trim().isNotEmpty) line.trim(),
      ];
      return now.join('\n') == was.join('\n') ? null : now;
    }

    final authors = changed(_authors, c.authors);
    final narrators = changed(_narrators, c.narrators);
    final number = num.tryParse(_number.text.trim());
    final series =
        _series.text.trim() != c.series ||
        _number.text.trim() != _numbered(c.sequence);
    if (authors == null && narrators == null && !series) return;
    await widget.api.setBookCredits(
      widget.book,
      authors: authors,
      narrators: narrators,
      series: series ? _series.text.trim() : null,
      sequence: series ? number : null,
    );
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _subtitle,
      _description,
      _language,
      _year,
      _age,
      _tags,
      _authors,
      _narrators,
      _series,
      _number,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final age = int.tryParse(_age.text.trim());
    final year = int.tryParse(_year.text.trim());
    if (_title.text.trim().isEmpty ||
        (_year.text.trim().isNotEmpty &&
            (year == null || year < 1 || year > 9999)) ||
        (_age.text.trim().isNotEmpty && (age == null || age < 0 || age > 18))) {
      setState(() => _error = l10n.percolateCheckDetails);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    String? value(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    try {
      await widget.api.editBook(widget.book, {
        'title': _title.text.trim(),
        'subtitle': value(_subtitle),
        'description': value(_description),
        'language': value(_language),
        if (_keepsYear && year != _wasYear) 'published_year': year,
        'audience': _audience,
        'spice': _spice,
        'min_age': age,
      });
      if (widget.owner) {
        for (final w in {...d.warnings, ..._warnings}) {
          if (d.warnings.contains(w) != _warnings.contains(w)) {
            await widget.api.setWarning(widget.book, w, _warnings.contains(w));
          }
        }
        final tags = {
          for (final t in _tags.text.split(','))
            if (t.trim().isNotEmpty) t.trim().toLowerCase(),
        };
        if (tags.length != d.tags.length || !tags.containsAll(d.tags)) {
          await widget.api.setTags(widget.book, tags);
        }
        await _saveCredits();
      }
      final found = _found;
      if (found != null) {
        await widget.api.linkDetails(
          widget.book,
          isbn: found.isbn,
          work: found.source == 'openlibrary' ? found.id : '',
        );
      }
      if (mounted) Navigator.pop(context);
    } on PercolateException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    int lines = 1,
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      controller: c,
      minLines: 1,
      maxLines: lines,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: label),
    ),
  );

  /// Looks like a field, and opens a list to choose from.
  Widget _choice(String label, String value, {required VoidCallback onTap}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: label,
                suffixIcon: const Icon(Icons.expand_more),
              ),
              // the colours of the paper it's on, not of the page around it
              child: Builder(
                builder: (context) =>
                    Text(value, style: Theme.of(context).textTheme.bodyLarge),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PercolateBar(title: l10n.percolateEditDetails),
      body: Builder(
        builder: (context) => percolateList(context, [
          PercolatePad(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _field(_title, l10n.percolateTitleField),
                if (_canLookUp)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      style: percolateFlush,
                      onPressed: _busy ? null : _lookUp,
                      child: Text(l10n.percolateLookUp),
                    ),
                  ),
                _field(_subtitle, l10n.percolateSubtitleField),
                if (_credits != null) ...[
                  _field(_authors, l10n.percolateAuthorsField, lines: 5),
                  _field(_narrators, l10n.percolateNarratorsField, lines: 5),
                  _field(_series, l10n.percolateSeriesField),
                  _field(
                    _number,
                    l10n.percolateSeriesNumber,
                    keyboard: TextInputType.number,
                  ),
                ],
                _field(_description, l10n.percolateDescriptionField, lines: 6),
                _field(_language, l10n.percolateLanguageField),
                if (_keepsYear)
                  _field(
                    _year,
                    l10n.percolateYearField,
                    keyboard: TextInputType.number,
                  ),
                _choice(
                  l10n.percolateAudienceField,
                  _audience == null
                      ? l10n.percolateNotSaid
                      : percolateAudience(l10n, _audience!),
                  onTap: () async {
                    final choice = await percolatePick<String>(
                      context,
                      [
                        ('', l10n.percolateNotSaid),
                        for (final a in percolateAudiences)
                          (a, percolateAudience(l10n, a)),
                      ],
                      current: _audience ?? '',
                      title: l10n.percolateAudienceField,
                    );
                    if (choice != null) {
                      setState(
                        () => _audience = choice.isEmpty ? null : choice,
                      );
                    }
                  },
                ),
                _choice(
                  l10n.percolateSpiceField,
                  _spice == null
                      ? l10n.percolateNotSaid
                      : percolateSpice(l10n, _spice!),
                  onTap: () async {
                    final choice = await percolatePick<int>(
                      context,
                      [
                        (-1, l10n.percolateNotSaid),
                        for (var i = 0; i <= 5; i++)
                          (i, percolateSpice(l10n, i)),
                      ],
                      current: _spice ?? -1,
                      title: l10n.percolateSpiceField,
                    );
                    if (choice != null) {
                      setState(() => _spice = choice < 0 ? null : choice);
                    }
                  },
                ),
                _field(
                  _age,
                  l10n.percolateAgeField,
                  keyboard: TextInputType.number,
                ),
                if (widget.owner) ...[_field(_tags, l10n.percolateTagsField)],
              ],
            ),
          ),
          if (widget.owner && d.warningNames.isNotEmpty) ...[
            PercolateHeading(l10n.percolateWarnings),
            PercolateRows(
              children: [
                for (final MapEntry(:key, :value) in d.warningNames.entries)
                  CheckboxListTile(
                    title: Text(value),
                    value: _warnings.contains(key),
                    onChanged: (v) => setState(
                      () => v == true
                          ? _warnings.add(key)
                          : _warnings.remove(key),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          if (_error != null) PercolateNote(_error!, error: true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: PercolateMainButton(
              label: l10n.save,
              onPressed: _busy ? null : _save,
            ),
          ),
        ]),
      ),
    );
  }
}

/// Books deleted in the last 30 days, which can still come back.
class PercolateDeletedScreen extends StatelessWidget {
  const PercolateDeletedScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<List<(String, String, DateTime)>>(
      title: l10n.percolateDeletedBooks,
      load: api.deletedBooks,
      builder: (context, books, act) => [
        PercolateNote(
          [
            if (books.isEmpty) l10n.percolateNoDeleted,
            l10n.percolateDeletedKept,
          ].join(' '),
        ),
        if (books.isNotEmpty)
          PercolateRows(
            children: [
              for (final (id, title, at) in books)
                PercolateRow(
                  title: title,
                  subtitle: MaterialLocalizations.of(
                    context,
                  ).formatMediumDate(at),
                  trailing: TextButton(
                    onPressed: () =>
                        act(() => api.trashBook(id, restore: true)),
                    child: Text(l10n.percolateRestore),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
