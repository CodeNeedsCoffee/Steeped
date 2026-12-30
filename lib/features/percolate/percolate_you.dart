import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/l10n.dart';
import '../auth/accounts_list.dart';
import '../auth/data/server_profile_repository.dart';
import '../settings/appearance_screen.dart';
import '../settings/settings_screen.dart';
import 'percolate_profile.dart';
import 'percolate_alerts.dart';
import 'percolate_api.dart';
import 'percolate_book_edit.dart';
import 'percolate_book.dart';
import 'percolate_book_menu.dart';
import 'percolate_circles.dart';
import 'percolate_desk.dart';
import 'percolate_downloads.dart';
import 'percolate_guardian.dart';
import 'percolate_history.dart';
import 'percolate_invites.dart';
import 'percolate_list.dart';
import 'percolate_models.dart';
import 'percolate_privacy.dart';
import 'percolate_providers.dart';
import 'percolate_push.dart';
import 'percolate_readers.dart';
import 'percolate_releases.dart';
import 'percolate_security.dart';
import 'percolate_sharing.dart';
import 'percolate_shelves.dart';
import 'percolate_stats.dart';
import 'percolate_sync.dart';
import 'percolate_upload.dart';
import 'percolate_widgets.dart';

/// Everything that is mine: stats, downloads, sharing and settings.
class PercolateYouScreen extends ConsumerStatefulWidget {
  const PercolateYouScreen({
    required this.api,
    required this.name,
    required this.streak,
    required this.downloads,
    required this.reports,
    this.mayUpload = true,
    required this.onSignOut,
    required this.onDelete,
    super.key,
  });

  final PercolateApi api;
  final String name;

  /// Days in a row with listening.
  final int streak;

  /// How many books are downloaded.
  final int downloads;

  /// Whether there are reports to handle.
  final bool reports;
  final bool mayUpload;
  final VoidCallback onSignOut;
  final VoidCallback onDelete;

  @override
  ConsumerState<PercolateYouScreen> createState() => _PercolateYouScreenState();
}

class _PercolateYouScreenState extends ConsumerState<PercolateYouScreen> {
  /// Which of the two tabs is open.
  bool _settings = false;

  PercolateApi get api => widget.api;
  String get name => widget.name;

  /// What was typed into the settings search.
  String _wanted = '';

  /// My picture and names, as the card at the top shows them.
  late Future<PercolateProfileCard?> _card = _readCard();

  /// Without it the card has just my name.
  Future<PercolateProfileCard?> _readCard() async {
    try {
      return await api.profileCard(api.session!.userId);
    } catch (_) {
      return null;
    }
  }

