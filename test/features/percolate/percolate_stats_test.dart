import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_stats.dart';

void main() {
  final t0 = DateTime(2030, 1, 10, 12);
  Duration m(int n) => Duration(minutes: n);

  test('only time spent playing is counted', () {
    final clock = ListeningClock()..start('a', t0);
    expect(clock.read(t0.add(m(2)))!.listened, m(2));
    expect(clock.read(t0.add(m(3)), stop: true)!.listened, m(3));
    // paused: nothing more is added
    expect(clock.read(t0.add(m(4)))!.listened, m(3));
  });

  test('a short break continues the sitting, a long one starts another', () {
    final clock = ListeningClock()..start('a', t0);
    final first = clock.read(t0.add(m(1)), stop: true)!;
    clock.start('a', t0.add(m(3)));
    final same = clock.read(t0.add(m(4)), stop: true)!;
    expect(same.id, first.id);
    expect(same.listened, m(2));
    clock.start('a', t0.add(m(20)));
    expect(clock.read(t0.add(m(21)))!.id, isNot(first.id));
    clock.start('b', t0.add(m(22)));
    expect(clock.read(t0.add(m(23)))!.book, 'b');
  });

  test('a streak survives an unfinished today and ends at a gap', () {
    DateTime d(int day) => DateTime(2030, 1, day);
    expect(streakOf([d(9), d(8), d(6)], t0), 2);
    expect(streakOf([d(10), d(9)], t0), 2);
    expect(streakOf([d(8)], t0), 0);
  });
}
