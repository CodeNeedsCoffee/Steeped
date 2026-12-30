import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/core/storage/app_database.dart';
import 'package:steeped/features/library/data/library_repository.dart';
import 'package:steeped/features/library/library_toolbar.dart';
import 'package:steeped/features/library/state/library_providers.dart';
import 'package:steeped/l10n/l10n.dart';
import 'package:steeped/models/library_item.dart';
import 'package:steeped/models/library_query.dart';

/// Books numbered from 0: [audio] and [ebook] say which each one is.
class _Library extends LibraryRepository {
  _Library(this.count, {required this.audio, required this.ebook})
    : super(Dio());

  final int count;
  final bool Function(int) audio;
  final bool Function(int) ebook;
  final asked = <String?>[];

  @override
  Future<LibraryItemsPage> fetchLibraryItems(
    String libraryId, {
    required int page,
    int limit = 40,
    String? filter,
    String? sort,
    bool desc = false,
    bool collapseSeries = false,
  }) async {
    asked.add(filter);
    final all = [
      for (var i = 0; i < count; i++)
        if (switch (filter) {
          'tracks.bm9uZQ==' => !audio(i),
          'ebooks.ZWJvb2s=' => ebook(i),
          _ => true,
        })
          LibraryItem.fromJson({
            'id': '$i',
            'media': {
              'numAudioFiles': audio(i) ? 1 : 0,
              'ebookFormat': ebook(i) ? 'epub' : null,
            },
          }),
    ];
    return LibraryItemsPage(
      items: all.skip(page * limit).take(limit).toList(),
      total: all.length,
      page: page,
    );
  }
}

ProviderContainer _container(_Library library) {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final c = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      libraryRepositoryProvider.overrideWithValue(library),
    ],
  );
  addTearDown(() async {
    c.dispose();
    await db.close();
  });
  return c;
}

Future<void> _settle(ProviderContainer c) async {
  do {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  } while (c.read(libraryItemsProvider('l')).isLoading);
}

void main() {
  test('audio shows everything that can be heard, both kinds too', () async {
    // one in ten is heard, and every other one of those is an ebook as well
    final library = _Library(
      1000,
      audio: (i) => i % 10 == 0,
      ebook: (i) => i % 20 != 0,
    );
    final c = _container(library);
    c.listen(libraryItemsProvider('l'), (_, _) {});
    await _settle(c);
    expect(c.read(libraryItemsProvider('l')).items, hasLength(40));

    c
        .read(libraryQueryProvider('l').notifier)
        .update(
          const LibraryQuery().withFilter(
            LibraryFilterGroup.ebooks,
            audioFilterValue,
          ),
        );
    await _settle(c);
    final first = c.read(libraryItemsProvider('l'));
    expect(first.items, hasLength(40), reason: 'enough to scroll');
    expect(first.items.every((i) => i.hasAudio), isTrue);
    expect(first.items.any((i) => i.hasEbook), isTrue);
    expect(first.hasMore, isTrue);

    while (c.read(libraryItemsProvider('l')).hasMore) {
      await c.read(libraryItemsProvider('l').notifier).loadMore();
    }
    final ids = [for (final i in c.read(libraryItemsProvider('l')).items) i.id];
    expect(ids, [for (var i = 0; i < 1000; i += 10) '$i']);
  });

  test('there is nothing to pick in a library of one kind', () async {
    Future<Object?> formats(bool audio, bool ebook) => _container(
      _Library(5, audio: (_) => audio, ebook: (_) => ebook),
    ).read(libraryFormatsProvider('l').future);
    expect(await formats(true, false), isNull);
    expect(await formats(false, true), isNull);
    expect(await formats(true, true), isNull);
    expect(
      await _container(
        _Library(5, audio: (i) => i < 4, ebook: (i) => i > 2),
      ).read(libraryFormatsProvider('l').future),
      (audio: 4, ebooks: 2),
    );
  });

  testWidgets('the row picks one format at a time', (tester) async {
    final c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) {
          final db = AppDatabase.forTesting(NativeDatabase.memory());
          ref.onDispose(db.close);
          return db;
        }),
        libraryRepositoryProvider.overrideWithValue(
          _Library(5, audio: (i) => i < 4, ebook: (i) => i > 2),
        ),
      ],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: LibraryToolbar(libraryId: 'l')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ebooks'));
    await tester.pumpAndSettle();
    expect(c.read(libraryQueryProvider('l')).filterParam, 'ebooks.ZWJvb2s=');
    await tester.tap(find.text('Audio'));
    await tester.pumpAndSettle();
    expect(c.read(libraryQueryProvider('l')).audioOnly, isTrue);
    expect(c.read(libraryQueryProvider('l')).filterParam, isNull);
    await tester.tap(find.text('Audio'));
    await tester.pumpAndSettle();
    expect(c.read(libraryQueryProvider('l')).hasFilter, isFalse);
  });
}
