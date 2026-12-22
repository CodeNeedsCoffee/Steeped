import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/linking/link_switch.dart';
import 'package:steeped/features/linking/read_along.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_reader.dart';

void main() {
  test('the playing book is described to the reader by its chapters', () {
    final item = percolateListeningItem(
      const PercolateBook(id: 'b', title: 'Dune', authors: 'Herbert'),
      const [('One', Duration.zero), ('Two', Duration(seconds: 60))],
      const Duration(seconds: 90),
    );
    expect(
      [for (final s in audioSpansOf(item)) (s.title, s.start, s.end)],
      [('One', 0.0, 60.0), ('Two', 60.0, 90.0)],
    );
    // nothing to stream or match against on another server
    expect(item.tracks, isEmpty);
  });

  testWidgets('the reader hears when the book starts and stops', (
    tester,
  ) async {
    final playing = ValueNotifier(false);
    final item = percolateListeningItem(
      const PercolateBook(id: 'b', title: 'Dune', authors: ''),
      const [],
      const Duration(seconds: 90),
    );
    final heard = <String?>[];
    playing.value = true;
    await tester.pumpWidget(
      ProviderScope(
        child: ProviderScope(
          overrides: percolateReadAlong(
            playing,
            () => playing.value ? item : null,
          ),
          child: Consumer(
            builder: (context, ref, _) {
              ref.listen(
                linkedPlayingProvider('b'),
                (_, next) => heard.add(next?.id),
              );
              ref.watch(linkedPlayingProvider('b'));
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    await tester.pump();
    // already playing as the reader opens still counts as a start
    expect(heard, ['b']);
    playing.value = false;
    await tester.pump();
    expect(heard, ['b', null]);
  });
}
