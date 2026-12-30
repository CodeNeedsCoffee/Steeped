import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import 'percolate_actions.dart';
import 'percolate_api.dart';
import 'percolate_book_menu.dart';
import 'percolate_desk.dart';
import 'percolate_finished.dart';
import 'percolate_providers.dart';
import 'percolate_widgets.dart';

/// The picture for starting or carrying on with a copy.
IconData percolateStartIcon(PercolateBook book) => book.hasAudio
    ? Icons.play_arrow
    : book.isPaper
    ? Icons.edit_outlined
    : Icons.menu_book;

/// Plays, opens, or for paper asks how far I am: whatever the copy is for.
Future<void> percolateStart(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book,
) => book.hasAudio
    ? percolateListen(context, ref, book)
    : book.isPaper
    ? percolateLogPages(context, ref, book)
    : percolateRead(context, ref, book);

/// The page [percent] is on in a copy of [pages].
int percolatePageAt(double percent, int pages) =>
    (percent * pages / 100).round().clamp(0, pages);

/// The last page of the story in a paper copy, once it has been said.
int? percolatePaperPages(PercolateBook book) =>
    book.isPaper && !book.pagesGuessed ? book.pages : null;

/// What was said in the sheet: how far, on which page, and in how long.
typedef _Said = ({double percent, int? page, int? minutes, int? pages});

/// Asks how far I have read in a paper book and keeps it.
Future<void> percolateLogPages(
  BuildContext context,
  WidgetRef ref,
  PercolateBook book, {
  PercolateChanged? after,
}) async {
  final api = ref.read(percolateApiProvider);
  final desk = ref.read(percolateDeskProvider);
  PercolatePaperPlace? was;
  var marks = const <(String, double)>[];
  Future<void> read(Future<void> Function() ask) async {
    try {
      await ask().timeout(const Duration(seconds: 4));
    } catch (_) {
      // it can be said without
    }
  }

  await Future.wait([
    read(() async => was = await api.paperPlace(book.id)),
    if (book.workId case final work?)
      read(() async => marks = await api.checkpointsIn(work)),
  ]);
  if (!context.mounted) return;
  final place =
      was ??
      (
        page: null,
        percent: desk.percents.value[book.id] ?? 0,
        at: null,
        finished: false,
      );
  final said = await percolateSheet<_Said>(
    context,
    (_) => _LogSheet(book: book, place: place, marks: marks),
  );
  if (said == null || !context.mounted) return;
  await percolateTry(context, () async {
    if (said.pages case final pages?) {
      try {
        await api.setPages(book.id, pages);
        desk.changed = true;
      } on PercolateException catch (e) {
        // the percentage is enough until the server is back
        if (e.status != null) rethrow;
      }
    }
    await api.logPaper(
      book.id,
      percent: said.percent,
      page: said.page,
      minutes: said.minutes,
    );
    if (!context.mounted) return;
    await percolateNoteChange(ref, after);
    if (!context.mounted) return;
    if (said.percent >= 100) {
      return showPercolateFinished(context, api, book, desk);
    }
    final passed = marks
        .where((m) => m.$2 > place.percent && m.$2 <= said.percent)
        .lastOrNull;
    if (passed != null) return percolateAtCheckpoint(context, passed.$1);
    final l10n = context.l10n;
    percolateSay(
      context,
      l10n.percolatePlaceSaved(l10n.percolatePercent(said.percent.round())),
    );
  });
}

enum _By { page, percent, today }

class _LogSheet extends StatefulWidget {
  const _LogSheet({
    required this.book,
    required this.place,
    required this.marks,
  });

  final PercolateBook book;
  final PercolatePaperPlace place;
  final List<(String, double)> marks;

