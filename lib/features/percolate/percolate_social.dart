import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import 'percolate_profile.dart';
import 'percolate_list.dart';
import 'percolate_actions.dart';
import '../settings/state/settings_providers.dart';
import 'percolate_api.dart';
import 'percolate_place.dart';
import 'percolate_book.dart';
import 'percolate_book_menu.dart';
import 'percolate_browse.dart';
import 'percolate_circles.dart';
import 'percolate_desk.dart';
import 'percolate_finished.dart';
import 'percolate_invite_friends.dart';
import 'percolate_moderation.dart';
import 'percolate_paper.dart';
import 'percolate_paper_add.dart';
import 'percolate_releases.dart';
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
  List<PercolateCircleAsk> asks,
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

  /// Everything on the page, asked for at once: one answer isn't worth waiting
  /// on before the next is asked for.
  Future<_Together> _load() async {
    // an older server has neither of these
    Future<T> extra<T>(Future<T> Function() read, T none) async {
      try {
        return await read();
      } on PercolateException {
        return none;
      }
    }

    Future<_Reading> reading(PercolateCircle c) async {
      final book = c.joined ? await api.circleBook(c.id) : null;
      if (book == null) {
        return (circle: c, book: null, percent: 0.0, ends: null);
      }
      final (percent, dates) = await (
        api.myPercent(book.$1),
        api.circleDates(c.id, book.$1),
      ).wait;
      return (circle: c, book: book, percent: percent, ends: dates.$2);
    }

    final circles = api.circles().then(
      (all) => Future.wait([for (final c in all) reading(c)]),
    );
    final friends = api.friends();
    final sharing = api.sharingWith();
    final invites = api.jamInvites();
    final asks = extra(api.circleAsks, const <PercolateCircleAsk>[]);
    final tandems = api.tandems();
    final blocked = api.blocked();
    final fresh = extra(api.newPosts, const <String, int>{});
    final listening = extra(api.friendsListening, const <PercolateListening>[]);
    // the first that fails is what is said; the rest are let finish
    await Future.wait<Object?>([
      circles,
      friends,
      sharing,
      invites,
      asks,
      tandems,
      blocked,
      fresh,
      listening,
    ]);
    return (
      circles: await circles,
      friends: await friends,
      sharing: await sharing,
      invites: await invites,
      asks: await asks,
      tandems: await tandems,
      blocked: await blocked,
      fresh: await fresh,
      listening: await listening,
    );
  }

  /// What was here last time, to show while it is asked for again. Who is
  /// listening and what I'm invited to join are about now, so they wait.
  Future<_Together> Function()? get _kept => switch (api.offlineStore) {
    final store? => () async {
      await store.ready;
      final was = await api.replaying(store.answers, _load);
      return (
        circles: was.circles,
        friends: was.friends,
        sharing: was.sharing,
        invites: const <(String, String, String)>[],
        asks: was.asks,
        tandems: was.tandems,
        blocked: was.blocked,
        fresh: was.fresh,
        listening: const <PercolateListening>[],
      );
    },
    _ => null,
  };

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
      await api.requestFriendByName(name);
      if (mounted) percolateSay(context, l10n.percolateRequestMaybe);
    });
  }

  @override
  Widget build(BuildContext context) => PercolateLoaded<_Together>(
    load: _load,
    kept: _kept,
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
          for (final ask in data.asks)
            PercolateCard(
              outlined: true,
              padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.percolateCircleAsk(ask.from, ask.circle)),
                  Wrap(
                    alignment: WrapAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => act(
                          () =>
                              api.answerCircleAsk(ask.circleId, accept: false),
                        ),
                        child: Text(l10n.percolateDeclineInvite),
                      ),
                      TextButton(
                        onPressed: () => act(() async {
                          await api.answerCircleAsk(ask.circleId, accept: true);
                          if (context.mounted) {
                            await percolateOfferProgress(
                              context,
                              api,
                              ask.circleId,
                            );
                          }
                        }),
                        child: Text(l10n.percolateAccept),
                      ),
                    ],
                  ),
                ],
              ),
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
              onTap: percolateOpensBook(context, api, work: t.workId),
              subtitle: t.invited
                  ? l10n.percolateReadInvite
                  : [
                      for (final (name, place, joined) in t.readers)
                        if (!joined)
                          l10n.percolateInvited(name)
                        else if (place == null)
                          '$name ${l10n.percolatePercent(0)}'
                        else
                          '$name: ${percolatePlaceText(l10n, place)}',
                    ].join('\n'),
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
                        () async {
                          if (await percolateConfirm(
                            context,
                            title: l10n.percolateRemoveFriend(f.name),
                            body: l10n.percolateRemoveFriendBody,
                            action: f.accepted || f.askedByMe
                                ? l10n.percolateTakeOut
                                : l10n.percolateRefuse,
                          )) {
                            await act(() => api.removeFriend(f.id));
                          }
                        },
                      ),
                    ]),
                  ),
                ],
              ),
            ),
          // a phone has the heart in its top bar; a wide screen has no such bar
          if (MediaQuery.sizeOf(context).width >= percolateWide)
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

  Future<void> _edit(BuildContext context, PercolateWish w, _Act act) async {
    final now = await percolateSheet<(String, String, String, bool)>(
      context,
      (_) => _EditWish(current: w),
    );
    if (now == null) return;
    await act(
      () => api.changeWish(
        w.id,
        title: now.$1,
        author: now.$2,
        format: now.$3,
        shared: now.$4,
      ),
    );
  }

  /// The page of the book a wish is for, where its forms are picked.
  Future<void> _look(BuildContext context, PercolateWish w, _Act act) async {
    final wished = PercolateWished(api);
    await wished.read();
    if (context.mounted) {
      await percolateOpen(
        context,
        PercolateFindScreen(
          api: api,
          wished: wished,
          book: PercolateFind(
            ref: w.ref!,
            title: w.title,
            author: w.author,
            year: w.year,
            cover: w.cover,
            comic: w.format == 'comic',
          ),
        ),
      );
    }
    wished.dispose();
    await act(() async {});
  }

  /// A friend's wish: open the book if I have it, or wish for it as well.
  void _wantToo(BuildContext context, PercolateWish w, _Act act) {
    final open = percolateOpensBook(
      context,
      api,
      title: w.title,
      author: w.author,
    );
    unawaited(
      percolateMenu(context, w.title, [
        if (open != null) (context.l10n.percolateAboutBook, open),
        (
          context.l10n.percolateWantThis,
          () => act(() async {
            await percolateWishFor(
              context,
              api,
              title: w.title,
              author: w.author,
              format: w.format,
            );
          }),
        ),
      ]),
    );
  }

  /// Ticks a wish, and offers to put the book on the to-be-read list when the
  /// library has it.
  Future<void> _got(
    BuildContext context,
    PercolateWish w,
    _Act act,
    bool got,
  ) => act(() async {
    await api.markWish(w.id, got: got);
    if (!got || !context.mounted) return;
    final desk = percolateDesk(context);
    final list = desk?.toBeRead.value;
    final book = desk?.titled(w.title, author: w.author);
    if (list == null || book == null || list.contains(book.id)) return;
    percolateSay(
      context,
      context.l10n.percolateGotIt(book.title),
      action: context.l10n.percolateToBeReadAdd,
      undo: () async {
        await api.setToBeRead(book.id, true);
        await desk!.readList(api);
        desk.touch();
      },
    );
  });

  Future<void> _remove(BuildContext context, PercolateWish w, _Act act) =>
      act(() async {
        await api.deleteWish(w.id);
        if (!context.mounted) return;
        percolateSay(
          context,
          context.l10n.percolateRemoved(w.title),
          undo: () => act(() => percolateWishAgain(api, w)),
        );
      });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget row(PercolateWish w, _Act act, {required bool browse}) {
      final book = percolateDesk(
        context,
      )?.have(w.title, author: w.author, isbn: w.isbn);
      return PercolateRow(
        leading: browse
            ? PercolateThumb(
                size: 56,
                child: PercolateFindCover(
                  api: api,
                  title: w.title,
                  cover: w.cover,
                  label: false,
                ),
              )
            : w.owner == null
            ? null
            : PercolateAvatar(w.owner!, size: 32),
        title: w.title,
        struck: w.got,
        onTap: () => browse && w.ref != null && !w.got
            ? _look(context, w, act)
            : w.owner == null
            ? _edit(context, w, act)
            : _wantToo(context, w, act),
        subtitle: [
          if (w.author.isNotEmpty) w.author,
          percolateWishForms(l10n, w),
          if (w.owner != null) w.owner!,
        ].join(', '),
        below: browse && !w.got && book != null
            ? const PercolateFindMark(mine: true)
            : null,
        trailing: w.owner != null
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: w.got,
                    semanticLabel: l10n.percolateGot,
                    onChanged: (v) => _got(context, w, act, v ?? false),
                  ),
                  IconButton(
                    tooltip: l10n.percolateRemove,
                    icon: const Icon(Icons.close),
                    onPressed: () => _remove(context, w, act),
                  ),
                ],
              ),
      );
    }

    return PercolatePage<({List<PercolateWish> wishes, bool browse})>(
      title: l10n.percolateWishes,
      load: () async {
        final can = api.features(); // which never fails
        return (wishes: await api.wishes(), browse: (await can).browse);
      },
      builder: (context, data, act) {
        final (:wishes, :browse) = data;
        // with covers to look at, each kind has a heading of its own
        final groups = !browse
            ? [(null, wishes)]
            : [
                (null, wishes.where((w) => w.owner == null && !w.got)),
                (
                  l10n.percolateWishGotten,
                  wishes.where((w) => w.owner == null && w.got),
                ),
                (
                  l10n.percolateFromOthers,
                  wishes.where((w) => w.owner != null),
                ),
              ];
        return [
          if (browse)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: PercolateMainButton(
                icon: Icons.search,
                label: l10n.percolateFindBooks,
                onPressed: () async {
                  await percolateOpen(context, PercolateBrowseScreen(api: api));
                  await act(() async {});
                },
              ),
            ),
          if (wishes.isEmpty) PercolateNote(l10n.percolateNoWishes),
          for (final (name, some) in groups)
            if (name == null || some.isNotEmpty) ...[
              if (name != null) PercolateHeading(name),
              PercolateRows(
                children: [
                  if (name == null)
                    ListTile(
                      leading: const Icon(Icons.add),
                      title: Text(
                        browse ? l10n.percolateTypeItIn : l10n.percolateAdd,
                      ),
                      onTap: () => _type(context, act),
                    ),
                  for (final w in some) row(w, act, browse: browse),
                ],
              ),
            ],
        ];
      },
    );
  }

  /// Adds a wish by hand.
  Future<void> _type(BuildContext context, _Act act) async {
    final wish = await _askWish(context, api);
    if (wish == null) return;
    await act(
      () => api.addWish(
        title: wish.$1,
        author: wish.$2,
        format: wish.$3,
        shared: wish.$4,
      ),
    );
  }
}

