import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_jam.dart';

void main() {
  final t0 = DateTime.utc(2030);
  Duration s(int n) => Duration(seconds: n);

  PercolateJamState shared({
    bool playing = true,
    bool hosting = false,
    bool everyone = true,
    int version = 3,
  }) => PercolateJamState(
    bookId: 'b',
    hosting: hosting,
    everyoneControls: everyone,
    playing: playing,
    position: s(100),
    rate: 1,
    anchoredAt: t0,
    version: version,
  );

  JamLocal local(
    int position, {
    bool playing = true,
    bool ready = true,
    double rate = 1,
    int after = 0,
  }) => (
    playing: playing,
    ready: ready,
    position: s(position),
    rate: rate,
    at: t0.add(s(after)),
  );

  JamAction step(
    JamLocal? before,
    JamLocal now, {
    PercolateJamState? state,
    int? seen = 3,
  }) => jamStep(
    shared: state ?? shared(),
    seen: seen,
    before: before,
    now: now,
    serverNow: now.at,
  );

  test('the position moves on while playing and holds while paused', () {
    expect(shared().positionAt(t0.add(s(10))), s(110));
    expect(shared(playing: false).positionAt(t0.add(s(10))), s(100));
  });

  test('a change by someone else is followed', () {
    expect(step(null, local(100), seen: 2), JamAction.follow);
  });

  test('keeping pace does nothing', () {
    expect(
      step(local(110, after: 10), local(111, after: 11)),
      JamAction.nothing,
    );
  });

  test('pausing, skipping and changing speed here are sent', () {
    final before = local(110, after: 10);
    expect(step(before, local(110, after: 11, playing: false)), JamAction.send);
    expect(step(before, local(141, after: 11)), JamAction.send);
    expect(step(before, local(111, after: 11, rate: 1.5)), JamAction.send);
  });

  test('without control they are undone instead', () {
    final state = shared(everyone: false);
    final before = local(110, after: 10);
    expect(
      step(before, local(110, after: 11, playing: false), state: state),
      JamAction.follow,
    );
    expect(step(before, local(141, after: 11), state: state), JamAction.follow);
  });

  test('a stall waits, then catches up without sending anything', () {
    final before = local(110, after: 10);
    expect(
      step(before, local(110, after: 15, ready: false)),
      JamAction.nothing,
    );
    expect(
      step(local(110, after: 15, ready: false), local(111, after: 16)),
      JamAction.follow,
    );
  });
}
