import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/app_database.dart';
import '../../../core/storage/session_storage.dart';
import '../../../l10n/l10n.dart';
import '../../downloads/state/download_controller.dart';
import '../../library/state/library_providers.dart';
import '../../percolate/percolate_api.dart';
import '../../percolate/percolate_downloads.dart';
import '../../percolate/percolate_jam.dart';
import '../../percolate/percolate_player.dart';
import '../../percolate/percolate_providers.dart';
import '../../percolate/percolate_push.dart';
import '../../player/state/pending_sync_controller.dart';
import '../../player/state/playback_controller.dart';
import '../../settings/data/app_settings.dart';
import '../../settings/state/settings_providers.dart';
import '../data/server_profile_repository.dart';
import 'session_controller.dart';
import 'session_state.dart';

/// QOL_PLAN E2.3: switching between saved servers/accounts.
///
/// [SessionController] owns *who is signed in*. This owns the
/// housekeeping around a switch that touches other features: stopping
/// playback (its final progress sync still goes to the account that was
/// playing) and resetting per-account UI state.
class ProfileSwitcher {
  ProfileSwitcher(this._ref);

  final Ref _ref;

  /// Stops playback and clears state that only makes sense for the account
  /// being left. Safe to call when nothing is playing.
  Future<void> prepareForChange() async {
    // while the connection is still that account's, so the place is saved there
    if (_ref.read(percolateAccountProvider) != null) {
      await _ref.read(percolateJamProvider).leave();
      await _ref.read(percolatePlayerProvider).stop();
    } else if (_ref.read(sessionControllerProvider) is SessionAuthenticated) {
      await _ref.read(playbackControllerProvider.notifier).closePlayer();
    }
    _ref.read(playQueueProvider.notifier).state = null;
    _ref.read(selectedLibraryIdProvider.notifier).state = null;
  }

  Future<void> switchTo(String profileId) async {
    await prepareForChange();
    await _ref.read(sessionControllerProvider.notifier).switchTo(profileId);
  }

  /// Removes a saved account. [deleteDownloads] also deletes the files that
  /// came from it; otherwise they stay on the device, still playable.
  Future<void> removeProfile(
    String profileId, {
    required bool deleteDownloads,
  }) async {
    final profile = await _ref
        .read(serverProfileRepositoryProvider)
        .find(profileId);
    if (profile?.type == percolateType) {
      await removePercolate(profileId, keepDownloads: !deleteDownloads);
      return;
    }
    final active = _ref.read(activeProfileIdProvider);
    if (profileId == active) await prepareForChange();
    if (deleteDownloads) {
      await _ref
          .read(downloadRepositoryProvider)
          .deleteDownloadsForProfile(profileId);
    }
    await _ref.read(sessionControllerProvider.notifier).removeProfile(profileId);
  }

  /// Signs a Percolate account out and forgets it. Its downloads go too, or
  /// are put aside for when the same person signs in again: only that
  /// account's screens can show them. Other accounts are untouched.
  Future<void> removePercolate(
    String profileId, {
    bool keepDownloads = false,
  }) async {
    final open = _ref.read(percolateAccountProvider)?.profileId == profileId;
    if (open) await prepareForChange();
    final api = open ? _ref.read(percolateApiProvider) : await _api(profileId);
    final profiles = _ref.read(serverProfileRepositoryProvider);
    final others = (await profiles.all()).any(
      (p) => p.type == percolateType && p.id != profileId,
    );
    final documents = _ref.read(percolateDocumentsProvider);
    final userId = (await profiles.find(profileId))?.userId ?? '';
    try {
      final own = await percolateDownloadRoot(documents, profileId);
      if (keepDownloads && userId.isNotEmpty) {
        if (await own.exists()) {
          final kept = await percolateDownloadRoot(
            documents,
            percolateKeptFolder(userId),
          );
          if (await kept.exists()) await kept.delete(recursive: true);
          await own.rename(kept.path);
        }
      } else {
        await PercolateDownloads(api, root: () async => own).removeAll();
      }
    } catch (_) {
      // a leftover file does no harm
    }
    try {
      if (api.session != null) {
        await percolateForgetPush(
          api,
          _ref.read(percolatePushProvider),
          keepPhone: others,
        );
      }
    } catch (_) {
      // the account still goes; the server drops a dead address by itself
    }
    api.signOut();
    await _ref.read(sessionControllerProvider.notifier).removeProfile(profileId);
  }

