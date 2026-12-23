import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import 'percolate_actions.dart';
import 'percolate_api.dart';
import 'percolate_circles.dart';
import 'percolate_moderation.dart';
import 'percolate_releases.dart';
import 'percolate_shelves.dart';
import 'percolate_widgets.dart';

/// A circle with the book it is reading.
typedef _Reading = ({
  PercolateCircle circle,
  (String, String)? book,
  double percent,
  DateTime? ends,
});

typedef _Together = ({
  List<_Reading> circles,
  List<PercolateFriend> friends,
  Set<String> sharing,
  List<(String, String, String)> invites,
  List<PercolateTandem> tandems,
  List<(String, String)> blocked,
  Map<String, int> fresh,
  List<PercolateListening> listening,
});

typedef _Act = Future<void> Function(Future<void> Function());

/// Circles and friends.
class PercolateTogether extends StatefulWidget {
  const PercolateTogether({
    required this.api,
    this.onJoinJam,
    this.books = const [],
    super.key,
  });

  final PercolateApi api;

  /// My library, for the covers of what circles read.
  final List<PercolateBook> books;

  /// Joins a listen-together session: (session, book).
  final Future<void> Function(String, String)? onJoinJam;

  @override
  State<PercolateTogether> createState() => PercolateTogetherState();
}

class PercolateTogetherState extends State<PercolateTogether> {
  bool _onFriends = false;
  _Act? _act;

  PercolateApi get api => widget.api;

  Future<_Together> _load() async {
    final circles = await api.circles();
    // an older server has neither of these
    Future<T> extra<T>(Future<T> Function() read, T none) async {
      try {
        return await read();
      } on PercolateException {
        return none;
      }
    }

    return (
      circles: await Future.wait([
        for (final c in circles)
          () async {
            final book = c.joined ? await api.circleBook(c.id) : null;
            return (
              circle: c,
              book: book,
              percent: book == null ? 0.0 : await api.myPercent(book.$1),
              ends: book == null ? null : (await api.circleDates(c.id)).$2,
            );
          }(),
      ]),
      friends: await api.friends(),
      sharing: await api.sharingWith(),
      invites: await api.jamInvites(),
      tandems: await api.tandems(),
      blocked: await api.blocked(),
      fresh: await extra(api.newPosts, const <String, int>{}),
      listening: await extra(
        api.friendsListening,
        const <PercolateListening>[],
      ),
    );
  }

  /// Turns to friends, or back to circles.
  void showFriends(bool on) => setState(() => _onFriends = on);

  /// The "+" in the bar.
  void add() {
    final l10n = context.l10n;
    unawaited(
      percolateMenu(context, l10n.percolateAdd, [
        (l10n.percolateNewCircle, _newCircle),
        (l10n.percolateJoinByCode, _joinByCode),
        (l10n.percolateAddFriend, _addFriend),
      ]),
    );
  }

  Future<void> _newCircle() async {
    final made = await percolateSheet<(String, bool)>(
      context,
      (_) => const _NewCircle(),
    );
    if (made == null) return;
    await _act?.call(() => api.createCircle(made.$1, open: made.$2));
  }

  Future<void> _joinByCode() async {
    final code = await percolateAsk(context, context.l10n.percolateInviteAsk);
    if (code == null) return;
    await _act?.call(() async {
      final id = await api.joinByCode(code);
      if (mounted) await percolateOfferProgress(context, api, id);
    });
  }

  Future<void> _addFriend() async {
    final l10n = context.l10n;
    final name = await percolateAsk(context, l10n.percolateFindFriend);
    if (name == null) return;
    await _act?.call(() async {
      final id = await api.findPerson(name.toLowerCase());
      if (id == null) throw PercolateException(l10n.percolatePersonNotFound);
      await api.requestFriend(id);
      if (mounted) percolateSay(context, l10n.percolateRequestSent);
    });
  }

