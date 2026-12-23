import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/app_database.dart';
import '../../../models/library_browse.dart';
import '../../auth/data/server_profile_repository.dart' show profileScopedKey;
import '../../auth/state/session_controller.dart';
import '../../auth/state/session_state.dart';
import 'library_providers.dart';

/// The books someone means to read next on an Audiobookshelf server.
///
/// Audiobookshelf has no such list, so it is an ordinary playlist, which makes
/// it follow the account between devices. Playlists belong to one library, so
/// there is one list per library. The playlist's id is remembered on the
/// device; its name is only used to find it on a device that doesn't know it.
class ToBeRead {
  ToBeRead(this._ref);

  final Ref _ref;

  /// Not translated: another device has to find the same playlist.
  static const playlistName = 'To be read';

  /// One change at a time, so two quick taps can't make two lists.
  Future<void> _last = Future.value();

  /// Finished books already dealt with. A reader reports its end on every
  /// page turn there and asks with `once`.
  final _left = <String>{};

  /// Whether the open account is on an Audiobookshelf server.
  bool get available =>
      _ref.read(sessionControllerProvider) is SessionAuthenticated;

  Future<T> _inTurn<T>(Future<T> Function() work) {
    final result = _last.then((_) => work());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  String get _key => profileScopedKey(
    _ref.read(activeProfileIdProvider) ?? '',
    'to_be_read',
  );

  Future<({Map<String, String> lists, Set<String> leaving})> _load() async {
    final db = _ref.read(appDatabaseProvider);
    final row = await (db.select(
      db.keyValueEntries,
    )..where((t) => t.key.equals(_key))).getSingleOrNull();
    try {
      final j = jsonDecode(row?.value ?? '{}') as Map<String, dynamic>;
      return (
        lists: (j['lists'] as Map? ?? {}).cast<String, String>(),
        leaving: {...(j['leaving'] as List? ?? []).cast<String>()},
      );
    } catch (_) {
      return (lists: <String, String>{}, leaving: <String>{});
    }
  }

  Future<void> _save(
    ({Map<String, String> lists, Set<String> leaving}) known,
  ) async {
    final db = _ref.read(appDatabaseProvider);
    await db
        .into(db.keyValueEntries)
        .insertOnConflictUpdate(
          KeyValueEntriesCompanion.insert(
            key: _key,
            value: jsonEncode({
              'lists': known.lists,
              'leaving': known.leaving.toList(),
            }),
          ),
        );
  }

  /// The list among [playlists], or null when there is none (yet).
  Future<Playlist?> pick(String libraryId, List<Playlist> playlists) async {
    final known = await _load();
    final id = known.lists[libraryId];
    for (final p in playlists) {
      if (p.id == id) return p;
    }
    for (final p in playlists) {
      if (p.name.trim().toLowerCase() == playlistName.toLowerCase()) {
        known.lists[libraryId] = p.id;
        await _save(known);
        return p;
      }
    }
    return null;
  }

  Future<Playlist?> _fresh(String libraryId) async => pick(
    libraryId,
    await _ref.read(libraryRepositoryProvider).fetchPlaylists(libraryId),
  );

  void _changed(String libraryId) {
    _ref.invalidate(playlistsProvider(libraryId));
    _ref.invalidate(playlistDetailProvider);
  }

  /// Puts books on the list, at the end or at [at]. Ones already there move
  /// only when [at] says where to. Returns how many are new.
  Future<int> add(String libraryId, List<String> itemIds, {int? at}) =>
      _inTurn(() async {
        final repo = _ref.read(libraryRepositoryProvider);
        _left.removeAll(itemIds);
        final known = await _load();
        if (itemIds.any(known.leaving.contains)) {
          known.leaving.removeAll(itemIds);
          await _save(known);
        }
        var list = await _fresh(libraryId);
        final fresh = [
          for (final id in itemIds)
            if (list == null || !list.contains(id)) id,
        ];
        try {
          if (list == null) {
            // Never made, or deleted by the server with its last book.
            list = await repo.createPlaylist(
              libraryId: libraryId,
              name: playlistName,
              items: [
                for (final id in fresh) (libraryItemId: id, episodeId: null),
              ],
            );
            final known = await _load();
            known.lists[libraryId] = list.id;
            await _save(known);
          } else {
            for (final id in fresh) {
              await repo.addToPlaylist(list.id, id);
            }
            if (at != null) {
              final now = await repo.fetchPlaylist(list.id);
              final moving = [
                for (final i in now.items)
                  if (i.episodeId == null && itemIds.contains(i.libraryItemId))
                    i,
              ];
              final rest = [...now.items]..removeWhere(moving.contains);
              rest.insertAll(at.clamp(0, rest.length), moving);
              await repo.reorderPlaylist(list.id, rest);
            }
          }
        } finally {
          _changed(libraryId);
        }
        return fresh.length;
      });

  /// Takes a book off. Returns where it stood, to put it back there, or null
  /// when it wasn't on the list.
  Future<int?> remove(String libraryId, String itemId) => _inTurn(() async {
    final list = await _fresh(libraryId);
    final at = list?.items.indexWhere(
      (i) => i.libraryItemId == itemId && i.episodeId == null,
    );
    if (list == null || at == null || at < 0) return null;
    try {
      await _ref
          .read(libraryRepositoryProvider)
          .removeFromPlaylist(list.id, itemId);
    } finally {
      _changed(libraryId);
    }
    return at;
  });

  Future<void> reorder(String libraryId, String id, List<PlaylistItem> items) =>
      _inTurn(() async {
        try {
          await _ref.read(libraryRepositoryProvider).reorderPlaylist(id, items);
        } finally {
          _changed(libraryId);
        }
      });

  /// A finished book leaves the list. Never fails: without a connection the
  /// book is noted, and leaves when the list is next read. Gives back where it
  /// stood (null when it wasn't on the list) and what is first now.
  Future<({String? libraryId, int? at, PlaylistItem? next})> finished(
    String itemId, {
    String? libraryId,
    bool once = false,
  }) async {
    const nothing = (libraryId: null, at: null, next: null);
    if (!available || (!_left.add(itemId) && once)) return nothing;
    try {
      final lib =
          libraryId ??
          (await _ref.read(libraryRepositoryProvider).fetchItemDetail(itemId))
              .libraryId;
      if (lib == null) return nothing;
      final at = await remove(lib, itemId);
      final list = await _fresh(lib);
      return (libraryId: lib, at: at, next: list?.items.firstOrNull);
    } catch (_) {
      _left.remove(itemId);
      try {
        final known = await _load();
        if (known.leaving.add(itemId)) await _save(known);
      } catch (_) {
        // closing down; the book can still be taken off by hand
      }
      return nothing;
    }
  }

  /// Takes off what was finished without a connection.
  Future<Playlist?> settle(String libraryId, Playlist? list) async {
    final known = await _load();
    if (list == null || known.leaving.isEmpty) return list;
    final due = [
      for (final i in list.items)
        if (i.episodeId == null && known.leaving.contains(i.libraryItemId)) i,
    ];
    if (due.isEmpty) return list;
    unawaited(
      _inTurn(() async {
        for (final i in due) {
          try {
            await _ref
                .read(libraryRepositoryProvider)
                .removeFromPlaylist(list.id, i.libraryItemId);
          } on DioException catch (e) {
            // no answer: try again next time
            if (e.response == null) return;
          }
          final now = await _load();
          now.leaving.remove(i.libraryItemId);
          await _save(now);
        }
      }).catchError((_) {}),
    );
    return Playlist(
      id: list.id,
      libraryId: list.libraryId,
      name: list.name,
      description: list.description,
      items: [...list.items]..removeWhere(due.contains),
    );
  }
}

final toBeReadProvider = Provider<ToBeRead>(ToBeRead.new);

/// The list of one library; null when there isn't one yet.
final toBeReadListProvider = FutureProvider.autoDispose
    .family<Playlist?, String>((ref, libraryId) async {
      final playlists = await ref.watch(playlistsProvider(libraryId).future);
      final service = ref.read(toBeReadProvider);
      return service.settle(
        libraryId,
        await service.pick(libraryId, playlists),
      );
    });

/// The first book on the list, offered when another one has just ended.
/// More than one screen listens; [taken] lets the first one show it.
class NextOffer {
  NextOffer(this.item);

  final PlaylistItem item;
  bool taken = false;
}

final nextOfferProvider = StateProvider<NextOffer?>((ref) => null);
