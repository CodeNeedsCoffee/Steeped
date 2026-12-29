import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_guardian.dart';
import 'package:steeped/features/percolate/percolate_stats.dart';

void main() {
  test('a pairing link carries the server and the code back intact', () {
    final uri = Uri.parse(
      percolatePairLink('https://books.example.com/percolate', 'AB12-CD34'),
    );
    expect(uri.scheme, 'steeped');
    expect(uri.path, '/percolate');
    expect(
      uri.queryParameters['server'],
      'https://books.example.com/percolate',
    );
    expect(uri.queryParameters['pair'], 'AB12-CD34');
  });

  test('a year in review counts only that year', () {
    final review = yearOf(
      2026,
      [
        DateTime.utc(2025, 12, 31),
        DateTime.utc(2026, 1, 1),
        DateTime.utc(2026, 3, 4),
        DateTime.utc(2026, 3, 5),
        DateTime.utc(2026, 3, 6),
      ],
      [
        (
          title: 'Old',
          at: DateTime(2025, 6),
          listened: const Duration(hours: 9),
        ),
        (title: 'A', at: DateTime(2026, 1), listened: const Duration(hours: 1)),
        (title: 'B', at: DateTime(2026, 3), listened: const Duration(hours: 2)),
        (title: 'A', at: DateTime(2026, 3), listened: const Duration(hours: 3)),
      ],
    );
    expect(review.days, 4);
    expect(review.longestRun, 3);
    expect(review.month, 3);
    expect(review.books.map((b) => b.$1), ['A', 'B']);
  });
}