  @override
  Widget build(BuildContext context) => PercolateLoaded<_Together>(
    load: _load,
    builder: (context, data, act) {
      _act = act;
      final l10n = context.l10n;
      final wide =
          MediaQuery.sizeOf(context).width >= percolateWide &&
          !percolateLargeText(context);
      final circles = _circles(context, data, act);
      final friends = _friends(context, data, act);
      return ListView(
        padding:
            MediaQuery.paddingOf(context) +
            const EdgeInsets.only(top: 12, bottom: 24),
        children: [
          if (MediaQuery.sizeOf(context).width >= percolateWide)
            PercolatePageTitle(
              l10n.percolateTogether,
              action: l10n.percolateAdd,
              onAction: add,
            ),
          for (final friend in data.listening)
            _Live(
              text: l10n.percolateIsListening(friend.name, friend.title),
              action: l10n.percolateJoin,
              onAction: () => act(() async {
                final (jam, book) = await api.joinListener(friend.userId);
                await widget.onJoinJam?.call(jam, book);
              }),
            ),
          for (final (jam, book, host) in data.invites)
            _Live(
              text: l10n.percolateInvitedYou(host),
              action: l10n.percolateJoin,
              onAction: () => widget.onJoinJam?.call(jam, book),
            ),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (title, side) in [
                  (l10n.percolateCircles, circles),
                  (l10n.percolateFriends, friends),
                ])
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PercolateHeading(
                          title,
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        ),
                        ...side,
                      ],
                    ),
                  ),
              ],
            )
          else ...[
            PercolateSeg(
              values: [
                (false, l10n.percolateCircles),
                (true, l10n.percolateFriends),
              ],
              selected: _onFriends,
              onSelected: (v) => setState(() => _onFriends = v),
            ),
            ..._onFriends ? friends : circles,
          ],
        ],
      );
    },
  );

  PercolateBook? _mine(String? work) => work == null
      ? null
      : widget.books.where((b) => b.workId == work).firstOrNull;

  List<Widget> _circles(BuildContext context, _Together data, _Act act) {
    final l10n = context.l10n;
    final dates = MaterialLocalizations.of(context);
    if (data.circles.isEmpty) {
      return [
        PercolateWelcome(
          title: l10n.percolateReadWithSomeone,
          body: l10n.percolateReadWithSomeoneBody,
          action: l10n.percolateNewCircle,
          onAction: _newCircle,
          other: l10n.percolateAddFriend,
          onOther: _addFriend,
        ),
      ];
    }
    return [
      for (final (:circle, :book, :percent, :ends) in data.circles)
        PercolateCard(
          onTap: !circle.joined
              ? null
              : () async {
                  await percolateOpen(
                    context,
                    PercolateCircleScreen(
                      api: api,
                      circle: circle,
                      books: widget.books,
                    ),
                  );
                  await act(() async {});
                },
          child: Row(
            children: [
              PercolateThumb(
                size: 56,
                child: switch (_mine(book?.$1)) {
                  final b? => PercolateCover(api: api, book: b, label: false),
                  _ => PercolateNoCover(
                    title: book?.$2 ?? circle.name,
                    label: false,
                  ),
                },
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Builder(
                  builder: (context) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        circle.name,
                        style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (circle.joined)
                        Text(
                          book == null
                              ? switch (data.fresh[circle.id]) {
                                  final n? => l10n.percolateNewPosts(n),
                                  null => l10n.percolateNoCircleBook,
                                }
                              : [
                                  book.$2,
                                  if (data.fresh[circle.id] case final n?)
                                    l10n.percolateNewPosts(n)
                                  else if (ends != null)
                                    l10n.percolateEnds(
                                      dates.formatShortMonthDay(ends),
                                    ),
                                ].join(', '),
                          style: percolateSoft(context),
                        ),
                      if (book != null) ...[
                        const SizedBox(height: 6),
                        PercolateProgress(percent),
                      ],
                    ],
                  ),
                ),
              ),
              if (!circle.joined)
                TextButton(
                  onPressed: () => act(() async {
                    await api.joinCircle(circle.id);
                    if (context.mounted) {
                      await percolateOfferProgress(context, api, circle.id);
                    }
                  }),
                  child: Text(l10n.percolateJoin),
                ),
            ],
          ),
        ),
    ];
  }

  List<Widget> _friends(BuildContext context, _Together data, _Act act) {
    final l10n = context.l10n;
    Widget button(String label, Future<void> Function() go) =>
        TextButton(onPressed: () => act(go), child: Text(label));
    return [
      if (data.friends.isEmpty)
        PercolateWelcome(
          title: l10n.percolateNoFriends,
          body: l10n.percolateNoFriendsBody,
          action: l10n.percolateAddFriend,
          onAction: _addFriend,
        ),
      if (data.friends.isEmpty) const SizedBox(height: 16),
      PercolateRows(
        children: [
          for (final t in data.tandems)
            PercolateRow(
              leading: PercolateThumb(
                size: 40,
                child: switch (_mine(t.workId)) {
                  final b? => PercolateCover(api: api, book: b, label: false),
                  _ => PercolateNoCover(title: t.title, label: false),
                },
              ),
              title: t.title,
              subtitle: t.invited
                  ? l10n.percolateReadInvite
                  : [
                      for (final (name, percent, joined) in t.readers)
                        joined
                            ? '$name ${l10n.percolatePercent(percent.round())}'
                            : l10n.percolateInvited(name),
                    ].join(', '),
              trailing: t.invited
                  ? button(l10n.percolateAccept, () async {
                      final mine = (await api.books())
                          .where((b) => b.workId == t.workId)
                          .firstOrNull;
                      if (mine == null) {
                        throw PercolateException(l10n.percolateNotYourBook);
                      }
                      await api.acceptTandem(t.id, mine.id);
                    })
                  : IconButton(
                      tooltip: l10n.percolateLeave,
                      icon: const Icon(Icons.close),
                      onPressed: () => act(() => api.leaveTandem(t.id)),
                    ),
            ),
          for (final f in data.friends)
            PercolateRow(
              leading: PercolateAvatar(f.name),
              title: f.name,
              subtitle: f.accepted
                  ? null
                  : f.askedByMe
                  ? l10n.percolateWaiting
                  : l10n.percolateWantsFriend,
              onTap: !f.accepted
                  ? null
                  : () => percolateOpen(
                      context,
                      PercolateProfileScreen(
                        api: api,
                        person: f.id,
                        name: f.name,
                      ),
                    ),
              trailing: Wrap(
                alignment: WrapAlignment.end,
                children: [
                  if (!f.accepted && !f.askedByMe)
                    button(l10n.percolateAccept, () => api.requestFriend(f.id)),
                  IconButton(
                    tooltip: l10n.percolateMore,
                    icon: const Icon(Icons.more_vert),
                    onPressed: () => percolateMenu(context, f.name, [
                      if (f.accepted)
                        (
                          '${l10n.percolateShareBooks}: '
                              '${data.sharing.contains(f.id) ? l10n.percolateOn : l10n.percolateOff}',
                          () => act(
                            () => api.setSharing(
                              f.id,
                              on: !data.sharing.contains(f.id),
                            ),
                          ),
                        ),
                      (
                        f.accepted || f.askedByMe
                            ? l10n.percolateDecline
                            : l10n.percolateRefuse,
                        () => act(() => api.removeFriend(f.id)),
                      ),
                    ]),
                  ),
                ],
              ),
            ),
          PercolateRow(
            title: l10n.percolateWishes,
            subtitle: l10n.percolateWishesBody,
            onTap: () =>
                percolateOpen(context, PercolateWishesScreen(api: api)),
          ),
          for (final (id, name) in data.blocked)
            PercolateRow(
              title: name.isEmpty ? l10n.percolateBlockedPerson : name,
              subtitle: l10n.percolateBlocked,
              trailing: button(l10n.percolateUnblock, () => api.unblock(id)),
            ),
        ],
      ),
    ];
  }
}

