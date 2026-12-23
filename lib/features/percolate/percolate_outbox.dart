import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/connectivity_service.dart';
import '../../core/storage/app_database.dart';
import '../ebook/data/pending_ebook_progress_store.dart';
import 'percolate_api.dart';
import 'percolate_providers.dart';

/// Whether trying again later could work: the server was out of reach or busy,
/// rather than saying no.
bool percolateWorthRetrying(PercolateException e) =>
    e.status == null || e.status == 401 || e.status == 429 || e.status! >= 500;

/// A listening place the server hasn't had yet.
typedef UnsentPlace = ({
  String book,
  Duration position,
  Duration total,
  DateTime at,
});

/// Places and listening time that couldn't be sent, kept on the device with
/// the time they happened. Kept by person, so signing out and in again
/// doesn't lose them.
class PercolateOutbox {
  PercolateOutbox(this._db, this._api);

  final AppDatabase _db;
  final PercolateApi _api;

  Map<String, dynamic>? _rows;
  String? _owner;

  /// Writes follow each other, so none overwrites another.
  Future<void> _turn = Future.value();

  static String _key(String owner) => 'percolate_outbox:$owner';

  Future<Map<String, dynamic>> _read(String owner) async {
    if (_rows != null && _owner == owner) return _rows!;
    final row = await (_db.select(
      _db.keyValueEntries,
    )..where((t) => t.key.equals(_key(owner)))).getSingleOrNull();
    var rows = <String, dynamic>{};
    try {
      if (row != null) rows = jsonDecode(row.value) as Map<String, dynamic>;
    } catch (_) {
      // unreadable: start again
    }
    _owner = owner;
    return _rows = rows;
  }

  /// [change] says whether it changed anything.
  Future<void> _edit(bool Function(Map<String, dynamic>) change) {
    final owner = _api.session?.userId;
    if (owner == null) return Future.value();
    return _turn = _turn.then((_) async {
      try {
        final rows = await _read(owner);
        if (!change(rows)) return;
        await _db
            .into(_db.keyValueEntries)
            .insertOnConflictUpdate(
              KeyValueEntriesCompanion.insert(
                key: _key(owner),
                value: jsonEncode(rows),
              ),
            );
      } catch (_) {
        // the storage is closing
      }
    });
  }

  static Map<String, dynamic> _part(Map<String, dynamic> rows, String name) =>
      (rows[name] ??= <String, dynamic>{}) as Map<String, dynamic>;

  Future<void> keepPlace(UnsentPlace p) => _edit((rows) {
    _part(rows, 'places')[p.book] = {
      'position_ms': p.position.inMilliseconds,
      'total_ms': p.total.inMilliseconds,
      'at': p.at.toUtc().toIso8601String(),
    };
    return true;
  });

  /// The server has the place in [book] as it was at [at], or a newer one.
  Future<void> placeSent(String book, DateTime at) => _edit((rows) {
    final places = _part(rows, 'places');
    final kept = places[book];
    if (kept is! Map) return false;
    if (DateTime.parse(kept['at'] as String).isAfter(at)) return false;
    places.remove(book);
    return true;
  });

  Future<void> keepSitting(
    String id,
    String book,
    DateTime started,
    Duration listened,
  ) => _edit((rows) {
    _part(rows, 'sittings')[id] = {
      'book': book,
      'started': started.toUtc().toIso8601String(),
      'listened_ms': listened.inMilliseconds,
    };
    return true;
  });

  Future<void> sittingSent(String id, Duration listened) => _edit((rows) {
    final sittings = _part(rows, 'sittings');
    final kept = sittings[id];
    if (kept is! Map ||
        (kept['listened_ms'] as int) > listened.inMilliseconds) {
      return false;
    }
    sittings.remove(id);
    return true;
  });

  Future<List<UnsentPlace>> places() async {
    final owner = _api.session?.userId;
    if (owner == null) return const [];
    await _turn;
    final rows = await _read(owner);
    return [
      for (final MapEntry(:key, :value) in _part(rows, 'places').entries)
        (
          book: key,
          position: Duration(milliseconds: value['position_ms'] as int),
          total: Duration(milliseconds: value['total_ms'] as int),
          at: DateTime.parse(value['at'] as String),
        ),
    ];
  }