  @override
  State<_LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends State<_LogSheet> {
  late final int? _known = percolatePaperPages(widget.book);
  late var _asked = _known == null ? _By.percent : _By.page;
  _By get _by => _pages == null ? _By.percent : _asked;
  final _number = TextEditingController();
  final _length = TextEditingController();
  final _minutes = TextEditingController();

  int? get _pages =>
      _known ??
      switch (int.tryParse(_length.text.trim())) {
        final n? when n > 0 && n <= 100000 => n,
        _ => null,
      };

  /// The page I was on, as I said it or worked out.
  int? get _page => switch (_pages) {
    final pages? =>
      (widget.place.page ?? percolatePageAt(widget.place.percent, pages)).clamp(
        0,
        pages,
      ),
    null => null,
  };

  @override
  void initState() {
    super.initState();
    _fill();
  }

  @override
  void dispose() {
    _number.dispose();
    _length.dispose();
    _minutes.dispose();
    super.dispose();
  }

  /// The number I would change, ready to be typed over.
  void _fill() {
    final text = switch (_by) {
      _By.page => '${_page ?? ''}',
      _By.percent => '${widget.place.percent.round()}',
      _By.today => '',
    };
    _number.value = TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: 0, extentOffset: text.length),
    );
  }

  /// How far that is, and on which page; null while it makes no sense.
  (double, int?)? get _reached {
    final n = int.tryParse(_number.text.trim());
    if (n == null || n < 0) return null;
    if (_by == _By.percent) return n > 100 ? null : (n.toDouble(), null);
    final pages = _pages;
    if (pages == null) return null;
    final page = _by == _By.page ? n : (_page ?? 0) + n;
    return page > pages ? null : (page * 100 / pages, page);
  }

  int? get _spent => int.tryParse(_minutes.text.trim());
  bool get _minutesFit =>
      _minutes.text.trim().isEmpty ||
      switch (_spent) {
        final n? => n <= 1440,
        null => false,
      };

  void _save((double, int?) to) => Navigator.pop<_Said>(context, (
    percent: to.$1,
    page: to.$2,
    minutes: _spent,
    pages: _known == null ? _pages : null,
  ));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final reached = _reached, pages = _pages, place = widget.place;
    final now = reached?.$1 ?? place.percent;
    final next = widget.marks.where((m) => m.$2 > now).firstOrNull;
    final when = place.at == null
        ? null
        : MaterialLocalizations.of(context).formatShortMonthDay(place.at!);
    Widget number(
      TextEditingController of,
      String label, {
      bool first = false,
      String? help,
    }) => TextField(
      controller: of,
      autofocus: first,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      decoration: InputDecoration(labelText: label, helperText: help),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) {
        if (_reached case final to? when _minutesFit) _save(to);
      },
    );
    return PercolateSheet(
      title: widget.book.title,
      body: when == null || place.percent <= 0
          ? null
          : pages != null
          ? l10n.percolateLastTimePage(_page!, pages, when)
          : l10n.percolateLastTimePercent(
              l10n.percolatePercent(place.percent.round()),
              when,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (_known == null)
            number(
              _length,
              l10n.percolateLastPage,
              help: l10n.percolateLastPageHint,
            ),
          if (pages != null)
            PercolateSeg<_By>(
              margin: EdgeInsets.zero,
              values: [
                (_By.page, l10n.percolateByPage),
                (_By.percent, l10n.percolateByPercent),
                (_By.today, l10n.percolateByToday),
              ],
              selected: _by,
              onSelected: (by) => setState(() {
                _asked = by;
                _fill();
              }),
            ),
          number(_number, switch (_by) {
            _By.page => l10n.percolatePageReached,
            _By.percent => l10n.percolatePercentReached,
            _By.today => l10n.percolatePagesToday,
          }, first: true),
          Semantics(
            liveRegion: true,
            child: Text(
              [
                if (reached case (final percent, final page))
                  [
                    if (page != null && pages != null)
                      l10n.percolatePageOf(page, pages),
                    l10n.percolatePercent(percent.floor()),
                  ].join(' · '),
                if (next case (final label, final at))
                  pages != null
                      ? l10n.percolateNextMarkPage(
                          label,
                          percolatePageAt(at, pages),
                        )
                      : l10n.percolateNextMark(
                          label,
                          l10n.percolatePercent(at.round()),
                        ),
              ].join('\n'),
              style: percolateSoft(context),
            ),
          ),
          number(_minutes, l10n.percolateMinutesSpent),
          PercolateMainButton(
            label: l10n.percolateSave,
            onPressed: reached == null || !_minutesFit
                ? null
                : () => _save(reached),
          ),
          PercolateSideButton(
            icon: Icons.check,
            label: l10n.percolateIFinished,
            onPressed: !_minutesFit ? null : () => _save((100, pages)),
          ),
        ],
      ),
    );
  }
}