/// Something going on right now.
class _Live extends StatelessWidget {
  const _Live({
    required this.text,
    required this.action,
    required this.onAction,
  });

  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => PercolateCard(
    outlined: true,
    padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
    child: Row(
      children: [
        Expanded(child: Text(text)),
        TextButton(onPressed: onAction, child: Text(action)),
      ],
    ),
  );
}

/// What I wish for, and what friends do.
class PercolateWishesScreen extends StatelessWidget {
  const PercolateWishesScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<List<PercolateWish>>(
      title: l10n.percolateWishes,
      load: api.wishes,
      builder: (context, wishes, act) => [
        if (wishes.isEmpty) PercolateNote(l10n.percolateNoWishes),
        PercolateRows(
          children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(l10n.percolateAdd),
              onTap: () async {
                final wish =
                    await percolateSheet<(String, String, String, bool)>(
                      context,
                      (_) => const _NewWish(),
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
            for (final w in wishes)
              PercolateRow(
                leading: w.owner == null
                    ? null
                    : PercolateAvatar(w.owner!, size: 32),
                title: w.title,
                struck: w.got,
                subtitle: [
                  if (w.author.isNotEmpty) w.author,
                  percolateFormat(l10n, w.format),
                  if (w.owner != null) w.owner!,
                ].join(', '),
                trailing: w.owner != null
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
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
        ),
      ],
    );
  }
}

class _NewCircle extends StatefulWidget {
  const _NewCircle();

  @override
  State<_NewCircle> createState() => _NewCircleState();
}

class _NewCircleState extends State<_NewCircle> {
  var _name = '';
  var _open = true;

  @override
  Widget build(BuildContext context) => PercolateSheet(
    title: context.l10n.percolateNewCircle,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          autofocus: true,
          maxLength: 100,
          decoration: InputDecoration(
            labelText: context.l10n.percolateCircleName,
            counterText: '',
          ),
          onChanged: (v) => setState(() => _name = v),
        ),
        SwitchListTile(
          title: Text(context.l10n.percolateOpenCircle),
          value: _open,
          onChanged: (v) => setState(() => _open = v),
        ),
        const SizedBox(height: 12),
        PercolateMainButton(
          label: context.l10n.percolateAdd,
          onPressed: _name.trim().isEmpty
              ? null
              : () => Navigator.pop(context, (_name.trim(), _open)),
        ),
      ],
    ),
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
    return PercolateSheet(
      title: l10n.percolateNewWish,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            autofocus: true,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: l10n.percolateWishTitle,
              counterText: '',
            ),
            onChanged: (v) => setState(() => _title = v),
          ),
          const SizedBox(height: 8),
          TextField(
            decoration: InputDecoration(labelText: l10n.percolateWishAuthor),
            onChanged: (v) => _author = v,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final f in const ['audiobook', 'ebook', 'print', 'comic'])
                PercolateChip(
                  label: percolateFormat(l10n, f),
                  selected: _format == f,
                  onSelected: (_) => setState(() => _format = f),
                ),
            ],
          ),
          SwitchListTile(
            title: Text(l10n.percolateShareWish),
            value: _shared,
            onChanged: (v) => setState(() => _shared = v),
          ),
          const SizedBox(height: 12),
          PercolateMainButton(
            label: l10n.percolateAdd,
            onPressed: _title.trim().isEmpty
                ? null
                : () => Navigator.pop(context, (
                    _title.trim(),
                    _author.trim(),
                    _format,
                    _shared,
                  )),
          ),
        ],
      ),
    );
  }
}

