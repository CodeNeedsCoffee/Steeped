import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../library/state/library_providers.dart';
import 'state/playback_controller.dart';

/// Asks, then puts a finished book or episode back at its beginning.
Future<void> confirmAndStartOver(
  BuildContext context,
  WidgetRef ref, {
  required String libraryItemId,
  String? episodeId,
  required String title,
  required double duration,
}) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.percolateStartOverTitle),
      content: Text(l10n.percolateStartOverBody(title)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l10n.percolateStartOver),
        ),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await ref
        .read(playbackControllerProvider.notifier)
        .startOver(
          libraryItemId: libraryItemId,
          episodeId: episodeId,
          duration: duration,
        );
    if (context.mounted) {
      ref.invalidate(itemDetailProvider);
      ref.invalidate(personalizedShelvesProvider);
    }
    messenger.showSnackBar(SnackBar(content: Text(l10n.startedOver)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.couldNotUpdate(e))));
  }
}
