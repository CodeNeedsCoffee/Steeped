import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_moderation.dart';

/// Loads something from the server, shows problems, and reloads after a change.
class _Loaded<T> extends StatefulWidget {
  const _Loaded({required this.load, required this.builder, super.key});

  final Future<T> Function() load;

  /// [act] runs a change and then loads again.
  final Widget Function(
    BuildContext context,
    T data,
    Future<void> Function(Future<void> Function()) act,
  )
  builder;

  @override
  State<_Loaded<T>> createState() => _LoadedState<T>();
}

class _LoadedState<T> extends State<_Loaded<T>> {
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
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        Expanded(
          child: data == null
              ? Center(
                  child: _error == null
                      ? const CircularProgressIndicator()
                      : TextButton(
                          onPressed: () => _run(null),
                          child: Text(context.l10n.retry),
                        ),
                )
              : RefreshIndicator(
                  onRefresh: () => _run(null),
                  child: widget.builder(context, data, _run),
                ),
        ),
      ],
    );
  }
}

/// One line of text from a dialog, or null when cancelled or left empty.
Future<String?> _ask(BuildContext context, String label) async {
  var text = '';
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: TextField(
        autofocus: true,
        decoration: InputDecoration(labelText: label),
        onChanged: (v) => text = v,
        onSubmitted: (_) => Navigator.pop(context, true),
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

typedef _Friends = (
  List<PercolateFriend>,
  bool,
  Set<String>,
  List<(String, String, String)>,
  List<PercolateTandem>,
  List<(String, String)>,
);

/// Friends, circles and wish lists.
class PercolateTogether extends StatelessWidget {
  const PercolateTogether({required this.api, this.onJoinJam, super.key});

  final PercolateApi api;

  /// Joins a listen-together session: (session, book).
  final Future<void> Function(String, String)? onJoinJam;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Column(
      children: [
        TabBar(
          tabs: [
            Tab(text: context.l10n.percolateFriends),
            Tab(text: context.l10n.percolateCircles),
            Tab(text: context.l10n.percolateWishes),
          ],
        ),
        Expanded(
          child: TabBarView(children: [_friends(), _circles(), _wishes()]),
        ),
      ],
    ),
  );

  Widget _friends() => _Loaded<_Friends>(
    load: () async => (
      await api.friends(),
      await api.discoverable(),
      await api.sharingWith(),
      await api.jamInvites(),
      await api.tandems(),
      await api.blocked(),
    ),
    builder: (context, data, act) {
      final (friends, discoverable, sharing, invites, tandems, blocked) = data;
      final l10n = context.l10n;
      return ListView(
        children: [
          for (final (jam, book, host) in invites)
            ListTile(
              leading: const Icon(Icons.podcasts),
              title: Text(l10n.percolateInvitedYou(host)),
              trailing: TextButton(
                onPressed: () => onJoinJam?.call(jam, book),
                child: Text(l10n.percolateJoin),
              ),
            ),
          for (final t in tandems) ...[
            ListTile(
              leading: const Icon(Icons.menu_book),
              title: Text(t.title),
              subtitle: Text(
                t.invited
                    ? l10n.percolateReadInvite
                    : l10n.percolateReadingTogether,
              ),
              trailing: Wrap(
                children: [
                  if (t.invited)
                    TextButton(
                      onPressed: () => act(() async {
                        final mine = (await api.books())
                            .where((b) => b.workId == t.workId)
                            .firstOrNull;
                        if (mine == null) {
                          throw PercolateException(l10n.percolateNotYourBook);
                        }
                        await api.acceptTandem(t.id, mine.id);
                      }),
                      child: Text(l10n.percolateAccept),
                    ),
                  IconButton(
                    tooltip: l10n.percolateLeave,
                    icon: const Icon(Icons.close),
                    onPressed: () => act(() => api.leaveTandem(t.id)),
                  ),
                ],
              ),
            ),
            if (!t.invited)
              for (final (name, percent, joined) in t.readers)
                ListTile(
                  dense: true,
                  title: Text(joined ? name : l10n.percolateInvited(name)),
                  subtitle: LinearProgressIndicator(value: percent / 100),
                  trailing: Text(l10n.percolatePercent(percent.round())),
                ),
          ],
          SwitchListTile(
            title: Text(l10n.percolateDiscoverable),
            value: discoverable,
            onChanged: (v) => act(() => api.setDiscoverable(v)),
          ),
          ListTile(
            leading: const Icon(Icons.add),
            title: Text(l10n.percolateFindFriend),
            onTap: () async {
              final name = await _ask(context, l10n.percolateFindFriend);
              if (name == null || !context.mounted) return;
              final messenger = ScaffoldMessenger.of(context);
              await act(() async {
                final id = await api.findPerson(name.toLowerCase());
                if (id == null) {
                  throw PercolateException(l10n.percolatePersonNotFound);
                }
                await api.requestFriend(id);
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.percolateRequestSent)),
                );
              });
            },
          ),
          if (friends.isEmpty) ListTile(title: Text(l10n.percolateNoFriends)),
          for (final f in friends) ...[
            ListTile(
              title: Text(f.name),
              subtitle: f.accepted
                  ? null
                  : Text(
                      f.askedByMe
                          ? l10n.percolateWaiting
                          : l10n.percolateWantsFriend,
                    ),
              trailing: Wrap(
                children: [
                  if (!f.accepted && !f.askedByMe)
                    TextButton(
                      onPressed: () => act(() => api.requestFriend(f.id)),
                      child: Text(l10n.percolateAccept),
                    ),
                  TextButton(
                    onPressed: () => act(() => api.removeFriend(f.id)),
                    child: Text(l10n.percolateDecline),
                  ),
                ],
              ),
            ),
            if (f.accepted)
              SwitchListTile(
                dense: true,
                title: Text(l10n.percolateShareBooks),
                value: sharing.contains(f.id),
                onChanged: (v) => act(() => api.setSharing(f.id, on: v)),
              ),
          ],
          for (final (id, name) in blocked)
            ListTile(
              title: Text(
                name.isEmpty ? l10n.percolateBlockedPerson : name,
              ),
              subtitle: Text(l10n.percolateBlocked),
              trailing: TextButton(
                onPressed: () => act(() => api.unblock(id)),
                child: Text(l10n.percolateUnblock),
              ),
            ),
        ],
      );
    },
  );

  Widget _circles() => _Loaded<List<PercolateCircle>>(
    load: api.circles,
    builder: (context, circles, act) {
      final l10n = context.l10n;
      return ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.add),
            title: Text(l10n.percolateNewCircle),
            onTap: () async {
              final made = await showDialog<(String, bool)>(
                context: context,
                builder: (_) => const _NewCircle(),
              );
              if (made == null) return;
              await act(() => api.createCircle(made.$1, open: made.$2));
            },
          ),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(l10n.percolateJoinByCode),
            onTap: () async {
              final code = await _ask(context, l10n.percolateInvite);
              if (code != null) await act(() => api.joinByCode(code));
            },
          ),
          if (circles.isEmpty) ListTile(title: Text(l10n.percolateNoCircles)),
          for (final c in circles)
            ListTile(
              title: Text(c.name),
              trailing: c.joined
                  ? null
                  : TextButton(
                      onPressed: () => act(() => api.joinCircle(c.id)),
                      child: Text(l10n.percolateJoin),
                    ),
              onTap: c.joined
                  ? () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              PercolateCircleScreen(api: api, circle: c),
                        ),
                      );
                      await act(() async {});
                    }
                  : null,
            ),
        ],
      );
    },
  );

  Widget _wishes() => _Loaded<List<PercolateWish>>(
    load: api.wishes,
    builder: (context, wishes, act) {
      final l10n = context.l10n;
      final formats = _formats(l10n);
      return ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.add),
            title: Text(l10n.percolateAdd),
            onTap: () async {
              final wish = await showDialog<(String, String, String, bool)>(
                context: context,
                builder: (_) => const _NewWish(),
              );
              if (wish == null) return;
              await act(
                () => api.addWish(
                  title: wish.$1,
                  author: wish.$2,
                  format: wish.$3,
                  shared: wish.$4,
                ),
              );
            },
          ),
          if (wishes.isEmpty) ListTile(title: Text(l10n.percolateNoWishes)),
          for (final w in wishes)
            ListTile(
              title: Text(
                w.title,
                style: w.got
                    ? const TextStyle(decoration: TextDecoration.lineThrough)
                    : null,
              ),
              subtitle: Text(
                [
                  if (w.author.isNotEmpty) w.author,
                  formats[w.format] ?? w.format,
                  if (w.owner != null) w.owner!,
                ].join(' · '),
              ),
              trailing: w.owner != null
                  ? null
                  : Wrap(
                      children: [
                        Checkbox(
                          value: w.got,
                          semanticLabel: l10n.percolateGot,
                          onChanged: (v) =>
                              act(() => api.markWish(w.id, got: v ?? false)),
                        ),
                        IconButton(
                          tooltip: l10n.percolateRemove,
                          icon: const Icon(Icons.close),
                          onPressed: () => act(() => api.deleteWish(w.id)),
                        ),
                      ],
                    ),
            ),
        ],
      );
    },
  );
}

