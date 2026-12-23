import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../settings/settings_screen.dart';
import '../settings/state/settings_providers.dart';
import 'percolate_widgets.dart';

/// How switching between listening and reading finds the spot. The same
/// choices as Steeped's settings, which only an Audiobookshelf sign-in opens.
class PercolateSyncScreen extends ConsumerWidget {
  const PercolateSyncScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(appSettingsProvider).valueOrNull;
    final controller = ref.read(appSettingsProvider.notifier);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PercolateBar(title: l10n.percolateSyncTitle),
      body: Builder(
        builder: (context) => settings == null
            ? const PercolateSkeleton()
            : percolateList(context, [
                PercolateRows(
                  children: [
                    SyncModeTile(
                      title: l10n.linkSyncToAudio,
                      value: settings.linkSyncToAudio,
                      onSave: (v) => controller.save(
                        settings.copyWith(linkSyncToAudio: v),
                      ),
                    ),
                    SyncModeTile(
                      title: l10n.linkSyncToEbook,
                      value: settings.linkSyncToEbook,
                      onSave: (v) => controller.save(
                        settings.copyWith(linkSyncToEbook: v),
                      ),
                    ),
                  ],
                ),
              ]),
      ),
    );
  }
}
