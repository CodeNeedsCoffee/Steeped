// StreamAudioSource is marked experimental, and is what lets the app feed the
// player itself.
// ignore_for_file: experimental_member_use

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';

import 'percolate_api.dart';
import 'percolate_models.dart';

/// A streamed book's sound, saved ahead of where it is playing. The player
/// reads from what is saved, so losing the server, or a link running out, goes
/// unheard until that is used up; after that it waits and carries on.
class PercolateAhead {
  PercolateAhead({
    required this.book,
    required this.files,
    required this.root,
    required this.link,
    required this.fetch,
    this.window = 64 * 1024 * 1024,
    this.piece = 512 * 1024,
    this.pause = const Duration(seconds: 2),
    this.lanes = 4,
  });

  final String book;
  final List<PercolateFile> files;
  final Future<Directory> Function() root;

  /// A new streaming address for a file.
  final Future<String> Function(String fileId) link;

  /// The bytes from [start] up to [end] of an address.
  final Future<Uint8List> Function(String url, int start, int end) fetch;

  /// How far ahead is fetched, in bytes. Nothing lent is fetched ahead.
  final int window;
  final int piece;

  /// Pieces asked for at once while the player is waiting on a long read, such
  /// as a large book's index: one at a time, each waits out its own round trip.
  final int lanes;

  /// The first wait after a failure; it doubles up to fifteen times as long.
  final Duration pause;

  /// Whether the server last said as many people are listening as it allows.
  bool full = false;

  bool _closed = false;
  Future<Directory>? _dir;
  final _links = <String, Future<String>>{};
  final _getting = <(int, int), Future<Uint8List>>{};

  /// What is saved, the longest unused first.
  final _saved = <(int, int)>{};

  /// The piece the player read last.
  (int, int) _at = (0, 0);
  bool _filling = false;

  /// Whether every file's size is known, without which it can't be done.
  static bool can(List<PercolateFile> files) =>
      files.isNotEmpty && files.every((f) => f.size > 0);

  AudioSource source(int file) => _AheadSource(this, file);

  /// Asks for new addresses from here on.
  void forgetLinks() => _links.clear();

  /// Stops fetching and removes what was saved.
  Future<void> close() async {
    _closed = true;
    try {
      final dir = await _dir;
      if (dir != null && await dir.exists()) await dir.delete(recursive: true);
    } on FileSystemException {
      // the system clears it in time
    }
  }

  /// Bytes [start] up to [end] of a file, waiting for any not yet here.
  Stream<List<int>> read(int file, int start, int end) async* {
    var at = start;
    while (at < end && !_closed) {
      final n = at ~/ piece;
      _alongside(file, n, end);
      final data = await _piece(file, n);
      _at = (file, n);
      unawaited(_fill());
      final from = at - n * piece, to = min(data.length, end - n * piece);
      if (to <= from) return;
      yield Uint8List.sublistView(data, from, to);
      at = n * piece + to;
    }
  }

  /// Starts on the pieces after [n] that the player will want before [end].
  void _alongside(int file, int n, int end) {
    if (window <= piece) return;
    for (var k = n + 1; k < n + lanes; k++) {
      if (k * piece >= end || (k - n) * piece >= window) return;
      unawaited(_early(file, k));
    }
  }

  Future<void> _early(int file, int n) async {
    try {
      if (!await (await _path(file, n)).exists()) await _piece(file, n);
    } catch (_) {
      // the player's own reading says what is wrong
    }
  }

  /// Fetches forward from where the player is, one piece at a time.
  Future<void> _fill() async {
    if (_filling) return;
    _filling = true;
    try {
      while (!_closed) {
        final next = await _missing();
        if (next == null) return;
        await _piece(next.$1, next.$2);
      }
    } catch (_) {
      // the player's own reading says what is wrong
    } finally {
      _filling = false;
    }
  }

  Future<(int, int)?> _missing() async {
    var (file, n) = _at;
    for (var ahead = 0; ahead < window; ahead += piece) {
      n++;
      if (n * piece >= files[file].size) {
        file++;
        n = 0;
        if (file >= files.length) return null;
      }
      if (!await (await _path(file, n)).exists()) return (file, n);
    }
    return null;
  }

  Future<File> _path(int file, int n) async {
    final dir = await (_dir ??= _open());
    return File('${dir.path}/${files[file].id}/$n');
  }

  /// This book's folder; other books' are removed.
  Future<Directory> _open() async {
    final base = Directory('${(await root()).path}/percolate_ahead');
    final dir = Directory('${base.path}/$book');
    await dir.create(recursive: true);
    await for (final other in base.list()) {
      if (other.path != dir.path) await other.delete(recursive: true);
    }
    return dir;
  }

  Future<Uint8List> _piece(int file, int n) =>
      _getting[(file, n)] ??= _get(file, n).whenComplete(() {
        _getting.remove((file, n));
      });

  Future<Uint8List> _get(int file, int n) async {
    final path = await _path(file, n);
    final start = n * piece, end = min(start + piece, files[file].size);
    if (await path.exists()) {
      final data = await path.readAsBytes();
      if (data.length == end - start) {
        _keep((file, n));
        return data;
      }
    }
    final id = files[file].id;
    var wait = pause;
    while (true) {
      if (_closed) throw PercolateException('closed');
      try {
        // pieces fetched together share one address
        final asked = _links[id] ??= _newLink(id);
        final String url;
        try {
          url = await asked;
        } on PercolateException {
          if (_links[id] == asked) unawaited(_links.remove(id));
          rethrow;
        }
        final data = await fetch(url, start, end);
        full = false;
        await _save(path, data);
        _keep((file, n));
        return data;
      } on PercolateException catch (e) {
        if (e is _Refused) rethrow;
        full = e.status == 503;
        // run out, or forgotten
        if (e.status == 403 || e.status == 404 || e.status == 401) {
          _links.remove(id);
        }
      }
      await Future<void>.delayed(wait);
      if (wait < pause * 15) wait *= 2;
    }
  }

  Future<String> _newLink(String id) async {
    try {
      return await link(id);
    } on PercolateException catch (e) {
      // no longer allowed: a loan ended, or the book is gone
      if (e.status == 403 || e.status == 404) {
        await close();
        throw _Refused(e.message, e.status);
      }
      rethrow;
    }
  }

  Future<void> _save(File path, Uint8List data) async {
    try {
      if (_closed) return;
      await path.parent.create(recursive: true);
      final part = File('${path.path}.part');
      await part.writeAsBytes(data);
      await part.rename(path.path);
    } on FileSystemException {
      // no room: it still plays
    }
  }

  void _keep((int, int) at) {
    _saved
      ..remove(at)
      ..add(at);
    // a window ahead, and as much again behind for going back
    while (_saved.length * piece > window * 2 + piece * 4) {
      final old = _saved.first;
      _saved.remove(old);
      unawaited(
        _path(
          old.$1,
          old.$2,
        ).then((f) => f.delete()).then<void>((_) {}, onError: (Object _) {}),
      );
    }
  }
}

class _Refused extends PercolateException {
  _Refused(super.message, super.status);
}

class _AheadSource extends StreamAudioSource {
  _AheadSource(this.ahead, this.file);

  final PercolateAhead ahead;
  final int file;

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final f = ahead.files[file];
    start ??= 0;
    end ??= f.size;
    return StreamAudioResponse(
      sourceLength: f.size,
      contentLength: end - start,
      offset: start,
      contentType: f.mime.isEmpty ? 'audio/mpeg' : f.mime,
      stream: ahead.read(file, start, end),
    );
  }
}
