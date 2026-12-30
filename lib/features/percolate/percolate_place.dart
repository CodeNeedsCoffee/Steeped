import '../../core/utils/format_duration.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';

/// "45% · 3h 12m of 14h 0m" for listening, "45% · page 130 of 290" for reading.
String percolatePlaceText(AppLocalizations l10n, PercolateHowFar place) {
  final percent = l10n.percolatePercent(place.percent.round());
  final PercolateHowFar(:audio, :positionMs, :durationMs, :page, :pages) =
      place;
  if (audio && positionMs != null && durationMs != null && durationMs > 0) {
    return l10n.percolatePlaceTime(
      percent,
      formatDurationText(l10n, positionMs / 1000),
      formatDurationText(l10n, durationMs / 1000),
    );
  }
  if (!audio && page != null && pages != null) {
    final at = l10n.percolatePlacePage(percent, page, pages);
    return place.paper ? l10n.percolateOnPaper(at) : at;
  }
  return place.paper ? l10n.percolateOnPaper(percent) : percent;
}
