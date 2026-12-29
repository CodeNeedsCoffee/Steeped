import 'package:flutter/material.dart';

import '../../core/utils/format_duration.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_widgets.dart';

/// The stats a profile can show, in the order they are offered.
const percolateStatNames = [
  'time',
  'pages',
  'finished',
  'finished_all',
  'streak',
  'best_streak',
  'days',
  'per_day',
  'authors',
  'longest',
];

/// The stretches the stats can look back over.
const percolateStatRanges = ['7', '30', '90', 'year', 'all'];

String percolateStatLabel(AppLocalizations l10n, String stat) => switch (stat) {
  'time' => l10n.percolateStatTime,
  'pages' => l10n.percolateStatPages,
  'finished' => l10n.percolateStatFinished,
  'finished_all' => l10n.percolateFinishedAll,
  'streak' => l10n.percolateStreak,
  'best_streak' => l10n.percolateStatBestStreak,
  'days' => l10n.percolateStatDays,
  'per_day' => l10n.percolateStatPerDay,
  'authors' => l10n.percolateStatAuthors,
  _ => l10n.percolateStatLongest,
};

String percolateRangeName(AppLocalizations l10n, String range) =>
    switch (range) {
      '7' => l10n.percolateLastDays(7),
      '30' => l10n.percolateLastDays(30),
      '90' => l10n.percolateLastDays(90),
      'all' => l10n.percolateAllTime,
      _ => l10n.percolateThisYear,
    };

/// A stat as it is shown; times come from the server in milliseconds.
String percolateStatValue(AppLocalizations l10n, String stat, int value) =>
    stat == 'time' || stat == 'per_day'
    ? formatDurationText(l10n, value / 1000)
    : '$value';

/// Picking the three stats my profile shows, and how far back they look.
class PercolateStatPicksScreen extends StatefulWidget {
  const PercolateStatPicksScreen({
    required this.api,
    required this.card,
    super.key,
  });

  final PercolateApi api;
  final PercolateProfileCard card;

  @override
  State<PercolateStatPicksScreen> createState() =>
      _PercolateStatPicksScreenState();
}

class _PercolateStatPicksScreenState extends State<PercolateStatPicksScreen> {
  late final _picks = [...widget.card.picks];
  late String _range = widget.card.range;
  late Map<String, int> _values = widget.card.stats ?? const {};
  bool _saving = false;

  Future<void> _chooseRange() async {
    final l10n = context.l10n;
    final next = await percolatePick<String>(
      context,
      [for (final r in percolateStatRanges) (r, percolateRangeName(l10n, r))],
      current: _range,
      title: l10n.percolateStatRange,
    );
    if (next == null || !mounted) return;
    setState(() => _range = next);
    await percolateTry(context, () async {
      final card = await widget.api.profileCard(
        widget.api.session!.userId,
        range: next,
      );
      if (mounted && _range == next) {
        setState(() => _values = card?.stats ?? _values);
      }
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final saved = await percolateTry(
      context,
      () => widget.api.saveStatPicks(_picks, _range),
    );
    if (saved) return navigator.pop();
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PercolateBar(title: l10n.percolateChooseStats),
      body: Builder(
        builder: (context) => percolateList(context, [
          PercolateRows(
            children: [
              PercolateRow(
                title: l10n.percolateStatRange,
                trailing: Text(percolateRangeName(l10n, _range)),
                onTap: _chooseRange,
              ),
            ],
          ),
          PercolateHeading(l10n.percolatePickThree),
          PercolateRows(
            children: [
              for (final stat in percolateStatNames)
                CheckboxListTile(
                  title: Text(percolateStatLabel(l10n, stat)),
                  subtitle: Text(
                    percolateStatValue(l10n, stat, _values[stat] ?? 0),
                  ),
                  value: _picks.contains(stat),
                  onChanged: _picks.length >= 3 && !_picks.contains(stat)
                      ? null
                      : (on) => setState(
                          () => on == true
                              ? _picks.add(stat)
                              : _picks.remove(stat),
                        ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: PercolateMainButton(
              label: l10n.percolateSave,
              onPressed: _saving ? null : _save,
            ),
          ),
        ]),
      ),
    );
  }
}