Map<String, String> _formats(AppLocalizations l10n) => {
  'audiobook': l10n.percolateAudiobook,
  'ebook': l10n.percolateEbook,
  'print': l10n.percolatePrint,
  'comic': l10n.percolateComic,
};

class _NewCircle extends StatefulWidget {
  const _NewCircle();

  @override
  State<_NewCircle> createState() => _NewCircleState();
}

class _NewCircleState extends State<_NewCircle> {
  var _name = '';
  var _open = true;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.l10n.percolateNewCircle),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          autofocus: true,
          maxLength: 100,
          decoration: InputDecoration(
            labelText: context.l10n.percolateCircleName,
          ),
          onChanged: (v) => _name = v,
        ),
        SwitchListTile(
          title: Text(context.l10n.percolateOpenCircle),
          value: _open,
          onChanged: (v) => setState(() => _open = v),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
      ),
      TextButton(
        onPressed: () {
          if (_name.trim().isNotEmpty) {
            Navigator.pop(context, (_name.trim(), _open));
          }
        },
        child: Text(context.l10n.percolateAdd),
      ),
    ],
  );
}

class _NewWish extends StatefulWidget {
  const _NewWish();

  @override
  State<_NewWish> createState() => _NewWishState();
}

class _NewWishState extends State<_NewWish> {
  var _title = '';
  var _author = '';
  var _format = 'audiobook';
  var _shared = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              autofocus: true,
              maxLength: 500,
              decoration: InputDecoration(labelText: l10n.percolateWishTitle),
              onChanged: (v) => _title = v,
            ),
            TextField(
              decoration: InputDecoration(labelText: l10n.percolateWishAuthor),
              onChanged: (v) => _author = v,
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final f in _formats(l10n).entries)
                  ChoiceChip(
                    label: Text(f.value),
                    selected: _format == f.key,
                    onSelected: (_) => setState(() => _format = f.key),
                  ),
              ],
            ),
            SwitchListTile(
              title: Text(l10n.percolateShareWish),
              value: _shared,
              onChanged: (v) => setState(() => _shared = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        TextButton(
          onPressed: () {
            if (_title.trim().isNotEmpty) {
              Navigator.pop(context, (
                _title.trim(),
                _author.trim(),
                _format,
                _shared,
              ));
            }
          },
          child: Text(l10n.percolateAdd),
        ),
      ],
    );
  }
}