/// A new wish as it is typed, beginning with [title]; null when given up.
Future<(String, String, String, bool)?> _askWish(
  BuildContext context,
  PercolateApi api, {
  String title = '',
}) async {
  final shared = (await api.sharingChoices()).wishes != 'private';
  if (!context.mounted) return null;
  return percolateSheet<(String, String, String, bool)>(
    context,
    (_) => _EditWish(title: title, shared: shared),
  );
}

/// Wishes for a book nobody lists, from what was looked for. True once added.
Future<bool> percolateTypeWish(
  BuildContext context,
  PercolateApi api, {
  required String title,
}) async {
  var added = false;
  await percolateTry(context, () async {
    final wish = await _askWish(context, api, title: title);
    if (wish == null) return;
    await api.addWish(
      title: wish.$1,
      author: wish.$2,
      format: wish.$3,
      shared: wish.$4,
    );
    added = true;
    if (context.mounted) {
      percolateSay(context, context.l10n.percolateOnWishList(wish.$1));
    }
  });
  return added;
}

class _NewCircle extends StatefulWidget {
  const _NewCircle();

  @override
  State<_NewCircle> createState() => _NewCircleState();
}

class _NewCircleState extends State<_NewCircle> {
  var _name = '';
  var _open = false;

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

/// Puts a book on my own wish list, unless it is there already.
Future<void> percolateWishFor(
  BuildContext context,
  PercolateApi api, {
  required String title,
  required String format,
  String author = '',
}) async {
  final l10n = context.l10n;
  final have = (await api.wishes()).any(
    (w) =>
        w.owner == null &&
        !w.got &&
        w.title.toLowerCase() == title.toLowerCase(),
  );
  if (!have) {
    await api.addWish(
      title: title,
      author: author,
      format: format,
      shared: (await api.sharingChoices()).wishes != 'private',
    );
  }
  if (context.mounted) percolateSay(context, l10n.percolateOnWishList(title));
}

class _EditWish extends StatefulWidget {
  const _EditWish({this.current, this.title = '', this.shared = false});

