import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/linking/sync_strategy.dart';
import 'package:steeped/features/percolate/percolate_switch.dart';

void main() {
  const total = Duration(seconds: 300);
  const chapters = [
    ('Chapter one', Duration.zero),
    ('Chapter two', Duration(seconds: 100)),
  ];

  test('chapters become spans up to the end of the book', () {
    final spans = percolateAudioSpans(chapters, total);
    expect(spans.map((s) => (s.start, s.end)), [(0, 100), (100, 300)]);
    expect(percolateAudioSpans(const [], total).single.end, 300);
  });

  test('a reading place lands in the same chapter of the audio', () {
    const ebook = [
      ChapterSpan('Chapter 1', 0, 0.5),
      ChapterSpan('Chapter 2', 0.5, 1),
    ];
    // halfway through the second chapter, not halfway by overall fraction
    expect(
      audioPlaceFor(0.75, ebook, percolateAudioSpans(chapters, total)),
      const Duration(seconds: 200),
    );
  });
}
