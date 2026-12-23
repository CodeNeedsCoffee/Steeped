import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/cellular_gate.dart' show CellularAction;
import '../../core/network/cover_image_url.dart';
import '../../core/theme/app_skin_style.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/cover_image.dart';
import '../../widgets/glass_surface.dart';
import '../../widgets/playback_loading_badge.dart';
import '../auth/state/session_controller.dart';
import '../auth/state/session_state.dart';
import '../library/state/to_be_read.dart';
import '../settings/data/app_settings.dart';
import '../settings/state/settings_providers.dart';
import 'now_playing_navigation.dart';
import 'state/playback_controller.dart';
import 'sync_failed_badge.dart';
import '../../l10n/l10n.dart';

/// PLAN.md Phase 5.2: persistent bottom bar. Drop this in as a Scaffold's
/// `bottomNavigationBar` on any authenticated screen — it collapses to
/// nothing when no item is loaded.
///
/// PLAN.md Phase 5.15/5.16/5.17: a floating, elevated card rather than a
/// flat edge-to-edge bar — skin-aware (frosted via [GlassSurface] on Glass
/// Modern, opaque on Bookshelf, matching how every other surface already
/// diverges per skin), with an expand chevron next to the cover and its own
/// 30s jump controls (all sized up per evan's follow-up feedback) so the two
/// most common actions don't require opening Now Playing first.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Centralized here (PLAN.md Phase 9.3) rather than at every play/download
    // call site, since MiniPlayer is already mounted on nearly every
    // authenticated screen.
    ref.listen(cellularBlockNoticeProvider, (previous, next) {
      if (next == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            next == CellularAction.stream
                ? context.l10n.cellularStreamBlocked
                : context.l10n.cellularDownloadBlocked,
          ),
        ),
      );
      Future.microtask(
        () => ref.read(cellularBlockNoticeProvider.notifier).state = null,
      );
    });

    // A book ended: offer the next one on the to-be-read list.
    ref.listen(nextOfferProvider, (_, offer) {
      if (offer == null || offer.taken) return;
      offer.taken = true;
      final next = offer.item;
      final playback = ref.read(playbackControllerProvider.notifier);
      final router = GoRouter.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.nextOnList(next.title)),
          duration: const Duration(seconds: 12),
          persist: false,
          action: SnackBarAction(
            label: next.isPlayable ? context.l10n.play : context.l10n.read,
            onPressed: () => next.isPlayable
                ? playback.playItem(next.libraryItemId)
                : router.push('/item/${next.libraryItemId}'),
          ),
        ),
      );
    });

    final item = ref.watch(currentPlaybackItemProvider);
    if (item == null) return const SizedBox.shrink();
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? const AppSettings();

    final session = ref.watch(sessionControllerProvider);
    final isPlaying = ref.watch(isPlayingProvider).valueOrNull ?? false;
    // PLAN.md Phase 5.14 reuse: the mini-player's own play/pause button sits
    // outside that phase's original sweep (which only covered rows that
    // *start* a load elsewhere) — but resuming/switching items from the
    // collapsed bar goes through the same [playbackLoadingIdProvider], so it
    // gets the identical spinner treatment instead of looking unresponsive
    // during the fetch-then-buffer gap.
    final isLoading = ref.watch(playbackLoadingIdProvider) == item.downloadId;
    final controller = ref.read(playbackControllerProvider.notifier);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radii = theme.extension<AppRadii>() ?? const AppRadii();
    final isFrosted =
        theme.extension<AppSkinStyle>()?.useFrostedSurfaces ?? false;
    final (serverUrl, token) = switch (session) {
      SessionAuthenticated(:final serverUrl, :final user) => (
        serverUrl,
        user.effectiveToken,
      ),
      _ => (null, null),
    };

    // Glass Modern: the default 55%-alpha surface sits dark-on-dark and the
    // card vanishes, so give the bar a lighter accent-tinted fill, a light
    // edge, an accent glow and a thin progress line (Bookshelf unchanged).
    final position = ref.watch(playbackPositionProvider).valueOrNull ?? 0.0;
    final duration = item.duration ?? 0.0;
    final progress = duration > 0 ? (position / duration).clamp(0.0, 1.0) : 0.0;
    final glassFill = Color.alphaBlend(
      scheme.primary.withValues(alpha: 0.22),
      scheme.surface,
    ).withValues(alpha: 0.88);

    final row = InkWell(
      onTap: () => openNowPlaying(context, ref),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.keyboard_arrow_up),
              iconSize: 36,
              tooltip: context.l10n.expand,
              onPressed: () => openNowPlaying(context, ref),
            ),
            if (serverUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(radii.sm),
                child: CoverImage(
                  url: coverImageUrl(
                    serverUrl: serverUrl,
                    itemId: item.id,
                    token: token,
                    updatedAt: item.updatedAt,
                  ),
                  width: 40,
                  height: 40,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium,
              ),
            ),
            const SyncFailedBadge(),
            IconButton(
              icon: const Icon(Icons.replay),
              iconSize: 28,
              visualDensity: VisualDensity.compact,
              tooltip: context.l10n.rewindSeconds(settings.jumpBackSeconds),
              onPressed: controller.jumpBackward,
            ),
            PlaybackLoadingBadge(
              isLoading: isLoading,
              child: IconButton(
                tooltip: isPlaying ? context.l10n.pause : context.l10n.play,
                icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow),
                iconSize: 36,
                onPressed: isLoading
                    ? null
                    : () => isPlaying ? controller.pause() : controller.resume(),
              ),
            ),
            IconButton(
              icon: Transform.flip(
                flipX: true,
                child: const Icon(Icons.replay),
              ),
              iconSize: 28,
              visualDensity: VisualDensity.compact,
              tooltip: context.l10n.forwardSeconds(settings.jumpForwardSeconds),
              onPressed: controller.jumpForward,
            ),
            IconButton(
              icon: const Icon(Icons.close),
              iconSize: 22,
              visualDensity: VisualDensity.compact,
              tooltip: context.l10n.stopPlayback,
              // Saves the position, ends the listening session and hides
              // the bar.
              onPressed: controller.closePlayer,
            ),
          ],
        ),
      ),
    );

    final content = isFrosted
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row,
              LinearProgressIndicator(
                value: progress,
                minHeight: 2,
                color: scheme.primary,
                backgroundColor: scheme.onSurface.withValues(alpha: 0.10),
              ),
            ],
          )
        : row;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Material(
          color: Colors.transparent,
          elevation: 8,
          shadowColor: isFrosted
              ? scheme.primary.withValues(alpha: 0.55)
              : Colors.black.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(radii.lg),
          clipBehavior: Clip.antiAlias,
          child: isFrosted
              ? DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radii.lg),
                    border: Border.all(
                      color: scheme.onSurface.withValues(alpha: 0.24),
                    ),
                  ),
                  child: GlassSurface(color: glassFill, child: content),
                )
              : Container(color: scheme.surfaceContainerHigh, child: content),
        ),
      ),
    );
  }
}