  /// What a new one is called to begin with.
  final String title;

  /// Where a new one starts.
  final bool shared;

  /// The one being changed; null for a new one.
  final PercolateWish? current;

  @override
  State<_EditWish> createState() => _EditWishState();
}

class _EditWishState extends State<_EditWish> {
  late var _title = widget.current?.title ?? widget.title;
  late var _author = widget.current?.author ?? '';
  late var _format = widget.current?.format ?? 'audiobook';
  late var _shared = widget.current?.shared ?? widget.shared;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolateSheet(
      title: widget.current == null
          ? l10n.percolateNewWish
          : l10n.percolateChangeWish,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            initialValue: _title,
            autofocus: widget.current == null,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: l10n.percolateWishTitle,
              counterText: '',
            ),
            onChanged: (v) => setState(() => _title = v),
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: _author,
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
            label: widget.current == null
                ? l10n.percolateAdd
                : l10n.percolateSave,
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
  List<(String, String)> books,
  Map<String, double> mineBy,
  List<(String, String, double)> marks,
  double mine,
  (DateTime?, DateTime?) dates,
  List<(String, String, String)> members,
  Map<String, PercolateHowFar> places,
  bool needsShare,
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

  /// The book of the circle being looked at; null for the one I am on.
  String? _chosen;

