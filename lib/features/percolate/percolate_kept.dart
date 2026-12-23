import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/app_database.dart';
import 'percolate_providers.dart';

/// Small choices kept on this device for each account, such as how the
/// library is sorted.
class PercolateKept {
  PercolateKept(this._db, this._account);

  final AppDatabase _db;
  final String _account;

  String _key(String name) => 'percolate_$name:$_account';

  /// Empty when nothing was kept, or it can't be read.
  Future<Map<String, dynamic>> read(String name) async {
    try {
      final row = await (_db.select(
        _db.keyValueEntries,
      )..where((t) => t.key.equals(_key(name)))).getSingleOrNull();
      if (row != null) return jsonDecode(row.value) as Map<String, dynamic>;
    } catch (_) {
      // start afresh
    }
    return const {};
  }

  Future<void> write(String name, Map<String, Object?> value) async {
    try {
      await _db
          .into(_db.keyValueEntries)
          .insertOnConflictUpdate(
            KeyValueEntriesCompanion.insert(
              key: _key(name),
              value: jsonEncode(value),
            ),
          );
    } catch (_) {
      // chosen again next time
    }
  }
}

final percolateKeptProvider = Provider<PercolateKept>(
  (ref) => PercolateKept(
    ref.watch(appDatabaseProvider),
    ref.watch(percolateAccountProvider.select((a) => a?.profileId)) ?? 'none',
  ),
);
