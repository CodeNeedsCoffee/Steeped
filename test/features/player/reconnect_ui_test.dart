import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/widgets/playback_loading_badge.dart';

void main() {
  testWidgets('the button under the reconnect spinner can be tapped', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: PlaybackLoadingBadge(
            isLoading: true,
            child: IconButton(
              icon: const Icon(Icons.pause),
              onPressed: () => taps++,
            ),
          ),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(find.byType(IconButton)));
    expect(taps, 1);
  });
}