  Future<UnsentPlace?> place(String book) async {
    try {
      return (await places()).where((p) => p.book == book).firstOrNull;
    } catch (_) {
      return null;
    }
  }

  /// Sends everything kept. Each place goes with the time it was reached, so
  /// the server keeps a newer one from another device. Stops when the server
  /// is out of reach.
  Future<void> send() async {
    for (final p in await places()) {
      if (!await _sent(
        () => _api.saveProgress(p.book, p.position, p.total, at: p.at),
      )) {
        return;
      }
      await placeSent(p.book, p.at);
    }
    final owner = _api.session?.userId;
    if (owner == null) return;
    final sittings = {..._part(await _read(owner), 'sittings')};
    for (final MapEntry(key: id, :value) in sittings.entries) {
      final listened = Duration(milliseconds: value['listened_ms'] as int);
      if (!await _sent(
        () => _api.saveSitting(
          id,
          value['book'] as String,
          DateTime.parse(value['started'] as String),
          listened,
        ),
      )) {
        return;
      }
      await sittingSent(id, listened);
    }
  }

  Future<void> forget() => _edit((rows) {
    rows.clear();
    return true;
  });
}

/// Whether the server has answered, whatever it said: a refusal (the book was
/// deleted, say) isn't worth asking again.
Future<bool> _sent(Future<void> Function() send) async {
  try {
    await send();
    return true;
  } on PercolateException catch (e) {
    return !percolateWorthRetrying(e);
  }
}

final percolateOutboxProvider = Provider<PercolateOutbox>(
  (ref) => PercolateOutbox(
    ref.watch(appDatabaseProvider),
    ref.watch(percolateApiProvider),
  ),
);

/// Sends what was kept while out of reach: when the account opens, when a
/// connection comes back, and every few minutes, because a server that was
/// down doesn't change the connection. Watched while a library is open.
class PercolateSender {
  PercolateSender(this._ref) {
    _connection = _ref.read(connectivityProvider).onConnectivityChanged.listen((
      now,
    ) {
      if (now.every((r) => r == ConnectivityResult.none)) return;
      // changes come in bursts
      _settle?.cancel();
      _settle = Timer(const Duration(seconds: 2), send);
    }, onError: (_) {});
    _again = Timer.periodic(const Duration(minutes: 3), (_) => send());
  }

  final Ref _ref;
  late final StreamSubscription<List<ConnectivityResult>> _connection;
  late final Timer _again;
  Timer? _settle;
  Future<void>? _sending;

  Future<void> send() => _sending ??= _send().whenComplete(() {
    _sending = null;
  });

  Future<void> _send() async {
    final api = _ref.read(percolateApiProvider);
    if (api.server == null || api.session == null) return;
    try {
      await _ref.read(percolateOutboxProvider).send();
      await _sendPages(api);
    } catch (_) {
      // tried again later
    }
  }

  /// Ebook places, which the readers queue themselves.
  Future<void> _sendPages(PercolateApi api) async {
    final account = _ref.read(percolateAccountProvider);
    if (account == null) return;
    final store = PendingEbookProgressStore(
      _ref.read(appDatabaseProvider),
      profileId: account.profileId,
    );
    for (final p in await store.pending()) {
      if (!await _sent(
        () => api.saveEbookPlace(
          p.itemId,
          p.location,
          p.fraction * 100,
          at: p.at,
        ),
      )) {
        return;
      }
      await store.remove(p.itemId, sentAt: p.at);
    }
  }

  void dispose() {
    unawaited(_connection.cancel());
    _again.cancel();
    _settle?.cancel();
  }
}

final percolateSenderProvider = Provider<PercolateSender>((ref) {
  // another account gets a sender of its own
  ref.watch(percolateApiProvider);
  final sender = PercolateSender(ref);
  ref.onDispose(sender.dispose);
  return sender;
});