  /// A connection for an account that isn't open, to sign it out.
  Future<PercolateApi> _api(String profileId) async {
    final storage = _ref.read(sessionStorageProvider);
    final api = PercolateApi(dio: _ref.read(percolateDioProvider));
    try {
      final server = await storage.readPercolateServer(profileId);
      final session = await storage.readPercolateSession(profileId);
      if (server != null) {
        api.server = PercolateServer.fromJson(
          jsonDecode(server) as Map<String, dynamic>,
        );
      }
      if (server != null && session != null) {
        api.session = PercolateSession.fromJson(
          jsonDecode(session) as Map<String, dynamic>,
        );
      }
    } catch (_) {
      // unreadable: nothing to tell the server
    }
    return api;
  }
}

final profileSwitcherProvider = Provider<ProfileSwitcher>(
  (ref) => ProfileSwitcher(ref),
);

/// Whether something is loaded in the player right now.
bool _isPlaying(WidgetRef ref) =>
    (ref.read(currentPlaybackItemProvider) != null ||
        ref.read(percolateAccountProvider) != null &&
            ref.read(percolatePlayerProvider).book.value != null) &&
    (ref.read(isPlayingProvider).valueOrNull ?? false);

/// Switches account, first confirming when audio is playing (unless the
/// user turned that prompt off). Returns true if the switch happened.
Future<bool> confirmAndSwitchProfile(
  BuildContext context,
  WidgetRef ref,
  ServerProfile target,
) async {
  final settings =
      ref.read(appSettingsProvider).valueOrNull ?? const AppSettings();
  if (settings.confirmSwitchWhilePlaying && _isPlaying(ref)) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.switchAccountTitle),
        content: Text(ctx.l10n.switchAccountWhilePlaying(_hostOf(target.serverUrl))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.switchAction),
          ),
        ],
      ),
    );
    if (ok != true) return false;
  }
  await ref.read(profileSwitcherProvider).switchTo(target.id);
  return true;
}

/// Asks what to do with the account's downloads, then removes it. Returns
/// true if the account was removed.
Future<bool> confirmAndRemoveProfile(
  BuildContext context,
  WidgetRef ref,
  ServerProfile profile, {
  bool signingOut = false,
}) async {
  // only the open account's own waiting progress is known here
  final unsent =
      profile.type != percolateType &&
          profile.id == ref.read(activeProfileIdProvider)
      ? (await ref.read(pendingSyncRepositoryProvider).pending()).length
      : 0;
  if (!context.mounted) return false;
  // true = delete downloads too, false = keep them, null = cancelled.
  final choice = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        signingOut
            ? ctx.l10n.percolateSignOutTitle(_hostOf(profile.serverUrl))
            : ctx.l10n.removeAccountTitle(accountName(profile)),
      ),
      content: Text(
        [
          profile.type == percolateType
              ? ctx.l10n.removePercolateMessage(_hostOf(profile.serverUrl))
              : ctx.l10n.removeAccountMessage(_hostOf(profile.serverUrl)),
          if (unsent > 0) ctx.l10n.signOutUnsent(unsent),
        ].join('\n\n'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(ctx.l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            signingOut
                ? ctx.l10n.percolateSignOutDelete
                : ctx.l10n.removeAndDeleteDownloads,
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(
            signingOut
                ? ctx.l10n.percolateSignOutKeep
                : ctx.l10n.removeKeepDownloads,
          ),
        ),
      ],
    ),
  );
  if (choice == null) return false;
  await ref
      .read(profileSwitcherProvider)
      .removeProfile(profile.id, deleteDownloads: choice);
  return true;
}

/// Signs the open account out, with the same question the accounts list asks.
Future<void> confirmAndSignOut(BuildContext context, WidgetRef ref) async {
  final id = ref.read(activeProfileIdProvider);
  final profile = id == null
      ? null
      : await ref.read(serverProfileRepositoryProvider).find(id);
  if (!context.mounted) return;
  if (profile != null) {
    await confirmAndRemoveProfile(context, ref, profile, signingOut: true);
  } else {
    // nothing saved to ask about, and there must always be a way out
    await ref.read(sessionControllerProvider.notifier).logout();
  }
}

/// What an account is called in lists. A Percolate name may not be read yet.
String accountName(ServerProfile p) =>
    p.username.isNotEmpty ? p.username : _hostOf(p.serverUrl);

/// The kind of server, as it is shown beside each account.
String accountType(ServerProfile p) =>
    p.type == percolateType ? 'Percolate' : 'Audiobookshelf';

/// "audiobooks.example.com" from "https://audiobooks.example.com:8443/abs".
String hostOfServerUrl(String serverUrl) => _hostOf(serverUrl);

String _hostOf(String serverUrl) {
  final uri = Uri.tryParse(serverUrl);
  if (uri == null || uri.host.isEmpty) return serverUrl;
  return uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
}
