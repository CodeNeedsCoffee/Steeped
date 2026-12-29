import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/percolate/percolate_look.dart';

void main() {
  testWidgets('a long list builds only the rows in view', (tester) async {
    final built = <int>{};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              PercolateSliverRows(
                count: 5000,
                row: (i) {
                  built.add(i);
                  return SizedBox(height: 60, child: Text('row $i'));
                },
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('row 0'), findsOneWidget);
    expect(built.length, lessThan(40));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await tester.pump();
    expect(built.length, lessThan(150));
  });
}
