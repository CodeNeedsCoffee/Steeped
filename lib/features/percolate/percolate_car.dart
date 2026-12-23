import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/voice_search.dart';
import '../auth/state/session_controller.dart';
import '../auth/state/session_state.dart';
import 'percolate_api.dart';
import 'percolate_player.dart';
import 'percolate_providers.dart';
import 'percolate_words.dart';

/// What Android Auto and CarPlay show while a Percolate account is open:
/// what I'm in, what is next, what is downloaded, and everything else.
class PercolateCar {
  PercolateCar(this._container);

  final ProviderContainer _container;

  static const _continue = 'percolate-continue';
  static const _next = 'percolate-next';
  static const _downloaded = 'percolate-downloaded';
  static const _all = 'percolate-all';

  PercolateApi get _api => _container.read(percolateApiProvider);

  /// Whether a Percolate account is open. The car may ask before the app has
  /// found out which account that is.
  Future<bool> open() async {
    for (var i = 0; i < 20; i++) {
      final session = _container.read(sessionControllerProvider);
      if (session is! SessionBootstrapping) return session is SessionPercolate;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return false;
  }

  List<MediaItem> root() {
    final words = percolateWords();
    return [
      for (final (id, name) in [
        (_continue, words.percolateContinue),
        (_next, words.percolateToBeRead),
        (_downloaded, words.percolateDownloaded),
        (_all, words.percolateLibrary),
      ])
        MediaItem(id: id, title: name, playable: false),
    ];
  }

  Future<List<MediaItem>> children(String parent) async {
    try {
      final books = switch (parent) {
        _continue => await _going(),
        _next => await _listed(),
        _downloaded => [
          for (final d
              in await _container.read(percolateDownloadsProvider).all())
            if (d.files.isNotEmpty) d.book,
        ],
        _all => await _library(),
        _ => const <PercolateBook>[],
      };
      return [
        for (final b in books)
          MediaItem(
            id: b.id,
            title: b.title,
            artist: b.authors.isEmpty ? null : b.authors,
            duration: b.duration == Duration.zero ? null : b.duration,
          ),
      ];
    } on PercolateException {
      // out of reach: the downloads are still there
      return const [];
    }
  }

  Future<List<PercolateBook>> _library() async => [
    for (final b in await _api.books())
      if (b.hasAudio) b,
  ];

  Future<List<PercolateBook>> _named(Iterable<String> ids) async {
    final books = {for (final b in await _library()) b.id: b};
    return [for (final id in ids) ?books[id]];
  }

  Future<List<PercolateBook>> _going() async => _named({
    for (final r in await _api.myReading())
      if (!r.finished && r.percent > 0) r.book,
  });

  Future<List<PercolateBook>> _listed() async =>
      _named((await _api.toBeRead())?.books ?? const []);

  Future<void> play(String id) async {
    final kept = await _container.read(percolateDownloadsProvider).find(id);
    final book =
        kept?.book ?? (await _library()).where((b) => b.id == id).firstOrNull;
    if (book == null) return;
    final files =
        kept?.files ??
        [
          for (final f in await _api.files(id))
            if (f.kind == 'audio') f,
        ];
    if (files.isEmpty) return;
    await _container.read(percolatePlayerProvider).play(book, files);
  }

  /// "Play <book>". Downloads are looked through first, so it works without
  /// a connection; no name means carrying on with the latest.
  Future<void> search(String query) async {
    String? match(List<PercolateBook> books) => pickVoiceMatch(query, [
      for (final b in books)
        VoiceCandidate(id: b.id, title: b.title, author: b.authors),
    ]);
    if (cleanVoiceQuery(query).isEmpty) {
      if ((await _going()).firstOrNull case final book?) await play(book.id);
      return;
    }
    final kept = [
      for (final d in await _container.read(percolateDownloadsProvider).all())
        d.book,
    ];
    final id = match(kept) ?? match(await _library());
    if (id != null) await play(id);
  }
}