  /// What was loaded last, and how to load it again: for the bar's menu.
  _Circle? _data;
  _Act? _act;

  Future<_Circle> _load() async {
    final id = circle.id;
    final books = await api.circleBooks(id);
    final book =
        books.where((b) => b.$1 == _chosen).firstOrNull ??
        await api.circleBook(id);
    final me = api.session?.userId;
    final mineBy = <String, double>{
      if (books.length > 1 && me != null)
        for (final e in (await api.places(books.map((b) => b.$1), [
          me,
        ])).entries)
          e.key.$2: e.value.percent,
    };
    final posts = await api.posts(id);
    // its posts are no longer new to me
    try {
      await api.seeCircle(id);
    } on PercolateException {
      // an older server doesn't count them
    }
    final members = await api.circleMembers(id);
    return (
      posts: posts,
      book: book,
      books: books,
      mineBy: mineBy,
      marks: book == null
          ? const <(String, String, double)>[]
          : await api.checkpoints(id, book.$1),
      mine: book == null ? 0.0 : await api.myPercent(book.$1),
      dates: book == null ? (null, null) : await api.circleDates(id, book.$1),
      members: members,
      places: book == null
          ? const <String, PercolateHowFar>{}
          : {
              for (final e in (await api.places([
                book.$1,
              ], members.map((m) => m.$1))).entries)
                e.key.$1: e.value,
            },
      needsShare: book != null && await api.circleNeedsShare(id),
      moderator: await api.moderates(id),
    );
  }

  Future<void> _addBooks(_Act act) async {
    var books = widget.books;
    if (books.isEmpty) await act(() async => books = await api.books());
    if (!mounted) return;
    // one row for a story, however many copies of it there are
    final seen = {for (final b in _data?.books ?? const []) b.$1};
    final picked = await Navigator.of(context).push(
      MaterialPageRoute<List<PercolateBook>>(
        builder: (_) => PercolatePickBooks(
          api: api,
          books: [
            for (final b in books)
              if (b.workId case final work? when seen.add(work)) b,
          ]..sort(PercolateBook.inOrder),
        ),
      ),
    );
    if (picked == null || picked.isEmpty) return;
    // a series goes in by its numbers, whatever order it was ticked in
    final ordered = [...picked]..sort(PercolateBook.inOrder);
    await act(
      () => api.addCircleBooks(circle.id, [for (final b in ordered) b.workId!]),
    );
  }

  Future<void> _write(double? mine, String? work, _Act act) async {
    final made = await percolateSheet<(String, bool)>(
      context,
      (_) => _WritePost(canHide: mine != null),
    );
    if (made == null) return;
    await act(
      () => api.post(
        circle.id,
        made.$1,
        spoilerAt: made.$2 ? mine : null,
        work: work,
      ),
    );
  }

  Future<void> _close(Future<void> Function() change) async {
    if (await percolateTry(context, change) && mounted) Navigator.pop(context);
  }