typedef _Circle = ({
  List<PercolatePost> posts,
  (String, String)? book,
  List<(String, String, double)> marks,
  double mine,
  (DateTime?, DateTime?) dates,
  List<(String, String, String)> members,
  Map<String, double> places,
  bool moderator,
});

/// One circle: its book, how far everyone is, and what they say.
class PercolateCircleScreen extends ConsumerStatefulWidget {
  const PercolateCircleScreen({
    required this.api,
    required this.circle,
    this.books = const [],
    super.key,
  });

  final PercolateApi api;
  final PercolateCircle circle;

  /// My library, for my own copy of the circle's book.
  final List<PercolateBook> books;

  @override
  ConsumerState<PercolateCircleScreen> createState() =>
      _PercolateCircleScreenState();
}

class _PercolateCircleScreenState extends ConsumerState<PercolateCircleScreen> {
  /// Posts whose spoiler warning was tapped through.
  final _revealed = <String>{};

  PercolateApi get api => widget.api;
  PercolateCircle get circle => widget.circle;

  Future<_Circle> _load() async {
    final id = circle.id;
    final book = await api.circleBook(id);
    final posts = await api.posts(id);
    // its posts are no longer new to me
    try {
      await api.seeCircle(id);
    } on PercolateException {
      // an older server doesn't count them
    }
    return (
      posts: posts,
      book: book,
      marks: book == null
          ? const <(String, String, double)>[]
          : await api.checkpoints(id, book.$1),
      mine: book == null ? 0.0 : await api.myPercent(book.$1),
      dates: book == null ? (null, null) : await api.circleDates(id),
      members: await api.circleMembers(id),
      places: book == null
          ? const <String, double>{}
          : await api.placesIn(book.$1),
      moderator: await api.moderates(id),
    );
  }

  Future<void> _pickBook(_Act act) async {
    final l10n = context.l10n;
    var books = widget.books;
    if (books.isEmpty) await act(() async => books = await api.books());
    if (!mounted) return;
    final work = await percolatePick<String>(context, [
      for (final b in books)
        if (b.workId case final work?) (work, b.title),
    ], title: l10n.percolatePickBook);
    if (work == null) return;
    await act(() => api.setCircleBook(circle.id, work));
  }

  Future<void> _write(double? mine, _Act act) async {
    final made = await percolateSheet<(String, bool)>(
      context,
      (_) => _WritePost(canHide: mine != null),
    );
    if (made == null) return;
    await act(
      () => api.post(circle.id, made.$1, spoilerAt: made.$2 ? mine : null),
    );
  }

