/// Notices when a circle's checkpoint is played or read into, as opposed to
/// jumped over. Places are percentages of the whole book.
class CheckpointStops {
  CheckpointStops([this.marks = const [], this._last]);

  /// (label, percent) of each checkpoint.
  List<(String, double)> marks;
  double? _last;
  final _passed = <double>{};

  /// The place changed by a jump: nothing in between was played.
  void moved() => _last = null;

  /// The label of the checkpoint just reached at [now], or null. A step longer
  /// than [step] is a jump. One already stopped at stops again only after going
  /// [rearm] back before it.
  String? reach(double now, {required double step, required double rearm}) {
    final before = _last;
    _last = now;
    _passed.removeWhere((at) => now < at - rearm);
    if (before == null || now <= before || now - before > step) return null;
    for (final (label, at) in marks) {
      if (before < at && now >= at && _passed.add(at)) return label;
    }
    return null;
  }
}
