import 'dart:math';

import 'package:flutter/material.dart';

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
class PercolateStatsScreen extends StatefulWidget {
  const PercolateStatsScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  State<PercolateStatsScreen> createState() => _PercolateStatsScreenState();
}

class _PercolateStatsScreenState extends State<PercolateStatsScreen> {
  final _year = DateTime.now().year;
  PercolateStats? _stats;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load([int? goal]) async {
    try {
      if (goal != null) await widget.api.setGoal(_year, goal);
      final stats = await widget.api.stats(_year);
      if (mounted) {
        setState(() {
          _stats = stats;
          _error = null;
        });
      }
    } on PercolateException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _setGoal() async {
    var text = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: context.l10n.percolateGoalQuestion,
          ),
          onChanged: (v) => text = v,
          onSubmitted: (_) => Navigator.pop(context, true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      ),
    );
    final books = int.tryParse(text.trim());
    if (ok == true && books != null && books > 0 && books <= 1000) {
      await _load(books);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stats = _stats;
    Widget row(String label, String value) =>
        ListTile(title: Text(label), trailing: Text(value));
    return Scaffold(
      appBar: PercolateBar(title: l10n.percolateStats),
      body: SafeArea(
        child: ListView(
          children: [
            if (_error != null) ListTile(title: Text(_error!)),
            if (stats == null && _error == null)
              const Center(child: CircularProgressIndicator()),
            if (stats != null) ...[
              row(l10n.percolateHoursThisYear, '${stats.thisYear.inHours}'),
              row(l10n.percolateHoursAllTime, '${stats.total.inHours}'),
              row(
                l10n.percolateStreak,
                '${streakOf(stats.days, DateTime.now())}',
              ),
              row(l10n.percolateFinishedThisYear, '${stats.finished}'),
              if (stats.goal case final goal?) ...[
                ListTile(
                  title: Text(l10n.percolateGoal(stats.finished, goal)),
                  subtitle: LinearProgressIndicator(
                    value: (stats.finished / goal).clamp(0.0, 1.0),
                  ),
                  onTap: _setGoal,
                ),
              ] else
                ListTile(
                  leading: const Icon(Icons.add),
                  title: Text(l10n.percolateSetGoal),
                  onTap: _setGoal,
                ),
            ],
          ],
        ),
      ),
    );
  }
}
