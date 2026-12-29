import 'package:intl/intl.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/utils/format_duration.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_widgets.dart';

/// Counts time spent playing, as one record per sitting.
class ListeningClock {
  String? _id;
  String? _book;
  DateTime? _started;
  DateTime? _since;
  DateTime? _paused;
  Duration _listened = Duration.zero;

  /// Starts or carries on counting. A break of more than five minutes, or
  /// another book, begins a new sitting.
  void start(String book, DateTime now) {
    final rested = _paused;
    if (_book != book ||
        (rested != null &&
            now.difference(rested) > const Duration(minutes: 5))) {
      _id = _uuid();
      _book = book;
      _started = now;
      _listened = Duration.zero;
      _since = null;
    }
    _since ??= now;
    _paused = null;
  }

  /// The sitting so far, or null before anything was played.
  ({String id, String book, DateTime started, Duration listened})? read(
    DateTime now, {
    bool stop = false,
  }) {
    if (_id == null) return null;
    final since = _since;
    if (since != null) {
      _listened += now.difference(since);
      _since = stop ? null : now;
      if (stop) _paused = now;
    }
    return (id: _id!, book: _book!, started: _started!, listened: _listened);
  }

  static String _uuid() {
    final random = Random.secure();
    final b = [for (var i = 0; i < 16; i++) random.nextInt(256)];
    b[6] = b[6] & 0x0f | 0x40;
    b[8] = b[8] & 0x3f | 0x80;
    final h = [for (final v in b) v.toRadixString(16).padLeft(2, '0')].join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }
}

/// Days in a row with listening, ending today or yesterday.
int streakOf(Iterable<DateTime> days, DateTime today) {
  DateTime date(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  final heard = {for (final d in days) date(d)};
  var day = date(today);
  // today isn't over: an empty today doesn't break the run
  if (!heard.contains(day)) day = day.subtract(const Duration(days: 1));
  var run = 0;
  while (heard.contains(day)) {
    run++;
    day = day.subtract(const Duration(days: 1));
  }
  return run;
}

/// Hours listened, the current run of days and this year's goal.
class PercolateStatsScreen extends StatelessWidget {
  const PercolateStatsScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final year = DateTime.now().year;
    // whole hours would leave a new listener at nothing
    String time(Duration d) => d.inHours < 10
        ? formatDurationText(l10n, d.inSeconds.toDouble())
        : '${d.inHours}';
    Widget row(String label, String value) => PercolateRow(
      title: label,
      bold: false,
      trailing: Builder(
        builder: (context) => Text(
          value,
          style: Theme.of(context).textTheme.titleMedium!.copyWith(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
    return PercolatePage<(PercolateStats, int?, int?)>(
      title: l10n.percolateStats,
      load: () async {
        final me = api.session?.userId;
        Future<int?> pages(String range) async => me == null
            ? null
            : (await api.profileCard(me, range: range))?.stats?['pages'];
        return (await api.stats(year), await pages('year'), await pages('all'));
      },
      builder: (context, data, act) {
        final (stats, pagesThisYear, pagesAll) = data;
        Future<void> setGoal() async {
          final books = int.tryParse(
            await percolateAsk(
                  context,
                  l10n.percolateGoalQuestion,
                  initial: stats.goal?.toString() ?? '',
                  keyboard: TextInputType.number,
                ) ??
                '',
          );
          if (books != null && books > 0 && books <= 1000) {
            await act(() => api.setGoal(year, books));
          }
        }

        return [
          PercolateRows(
            children: [
              PercolateRow(
                title: l10n.yearInReview,
                bold: false,
                trailing: Text('$year'),
                onTap: () => percolateOpen(
                  context,
                  PercolateYearScreen(api: api, year: year),
                ),
              ),
              row(l10n.percolateHoursThisYear, time(stats.thisYear)),
              row(l10n.percolateHoursAllTime, time(stats.total)),
              if (pagesThisYear != null)
                row(l10n.percolatePagesThisYear, '$pagesThisYear'),
              if (pagesAll != null)
                row(l10n.percolatePagesAllTime, '$pagesAll'),
              row(
                l10n.percolateStreak,
                '${streakOf(stats.days, DateTime.now())}',
              ),
              row(l10n.percolateFinishedThisYear, '${stats.finished}'),
              if (stats.goal case final goal?)
                PercolateRow(
                  title: l10n.percolateGoal(stats.finished, goal),
                  below: PercolateProgress(stats.finished / goal * 100),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: setGoal,
                )
              else
                ListTile(
                  leading: const Icon(Icons.add),
                  title: Text(l10n.percolateSetGoal),
                  onTap: setGoal,
                ),
            ],
          ),
        ];
      },
    );
  }
}

/// The year's listening, boiled down.
({int days, int longestRun, int? month, List<(String, Duration)> books}) yearOf(
  int year,
  Iterable<DateTime> days,
  Iterable<({String title, DateTime at, Duration listened})> sessions,
) {
  final heard = {
    for (final d in days)
      if (d.year == year) DateTime.utc(d.year, d.month, d.day),
  }.toList()..sort();
  var longest = 0, run = 0;
  for (final (i, d) in heard.indexed) {
    run = i > 0 && d.difference(heard[i - 1]).inDays == 1 ? run + 1 : 1;
    if (run > longest) longest = run;
  }
  final books = <String, Duration>{};
  final months = <int, Duration>{};
  for (final s in sessions) {
    if (s.at.year != year) continue;
    if (s.title.isNotEmpty) {
      books[s.title] = (books[s.title] ?? Duration.zero) + s.listened;
    }
    months[s.at.month] = (months[s.at.month] ?? Duration.zero) + s.listened;
  }
  final ranked = [for (final e in books.entries) (e.key, e.value)]
    ..sort((a, b) => b.$2.compareTo(a.$2));
  int? month;
  for (final e in months.entries) {
    if (month == null || e.value > months[month]!) month = e.key;
  }
  return (
    days: heard.length,
    longestRun: longest,
    month: month,
    books: ranked.take(5).toList(),
  );
}

class PercolateYearScreen extends StatelessWidget {
  const PercolateYearScreen({required this.api, required this.year, super.key});

  final PercolateApi api;
  final int year;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String time(Duration d) => formatDurationText(l10n, d.inSeconds.toDouble());
    Widget row(String label, String value) =>
        PercolateRow(title: label, bold: false, trailing: Text(value));
    return PercolatePage<(PercolateStats, List<PercolateSitting>)>(
      title: '${l10n.yearInReview} $year',
      load: () async {
        final stats = await api.stats(year);
        return (stats, await api.sessionsIn(year));
      },
      builder: (context, data, act) {
        final (stats, sessions) = data;
        final review = yearOf(year, stats.days, [
          for (final s in sessions)
            (title: s.title, at: s.at, listened: s.listened),
        ]);
        return [
          PercolateRows(
            children: [
              row(l10n.percolateHoursThisYear, time(stats.thisYear)),
              row(l10n.percolateFinishedThisYear, '${stats.finished}'),
              row(l10n.percolateDaysListened, '${review.days}'),
              row(l10n.percolateLongestStreak, '${review.longestRun}'),
              if (review.month case final month?)
                row(
                  l10n.percolateBusiestMonth,
                  DateFormat.MMMM(
                    Localizations.localeOf(context).toString(),
                  ).format(DateTime(year, month)),
                ),
            ],
          ),
          if (review.books.isNotEmpty) ...[
            PercolateHeading(l10n.percolateMostHeard),
            PercolateRows(
              children: [
                for (final (title, heard) in review.books)
                  row(title, time(heard)),
              ],
            ),
          ],
        ];
      },
    );
  }
}