  Future<void> _close(Future<void> Function() change) async {
    if (await percolateTry(context, change) && mounted) Navigator.pop(context);
  }

  Future<void> _invite() => percolateTry(context, () async {
    final code = await api.circleInvite(circle.id);
    if (!mounted) return;
    await percolateShow(context, context.l10n.percolateInviteAsk, code);
  });

  void _more() {
    final l10n = context.l10n;
    unawaited(
      percolateMenu(context, circle.name, [
        (
          l10n.percolateMembers,
          () => percolateOpen(
            context,
            PercolateMembersScreen(api: api, circle: circle),
          ),
        ),
        if (circle.owned) ...[
          (l10n.percolateInviteCode, _invite),
          (
            l10n.percolateDeleteCircle,
            () async {
              if (await percolateConfirm(
                context,
                title: l10n.percolateDeleteCircle,
                body: l10n.percolateDeleteCircleBody,
                action: l10n.percolateDelete,
              )) {
                await _close(() => api.deleteCircle(circle.id));
              }
            },
          ),
        ] else
          (l10n.percolateLeave, () => _close(() => api.leaveCircle(circle.id))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PercolateBar(
        title: circle.name,
        actions: [
          IconButton(
            tooltip: l10n.percolateMore,
            icon: const Icon(Icons.more_vert),
            onPressed: _more,
          ),
        ],
      ),
      body: PercolateLoaded<_Circle>(
        load: _load,
        builder: (context, data, act) => percolateMeasure(
          ListView(
            padding:
                MediaQuery.paddingOf(context) +
                const EdgeInsets.only(top: 12, bottom: 24),
            children: [
              ..._reading(context, data, act),
              if (data.book != null) ...[
                ..._checkpoints(context, data, act),
                PercolateHeading(l10n.percolateWherePeopleAre),
                PercolateRows(
                  children: [
                    for (final (id, name, _) in data.members)
                      PercolateRow(
                        leading: PercolateAvatar(name),
                        title: id == api.session?.userId
                            ? l10n.percolateYou
                            : name,
                        subtitle: data.places.containsKey(id)
                            ? null
                            : l10n.percolateNotShared,
                        below: switch (data.places[id]) {
                          final p? => PercolateProgress(p),
                          null => null,
                        },
                      ),
                  ],
                ),
              ],
              PercolateHeading(
                l10n.percolateDiscussion,
                action: l10n.percolatePostAction,
                onAction: () =>
                    _write(data.book == null ? null : data.mine, act),
              ),
              PercolatePad(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (data.posts.isEmpty)
                      Builder(
                        builder: (context) => Text(
                          l10n.percolateNoPosts,
                          style: percolateSoft(context).copyWith(fontSize: 15),
                        ),
                      ),
                    for (final p in data.posts) _post(context, p, data, act),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The book everyone reads, and listening to it together.
  List<Widget> _reading(BuildContext context, _Circle data, _Act act) {
    final l10n = context.l10n;
    final book = data.book;
    if (book == null) {
      return [
        PercolateWelcome(
          title: l10n.percolateNoCircleBook,
          body: circle.owned
              ? l10n.percolatePickBook
              : l10n.percolateOwnerPicks,
          action: circle.owned ? l10n.percolatePick : null,
          onAction: () => _pickBook(act),
        ),
      ];
    }
    final mine = widget.books.where((b) => b.workId == book.$1).firstOrNull;
    final format = MaterialLocalizations.of(context).formatShortMonthDay;
    final (from, to) = data.dates;
    return [
      PercolateCard(
        onTap: circle.owned ? () => _pickBook(act) : null,
        child: PercolateRow(
          leading: PercolateThumb(
            size: 56,
            child: mine == null
                ? PercolateNoCover(title: book.$2, label: false)
                : PercolateCover(api: api, book: mine, label: false),
          ),
          title: book.$2,
          subtitle: from != null && to != null
              ? l10n.percolateDates(format(from), format(to))
              : to != null
              ? l10n.percolateEnds(format(to))
              : null,
        ),
      ),
      if (mine != null && mine.hasAudio)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PercolateMainButton(
            label: l10n.percolateListenTogether,
            onPressed: () => percolateListenWithOthers(context, ref, mine),
          ),
        ),
    ];
  }

  List<Widget> _checkpoints(BuildContext context, _Circle data, _Act act) {
    final l10n = context.l10n;
    if (data.marks.isEmpty && !circle.owned) return const [];
    final next = data.marks.where((m) => m.$3 > data.mine).firstOrNull;
    return [
      PercolateHeading(
        next == null ? l10n.percolateCheckpoints : l10n.percolateNextCheckpoint,
        action: circle.owned ? l10n.percolateAdd : null,
        onAction: () async {
          final label = await percolateAsk(
            context,
            l10n.percolateCheckpointName,
          );
          if (label == null || !context.mounted) return;
          final percent = double.tryParse(
            await percolateAsk(
                  context,
                  l10n.percolateCheckpointAt,
                  keyboard: TextInputType.number,
                ) ??
                '',
          );
          if (percent == null) return;
          await act(
            () => api.addCheckpoint(circle.id, data.book!.$1, label, percent),
          );
        },
      ),
      if (data.marks.isEmpty)
        PercolateNote(l10n.percolateNoCheckpoints)
      else
        PercolateRows(
          children: [
            // the next one first, then the others in order
            for (final (id, label, percent) in [
              ?next,
              ...data.marks.where((m) => m != next),
            ])
              PercolateRow(
                title: label,
                bold: id == next?.$1,
                subtitle: data.mine >= percent
                    ? l10n.percolateReached(percent.round())
                    : l10n.percolateYouAreAt(
                        percent.round(),
                        data.mine.round(),
                      ),
                trailing: circle.owned
                    ? IconButton(
                        tooltip: l10n.percolateRemove,
                        icon: const Icon(Icons.close),
                        onPressed: () => act(() => api.removeCheckpoint(id)),
                      )
                    : data.mine >= percent
                    ? const ExcludeSemantics(child: Icon(Icons.check))
                    : null,
              ),
          ],
        ),
    ];
  }

  Widget _post(BuildContext context, PercolatePost p, _Circle data, _Act act) {
    final l10n = context.l10n;
    final at = p.spoilerAt ?? 0;
    final hidden = !p.mine && at > data.mine && !_revealed.contains(p.id);
    Future<void> remove() => act(() => api.deletePost(p.id));
    return PercolateQuote(
      trailing: p.mine
          ? IconButton(
              tooltip: l10n.percolateRemove,
              icon: const Icon(Icons.close),
              onPressed: remove,
            )
          : PercolateModerationMenu(
              api: api,
              kind: 'post',
              subject: p.id,
              authorId: p.authorId,
              author: p.author,
              onBlocked: () => act(() async {}),
              onRemove: !data.moderator
                  ? null
                  : () async {
                      if (await percolateConfirm(
                        context,
                        title: l10n.percolateRemovePost,
                        body: l10n.percolateRemovePostBody,
                        action: l10n.percolateTakeOut,
                      )) {
                        await remove();
                      }
                    },
            ),
      children: [
        Text(
          p.mine ? l10n.percolateYou : p.author,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        if (hidden) ...[
          Builder(
            builder: (context) => Text(
              l10n.percolateAheadOfYou(at.round(), data.mine.round()),
              style: percolateSoft(context).copyWith(fontSize: 14.5),
            ),
          ),
          const SizedBox(height: 6),
          PercolateSideButton(
            label: l10n.percolateShowAnyway,
            onPressed: () => setState(() => _revealed.add(p.id)),
          ),
        ] else
          Text(p.body),
      ],
    );
  }
}

class _WritePost extends StatefulWidget {
  const _WritePost({required this.canHide});

  /// Whether the circle has a book to be behind in.
  final bool canHide;

  @override
  State<_WritePost> createState() => _WritePostState();
}

class _WritePostState extends State<_WritePost> {
  var _body = '';
  var _hide = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolateSheet(
      title: l10n.percolatePost,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            autofocus: true,
            maxLength: 10000,
            maxLines: 6,
            minLines: 3,
            decoration: InputDecoration(
              labelText: l10n.percolateMessage,
              counterText: '',
            ),
            onChanged: (v) => setState(() => _body = v),
          ),
          if (widget.canHide)
            SwitchListTile(
              title: Text(l10n.percolateHideUntil),
              value: _hide,
              onChanged: (v) => setState(() => _hide = v),
            ),
          const SizedBox(height: 12),
          PercolateMainButton(
            label: l10n.percolatePostAction,
            onPressed: _body.trim().isEmpty
                ? null
                : () => Navigator.pop(context, (_body.trim(), _hide)),
          ),
        ],
      ),
    );
  }
}