  Future<void> _invite() => percolateOpen(
    context,
    PercolateInviteFriendsScreen(api: api, circle: circle.id),
  );

  /// The day the circle means to have finished its book.
  Future<void> _finishBy(String work, DateTime? now, _Act act) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final day = await showDatePicker(
      context: context,
      helpText: context.l10n.percolateFinishBy,
      initialDate: now != null && !now.isBefore(today)
          ? now
          : today.add(const Duration(days: 28)),
      firstDate: today,
      lastDate: today.add(const Duration(days: 3650)),
    );
    if (day != null) await act(() => api.setCircleEnd(circle.id, work, day));
  }

  void _more() {
    final l10n = context.l10n;
    final data = _data, act = _act;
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
          if (act != null && data?.book != null) ...[
            (l10n.percolateAddBooks, () => _addBooks(act)),
            (
              l10n.percolateRemoveCircleBook(data!.book!.$2),
              () async {
                _chosen = null;
                await act(() => api.removeCircleBook(circle.id, data.book!.$1));
              },
            ),
            (
              l10n.percolateFinishBy,
              () => _finishBy(data.book!.$1, data.dates.$2, act),
            ),
            if (data.dates.$2 != null)
              (
                l10n.percolateNoEndDate,
                () =>
                    act(() => api.setCircleEnd(circle.id, data.book!.$1, null)),
              ),
          ],
          (l10n.percolateInviteFriends, _invite),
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
        builder: (context, data, act) {
          _data = data;
          _act = act;
          return percolateMeasure(
            ListView(
              padding:
                  MediaQuery.paddingOf(context) +
                  const EdgeInsets.only(top: 12, bottom: 24),
              children: [
                ..._reading(context, data, act),
                if (data.book != null) ...[
                  ..._checkpoints(context, data, act),
                  PercolateHeading(l10n.percolateWherePeopleAre),
                  if (data.needsShare)
                    PercolateCard(
                      outlined: true,
                      padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(l10n.percolateNotSharingHere),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(
                              onPressed: () =>
                                  act(() => api.shareCircleProgress(circle.id)),
                              child: Text(l10n.percolateShare),
                            ),
                          ),
                        ],
                      ),
                    ),
                  PercolateRows(
                    children: [
                      for (final (id, name, _) in data.members)
                        PercolateRow(
                          leading: PercolateAvatar(name),
                          title: id == api.session?.userId
                              ? l10n.percolateYou
                              : name,
                          subtitle: switch (data.places[id]) {
                            final p? => percolatePlaceText(l10n, p),
                            null => l10n.percolateNotShared,
                          },
                          below: switch (data.places[id]) {
                            final p? => PercolateProgress(p.percent),
                            null => null,
                          },
                        ),
                    ],
                  ),
                ],
                PercolateHeading(
                  l10n.percolateDiscussion,
                  action: l10n.percolatePostAction,
                  onAction: () => _write(
                    data.book == null ? null : data.mine,
                    data.book?.$1,
                    act,
                  ),
                ),
                PercolatePad(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (data.posts.isEmpty)
                        Builder(
                          builder: (context) => Text(
                            l10n.percolateNoPosts,
                            style: percolateSoft(
                              context,
                            ).copyWith(fontSize: 15),
                          ),
                        ),
                      for (final p in data.posts) _post(context, p, data, act),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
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
          onAction: () => _addBooks(act),
        ),
      ];
    }
    final copies = _copies(book.$1);
    final mine = copies.firstOrNull;
    final audio = copies.where((b) => b.hasAudio).firstOrNull;
    final format = MaterialLocalizations.of(context).formatShortMonthDay;
    final (from, to) = data.dates;
    return [
      if (data.books.length > 1)
        PercolatePad(
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (i, (work, title)) in data.books.indexed)
                ChoiceChip(
                  label: Text('${i + 1}. $title'),
                  selected: work == book.$1,
                  onSelected: (_) {
                    _chosen = work;
                    unawaited(act(() async {}));
                  },
                ),
            ],
          ),
        ),
      PercolateCard(
        onTap: mine == null
            ? null
            : () => percolateOpen(
                context,
                PercolateBookScreen(api: api, book: mine, books: _mine),
              ),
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
      if (mine == null && api.hasPaper == true)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PercolateSideButton(
            icon: Icons.add,
            label: l10n.percolateAddPaperCopy,
            onPressed: () async {
              final id = await percolateAddPaperOf(
                context,
                ref,
                api,
                story: (
                  circle: circle.id,
                  name: circle.name,
                  work: book.$1,
                  title: book.$2,
                ),
              );
              if (id != null) await act(() async {});
            },
          ),
        ),
      if (audio != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PercolateMainButton(
            label: l10n.percolateListenTogether,
            onPressed: () => percolateListenWithOthers(context, ref, audio),
          ),
        ),
    ];
  }

  List<PercolateBook> get _mine {
    final books = ref.read(percolateDeskProvider).books.value;
    return books.isEmpty ? widget.books : books;
  }

  /// My copies of the circle's book, the one I would open first.
  List<PercolateBook> _copies(String work) {
    final all = [
      for (final b in _mine)
        if (b.workId == work) b,
    ];
    final first = ref.read(percolateDeskProvider).titles.once(all);
    return [
      ...first,
      for (final b in all)
        if (!first.contains(b)) b,
    ];
  }

  /// On paper nothing notices how far I got, so I say it here.
  Future<void> _readTo(PercolateBook paper, double percent, _Act act) =>
      act(() async {
        final pages = percolatePaperPages(paper);
        await api.logPaper(
          paper.id,
          percent: percent,
          page: pages == null ? null : percolatePageAt(percent, pages),
        );
        await percolateNoteChange(ref);
        if (mounted && percent >= 100) {
          await showPercolateFinished(
            context,
            api,
            paper,
            ref.read(percolateDeskProvider),
          );
        }
      });

  List<Widget> _checkpoints(BuildContext context, _Circle data, _Act act) {
    final l10n = context.l10n;
    if (data.marks.isEmpty && !circle.owned) return const [];
    final settings = ref.watch(appSettingsProvider).valueOrNull;
    final next = data.marks.where((m) => m.$3 > data.mine).firstOrNull;
    final paper = _copies(data.book!.$1).where((b) => b.isPaper).firstOrNull;
    final pages = paper == null ? null : percolatePaperPages(paper);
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
      if (settings != null && data.marks.isNotEmpty)
        PercolatePad(
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.l10n.percolateStopAtCheckpoints),
            subtitle: Text(context.l10n.percolateStopAtCheckpointsHint),
            value: settings.stopAtCheckpoints,
            onChanged: (v) => ref
                .read(appSettingsProvider.notifier)
                .save(settings.copyWith(stopAtCheckpoints: v)),
          ),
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
                    : [
                        l10n.percolateYouAreAt(
                          percent.round(),
                          data.mine.round(),
                        ),
                        if (pages != null)
                          l10n.percolateAboutPageYours(
                            percolatePageAt(percent, pages),
                          ),
                      ].join('\n'),
                below: paper != null && id == next?.$1
                    ? Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          style: percolateFlush,
                          onPressed: () => _readTo(paper, percent, act),
                          child: Text(l10n.percolateReadThisFar),
                        ),
                      )
                    : null,
                trailing: circle.owned
                    ? IconButton(
                        tooltip: l10n.percolateRemove,
                        icon: const Icon(Icons.close),
                        onPressed: () => act(() async {
                          await api.removeCheckpoint(id);
                          if (!context.mounted) return;
                          percolateSay(
                            context,
                            l10n.percolateRemoved(label),
                            undo: () => act(
                              () => api.addCheckpoint(
                                circle.id,
                                data.book!.$1,
                                label,
                                percent,
                              ),
                            ),
                          );
                        }),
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
    // measured against my place in the book it was written about
    final mine = data.mineBy[p.workId] ?? data.mine;
    final about = data.books.length > 1
        ? data.books.where((b) => b.$1 == p.workId).firstOrNull?.$2
        : null;
    final hidden = !p.mine && at > mine && !_revealed.contains(p.id);
    Future<void> remove() => act(() => api.deletePost(p.id));
    return PercolateQuote(
      trailing: p.mine
          ? IconButton(
              tooltip: l10n.percolateRemove,
              icon: const Icon(Icons.close),
              onPressed: () async {
                if (await percolateConfirm(
                  context,
                  title: l10n.percolateRemovePost,
                  body: l10n.percolateRemoveOwnPostBody,
                  action: l10n.percolateTakeOut,
                )) {
                  await remove();
                }
              },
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
          [p.mine ? l10n.percolateYou : p.author, ?about].join(' · '),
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
