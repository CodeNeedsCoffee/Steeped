import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/player/now_playing_screen.dart';
import 'package:steeped/l10n/gen/app_localizations.dart';

/// Opens the sheet the way Now Playing does and records what "Start timer"
/// asked for.
Future<List<String>> _run(
  WidgetTester tester,
  Future<void> Function() interact,
) async {
  final calls = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => SleepTimerSheet(
              initialMinutes: 30,
              isActive: false,
              chapterMinutesLeft: 17,
              onStart: (m) => calls.add('minutes:$m'),
              onStartChapterEnd: () => calls.add('chapterEnd'),
              onCancel: () => calls.add('cancel'),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await interact();
  await tester.tap(find.text('Start timer'));
  await tester.pumpAndSettle();
  return calls;
}

void main() {
  testWidgets('End of chapter starts the chapter-end timer, not a fixed '
      'number of minutes', (tester) async {
    final calls = await _run(tester, () async {
      await tester.tap(find.text('End of chapter'));
      await tester.pump();
      // Still shows how long that is.
      expect(find.text('17 min'), findsWidgets);
    });
    expect(calls, ['chapterEnd']);
  });

  testWidgets('picking a preset after End of chapter goes back to minutes',
      (tester) async {
    final calls = await _run(tester, () async {
      await tester.tap(find.text('End of chapter'));
      await tester.pump();
      await tester.tap(find.text('45 min'));
      await tester.pump();
    });
    expect(calls, ['minutes:45']);
  });

  testWidgets('without End of chapter it is a plain timer', (tester) async {
    expect(await _run(tester, () async {}), ['minutes:30']);
  });
}