  /// Who I am, large, leading to my profile.
  Widget _me(BuildContext context) => FutureBuilder(
    future: _card,
    builder: (context, snapshot) {
      final l10n = context.l10n;
      final card = snapshot.data;
      final shown = card?.name ?? (name.isEmpty ? l10n.percolateYou : name);
      return PercolateRows(
        children: [
          Semantics(
            button: true,
            child: InkWell(
              onTap: () async {
                await percolateOpen(
                  context,
                  PercolateProfileScreen(
                    api: api,
                    person: api.session!.userId,
                    name: shown,
                  ),
                );
                // it may have been changed there
                if (mounted) setState(() => _card = _readCard());
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  spacing: 16,
                  children: [
                    PercolateFace(
                      name: shown,
                      emoji: card?.emoji,
                      color: card?.color,
                      size: 68,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            shown,
                            style: Theme.of(context).textTheme.titleLarge!
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (card != null)
                            Text(
                              card.username,
                              style: percolateSoft(context),
                            ),
                          Text(
                            l10n.percolateViewProfile,
                            style: percolateSoft(
                              context,
                            ).copyWith(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: percolateSoft(context).color,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _settingsRows(
    BuildContext context,
    Widget Function(String, Widget, [String]) row,
  ) {
    final l10n = context.l10n;
    // each row with the other words it can be found by
    final all = <(String, List<String>, Widget)>[
      (
        l10n.appearance,
        [l10n.skin],
        row(l10n.appearance, const AppearanceScreen()),
      ),
      (
        l10n.percolateDeviceSettings,
        [
          l10n.playbackSpeed,
          l10n.sleepTimer,
          l10n.percolateDownloads,
          l10n.percolateRead,
        ],
        row(
          l10n.percolateDeviceSettings,
          const SettingsScreen(deviceOnly: true),
        ),
      ),
      (
        l10n.percolateSync,
        const [],
        row(l10n.percolateSync, const PercolateSyncScreen()),
      ),
      (
        l10n.percolateAlerts,
        const [],
        row(
          l10n.percolateAlerts,
          PercolateAlertsScreen(
            api: api,
            push: ref.read(percolatePushProvider),
          ),
        ),
      ),
      (
        l10n.percolateEreaders,
        [l10n.percolateKindle],
        row(l10n.percolateEreaders, PercolateReadersScreen(api: api)),
      ),
      (
        l10n.percolatePrivacy,
        [l10n.percolateHistory],
        row(l10n.percolatePrivacy, PercolatePrivacyScreen(api: api)),
      ),
      (
        l10n.percolateSecurity,
        [l10n.percolateTwoFactor],
        row(l10n.percolateSecurity, PercolateSecurityScreen(api: api)),
      ),
      if ((ref.watch(serverProfilesProvider).valueOrNull?.length ?? 0) > 1)
        (
          l10n.percolateAccounts,
          [l10n.percolateSwitchServer],
          PercolateRow(
            title: l10n.percolateAccounts,
            bold: false,
            onTap: () => percolateOpen(
              context,
              const PercolateAccountsScreen(canAdd: false),
            ),
            trailing: Text(api.server?.name ?? ''),
          ),
        ),
      (
        l10n.addServerOrAccount,
        [l10n.percolateAccounts],
        PercolateRow(
          title: l10n.addServerOrAccount,
          bold: false,
          onTap: () => context.push('/add-server'),
        ),
      ),
      (
        l10n.percolateSignOut,
        const [],
        PercolateRow(
          title: l10n.percolateSignOut,
          bold: false,
          onTap: () {
            Navigator.pop(context);
            widget.onSignOut();
          },
        ),
      ),
      (
        l10n.percolateDeleteAccount,
        const [],
        PercolateRow(
          title: l10n.percolateDeleteAccount,
          bold: false,
          danger: true,
          onTap: () {
            Navigator.pop(context);
            widget.onDelete();
          },
        ),
      ),
    ];
    final wanted = _wanted.trim().toLowerCase();
    final found = [
      for (final (title, words, tile) in all)
        if ([title, ...words].any((w) => w.toLowerCase().contains(wanted)))
          tile,
    ];
    return found.isEmpty
        ? PercolateNote(l10n.noResults)
        : PercolateRows(children: found);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget row(String title, Widget page, [String detail = '']) => PercolateRow(
      title: title,
      bold: false,
      trailing: detail.isEmpty ? null : Text(detail),
      onTap: () => percolateOpen(context, page),
    );
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PercolateBar(title: l10n.percolateYou),
      body: Builder(
        builder: (context) => percolateMeasure(
          ListView(
            padding:
                MediaQuery.paddingOf(context) +
                const EdgeInsets.only(top: 12, bottom: 24),
            children: [
              _me(context),
              PercolateSeg<bool>(
                values: [(false, l10n.percolateLibrary), (true, l10n.settings)],
                selected: _settings,
                onSelected: (v) => setState(() => _settings = v),
              ),
              if (!_settings)
                PercolateRows(
                  children: [
                    row(
                      l10n.percolateStats,
                      PercolateStatsScreen(api: api),
                      widget.streak == 0
                          ? ''
                          : l10n.percolateDayStreak(widget.streak),
                    ),
                    if (api.hasToBeRead ?? false)
                      row(
                        l10n.percolateToBeRead,
                        PercolateListScreen.toBeRead(api: api),
                      ),
                    row(
                      l10n.percolateHistory,
                      PercolateHistoryScreen(api: api),
                    ),
                    row(
                      l10n.percolateDownloads,
                      const PercolateDownloadsScreen(),
                      widget.downloads == 0
                          ? ''
                          : l10n.percolateBookCount(widget.downloads),
                    ),
                    row(
                      l10n.percolateShelves,
                      PercolateShelvesScreen(api: api),
                    ),
                    row(
                      l10n.percolateReleases,
                      PercolateReleasesScreen(api: api),
                    ),
                    row(
                      l10n.percolateSharing,
                      PercolateSharingScreen(api: api),
                    ),
                    row(
                      l10n.percolateInvites,
                      PercolateInvitesScreen(api: api),
                    ),
                    row(
                      l10n.percolateGuardian,
                      PercolateGuardianScreen(api: api),
                    ),
                    if (widget.reports)
                      row(
                        l10n.percolateReports,
                        PercolateReportsScreen(api: api),
                      ),
                    if (widget.mayUpload)
                      row(
                        l10n.percolateUpload,
                        PercolateUploadScreen(api: api),
                      ),
                    row(
                      l10n.percolateDeletedBooks,
                      PercolateDeletedScreen(api: api),
                    ),
                  ],
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: l10n.percolateSearchSettings,
                    ),
                    onChanged: (v) => setState(() => _wanted = v),
                  ),
                ),
                _settingsRows(context, row),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The saved servers and accounts, of either kind.
class PercolateAccountsScreen extends StatelessWidget {
  const PercolateAccountsScreen({this.canAdd = true, super.key});

  final bool canAdd;

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: PercolateBar(title: context.l10n.percolateAccounts),
    body: Builder(
      builder: (context) => percolateList(context, [
        PercolateRows(
          children: [
            Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AccountsList(canAdd: canAdd),
              ),
            ),
          ],
        ),
      ]),
    ),
  );
}

/// The books kept on this device.
class PercolateDownloadsScreen extends ConsumerWidget {
  const PercolateDownloadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final downloads = ref.read(percolateDownloadsProvider);
    int size(PercolateDownload d) =>
        d.everything.fold(0, (sum, f) => sum + f.size);
    return PercolatePage<List<PercolateDownload>>(
      title: l10n.percolateDownloads,
      load: downloads.all,
      builder: (context, kept, act) => [
        if (kept.isEmpty)
          PercolateNote(l10n.percolateNoDownloads)
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Text(
              l10n.percolateOnThisDevice(
                percolateSize(kept.fold(0, (sum, d) => sum + size(d))),
              ),
              style: percolateSoft(context).copyWith(fontSize: 15),
            ),
          ),
          PercolateRows(
            children: [
              for (final d in kept)
                PercolateRow(
                  leading: PercolateThumb(
                    child: PercolateCover(
                      api: ref.read(percolateApiProvider),
                      book: d.book,
                      label: false,
                    ),
                  ),
                  title: d.book.title,
                  onTap: () => percolateOpen(
                    context,
                    PercolateBookScreen(
                      api: ref.read(percolateApiProvider),
                      book: d.book,
                      books: ref.read(percolateDeskProvider).books.value,
                    ),
                  ),
                  subtitle: percolateSize(size(d)),
                  trailing: TextButton(
                    onPressed: () async {
                      if (await percolateRemoveDownload(context, ref, d.book)) {
                        await act(() async {});
                      }
                    },
                    child: Text(l10n.percolateTakeOut),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
