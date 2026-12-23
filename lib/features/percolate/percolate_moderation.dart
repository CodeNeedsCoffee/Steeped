import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_widgets.dart';

/// Report or block, on something another person wrote.
class PercolateModerationMenu extends StatelessWidget {
  const PercolateModerationMenu({
    required this.api,
    required this.kind,
    required this.subject,
    required this.authorId,
    required this.author,
    required this.onBlocked,
    this.onRemove,
    super.key,
  });

  final PercolateApi api;

  /// 'post' or 'review'.
  final String kind;
  final String subject;
  final String authorId;
  final String author;
  final VoidCallback onBlocked;

  /// Offered to a moderator.
  final VoidCallback? onRemove;

  Future<void> _report(BuildContext context) async {
    final l10n = context.l10n;
    final reason = await percolateAsk(
      context,
      l10n.percolateReportWhy,
      action: l10n.percolateReport,
      lines: 4,
      maxLength: 2000,
    );
    if (reason == null || !context.mounted) return;
    final sent = await percolateTry(
      context,
      () => api.report(kind, subject, reason),
    );
    if (sent && context.mounted) percolateSay(context, l10n.percolateReported);
  }

  Future<void> _block(BuildContext context) async {
    final l10n = context.l10n;
    if (!await percolateConfirm(
          context,
          title: l10n.percolateBlock(author),
          body: l10n.percolateBlockBody,
          action: l10n.percolateBlock(author),
        ) ||
        !context.mounted) {
      return;
    }
    if (await percolateTry(context, () => api.block(authorId))) onBlocked();
  }

  @override
  Widget build(BuildContext context) => PercolateMore(
    onPressed: () => percolateMenu(context, author, [
      (context.l10n.percolateReport, () => _report(context)),
      (context.l10n.percolateBlock(author), () => _block(context)),
      if (onRemove case final remove?)
        (context.l10n.percolateRemovePost, remove),
    ]),
  );
}
