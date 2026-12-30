import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/bookcase.dart';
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
    this.again,
    this.waiting = const PercolateSkeleton(),
    this.kept,
    super.key,
  });

  /// What was shown last time, to stand in until the first load is done.
  final Future<T> Function()? kept;

  final Future<T> Function() load;

  /// Shown until the first load is done.
  final Widget waiting;

  /// Also run when the page is pulled down, before loading again.
  final Future<void> Function()? onPull;

  /// Loads again whenever this tells it to.
  final Listenable? again;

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
    widget.again?.addListener(_reload);
    _run(null);
    widget.kept?.call().then((data) {
      if (mounted && _data == null) setState(() => _data = data);
    }, onError: (_) {});
  }

  void _reload() => _run(null);

  @override
  void didUpdateWidget(PercolateLoaded<T> old) {
    super.didUpdateWidget(old);
    if (old.again == widget.again) return;
    old.again?.removeListener(_reload);
    widget.again?.addListener(_reload);
  }

  @override
  void dispose() {
    widget.again?.removeListener(_reload);
    super.dispose();
  }

  Future<void> _run(Future<void> Function()? change) async {
    String? refused;
    String? error;
    var unreachable = false;
    try {
      await change?.call();
    } on PercolateException catch (e) {
      refused = e.message;
    } catch (_) {
      // not read up front: the first load runs from initState
      if (mounted) refused = context.l10n.percolateWentWrong;
    }
    try {
      final data = await widget.load();
      if (mounted) setState(() => _data = data);
    } on PercolateException catch (e) {
      error = e.message;
      unreachable = e.status == null;
    }
    if (mounted) {
      setState(() {
        _error = error;
        _unreachable = unreachable;
      });
      // what someone just tried is answered briefly, the page left as it was
      if (refused != null && error == null) percolateSay(context, refused);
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
      // its own context, so the padding taken away below stays away
      child: Builder(builder: (context) => widget.builder(context, data, _run)),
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
  final List<Widget> Function(
    BuildContext context,
    T data,
    Future<void> Function(Future<void> Function()) act,
  )
  builder;

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: PercolateBar(title: title),
    body: PercolateLoaded<T>(
      load: load,
      waiting: percolateMeasure(const PercolateSkeleton()),
      builder: (context, data, act) =>
          percolateList(context, builder(context, data, act)),
    ),
  );
}

/// The scrolling body of a page whose bar it runs under.
Widget percolateList(BuildContext context, List<Widget> children) =>
    percolateMeasure(
      ListView(
        padding:
            MediaQuery.paddingOf(context) +
            const EdgeInsets.only(top: 12, bottom: 24),
        children: children,
      ),
    );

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

/// Outside any sheet of paper, so popups look alike wherever they open from.
BuildContext _plain(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).context;

/// Says something briefly at the bottom of the screen.
///
/// [undo] adds a button that takes back what it speaks of, or does [action].
void percolateSay(
  BuildContext context,
  String text, {
  Future<void> Function()? undo,
  String? action,
}) {
  if (!context.mounted) return;
  // a short line on a tablet doesn't need its whole width
  final wide = MediaQuery.sizeOf(context).width >= percolateWide;
  final messenger = ScaffoldMessenger.of(context);
  // what was said before gives way, and its undo with it
  if (undo != null) messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      action: undo == null
          ? null
          : SnackBarAction(
              label: action ?? context.l10n.percolateUndo,
              textColor: percolateBookcase(_plain(context))
                  ? Bookcase.onPaper
                  : null,
              onPressed: () => percolateTry(context, undo),
            ),
      persist: false,
      duration: Duration(seconds: undo == null ? 4 : 7),
      behavior: SnackBarBehavior.floating,
      width: wide ? 480 : null,
      margin: wide ? null : const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      // the bookcase answers on paper
      backgroundColor: percolateBookcase(_plain(context))
          ? Bookcase.paper
          : null,
      content: Builder(
        builder: (context) => Text(
          text,
          style: percolateBookcase(_plain(context))
              ? const TextStyle(color: Bookcase.onPaper)
              : null,
        ),
      ),
    ),
  );
}

