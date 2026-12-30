import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_models.dart';
import 'percolate_widgets.dart';

/// The hours a length slider stops at; the last stands for any longer.
const percolateHourStops = [0, 2, 5, 10, 15, 20, 30, 40];

/// The stops a slider is between, lowest and highest; null is anything.
typedef PercolateSpan = (int, int)?;

const _spices = 5;

/// Whether [b] is within the spice and length picked. A book nobody rated only
/// passes a narrowed spice where [unrated] books are wanted too.
bool percolateInRange(
  PercolateBook b, {
  PercolateSpan spice,
  PercolateSpan hours,
  bool unrated = false,
}) {
  if (spice case (final low, final high)) {
    final s = b.spice;
    if (s == null ? !unrated : s < low || s > high) return false;
  }
  if (hours case (final low, final high)) {
    final minutes = b.length.inMinutes;
    if (minutes == 0 || minutes < percolateHourStops[low] * 60) return false;
    if (high < percolateHourStops.length - 1 &&
        minutes > percolateHourStops[high] * 60) {
      return false;
    }
  }
  return true;
}

/// A kept span, as far as it still means something.
PercolateSpan percolateSpan(Object? kept, {bool hours = false}) {
  final top = hours ? percolateHourStops.length - 1 : _spices;
  if (kept case [
    final int low,
    final int high,
  ] when low >= 0 && low <= high && high <= top) {
    return low == 0 && high == top ? null : (low, high);
  }
  return null;
}

/// The sliders for how spicy and how long.
class PercolateRanges extends StatelessWidget {
  const PercolateRanges({
    required this.spice,
    required this.hours,
    required this.unrated,
    required this.onSpice,
    required this.onHours,
    required this.onUnrated,
    super.key,
  });

  final PercolateSpan spice;
  final PercolateSpan hours;
  final bool unrated;
  final ValueChanged<PercolateSpan> onSpice;
  final ValueChanged<PercolateSpan> onHours;
  final ValueChanged<bool> onUnrated;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final top = percolateHourStops.length - 1;
    final (spiceLow, spiceHigh) = spice ?? (0, _spices);
    final (hourLow, hourHigh) = hours ?? (0, top);
    String long(int stop) => '${percolateHourStops[stop]}';
    final spiceSays = spice == null
        ? l10n.percolateSpiceAny
        : spiceLow == spiceHigh
        ? l10n.percolateSpiceLevel(spiceLow)
        : l10n.percolateSpiceBetween(spiceLow, spiceHigh);
    final hoursSay = hours == null
        ? l10n.percolateLengthAny
        : hourHigh == top
        ? l10n.percolateLengthOver(long(hourLow))
        : l10n.percolateLengthBetween(long(hourLow), long(hourHigh));
    Widget slider(
      String says,
      (int, int) at,
      int most,
      String Function(int) name,
      ValueChanged<PercolateSpan> to,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(says, style: percolateSoft(context)),
        RangeSlider(
          max: most.toDouble(),
          divisions: most,
          values: RangeValues(at.$1.toDouble(), at.$2.toDouble()),
          labels: RangeLabels(name(at.$1), name(at.$2)),
          semanticFormatterCallback: (v) => name(v.round()),
          onChanged: (v) {
            final low = v.start.round(), high = v.end.round();
            to(low == 0 && high == most ? null : (low, high));
          },
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        slider(spiceSays, (spiceLow, spiceHigh), _spices, (v) => '$v', onSpice),
        if (spice != null)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.percolateSpiceUnrated),
            value: unrated,
            onChanged: onUnrated,
          ),
        slider(
          hoursSay,
          (hourLow, hourHigh),
          top,
          (v) => v == top ? '${long(v)}+' : long(v),
          onHours,
        ),
      ],
    );
  }
}