typedef _Circle = (
  List<PercolatePost>,
  (String, String)?,
  List<(String, String, double)>,
  double,
);

/// One circle: its book, checkpoints and posts.
class PercolateCircleScreen extends StatefulWidget {
  const PercolateCircleScreen({
    required this.api,
    required this.circle,
    super.key,
  });

  final PercolateApi api;
  final PercolateCircle circle;

  @override
  State<PercolateCircleScreen> createState() => _PercolateCircleScreenState();
}

class _PercolateCircleScreenState extends State<PercolateCircleScreen> {
  final _text = TextEditingController();

  /// Posts whose spoiler warning was tapped through.
  final _revealed = <String>{};

  /// Whether the next post is hidden until readers get as far as I am.
  bool _spoiler = false;

  Future<_Circle> _load() async {
    final api = widget.api;
    final id = widget.circle.id;
    final book = await api.circleBook(id);
    return (
      await api.posts(id),
      book,
      book == null
          ? const <(String, String, double)>[]
          : await api.checkpoints(id, book.$1),
      book == null ? 0.0 : await api.myPercent(book.$1),
    );
  }

  Future<void> _pickBook(
    Future<void> Function(Future<void> Function()) act,
  ) async {
    var books = const <PercolateBook>[];
    await act(() async {
      books = [
        for (final b in await widget.api.books())
          if (b.workId != null) b,
      ];
    });
    if (!mounted) return;
    final work = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          for (final b in books)
            ListTile(
              title: Text(b.title),
              onTap: () => Navigator.pop(context, b.workId),
            ),
        ],
      ),
    );
    if (work == null) return;
    await act(() => widget.api.setCircleBook(widget.circle.id, work));
  }

  Future<void> _addCheckpoint(
    String work,
    Future<void> Function(Future<void> Function()) act,
  ) async {
    final l10n = context.l10n;
    final label = await _ask(context, l10n.percolateCheckpointName);
    if (label == null || !mounted) return;
    final percent = double.tryParse(
      await _ask(context, l10n.percolateCheckpointAt) ?? '',
    );
    if (percent == null) return;
    await act(
      () => widget.api.addCheckpoint(widget.circle.id, work, label, percent),
    );
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _close(Future<void> Function() change) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await change();
      navigator.pop();
    } on PercolateException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _invite() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final code = await widget.api.circleInvite(widget.circle.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.l10n.percolateInvite),
          content: SelectableText(code),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).okButtonLabel),
            ),
          ],
        ),
      );
    } on PercolateException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final circle = widget.circle;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(circle.name),
        actions: [
          PopupMenuButton<void>(
            itemBuilder: (_) => [
              if (circle.owned) ...[
                PopupMenuItem(
                  onTap: _invite,
                  child: Text(l10n.percolateInviteCode),
                ),
                PopupMenuItem(
                  onTap: () => _close(() => api.deleteCircle(circle.id)),
                  child: Text(l10n.percolateDeleteCircle),
                ),
              ] else
                PopupMenuItem(
                  onTap: () => _close(() => api.leaveCircle(circle.id)),
                  child: Text(l10n.percolateLeave),
                ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: _Loaded<_Circle>(
          load: _load,
          builder: (context, data, act) {
            final (posts, book, marks, mine) = data;
            return Column(
              children: [
                if (circle.owned || book != null)
                  ListTile(
                    leading: const Icon(Icons.menu_book),
                    title: Text(book?.$2 ?? l10n.percolatePickBook),
                    subtitle: book == null
                        ? null
                        : Text(l10n.percolatePercent(mine.round())),
                    onTap: circle.owned ? () => _pickBook(act) : null,
                    trailing: circle.owned && book != null
                        ? IconButton(
                            tooltip: l10n.percolateAddCheckpoint,
                            icon: const Icon(Icons.add),
                            onPressed: () => _addCheckpoint(book.$1, act),
                          )
                        : null,
                  ),
                for (final (id, label, percent) in marks)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      mine >= percent
                          ? Icons.check_circle
                          : Icons.circle_outlined,
                    ),
                    title: Text(label),
                    subtitle: Text(l10n.percolatePercent(percent.round())),
                    trailing: circle.owned
                        ? IconButton(
                            tooltip: l10n.percolateRemove,
                            icon: const Icon(Icons.close),
                            onPressed: () =>
                                act(() => api.removeCheckpoint(id)),
                          )
                        : null,
                  ),
                Expanded(
                  child: ListView(
                    reverse: true,
                    children: [
                      if (posts.isEmpty)
                        ListTile(title: Text(l10n.percolateNoPosts)),
                      for (final p in posts)
                        ListTile(
                          title: Text(
                            p.mine ||
                                    (p.spoilerAt ?? 0) <= mine ||
                                    _revealed.contains(p.id)
                                ? p.body
                                : l10n.percolateHiddenPost(
                                    p.spoilerAt!.round(),
                                  ),
                          ),
                          subtitle: Text(p.author),
                          onTap: () => setState(() => _revealed.add(p.id)),
                          trailing: p.mine
                              ? IconButton(
                                  tooltip: l10n.percolateRemove,
                                  icon: const Icon(Icons.close),
                                  onPressed: () =>
                                      act(() => api.deletePost(p.id)),
                                )
                              : PercolateModerationMenu(
                                  api: api,
                                  kind: 'post',
                                  subject: p.id,
                                  authorId: p.authorId,
                                  author: p.author,
                                  onBlocked: () => act(() async {}),
                                ),
                        ),
                    ],
                  ),
                ),
                if (book != null)
                  SwitchListTile(
                    dense: true,
                    title: Text(l10n.percolateHideUntil),
                    value: _spoiler,
                    onChanged: (v) => setState(() => _spoiler = v),
                  ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: TextField(
                    controller: _text,
                    maxLength: 10000,
                    maxLines: 4,
                    minLines: 1,
                    decoration: InputDecoration(
                      labelText: l10n.percolatePost,
                      counterText: '',
                      suffixIcon: IconButton(
                        tooltip: l10n.percolateSend,
                        icon: const Icon(Icons.check),
                        onPressed: () {
                          final body = _text.text.trim();
                          if (body.isEmpty) return;
                          act(() async {
                            await api.post(
                              circle.id,
                              body,
                              spoilerAt: _spoiler ? mine : null,
                            );
                            _text.clear();
                          });
                        },
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Everyone's reviews of a story, and writing your own.
class PercolateReviewsScreen extends StatelessWidget {
  const PercolateReviewsScreen({
    required this.api,
    required this.book,
    super.key,
  });

  final PercolateApi api;
  final PercolateBook book;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(book.title)),
    body: SafeArea(
      child: _Loaded<List<PercolateReview>>(
        load: () => api.reviews(book.workId!),
        builder: (context, reviews, act) {
          final l10n = context.l10n;
          final mine = reviews.where((r) => r.mine).firstOrNull;
          return ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.bookmark_border),
                title: Text(l10n.percolateYourReview),
                onTap: () async {
                  final made = await showDialog<(double, String, bool, bool)>(
                    context: context,
                    builder: (_) => _WriteReview(mine),
                  );
                  if (made == null) return;
                  await act(
                    () => api.saveReview(
                      book.workId!,
                      rating: made.$1,
                      body: made.$2,
                      spoiler: made.$3,
                      scope: made.$4 ? 'friends' : 'public',
                    ),
                  );
                },
              ),
              if (reviews.isEmpty)
                ListTile(title: Text(l10n.percolateNoReviews)),
              for (final r in reviews)
                _ReviewTile(
                  r,
                  menu: r.mine
                      ? null
                      : PercolateModerationMenu(
                          api: api,
                          kind: 'review',
                          subject: r.id,
                          authorId: r.authorId,
                          author: r.author,
                          onBlocked: () => act(() async {}),
                        ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _ReviewTile extends StatefulWidget {
  const _ReviewTile(this.review, {this.menu});
  final PercolateReview review;
  final Widget? menu;

  @override
  State<_ReviewTile> createState() => _ReviewTileState();
}

class _ReviewTileState extends State<_ReviewTile> {
  var _shown = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.review;
    final hidden = r.spoiler && !r.mine && !_shown;
    return ListTile(
      title: Text(
        '${r.author} · ${context.l10n.percolateRating(r.rating.toString())}',
      ),
      subtitle: r.body.isEmpty
          ? null
          : Text(hidden ? context.l10n.percolateShowSpoiler : r.body),
      onTap: hidden ? () => setState(() => _shown = true) : null,
      trailing: widget.menu,
    );
  }
}

class _WriteReview extends StatefulWidget {
  const _WriteReview(this.current);
  final PercolateReview? current;

  @override
  State<_WriteReview> createState() => _WriteReviewState();
}

class _WriteReviewState extends State<_WriteReview> {
  late var _rating = widget.current?.rating ?? 4.0;
  late var _spoiler = widget.current?.spoiler ?? false;
  late var _friends = widget.current?.scope == 'friends';
  late final _body = TextEditingController(text: widget.current?.body);

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.percolateRating(_rating.toString())),
            Slider(
              value: _rating,
              min: 0.5,
              max: 5,
              divisions: 9,
              onChanged: (v) => setState(() => _rating = v),
            ),
            TextField(
              controller: _body,
              maxLines: 6,
              minLines: 3,
              decoration: InputDecoration(labelText: l10n.percolateReviewText),
            ),
            SwitchListTile(
              title: Text(l10n.percolateSpoiler),
              value: _spoiler,
              onChanged: (v) => setState(() => _spoiler = v),
            ),
            SwitchListTile(
              title: Text(l10n.percolateFriendsOnly),
              value: _friends,
              onChanged: (v) => setState(() => _friends = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, (
            _rating,
            _body.text.trim(),
            _spoiler,
            _friends,
          )),
          child: Text(l10n.percolateSave),
        ),
      ],
    );
  }
}
