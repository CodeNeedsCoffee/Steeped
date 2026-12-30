import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_checkpoints.dart';

void main() {
  String? go(CheckpointStops s, double to) => s.reach(to, step: 5, rearm: 2);

  test('stops once when a checkpoint is played into', () {
    final s = CheckpointStops([('Part one', 30)], 29);
    expect(go(s, 29.5), isNull);
    expect(go(s, 30.1), 'Part one');
    // stepping back a little and carrying on doesn't stop again
    s.moved();
    expect(go(s, 29.5), isNull);
    expect(go(s, 30.2), isNull);
  });

  test('a jump past a checkpoint does not stop', () {
    final s = CheckpointStops([('Part one', 30)], 10);
    expect(go(s, 60), isNull);
  });

  test('going well back arms it again', () {
    final s = CheckpointStops([('Part one', 30)], 29);
    expect(go(s, 31), 'Part one');
    s.moved();
    expect(go(s, 27), isNull);
    expect(go(s, 30), 'Part one');
  });
}
