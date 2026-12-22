import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';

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
    final messenger = ScaffoldMessenger.of(context);
    var reason = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: TextField(
          autofocus: true,
          maxLength: 2000,
          maxLines: 4,
          minLines: 1,
          decoration: InputDecoration(labelText: l10n.percolateReportWhy),
          onChanged: (v) => reason = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.percolateReport),
          ),
        ],
      ),
    );
    if (ok != true || reason.trim().isEmpty) return;
    try {
      await api.report(kind, subject, reason.trim());
      messenger.showSnackBar(SnackBar(content: Text(l10n.percolateReported)));
    } on PercolateException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _block(BuildContext context) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.percolateBlock(author)),
        content: Text(l10n.percolateBlockBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.percolateBlock(author)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await api.block(authorId);
      onBlocked();
    } on PercolateException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<void>(
    itemBuilder: (_) => [
      PopupMenuItem(
        onTap: () => _report(context),
        child: Text(context.l10n.percolateReport),
      ),
      PopupMenuItem(
        onTap: () => _block(context),
        child: Text(context.l10n.percolateBlock(author)),
      ),
      if (onRemove != null)
        PopupMenuItem(
          onTap: onRemove,
          child: Text(context.l10n.percolateRemovePost),
        ),
    ],
  );
}
