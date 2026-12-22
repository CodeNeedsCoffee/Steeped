import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/ebook/data/ebook_repository.dart';
import 'package:steeped/features/ebook/data/pending_ebook_progress_store.dart';
import 'package:steeped/features/ebook/data/reading_position.dart';
import 'package:steeped/features/player/state/playback_controller.dart'
    show progressRepositoryProvider;
import 'package:steeped/features/ebook/state/ebook_providers.dart';
import 'package:steeped/features/player/data/progress_repository.dart';

class _Ebooks extends Fake implements EbookRepository {
  final saved = <String>[];
  @override
  Future<void> savePosition(String itemId, ReadingPosition position) async =>
      saved.add(position.location);
}

class _Progress extends Fake implements ProgressRepository {
  final sent = <String?>[];
  @override
  Future<void> updateEbookProgress({
    required String libraryItemId,
    required String ebookLocation,
    required double ebookProgress,
    bool? isFinished,
  }) async => sent.add(ebookLocation);
}

class _Queue extends Fake implements PendingEbookProgressStore {
  @override
  Future<void> remove(String itemId, {DateTime? sentAt}) async {}
}

class _Reader extends ConsumerStatefulWidget {
  const _Reader();
  @override
  ConsumerState<_Reader> createState() => _ReaderState();
}

class _ReaderState extends ConsumerState<_Reader> {
  @override
  void deactivate() {
    saveReadingPosition(ref, itemId: 'i', location: '2', fraction: 0.5);
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  testWidgets('a closing reader saves locally and to the server', (t) async {
    final ebooks = _Ebooks();
    final progress = _Progress();
    Widget app(Widget child) => ProviderScope(
      overrides: [
        ebookRepositoryProvider.overrideWithValue(ebooks),
        progressRepositoryProvider.overrideWithValue(progress),
        pendingEbookProgressStoreProvider.overrideWithValue(_Queue()),
      ],
      child: child,
    );
    await t.pumpWidget(app(const _Reader()));
    await t.pumpWidget(app(const SizedBox()));
    await t.pump();
    expect(t.takeException(), isNull);
    expect(ebooks.saved, ['2']);
    expect(progress.sent, ['2']);
  });
}
