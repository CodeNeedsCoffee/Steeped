import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_look.dart';

export 'percolate_covers.dart';
export 'percolate_look.dart';

/// Loads something from the server, shows problems, and reloads after a change.
class PercolateLoaded<T> extends StatefulWidget {
  const PercolateLoaded({
    required this.load,
    required this.builder,
    this.onPull,
    this.waiting = const PercolateSkeleton(),
    super.key,
  });

  final Future<T> Function() load;

  /// Shown until the first load is done.
  final Widget waiting;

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

  /// Whether the server couldn't be reached at all.
  bool _unreachable = false;

  @override
  void initState() {
    super.initState();
    _run(null);
  }

  Future<void> _run(Future<void> Function()? change) async {
    String? error;
    var unreachable = false;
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
      unreachable = e.status == null;
    }
    if (mounted) {
      setState(() {
        _error = error;
        _unreachable = unreachable;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final l10n = context.l10n;
    if (data == null) {
      if (_error == null) return widget.waiting;
      return PercolateFlow(
        title: _unreachable
            ? l10n.percolateUnreachable
            : l10n.percolateDidntLoad,
        body: _unreachable ? l10n.percolateUnreachableBody : _error,
        action: l10n.percolateTryAgain,
        onAction: () {
          setState(() => _error = null);
          _run(null);
        },
      );
    }
    final page = RefreshIndicator(
      edgeOffset: MediaQuery.paddingOf(context).top,
      onRefresh: () => _run(widget.onPull),
      child: widget.builder(context, data, _run),
    );
    if (_error == null) return page;
    // what was loaded before stays, under a line saying what went wrong
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            12 + MediaQuery.paddingOf(context).top,
            16,
            12,
          ),
          child: Semantics(
            liveRegion: true,
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: page,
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
    appBar: PercolateBar(title: title),
    body: SafeArea(
      child: percolateMeasure(
        percolateOnPaper(
          context,
          PercolateLoaded<T>(load: load, builder: builder),
        ),
      ),
    ),
  );
}

/// Keeps a page's lines short enough to read on a wide screen.
Widget percolateMeasure(Widget child) => Align(
  alignment: Alignment.topCenter,
  child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 720),
    child: child,
  ),
);

/// [over] covers the tabs too, except beside a tablet's rail.
Future<void> percolateOpen(
  BuildContext context,
  Widget page, {
  bool over = false,
}) => Navigator.of(
  context,
  rootNavigator: over && MediaQuery.sizeOf(context).width < percolateWide,
).push(MaterialPageRoute<void>(builder: (_) => page));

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

/// What a bottom sheet holds: a title, a line about it, and the rest. It
/// scrolls when it is taller than the screen.
class PercolateSheet extends StatelessWidget {
  const PercolateSheet({
    required this.title,
    required this.child,
    this.body,
    super.key,
  });

  final String title;
  final String? body;
  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        20,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium!.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (body != null) Text(body!, style: percolateSoft(context)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    ),
  );
}

/// One thing to do in a sheet's list.
typedef PercolateDo = (String label, VoidCallback go);

/// A sheet of things to do.
Future<void> percolateMenu(
  BuildContext context,
  String title,
  List<PercolateDo> choices,
) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => PercolateSheet(
    title: title,
    child: Column(
      children: [
        for (final (label, go) in choices)
          PercolateRow(
            title: label,
            bold: false,
            onTap: () {
              Navigator.pop(context);
              go();
            },
          ),
      ],
    ),
  ),
);

/// A list of choices from the bottom of the screen; null when dismissed.
Future<T?> percolatePick<T>(
  BuildContext context,
  List<(T, String)> choices, {
  T? current,
  String? title,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => ListView(
    shrinkWrap: true,
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
    children: [
      if (title != null)
        Semantics(
          header: true,
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium!.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      for (final (value, label) in choices)
        PercolateRow(
          title: label,
          bold: value == current,
          trailing: value == current ? const Icon(Icons.check) : null,
          onTap: () => Navigator.pop(context, value),
        ),
    ],
  ),
);
