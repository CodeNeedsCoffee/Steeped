import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'percolate_api.dart';
import 'percolate_downloads.dart';

const percolateServerKey = 'percolate_server';
const percolateSessionKey = 'percolate_session';

/// Replaced in tests.
final percolateDioProvider = Provider<Dio?>((ref) => null);

/// One connection for the whole app, so playback keeps saving after the screen
/// closes. The session is kept in secure storage as it changes.
final percolateApiProvider = Provider<PercolateApi>((ref) {
  const storage = FlutterSecureStorage();
  return PercolateApi(
    dio: ref.watch(percolateDioProvider),
    onSession: (s) => unawaited(
      s == null
          ? storage.delete(key: percolateSessionKey)
          : storage.write(
              key: percolateSessionKey,
              value: jsonEncode(s.toJson()),
            ),
    ),
  );
});

final percolateDownloadsProvider = Provider<PercolateDownloads>(
  (ref) => PercolateDownloads(ref.watch(percolateApiProvider)),
);
