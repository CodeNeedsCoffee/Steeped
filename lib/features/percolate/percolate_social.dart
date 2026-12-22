import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';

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
    ),
    builder: (context, data, act) {
      final (friends, discoverable, sharing, invites) = data;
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

/// One circle's posts.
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
        child: _Loaded<List<PercolatePost>>(
          load: () => api.posts(circle.id),
          builder: (context, posts, act) => Column(
            children: [
              Expanded(
                child: ListView(
                  reverse: true,
                  children: [
                    if (posts.isEmpty)
                      ListTile(title: Text(l10n.percolateNoPosts)),
                    for (final p in posts)
                      ListTile(
                        title: Text(p.body),
                        subtitle: Text(p.author),
                        trailing: p.mine
                            ? IconButton(
                                tooltip: l10n.percolateRemove,
                                icon: const Icon(Icons.close),
                                onPressed: () =>
                                    act(() => api.deletePost(p.id)),
                              )
                            : null,
                      ),
                  ],
                ),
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
                          await api.post(circle.id, body);
                          _text.clear();
                        });
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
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
              for (final r in reviews) _ReviewTile(r),
            ],
          );
        },
      ),
    ),
  );
}

class _ReviewTile extends StatefulWidget {
  const _ReviewTile(this.review);
  final PercolateReview review;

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
