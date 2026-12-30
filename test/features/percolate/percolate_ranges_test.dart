import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_models.dart';
import 'package:steeped/features/percolate/percolate_ranges.dart';

void main() {
  PercolateBook book({int? spice, int hours = 0}) => PercolateBook(
    id: 'a',
    title: 'A',
    authors: '',
    narrators: '',
    duration: Duration(hours: hours),
    spice: spice,
  );

  test('narrows by spice and length', () {
    expect(percolateInRange(book(spice: 3), spice: (2, 4)), isTrue);
    expect(percolateInRange(book(spice: 5), spice: (2, 4)), isFalse);
    expect(percolateInRange(book(), spice: (0, 1)), isFalse);
    expect(percolateInRange(book(), spice: (0, 1), unrated: true), isTrue);
    // 5 to 10 hours, and the last stop means anything longer
    expect(percolateInRange(book(hours: 7), hours: (2, 3)), isTrue);
    expect(percolateInRange(book(hours: 12), hours: (2, 3)), isFalse);
    expect(percolateInRange(book(hours: 90), hours: (4, 7)), isTrue);
    expect(percolateInRange(book(), hours: (0, 3)), isFalse);
  });

  test('keeps only a span that still means something', () {
    expect(percolateSpan([1, 3]), (1, 3));
    expect(percolateSpan([0, 5]), isNull);
    expect(percolateSpan([3, 1]), isNull);
    expect(percolateSpan([0, 9]), isNull);
    expect(percolateSpan([0, 3], hours: true), (0, 3));
  });
}
