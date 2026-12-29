import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/reading_position.dart';

/// A passage someone else highlighted and let this reader see.
typedef OthersHighlight = ({int paragraph, String text, String who, String note});

/// Highlights shared between readers, on a server that has people to share
/// with.
abstract class ReaderSharing {
  /// Which highlights to draw: this reader's own, and other people's.
  Future<({bool own, bool others})> shown();

  Future<void> show({bool? own, bool? others});

  Future<List<OthersHighlight>> others();

  /// Asks who may see the highlights just [added].
  Future<void> offerToShare(BuildContext context, List<EbookHighlight> added);
}

/// Null where highlights are only ever the reader's own.
final readerSharingProvider = Provider<ReaderSharing?>((ref) => null);
