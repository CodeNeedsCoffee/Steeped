import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/features/stats/data/stats_repository.dart';
import 'package:steeped/features/stats/state/stats_providers.dart';
import 'package:steeped/models/listening_session.dart';

/// Answers each request only when the test says so.
class _FakeStats extends StatsRepository {
  _FakeStats() : super(Dio());

  final requests = <(int, Completer<ListeningSessionsPage>)>[];

  @override
  Future<ListeningSessionsPage> fetchListeningSessions({
    required int page,
    int itemsPerPage = 20,
  }) {
    final answer = Completer<ListeningSessionsPage>();
    requests.add((page, answer));
    return answer.future;
  }

  void answer(int request, String id) {
    final (page, completer) = requests[request];
    completer.complete(
      ListeningSessionsPage(
        sessions: [
          ListeningSession.fromJson({'id': id, 'libraryItemId': id}),
        ],
        total: 3,
        page: page,
        numPages: 3,
      ),
    );
  }
}

void main() {
  late _FakeStats stats;
  late ProviderContainer container;

  Future<void> settle() => Future<void>.delayed(Duration.zero);
  List<String> shown() => [
    for (final s in container.read(historyControllerProvider).sessions)
      s.libraryItemId,
  ];

  setUp(() async {
    stats = _FakeStats();
    container = ProviderContainer(
      overrides: [statsRepositoryProvider.overrideWithValue(stats)],
    );
    addTearDown(container.dispose);
    container.listen(historyControllerProvider, (_, _) {});
    await settle();
  });

  // What the player does when a listening session ends.
  Future<void> sessionEnds() async {
    container.invalidate(historyControllerProvider);
    await settle();
  }

  test('reloads after a listening session ends', () async {
    stats.answer(0, 'old');
    await settle();
    expect(shown(), ['old']);

    await sessionEnds();
    stats.answer(1, 'new');
    await settle();
    expect(shown(), ['new']);
  });

  test('an answer from before the reload does not replace it', () async {
    await sessionEnds();
    stats.answer(1, 'new');
    await settle();
    stats.answer(0, 'old');
    await settle();
    expect(shown(), ['new']);
  });

  test('a next page from before the reload is not added to it', () async {
    stats.answer(0, 'old');
    await settle();
    unawaited(container.read(historyControllerProvider.notifier).loadMore());
    await sessionEnds();
    stats.answer(2, 'new');
    await settle();
    stats.answer(1, 'old page 2');
    await settle();

    expect(shown(), ['new']);
    expect(container.read(historyControllerProvider).page, 0);
  });
}
