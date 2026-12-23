import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/storage/app_database.dart';
import '../../core/storage/session_storage.dart';
import '../auth/data/server_profile_repository.dart';
import 'percolate_providers.dart';
import 'percolate_push.dart';

/// The one-time move from "a single Percolate sign-in" to an account in the
/// shared list. Its tokens, downloads and unsent reading places go with it,
/// and the old keys are deleted last, so a crash at any point is finished on
/// the next start.
class PercolateMigrator {
  PercolateMigrator({
    required this.db,
    required this.storage,
    required this.profiles,
    required this.secure,
    required this.documents,
    String Function()? newId,
  }) : _newId = newId ?? ServerProfileRepository.newId;

  final AppDatabase db;
  final SessionStorage storage;
  final ServerProfileRepository profiles;
  final FlutterSecureStorage secure;
  final Future<Directory> Function() documents;
  final String Function() _newId;

  /// The new account's id, or null when there was nothing to move.
  Future<String?> migrateIfNeeded() async {
    final serverRaw = await secure.read(key: percolateServerKey);
    final sessionRaw = await secure.read(key: percolateSessionKey);
    if (serverRaw == null) return null;

    String url;
    String serverName;
    var userId = '';
    try {
      final server = jsonDecode(serverRaw) as Map<String, dynamic>;
      url = server['url'] as String;
      serverName = server['name'] as String? ?? '';
      if (sessionRaw != null) {
        userId = (jsonDecode(sessionRaw) as Map)['user_id'] as String;
      }
    } catch (_) {
      // unreadable: it couldn't have signed in before either
      await _forgetOld();
      return null;
    }

    final audio = Directory('${(await documents()).path}/percolate_audio');
    // signed out, with nothing kept: only an address, not worth an account
    if (sessionRaw == null && !await _hasBooks(audio)) {
      await _forgetOld();
      return null;
    }

    final existing = await profiles.findPercolate(url, userId);
    final id = existing?.id ?? _newId();
    await storage.savePercolateServer(id, serverRaw);
    await storage.savePercolateSession(id, sessionRaw);
    await profiles.upsert(
      id: id,
      type: percolateType,
      serverUrl: url,
      username: existing?.username ?? '',
      userId: userId,
      displayName: serverName,
    );
    await _moveBooks(audio, id);
    final device = await secure.read(key: percolateDeviceKey(null));
    if (device != null && userId.isNotEmpty) {
      await secure.write(key: percolateDeviceKey(userId), value: device);
      await secure.delete(key: percolateDeviceKey(null));
    }
    await db.customUpdate(
      'UPDATE key_value_entries SET "key" = ? WHERE "key" = ?',
      variables: [
        Variable<String>(profileScopedKey(id, 'pending_ebook_progress')),
        Variable<String>(
          profileScopedKey('percolate', 'pending_ebook_progress'),
        ),
      ],
      updates: {db.keyValueEntries},
    );
    await _forgetOld();
    return id;
  }

  Future<void> _forgetOld() async {
    await secure.delete(key: percolateSessionKey);
    await secure.delete(key: percolateServerKey);
  }

  /// A book folder sat directly in the root; an account's folder holds them.
  Future<bool> _isBook(FileSystemEntity e) async =>
      e is Directory &&
      (await e.list().any((f) => f is File));

  Future<bool> _hasBooks(Directory root) async {
    if (!await root.exists()) return false;
    await for (final e in root.list()) {
      if (await _isBook(e)) return true;
    }
    return false;
  }

  Future<void> _moveBooks(Directory root, String id) async {
    if (!await root.exists()) return;
    final books = [
      await for (final e in root.list())
        if (await _isBook(e)) e as Directory,
    ];
    if (books.isEmpty) return;
    await Directory('${root.path}/$id').create();
    for (final book in books) {
      final name = book.uri.pathSegments.lastWhere((s) => s != '');
      await book.rename('${root.path}/$id/$name');
    }
  }
}