/// Runs one thing someone asked for, and says so if it goes wrong. Returns
/// whether it worked.
Future<bool> percolateTry(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
    return true;
  } on PercolateException catch (e) {
    if (context.mounted) percolateSay(context, e.message);
  } catch (_) {
    // read only now: this may have been called from initState
    if (context.mounted) {
      percolateSay(context, context.l10n.percolateWentWrong);
    }
  }
  return false;
}

/// Copies [text] and says so.
Future<void> percolateCopy(BuildContext context, String text) async {
  final copied = context.l10n.percolateCopied;
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) percolateSay(context, copied);
}

/// The outline that sets a popup apart when contrast has flattened the
/// colours: black on black has no edge of its own.
BorderSide _popupEdge(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return scheme.outlineVariant == scheme.onSurface
      ? BorderSide(color: scheme.onSurface, width: 1.5)
      : BorderSide.none;
}

/// Shows an [AlertDialog]: in the bookcase on a slip of paper.
Future<T?> percolateDialog<T>(
  BuildContext context,
  WidgetBuilder builder, {
  bool dismissible = true,
}) {
  final root = _plain(context);
  final around = Theme.of(root);
  final edge = _popupEdge(root);
  final theme = percolateBookcase(root)
      ? BookcasePaper.ink(around).copyWith(
          dialogTheme: const DialogThemeData(
            backgroundColor: Bookcase.paper,
            shape: RoundedRectangleBorder(borderRadius: BookcasePaper.shape),
          ),
        )
      : edge == BorderSide.none
      ? around
      : around.copyWith(
          dialogTheme: DialogThemeData(
            shape: RoundedRectangleBorder(
              side: edge,
              borderRadius: BorderRadius.circular(28),
            ),
          ),
        );
  return showDialog<T>(
    context: root,
    barrierDismissible: dismissible,
    builder: (_) => Theme(
      data: theme,
      child: Builder(builder: builder),
    ),
  );
}

/// One piece of text from a dialog, or null when cancelled or left empty.
Future<String?> percolateAsk(
  BuildContext context,
  String label, {
  String initial = '',
  String? action,
  TextInputType? keyboard,
  int lines = 1,
  int? maxLength,
}) async {
  var text = initial;
  final ok = await percolateDialog<bool>(
    context,
    (context) => AlertDialog(
      scrollable: true,
      content: TextFormField(
        initialValue: initial,
        autofocus: true,
        keyboardType: keyboard,
        maxLength: maxLength,
        maxLines: lines,
        minLines: 1,
        decoration: InputDecoration(labelText: label, counterText: ''),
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
          child: Text(
            action ?? MaterialLocalizations.of(context).okButtonLabel,
          ),
        ),
      ],
    ),
  );
  return ok == true && text.trim().isNotEmpty ? text.trim() : null;
}

