import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../core/utils/format_duration.dart';
import 'percolate_api.dart';
import 'percolate_desk.dart';
import 'percolate_widgets.dart';

/// What I listened to and when, and erasing it.
class PercolateHistoryScreen extends StatelessWidget {
  const PercolateHistoryScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final dates = MaterialLocalizations.of(context);
    return PercolatePage<List<PercolateSitting>>(
      title: l10n.percolateHistory,
      load: api.listeningHistory,
      builder: (context, all, act) {
        if (all.isEmpty) return [PercolateNote(l10n.percolateNoHistory)];
        final days = <DateTime, List<PercolateSitting>>{};
        for (final s in all) {
          (days[DateUtils.dateOnly(s.at)] ??= []).add(s);
        }
        return [
          for (final MapEntry(key: day, value: sittings) in days.entries) ...[
            PercolateHeading(dates.formatMediumDate(day)),
            PercolateRows(
              children: [
                for (final s in sittings)
                  PercolateRow(
                    title: s.title,
                    bold: false,
                    onTap: percolateOpensBook(context, api, id: s.book),
                    subtitle: [
                      dates.formatTimeOfDay(TimeOfDay.fromDateTime(s.at)),
                      formatDurationText(l10n, s.listened.inSeconds.toDouble()),
                    ].join(' · '),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          PercolatePad(
            child: OutlinedButton(
              onPressed: () async {
                if (await percolateConfirm(
                  context,
                  title: l10n.percolateErase,
                  body: l10n.percolateEraseConfirm,
                  action: l10n.percolateEraseAction,
                )) {
                  await act(api.eraseHistory);
                }
              },
              child: Text(l10n.percolateErase),
            ),
          ),
        ];
      },
    );
  }
}
