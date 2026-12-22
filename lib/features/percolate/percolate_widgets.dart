import 'package:flutter/material.dart';

import '../../core/theme/app_skin_style.dart';
import '../../core/theme/bookcase.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';

/// Loads something from the server, shows problems, and reloads after a change.
class PercolateLoaded<T> extends StatefulWidget {
  const PercolateLoaded({
    required this.load,
    required this.builder,
    this.onPull,
    super.key,
  });

  final Future<T> Function() load;

  /// Also run when the page is pulled down, before loading again.
  final Future<void> Function()? onPull;

  /// [act] runs a change and then loads again.
  final Widget Function(
    BuildContext context,
    T data,
    Future<void> Function(Future<void> Function()) act,
  )
  builder;

  @override
  State<PercolateLoaded<T>> createState() => _PercolateLoadedState<T>();
}

class _PercolateLoadedState<T> extends State<PercolateLoaded<T>> {
  T? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run(null);
  }

  Future<void> _run(Future<void> Function()? change) async {
    String? error;
    try {
      await change?.call();
    } on PercolateException catch (e) {
      error = e.message;
    } catch (_) {
      // not read up front: the first load runs from initState
      if (mounted) error = context.l10n.percolateWentWrong;
    }
    try {
      final data = await widget.load();
      if (mounted) setState(() => _data = data);
    } on PercolateException catch (e) {
      error ??= e.message;
    }
    if (mounted) setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Column(
      children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        Expanded(
          child: data == null
              ? Center(
                  child: _error == null
                      ? CircularProgressIndicator(
                          semanticsLabel: context.l10n.percolateLoading,
                        )
                      : TextButton(
                          onPressed: () => _run(null),
                          child: Text(context.l10n.retry),
                        ),
                )
              : RefreshIndicator(
                  onRefresh: () => _run(widget.onPull),
                  child: widget.builder(context, data, _run),
                ),
        ),
      ],
    );
  }
}

/// A page of its own around [PercolateLoaded].
class PercolatePage<T> extends StatelessWidget {
  const PercolatePage({
    required this.title,
    required this.load,
    required this.builder,
    super.key,
  });

  final String title;
  final Future<T> Function() load;
  final Widget Function(
    BuildContext context,
    T data,
    Future<void> Function(Future<void> Function()) act,
  )
  builder;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: percolateOnPaper(
        context,
        PercolateLoaded<T>(load: load, builder: builder),
      ),
    ),
  );
}

/// Whether books stand on shelves here (the Bookshelf theme, unless high
/// contrast has flattened it).
bool percolateBookcase(BuildContext context) =>
    Theme.of(context).extension<AppSkinStyle>()?.coverStyle ==
        CoverStyle.bookSpine &&
    Theme.of(context).scaffoldBackgroundColor == Colors.transparent;

/// In the Bookshelf theme, lists and text sit on a paper page.
Widget percolateOnPaper(BuildContext context, Widget child) =>
    percolateBookcase(context) ? BookcasePaper(child: child) : child;

/// A heading that screen readers can jump between.
class PercolateHeading extends StatelessWidget {
  const PercolateHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleMedium;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Semantics(
        header: true,
        // a brass nameplate in the bookcase
        child: !percolateBookcase(context)
            ? Text(text, style: style)
            : Align(
                alignment: AlignmentDirectional.centerStart,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: Bookcase.brass,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: Text(
                      text,
                      style: style?.copyWith(color: Bookcase.onBrass),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

Future<void> percolateOpen(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// One line of text from a dialog, or null when cancelled or left empty.
Future<String?> percolateAsk(
  BuildContext context,
  String label, {
  String initial = '',
  TextInputType? keyboard,
  int lines = 1,
}) async {
  var text = initial;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: TextFormField(
        initialValue: initial,
        autofocus: true,
        keyboardType: keyboard,
        maxLines: lines,
        minLines: 1,
        decoration: InputDecoration(labelText: label),
        onChanged: (v) => text = v,
        onFieldSubmitted: (_) => Navigator.pop(context, true),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    ),
  );
  return ok == true && text.trim().isNotEmpty ? text.trim() : null;
}

/// Asks before something that can't be taken back.
Future<bool> percolateConfirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// A list of choices from the bottom of the screen; null when dismissed.
Future<T?> percolatePick<T>(
  BuildContext context,
  List<(T, String)> choices, {
  T? current,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => ListView(
    shrinkWrap: true,
    children: [
      for (final (value, label) in choices)
        ListTile(
          title: Text(label),
          selected: value == current,
          trailing: value == current ? const Icon(Icons.check) : null,
          onTap: () => Navigator.pop(context, value),
        ),
    ],
  ),
);