/// Asks before going ahead; [danger] when it can't be taken back.
Future<bool> percolateConfirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  bool danger = true,
}) async =>
    await percolateDialog<bool>(
      context,
      (context) => AlertDialog(
        scrollable: true,
        title: PercolateSheetTitle(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          TextButton(
            style: danger
                ? TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  )
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// Shows something to pass on, such as a code, which stays until closed.
Future<void> percolateShow(BuildContext context, String title, String text) =>
    percolateDialog<void>(
      context,
      dismissible: false,
      (context) => AlertDialog(
        scrollable: true,
        title: PercolateSheetTitle(title),
        content: SelectableText(
          text,
          // a code on its own is there to be read out
          style: text.length > 24
              ? null
              : Theme.of(context).textTheme.headlineSmall!.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => percolateCopy(context, text),
            child: Text(context.l10n.percolateCopy),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.percolateDone),
          ),
        ],
      ),
    );

/// Opens a sheet from the bottom, over the tabs: in the bookcase, of paper.
Future<T?> percolateSheet<T>(BuildContext context, WidgetBuilder builder) {
  final root = _plain(context);
  final paper = percolateBookcase(root);
  final edge = _popupEdge(root);
  return showModalBottomSheet<T>(
    context: root,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: paper ? Colors.transparent : null,
    elevation: paper ? 0 : null,
    shape: edge == BorderSide.none
        ? null
        : RoundedRectangleBorder(
            side: edge,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
    builder: !paper
        ? builder
        : (_) => BookcasePaper(
            margin: EdgeInsets.zero,
            child: Builder(builder: builder),
          ),
  );
}

/// The title of a sheet or dialog.
class PercolateSheetTitle extends StatelessWidget {
  const PercolateSheetTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleMedium!.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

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
          PercolateSheetTitle(title),
          if (body != null) Text(body!, style: percolateSoft(context)),
          const SizedBox(height: 12),
          percolateTiles(context, child),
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
) => percolateGroups(context, title, [(null, choices)]);

/// The same in groups, each under a word saying what it is about, or just
/// set apart. A group with nothing in it is left out.
Future<void> percolateGroups(
  BuildContext context,
  String title,
  List<(String?, List<PercolateDo>)> groups, {
  List<(IconData, String, VoidCallback)> top = const [],
}) => percolateSheet<void>(context, (context) {
  final shown = [
    for (final g in groups)
      if (g.$2.isNotEmpty) g,
  ];
  return PercolateSheet(
    title: title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // what is used most, side by side
        if (top.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (icon, label, go) in top)
                  Expanded(
                    child: PercolateControl(
                      icon: icon,
                      label: label,
                      onTap: () {
                        Navigator.pop(context);
                        go();
                      },
                    ),
                  ),
              ],
            ),
          ),
        for (final (i, (name, choices)) in shown.indexed) ...[
          if (name != null)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 14, bottom: 2),
              child: Semantics(
                header: true,
                child: Text(name, style: percolateSoft(context)),
              ),
            )
          else if (i > 0)
            const Divider(),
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
      ],
    ),
  );
});

/// A list of choices from the bottom of the screen; null when dismissed.
Future<T?> percolatePick<T>(
  BuildContext context,
  List<(T, String)> choices, {
  T? current,
  String? title,
}) => percolateSheet<T>(
  context,
  (context) => _Pick<T>(choices: choices, current: current, title: title),
);

/// A list to pick one from, with a search over it once it is long.
class _Pick<T> extends StatefulWidget {
  const _Pick({required this.choices, this.current, this.title});

  final List<(T, String)> choices;
  final T? current;
  final String? title;

  @override
  State<_Pick<T>> createState() => _PickState<T>();
}

class _PickState<T> extends State<_Pick<T>> {
  var _words = '';

  @override
  Widget build(BuildContext context) {
    final searching = widget.choices.length > 8;
    final wanted = _words.toLowerCase().split(' ');
    final found = [
      for (final c in widget.choices)
        if (wanted.every(c.$2.toLowerCase().contains)) c,
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        children: [
          if (widget.title != null) ...[
            PercolateSheetTitle(widget.title!),
            const SizedBox(height: 12),
          ],
          if (searching) ...[
            TextField(
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: context.l10n.percolateSearch,
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _words = v.trim()),
            ),
            const SizedBox(height: 8),
          ],
          if (found.isEmpty) PercolateNote(context.l10n.percolateNoMatches),
          for (final (value, label) in found)
            PercolateRow(
              title: label,
              bold: value == widget.current,
              trailing: value == widget.current
                  ? const Icon(Icons.check)
                  : null,
              onTap: () => Navigator.pop(context, value),
            ),
        ],
      ),
    );
  }
}

/// Says that a circle's checkpoint has been reached.
Future<void> percolateAtCheckpoint(BuildContext context, String label) =>
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.percolateCheckpointReachedTitle),
        content: Text(label),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      ),
    );
