import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/storage/session_storage.dart';

import 'percolate_api.dart';
import 'percolate_offline.dart';
import 'percolate_downloads.dart';
import 'percolate_words.dart';

/// Where the single sign-in was kept before accounts: read only to move it.
const percolateServerKey = 'percolate_server';
const percolateSessionKey = 'percolate_session';

/// Replaced in tests.
final percolateDioProvider = Provider<Dio?>((ref) => null);

/// The app's documents folder, where downloads live. Replaced in tests.
final percolateDocumentsProvider = Provider<Future<Directory> Function()>(
  (ref) => getApplicationDocumentsDirectory,
);

/// The Percolate account the app has open.
class PercolateAccount {
  const PercolateAccount({
    required this.profileId,
    required this.url,
    this.name = '',
    this.server,
    this.session,
  });

  final String profileId;
  final String url;

  /// The person's name as last read.
  final String name;
  final PercolateServer? server;

  /// Null when it has to be signed in again.
  final PercolateSession? session;
}

/// Set by the session controller when it opens or leaves a Percolate account.
final percolateAccountProvider = StateProvider<PercolateAccount?>(
  (ref) => null,
);

/// Where audio fetched ahead is kept. Replaced in tests.
final percolateAheadRootProvider = Provider<Future<Directory> Function()>(
  (ref) => getTemporaryDirectory,
);

/// Where the signed-in account's answers and unsent changes are kept.
final percolateOfflineProvider = Provider<PercolateOffline?>((ref) {
  final account = ref.watch(percolateAccountProvider);
  if (account == null) return null;
  final documents = ref.watch(percolateDocumentsProvider);
  return PercolateOffline(() async {
    final root = await percolateDownloadRoot(documents, account.profileId);
    return File('${root.path}/offline.json');
  });
});

/// The open account's connection, so playback keeps saving after the screen
/// closes. Its session is kept in that account's secure storage as it changes,
/// so a late refresh can never land in another account.
final percolateApiProvider = Provider<PercolateApi>((ref) {
  final account = ref.watch(percolateAccountProvider);
  final storage = ref.watch(sessionStorageProvider);
  final offline = ref.watch(percolateOfflineProvider);
  return PercolateApi(
      dio: ref.watch(percolateDioProvider),
      onSession: account == null
          ? null
          : (s) => unawaited(
              storage.savePercolateSession(
                account.profileId,
                s == null ? null : jsonEncode(s.toJson()),
              ),
            ),
    )
    ..server = account?.server
    ..session = account?.session
    ..offlineStore = offline;
});

/// Each account keeps its downloads in a folder of its own.
Future<Directory> percolateDownloadRoot(
  Future<Directory> Function() documents,
  String profileId,
) async => Directory('${(await documents()).path}/percolate_audio/$profileId');

/// Where the downloads of a person who signed out wait for them to come back.
String percolateKeptFolder(String userId) => 'kept_$userId';

/// Gives [profileId] the downloads kept when this person last signed out.
Future<void> percolateReclaimDownloads(
  Future<Directory> Function() documents,
  String userId,
  String profileId,
) async {
  try {
    final kept = await percolateDownloadRoot(
      documents,
      percolateKeptFolder(userId),
    );
    if (!await kept.exists()) return;
    final own = await percolateDownloadRoot(documents, profileId);
    if (await own.exists()) return;
    await kept.rename(own.path);
  } catch (_) {
    // they can be downloaded again
  }
}

final percolateDownloadsProvider = Provider<PercolateDownloads>((ref) {
  final id = ref.watch(percolateAccountProvider)?.profileId ?? 'none';
  final documents = ref.watch(percolateDocumentsProvider);
  return PercolateDownloads(
    ref.watch(percolateApiProvider),
    root: () => percolateDownloadRoot(documents, id),
    fetch: ref.watch(percolateFetchProvider),
  );
});

/// How files are brought to the phone: by the system's own downloader, which
/// carries on while the app is in the background. Null elsewhere, and in tests.
final percolateFetchProvider = Provider<PercolateFetch?>(
  (ref) =>
      (Platform.isAndroid || Platform.isIOS) &&
          ref.watch(percolateDioProvider) == null
      ? _fetchInBackground
      : null,
);

Future<void> _fetchInBackground(
  String url,
  String path, {
  void Function(double)? onProgress,
  CancelToken? cancel,
}) async {
  final (base, directory, filename) = await Task.split(filePath: path);
  final downloader = FileDownloader();
  final parts = path.split('/');
  final id = 'percolate_${parts[parts.length - 2]}_${parts.last}';
  // one left from before the app was closed would write to the same file
  await downloader.cancelTaskWithId(id);
  final task = DownloadTask(
    taskId: id,
    url: url,
    baseDirectory: base,
    directory: directory,
    filename: filename,
    updates: Updates.statusAndProgress,
    allowPause: true,
    retries: 5,
  );
  cancel?.whenCancel.then((_) => downloader.cancelTaskWithId(id));
  final end = await downloader.download(
    task,
    onProgress: (p) {
      // below zero it is a state, not a part
      if (p >= 0) onProgress?.call(p);
    },
  );
  if (end.status != TaskStatus.complete) {
    throw PercolateException(
      percolateWords().percolateNotDownloaded,
      end.responseStatusCode,
    );
  }
}
