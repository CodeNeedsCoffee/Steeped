import '../../core/native_features.dart';
import '../linking/precise_service.dart';
import 'dart:io' show Platform;

import '../streaks/reminder_service.dart';
import '../streaks/streak_providers.dart';
import '../linking/sync_strategy.dart' show SyncMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';

import '../../core/theme/skin_registry.dart';
import '../auth/state/session_controller.dart';
import '../auth/state/session_state.dart';
import '../ebook/ereader_settings_panel.dart';
import '../player/state/pending_sync_controller.dart';
import '../player/time_display_mode_selector.dart';
import 'data/app_settings.dart';
import 'state/settings_providers.dart';
import '../../l10n/l10n.dart';
import '../../l10n/enum_labels.dart';

/// PLAN.md Phase 9.3: settings taxonomy matching the reference app —
/// Playback, Data, User Interface, Ereader, Sleep Timer, Advanced. Every
/// toggle here is wired to real behavior (see PLAN.md Phase 9 for exactly
/// where each one is consumed) — no dead switches.
///
/// **Appearance** (PLAN.md Phase 2.6) fills the slot this screen's Phase
/// 9.3 note originally left reserved — a real skin switcher now exists,
/// see `AppearanceScreen`.
///
/// Not included: **Android Auto** (Milestone 4, nothing to configure yet).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({this.deviceOnly = false, super.key});

  /// Leaves out what is about an Audiobookshelf server, for when a Percolate
  /// one is open.
  final bool deviceOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final settingsAsync = ref.watch(appSettingsProvider);
    final settings = settingsAsync.valueOrNull ?? const AppSettings();
    final controller = ref.read(appSettingsProvider.notifier);
    final isAdmin =
        session is SessionAuthenticated &&
        (session.user.type == 'root' || session.user.type == 'admin');

    return Scaffold(
      appBar: AppBar(
        title: Text(
          deviceOnly
              ? context.l10n.percolateDeviceSettings
              : context.l10n.settings,
        ),
      ),
      body: ListView(
        children: [
          if (!deviceOnly) ...[
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(context.l10n.account),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/account'),
          ),
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: Text(context.l10n.appearance),
            subtitle: Text(
              skinByName(settings.skinId).id.localized(context.l10n),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/appearance'),
          ),
          ListTile(
            leading: const Icon(Icons.bar_chart_outlined),
            title: Text(context.l10n.stats),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/stats'),
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: Text(context.l10n.history),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/history'),
          ),
          if (isAdmin)
            ListTile(
              leading: const Icon(Icons.rss_feed),
              title: Text(context.l10n.rssFeeds),
              subtitle: Text(context.l10n.adminNotYetImplemented),
              enabled: false,
            ),
          ],

          _SectionHeader(context.l10n.sectionPlayback),
          ListTile(
            title: Text(context.l10n.jumpBack),
            subtitle: Slider(
              value: settings.jumpBackSeconds.toDouble(),
              min: 5,
              max: 120,
              divisions: 23,
              label: '${settings.jumpBackSeconds}s',
              onChanged: (v) => controller.save(
                settings.copyWith(jumpBackSeconds: v.round()),
              ),
            ),
          ),
          ListTile(
            title: Text(context.l10n.jumpForward),
            subtitle: Slider(
              value: settings.jumpForwardSeconds.toDouble(),
              min: 5,
              max: 120,
              divisions: 23,
              label: '${settings.jumpForwardSeconds}s',
              onChanged: (v) => controller.save(
                settings.copyWith(jumpForwardSeconds: v.round()),
              ),
            ),
          ),
          SwitchListTile(
            title: Text(context.l10n.allowSeekingOnLockScreen),
            subtitle: Text(context.l10n.showADraggableProgressBar),
            value: settings.allowSeekOnMediaControls,
            onChanged: (v) =>
                controller.save(settings.copyWith(allowSeekOnMediaControls: v)),
          ),
          ListTile(
            title: Text(context.l10n.autoRewindOnResume),
            subtitle: Text(context.l10n.stepBackALittleWhen),
            trailing: DropdownButton<int>(
              value:
                  const [
                    0,
                    3,
                    5,
                    10,
                    15,
                    30,
                  ].contains(settings.autoRewindSeconds)
                  ? settings.autoRewindSeconds
                  : 0,
              underline: const SizedBox.shrink(),
              onChanged: (v) {
                if (v != null) {
                  controller.save(settings.copyWith(autoRewindSeconds: v));
                }
              },
              items: [
                for (final v in const [0, 3, 5, 10, 15, 30])
                  DropdownMenuItem(
                    value: v,
                    child: Text(
                      v == 0
                          ? context.l10n.autoRewindOff
                          : context.l10n.secondsShort(v),
                    ),
                  ),
              ],
            ),
          ),
          if (settings.autoRewindSeconds > 0)
            SwitchListTile(
              title: Text(context.l10n.rewindFurtherAfterLongPauses),
              subtitle: Text(context.l10n.autoRewindScaleHint),
              value: settings.autoRewindScale,
              onChanged: (v) =>
                  controller.save(settings.copyWith(autoRewindScale: v)),
            ),
          if (deviceOnly)
            SwitchListTile(
              title: Text(context.l10n.percolateStopAtCheckpoints),
              subtitle: Text(context.l10n.percolateStopAtCheckpointsHint),
              value: settings.stopAtCheckpoints,
              onChanged: (v) =>
                  controller.save(settings.copyWith(stopAtCheckpoints: v)),
            ),
          if (!deviceOnly) ...[
          SwitchListTile(
            title: Text(context.l10n.scaleElapsedTimeBySpeed),
            subtitle: Text(context.l10n.showNowPlayingSTime),
            value: settings.scaleElapsedTimeBySpeed,
            onChanged: (v) =>
                controller.save(settings.copyWith(scaleElapsedTimeBySpeed: v)),
          ),
          SwitchListTile(
            title: Text(context.l10n.showTracksTab),
            subtitle: Text(context.l10n.onNowPlayingAddA),
            value: settings.showTracksTab,
            onChanged: (v) =>
                controller.save(settings.copyWith(showTracksTab: v)),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 8,
              children: [
                Text(
                  context.l10n.timeDisplayTooltip,
                  style: TextStyle(fontSize: 16),
                ),
                TimeDisplayModeSelector(),
              ],
            ),
          ),
          ],

          _SectionHeader(context.l10n.sectionSleepTimer),
          ListTile(
            title: Text(context.l10n.defaultDuration),
            subtitle: Slider(
              value: settings.sleepTimerDefaultMinutes.toDouble(),
              min: 5,
              max: 90,
              divisions: 17,
              label: '${settings.sleepTimerDefaultMinutes}m',
              onChanged: (v) => controller.save(
                settings.copyWith(sleepTimerDefaultMinutes: v.round()),
              ),
            ),
          ),
          ListTile(
            title: Text(context.l10n.extendBy),
            subtitle: Slider(
              value: settings.sleepExtendMinutes.toDouble(),
              min: 1,
              max: 30,
              divisions: 29,
              label: '${settings.sleepExtendMinutes}m',
              onChanged: (v) => controller.save(
                settings.copyWith(sleepExtendMinutes: v.round()),
              ),
            ),
          ),
          SwitchListTile(
            title: Text(context.l10n.fadeOutBeforePausing),
            value: settings.sleepFadeOut,
            onChanged: (v) =>
                controller.save(settings.copyWith(sleepFadeOut: v)),
          ),
          if (settings.sleepFadeOut)
            ListTile(
              title: Text(context.l10n.fadeLength),
              subtitle: Slider(
                value: settings.sleepFadeSeconds.toDouble(),
                min: 3,
                max: 30,
                divisions: 27,
                label: '${settings.sleepFadeSeconds}s',
                onChanged: (v) => controller.save(
                  settings.copyWith(sleepFadeSeconds: v.round()),
                ),
              ),
            ),
          SwitchListTile(
            title: Text(context.l10n.sleepChimeBeforePausing),
            value: settings.sleepChime,
            onChanged: (v) => controller.save(settings.copyWith(sleepChime: v)),
          ),
          SwitchListTile(
            title: Text(context.l10n.startAutomaticallyAtNight),
            subtitle: Text(context.l10n.beginTheDefaultTimerWhen),
            value: settings.sleepAutoWindow,
            onChanged: (v) =>
                controller.save(settings.copyWith(sleepAutoWindow: v)),
          ),
          if (settings.sleepAutoWindow) ...[
            _TimeOfDayTile(
              title: 'Window starts',
              minutes: settings.sleepWindowStartMinutes,
              onChanged: (m) => controller.save(
                settings.copyWith(sleepWindowStartMinutes: m),
              ),
            ),
            _TimeOfDayTile(
              title: 'Window ends',
              minutes: settings.sleepWindowEndMinutes,
              onChanged: (m) =>
                  controller.save(settings.copyWith(sleepWindowEndMinutes: m)),
            ),
          ],

          _SectionHeader(context.l10n.sectionData),
          _CellularPolicyTile(
            title: 'Stream over cellular',
            value: settings.cellularStreaming,
            onChanged: (v) =>
                controller.save(settings.copyWith(cellularStreaming: v)),
          ),
          _CellularPolicyTile(
            title: 'Download over cellular',
            value: settings.cellularDownloads,
            onChanged: (v) =>
                controller.save(settings.copyWith(cellularDownloads: v)),
          ),

          if (Platform.isAndroid)
            SwitchListTile(
              title: Text(context.l10n.treatMeteredWiFiLike),
              subtitle: Text(context.l10n.applyTheChoicesAboveTo),
              value: settings.treatMeteredAsCellular,
              onChanged: (v) =>
                  controller.save(settings.copyWith(treatMeteredAsCellular: v)),
            ),

          if (!deviceOnly) ...[
          _SectionHeader(context.l10n.sectionLibrary),
          SwitchListTile(
            title: Text(context.l10n.rememberLibrarySection),
            subtitle: Text(context.l10n.reopenOnBooksAuthorsCollections),
            value: settings.rememberLibrarySection,
            onChanged: (v) =>
                controller.save(settings.copyWith(rememberLibrarySection: v)),
          ),
          SwitchListTile(
            title: Text(context.l10n.collapseSeries),
            subtitle: Text(context.l10n.showEachSeriesAsA),
            value: settings.collapseSeries,
            onChanged: (v) =>
                controller.save(settings.copyWith(collapseSeries: v)),
          ),

          _SectionHeader(context.l10n.sectionAccount),
          SwitchListTile(
            title: Text(context.l10n.maskServerAddress),
            subtitle: Text(context.l10n.hideTheAddressOnThe),
            value: settings.maskServerAddress,
            onChanged: (v) =>
                controller.save(settings.copyWith(maskServerAddress: v)),
          ),
          SwitchListTile(
            title: Text(context.l10n.askBeforeSwitching),
            subtitle: Text(context.l10n.askBeforeSwitchingHint),
            value: settings.confirmSwitchWhilePlaying,
            onChanged: (v) => controller.save(
              settings.copyWith(confirmSwitchWhilePlaying: v),
            ),
          ),
          SwitchListTile(
            title: Text(context.l10n.showOtherServerDownloads),
            subtitle: Text(context.l10n.showOtherServerDownloadsHint),
            value: settings.showOtherServerDownloads,
            onChanged: (v) =>
                controller.save(settings.copyWith(showOtherServerDownloads: v)),
          ),

          ],
          _SectionHeader(context.l10n.sectionUserInterface),
          SwitchListTile(
            title: Text(context.l10n.hapticFeedback),
            value: settings.hapticFeedbackEnabled,
            onChanged: (v) =>
                controller.save(settings.copyWith(hapticFeedbackEnabled: v)),
          ),
          SwitchListTile(
            title: Text(context.l10n.keepScreenAwakeWhilePlaying),
            value: settings.keepScreenAwake,
            onChanged: (v) =>
                controller.save(settings.copyWith(keepScreenAwake: v)),
          ),
          SwitchListTile(
            title: Text(context.l10n.lockToPortrait),
            value: settings.lockPortrait,
            onChanged: (v) =>
                controller.save(settings.copyWith(lockPortrait: v)),
          ),
          ListTile(
            title: Text(context.l10n.language),
            subtitle: Text(context.l10n.englishTheOnlyLanguageTranslated),
            trailing: Text(context.l10n.english),
          ),

          _SectionHeader(context.l10n.sectionEreader),
          const EreaderSettingsPanel(showTheme: false),

          if (!deviceOnly) ...[
          _SectionHeader(context.l10n.sectionStreaks),
          SwitchListTile(
            title: Text(context.l10n.showStreakChip),
            subtitle: Text(context.l10n.showStreakChipHint),
            value: settings.showStreak,
            onChanged: (v) => controller.save(settings.copyWith(showStreak: v)),
          ),
          ListTile(
            title: Text(context.l10n.streakBar),
            subtitle: Text(context.l10n.streakBarHint),
            trailing: SizedBox(
              width: 120,
              child: DropdownButton<int>(
                isExpanded: true,
                value:
                    const [
                      0,
                      5,
                      10,
                      15,
                      30,
                      60,
                    ].contains(settings.streakGoalMinutes)
                    ? settings.streakGoalMinutes
                    : 0,
                underline: const SizedBox.shrink(),
                onChanged: (v) {
                  if (v != null) {
                    controller.save(settings.copyWith(streakGoalMinutes: v));
                  }
                },
                items: [
                  for (final v in const [0, 5, 10, 15, 30, 60])
                    DropdownMenuItem(
                      value: v,
                      child: Text(
                        v == 0
                            ? context.l10n.streakBarAny
                            : context.l10n.streakBarMinutes(v),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (!settings.streakWeekly)
            SwitchListTile(
              title: Text(context.l10n.streakForgive),
              subtitle: Text(context.l10n.streakForgiveHint),
              value: settings.streakForgive,
              onChanged: (v) =>
                  controller.save(settings.copyWith(streakForgive: v)),
            ),
          SwitchListTile(
            title: Text(context.l10n.streakWeekly),
            subtitle: Text(context.l10n.streakWeeklyHint),
            value: settings.streakWeekly,
            onChanged: (v) =>
                controller.save(settings.copyWith(streakWeekly: v)),
          ),

          if (NativeFeatures.streakReminders) ...[
            SwitchListTile(
              title: Text(context.l10n.streakReminder),
              subtitle: Text(context.l10n.streakReminderHint),
              value: settings.streakReminder,
              onChanged: (on) async {
                if (!on) {
                  controller.save(settings.copyWith(streakReminder: false));
                  return;
                }
                final ok = await _enableReminder(context);
                if (ok)
                  controller.save(settings.copyWith(streakReminder: true));
              },
            ),
            if (settings.streakReminder) ...[
              ListTile(
                title: Text(context.l10n.streakReminderTime),
                trailing: Text(
                  TimeOfDay(
                    hour: settings.streakReminderMinutes ~/ 60,
                    minute: settings.streakReminderMinutes % 60,
                  ).format(context),
                ),
                onTap: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(
                      hour: settings.streakReminderMinutes ~/ 60,
                      minute: settings.streakReminderMinutes % 60,
                    ),
                  );
                  if (t != null) {
                    controller.save(
                      settings.copyWith(
                        streakReminderMinutes: t.hour * 60 + t.minute,
                      ),
                    );
                  }
                },
              ),
              ListTile(
                title: Text(context.l10n.streakReminderTest),
                subtitle: Text(context.l10n.streakReminderTestHint),
                onTap: () => sendTestReminder(
                  ref.read(streakProvider).valueOrNull?.current ?? 1,
                  weekly: settings.streakWeekly,
                ),
              ),
              SwitchListTile(
                title: Text(context.l10n.streakReminderQuiet),
                subtitle: Text(context.l10n.streakReminderQuietHint),
                value: settings.streakReminderQuiet,
                onChanged: (v) =>
                    controller.save(settings.copyWith(streakReminderQuiet: v)),
              ),
            ],
          ],

          _SectionHeader(context.l10n.sectionLinkedBooks),
          ListTile(
            title: Text(context.l10n.linkSwitchBehaviour),
            trailing: SizedBox(
              width: 140,
              child: DropdownButton<String>(
                isExpanded: true,
                value: settings.linkSwitchMode,
                underline: const SizedBox.shrink(),
                onChanged: (v) {
                  if (v != null) {
                    controller.save(settings.copyWith(linkSwitchMode: v));
                  }
                },
                items: [
                  DropdownMenuItem(
                    value: 'ask',
                    child: Text(context.l10n.linkSwitchAsk),
                  ),
                  DropdownMenuItem(
                    value: 'switch',
                    child: Text(context.l10n.linkSwitchSwitch),
                  ),
                  DropdownMenuItem(
                    value: 'both',
                    child: Text(context.l10n.linkSwitchBoth),
                  ),
                ],
              ),
            ),
          ),
          SwitchListTile(
            title: Text(context.l10n.linkDockSetting),
            value: settings.linkDock,
            onChanged: (v) => controller.save(settings.copyWith(linkDock: v)),
          ),
          SwitchListTile(
            title: Text(context.l10n.linkFollowSetting),
            value: settings.linkFollow,
            onChanged: (v) => controller.save(settings.copyWith(linkFollow: v)),
          ),
          SyncModeTile(
            title: context.l10n.linkSyncToAudio,
            value: settings.linkSyncToAudio,
            onSave: (v) =>
                controller.save(settings.copyWith(linkSyncToAudio: v)),
          ),
          SyncModeTile(
            title: context.l10n.linkSyncToEbook,
            value: settings.linkSyncToEbook,
            onSave: (v) =>
                controller.save(settings.copyWith(linkSyncToEbook: v)),
          ),

          if (Platform.isAndroid) ...[
            _SectionHeader(context.l10n.sectionAndroidAuto),
            ListTile(
              title: Text(context.l10n.itemsPerList),
              subtitle: Text(context.l10n.howManyEntriesEachBrowse),
              trailing: DropdownButton<int>(
                value: const [20, 40, 100].contains(settings.autoBrowseLimit)
                    ? settings.autoBrowseLimit
                    : 40,
                underline: const SizedBox.shrink(),
                onChanged: (v) {
                  if (v != null) {
                    controller.save(settings.copyWith(autoBrowseLimit: v));
                  }
                },
                items: const [
                  DropdownMenuItem(value: 20, child: Text('20')),
                  DropdownMenuItem(value: 40, child: Text('40')),
                  DropdownMenuItem(value: 100, child: Text('100')),
                ],
              ),
            ),
            SwitchListTile(
              title: Text(context.l10n.newestBookFirstInA),
              subtitle: Text(context.l10n.otherwiseBooksListInReading),
              value: settings.autoSeriesNewestFirst,
              onChanged: (v) =>
                  controller.save(settings.copyWith(autoSeriesNewestFirst: v)),
            ),
          ],

          _SectionHeader(context.l10n.sectionAdvanced),
          const _PendingSyncTile(),
          SwitchListTile(
            title: Text(context.l10n.showSyncFailedIndicator),
            subtitle: Text(context.l10n.badgeOnThePlayerWhile),
            value: settings.showSyncIndicator,
            onChanged: (v) =>
                controller.save(settings.copyWith(showSyncIndicator: v)),
          ),
          ],
          if (deviceOnly) _SectionHeader(context.l10n.sectionAdvanced),
          if (Platform.isAndroid) const _BatteryOptimizationTile(),
          if (!deviceOnly) ...[
          ListTile(
            leading: const Icon(Icons.folder_outlined),
            title: Text(context.l10n.localMedia),
            subtitle: Text(context.l10n.importOnDeviceAudioFiles),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/local-media'),
          ),
          ListTile(
            leading: const Icon(Icons.article_outlined),
            title: Text(context.l10n.logs),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/logs'),
          ),
          ],
          const _AppUpdatesTile(),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

/// Which Shorebird patch this phone is running, so you can tell after
/// `shorebird patch` whether it landed (docs/OTA_UPDATES.md). Shorebird's
/// own auto_update (shorebird.yaml) does the checking: on launch it looks
/// for a newer patch, downloads it in the background, and the next launch
/// runs it. This tile only reads that state; it never triggers an update.
class _AppUpdatesTile extends StatefulWidget {
  const _AppUpdatesTile();

  @override
  State<_AppUpdatesTile> createState() => _AppUpdatesTileState();
}

class _AppUpdatesTileState extends State<_AppUpdatesTile> {
  final _updater = ShorebirdUpdater();
  late final Future<(Patch?, Patch?)> _patches = _read();

  Future<(Patch?, Patch?)> _read() async {
    try {
      return (
        await _updater.readCurrentPatch(),
        await _updater.readNextPatch(),
      );
    } on ReadPatchException {
      return (null, null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FutureBuilder<(Patch?, Patch?)>(
      future: _patches,
      builder: (context, snapshot) {
        final (current, next) = snapshot.data ?? (null, null);
        final pending = next != null && next.number != current?.number;
        final String subtitle;
        if (!_updater.isAvailable) {
          subtitle = l10n.appUpdatesUnavailable;
        } else if (!snapshot.hasData) {
          subtitle = '';
        } else if (current == null) {
          subtitle = pending
              ? l10n.appUpdatesStorePatchReady(next.number)
              : l10n.appUpdatesStoreBuild;
        } else {
          subtitle = pending
              ? l10n.appUpdatesPatchReady(current.number, next.number)
              : l10n.appUpdatesPatch(current.number);
        }
        return ListTile(
          leading: const Icon(Icons.system_update_outlined),
          title: Text(l10n.appUpdates),
          subtitle: Text(subtitle),
        );
      },
    );
  }
}

/// Bug fix 2026-09-22: streamed playback silently stalled while the phone
/// was locked. Android's app-standby/Doze battery management can throttle a
/// backgrounded app's audio focus and networking even with a
/// correctly-declared `mediaPlayback` foreground service (see
/// AndroidManifest.xml) — confirmed live via `adb shell cmd appops get`
/// showing `TAKE_AUDIO_FOCUS`/`CONTROL_AUDIO` scoped to foreground-only.
///
/// Changed 2026-12-11: this used to ask for the exemption directly, which
/// needs the `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` permission. Google Play
/// only allows that for a short list of app types, and media players aren't
/// on it. The tile now opens Android's battery optimization list instead
/// (no permission needed), where the user picks Steeped and chooses
/// "Don't optimize". Both calls live in MainActivity.kt on the
/// `steeped/device_storage` channel. iOS has no equivalent concept —
/// `UIBackgroundModes: audio` (Info.plist) is the entire story there — so
/// this tile is Android-only.
class _BatteryOptimizationTile extends StatefulWidget {
  const _BatteryOptimizationTile();

  @override
  State<_BatteryOptimizationTile> createState() =>
      _BatteryOptimizationTileState();
}

class _BatteryOptimizationTileState extends State<_BatteryOptimizationTile>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('steeped/device_storage');

  bool? _exempt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The change is made in the system Settings app, so re-read it when the
    // user comes back here.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    bool? exempt;
    try {
      exempt = await _channel.invokeMethod<bool>(
        'isIgnoringBatteryOptimizations',
      );
    } on PlatformException {
      exempt = null;
    }
    if (mounted) setState(() => _exempt = exempt);
  }

  Future<void> _openSettings() async {
    try {
      await _channel.invokeMethod<bool>('openBatteryOptimizationSettings');
    } on PlatformException {
      // Nothing to open on this device; the tile simply stays as it was.
    }
  }

  @override
  Widget build(BuildContext context) {
    final exempt = _exempt ?? false;
    return ListTile(
      leading: const Icon(Icons.battery_charging_full_outlined),
      title: Text(context.l10n.unrestrictedBackgroundPlayback),
      subtitle: Text(
        exempt ? context.l10n.batteryExempt : context.l10n.batteryRecommended,
      ),
      trailing: exempt
          ? Icon(
              Icons.check_circle,
              color: Theme.of(context).colorScheme.primary,
            )
          : const Icon(Icons.chevron_right),
      onTap: exempt ? null : _openSettings,
    );
  }
}

class _PendingSyncTile extends ConsumerWidget {
  const _PendingSyncTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(pendingSyncCountProvider).valueOrNull ?? 0;
    return ListTile(
      leading: const Icon(Icons.sync_outlined),
      title: Text(context.l10n.progressSync),
      subtitle: Text(
        count == 0
            ? context.l10n.progressSyncAllSynced
            : context.l10n.updatesWaitingToSync(count),
      ),
      trailing: count == 0
          ? null
          : TextButton(
              onPressed: () => ref
                  .read(pendingSyncControllerProvider.notifier)
                  .flushPending(),
              child: Text(context.l10n.retryNow),
            ),
    );
  }
}

class _TimeOfDayTile extends StatelessWidget {
  const _TimeOfDayTile({
    required this.title,
    required this.minutes,
    required this.onChanged,
  });

  final String title;
  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    return ListTile(
      title: Text(title),
      trailing: Text(time.format(context)),
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: time,
        );
        if (picked != null) onChanged(picked.hour * 60 + picked.minute);
      },
    );
  }
}

class _CellularPolicyTile extends StatelessWidget {
  const _CellularPolicyTile({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final CellularPolicy value;
  final ValueChanged<CellularPolicy> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(title),
      trailing: DropdownButton<CellularPolicy>(
        value: value,
        underline: const SizedBox.shrink(),
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
        items: [
          DropdownMenuItem(
            value: CellularPolicy.always,
            child: Text(context.l10n.always),
          ),
          DropdownMenuItem(
            value: CellularPolicy.ask,
            child: Text(context.l10n.ask),
          ),
          DropdownMenuItem(
            value: CellularPolicy.never,
            child: Text(context.l10n.never),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

/// Explains the reminder, then asks for the notification permission. False
/// when the user declines the explanation or the system permission.
Future<bool> _enableReminder(BuildContext context) async {
  final agreed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(ctx.l10n.streakReminderAskTitle),
      content: Text(ctx.l10n.streakReminderAskBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(ctx.l10n.streakReminderAskTurnOn),
        ),
      ],
    ),
  );
  if (agreed != true) return false;
  final status = await Permission.notification.request();
  if (!status.isGranted && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l10n.streakReminderDenied)));
    return false;
  }
  return status.isGranted;
}

/// A dropdown for how a switch finds its place (off, estimated or precise),
/// used once for each direction. Turning on Precise checks that this phone can
/// do it and asks for the microphone permission the recogniser needs.
class SyncModeTile extends StatelessWidget {
  const SyncModeTile({
    required this.title,
    required this.value,
    required this.onSave,
    super.key,
  });

  final String title;
  final String value;
  final ValueChanged<String> onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final mode = value == SyncMode.off.name
        ? SyncMode.off.name
        : value == SyncMode.precise.name && NativeFeatures.preciseSync
        ? SyncMode.precise.name
        : SyncMode.estimated.name;
    return ListTile(
      title: Text(title),
      subtitle: Text(switch (mode) {
        'off' => l10n.linkSyncOffHint,
        'precise' =>
          Platform.isIOS ? l10n.preciseDownloadFirst : l10n.linkSyncPreciseHint,
        _ => l10n.linkSyncEstimatedHint,
      }),
      // as wide as its longest choice, so no font breaks a word in it
      trailing: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.34,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: DropdownButton<String>(
            value: mode,
            underline: const SizedBox.shrink(),
            onChanged: (v) async {
              if (v == null) return;
              final messenger = ScaffoldMessenger.of(context);
              if (v == SyncMode.precise.name) {
                if (!await preciseAvailable()) {
                  messenger.showSnackBar(
                    SnackBar(content: Text(l10n.preciseUnavailable)),
                  );
                  return;
                }
                if (!await preciseHasPermission(ask: true)) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        Platform.isIOS
                            ? l10n.preciseNeedsSpeechPermission
                            : l10n.preciseNeedsPermission,
                      ),
                    ),
                  );
                  return;
                }
                if (!await preciseModelReady()) {
                  if (!context.mounted) return;
                  if (!await _prepareSpeechModel(context)) {
                    messenger.showSnackBar(
                      SnackBar(content: Text(l10n.preciseModelFailed)),
                    );
                    return;
                  }
                }
              }
              onSave(v);
            },
            items: [
              DropdownMenuItem(
                value: SyncMode.off.name,
                child: Text(l10n.linkSyncOff),
              ),
              DropdownMenuItem(
                value: SyncMode.estimated.name,
                child: Text(l10n.linkSyncEstimated),
              ),
              if (NativeFeatures.preciseSync)
                DropdownMenuItem(
                  value: SyncMode.precise.name,
                  child: Text(l10n.linkSyncPrecise),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// iOS: installs the speech model behind a progress dialog. True when ready.
Future<bool> _prepareSpeechModel(BuildContext context) async {
  final l10n = context.l10n;
  final progress = ValueNotifier<double>(0);
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(l10n.precisePreparingModel),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.precisePreparingModelHint),
            const SizedBox(height: 16),
            ValueListenableBuilder<double>(
              valueListenable: progress,
              builder: (_, v, _) =>
                  LinearProgressIndicator(value: v > 0 ? v : null),
            ),
          ],
        ),
      ),
    ),
  );
  final ok = await precisePrepare(onProgress: (f) => progress.value = f);
  navigator.pop();
  progress.dispose();
  return ok;
}
