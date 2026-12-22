import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_handler_provider.dart';
import '../../l10n/l10n.dart';
import 'percolate_player.dart';

/// The bar under the library while a Percolate book is loaded.
class PercolateControls extends ConsumerWidget {
  const PercolateControls({required this.player, super.key});

  final PercolatePlayer player;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ValueListenableBuilder(
    valueListenable: player.book,
    builder: (context, book, _) {
      if (book == null) return const SizedBox.shrink();
      final handler = ref.read(audioHandlerProvider);
      return StreamBuilder(
        stream: handler.playbackState,
        builder: (context, snapshot) {
          final playing = snapshot.data?.playing ?? false;
          return ListTile(
            title: Text(
              book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: context.l10n.percolateBack,
                  icon: const Icon(Icons.replay),
                  onPressed: handler.rewind,
                ),
                IconButton(
                  tooltip: playing
                      ? context.l10n.percolatePause
                      : context.l10n.percolatePlay,
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                  onPressed: () =>
                      unawaited(playing ? handler.pause() : handler.play()),
                ),
                IconButton(
                  tooltip: context.l10n.percolateForward,
                  icon: Transform.flip(
                    flipX: true,
                    child: const Icon(Icons.replay),
                  ),
                  onPressed: handler.fastForward,
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
