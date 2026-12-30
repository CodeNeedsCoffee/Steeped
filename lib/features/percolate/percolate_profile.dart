import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/storage/app_database.dart';
import '../../core/patch_icons.dart';
import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_place.dart';
import 'percolate_desk.dart';
import 'percolate_list.dart';
import 'percolate_privacy.dart';
import 'percolate_reviews.dart';
import 'percolate_shelves.dart';
import 'percolate_shelf_icons.dart';
import 'percolate_social.dart';
import 'percolate_stat_picks.dart';
import 'percolate_widgets.dart';

/// The backgrounds a picture can sit on.
const percolateProfileColors = [
  Color(0xFF6D4C41),
  Color(0xFFB0453A),
  Color(0xFFC0741F),
  Color(0xFF8A7B1F),
  Color(0xFF3F7D4E),
  Color(0xFF1F7A7A),
  Color(0xFF3A64A8),
  Color(0xFF7B4F9D),
];

const _faces = [
  '🦊', '🐻', '🐼', '🐨', '🐯', '🦁', '🐸', '🐙', //
  '🦉', '🐝', '🦋', '🐢', '🐳', '🦄', '🐉', '🐈',
  '🐕', '🐇', '☕', '📚', '🎧', '🔖', '🕯️', '🗝️',
  '🌙', '⭐', '🌿', '🌸', '🍄', '🚀', '🔥', '⚔️',
];

/// Someone's picture: the one they chose, or their initial.
class PercolateFace extends StatelessWidget {
  const PercolateFace({
    required this.name,
    this.emoji,
    this.color,
    this.size = 96,
    super.key,
  });

  final String name;
  final String? emoji;
  final int? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final picked = emoji;
    if (picked == null && color == null) {
      return PercolateAvatar(name, size: size);
    }
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: percolateProfileColors[color ?? 0],
        ),
        child: Text(
          picked ??
              (name.trim().isEmpty
                  ? '?'
                  : name.trim().characters.first.toUpperCase()),
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: size * (picked == null ? 0.42 : 0.52),
            height: 1.1,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

typedef _Page = ({
  PercolateProfileCard? card,
  List<PercolateReading> reading,
  Map<(String, String), PercolateHowFar> places,
  List<PercolateShelf> shelves,
  List<(String, double, String, bool)> reviews,
  List<(String, String)> wishes,
  Map<String, String> titles,
  PercolateFriend? friendship,
  List<(String, DateTime?)> read,
  String? readScope,

  /// Paper books on the shelves shown here, which aren't mine to open.
  List<(String, PercolateListed, int)> paper,
  List<(PercolateListed, DateTime)> paperRead,
});

/// Someone's page: who they are, how much they've read, and what they share.
class PercolateProfileScreen extends StatelessWidget {
  const PercolateProfileScreen({
    required this.api,
    required this.person,
    required this.name,
    super.key,
  });

  final PercolateApi api;
  final String person;
  final String name;

  bool get _mine => person == api.session?.userId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<_Page>(
      title: l10n.percolateProfile,
      load: () async {
        // what's finished, or not really begun, isn't being read now
        final reading = [
          for (final r in await api.friendsReading(person: person))
            if (!r.finished && r.percent >= 0.5 && r.percent < 99.5) r,
        ];
        final shelves = await api.lists(person);
        return (
          card: await api.profileCard(person),
          reading: reading,
          places: await api.places(
            [
              for (final r in reading)
                if (r.work.isNotEmpty) r.work,
            ],
            [person],
          ),
          shelves: shelves,
          paper: _mine
              ? const <(String, PercolateListed, int)>[]
              : await api.paperOn([for (final s in shelves) s.id]),
          paperRead: _mine
              ? const <(PercolateListed, DateTime)>[]
              : await api.finishedPaper(person),
          reviews: await api.reviewsBy(person),
          wishes: await api.wishesOf(person),
          titles: {for (final b in await api.books()) b.id: b.title},
          friendship: _mine
              ? null
              : (await api.friends()).where((f) => f.id == person).firstOrNull,
          read: await api.finishedBooks(person),
          readScope: _mine ? await api.readScope() : null,
        );
      },
      builder: (context, data, act) {
        final card = data.card;
        final hidden = card?.hidden ?? const <String>{};
        final shown = card?.name ?? name;
        final reading = hidden.contains('reading')
            ? const <PercolateReading>[]
            : data.reading;
        final shelves = hidden.contains('shelves')
            ? const <PercolateShelf>[]
            : data.shelves;
        final reviews = hidden.contains('reviews')
            ? const <(String, double, String, bool)>[]
            : data.reviews;
        final toBeRead = shelves.where((s) => s.toBeRead).firstOrNull;
        final named = [
          for (final s in shelves)
            if (!s.toBeRead) s,
        ];
        // books I can't open stay out
        List<String> known(PercolateShelf? shelf) {
          final ids = [
            for (final id in shelf?.books ?? const <String>[])
              if (data.titles.containsKey(id)) id,
          ];
          // but a paper book has nothing to open, and is only named
          final paper = [
            for (final p in data.paper)
              if (p.$1 == shelf?.id && !ids.contains(p.$2.id)) p,
          ]..sort((a, b) => a.$3.compareTo(b.$3));
          for (final (_, b, place) in paper) {
            ids.insert(place.clamp(0, ids.length), b.id);
          }
          return ids;
        }

        final papers = {
          for (final (_, b, _) in data.paper) b.id: b,
          for (final (b, _) in data.paperRead) b.id: b,
        };
        final finished = [
          for (final (id, at) in data.read)
            if (data.titles.containsKey(id)) (id, at),
          for (final (b, at) in data.paperRead)
            if (!data.read.any((r) => r.$1 == b.id)) (b.id, at),
        ];
        if (data.paperRead.isNotEmpty) {
          DateTime when((String, DateTime?) r) => r.$2 ?? DateTime(0);
          finished.sort((a, b) => when(b).compareTo(when(a)));
        }
        final read = [
          if (!hidden.contains('shelves'))
            for (final (id, _) in finished) id,
        ];
        // mine are listed even while empty, so who sees them can be set
        final showToBeRead =
            !hidden.contains('shelves') &&
            (toBeRead != null || (_mine && (api.hasToBeRead ?? false)));
        final showRead =
            !hidden.contains('shelves') && (_mine || read.isNotEmpty);
        Future<void> open(Widget page) async {
          await percolateOpen(context, page);
          await act(() async {});
        }

        Widget shelf({
          required Widget leading,
          required String title,
          required List<String> books,
          String? scope,
          void Function(String)? onScope,
          Widget? page,
        }) => PercolateRow(
          leading: leading,
          title: title,
          subtitle: l10n.percolateBookCount(books.length),
          trailing: _mine && scope != null && onScope != null
              ? PercolateScopeButton(scope, onPicked: onScope)
              : null,
          onTap: () => open(
            _mine && page != null
                ? page
                : PercolateShelfBooks(
                    api: api,
                    title: title,
                    books: books,
                    papers: papers,
                  ),
          ),
        );
        final wishes = hidden.contains('wishes')
            ? const <(String, String)>[]
            : data.wishes;
        return [
          Center(
            child: PercolateFace(
              name: shown,
              emoji: card?.emoji,
              color: card?.color,
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            header: true,
            child: Text(
              shown,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          if (card != null) ...[
            Text(
              l10n.percolateMemberSince(
                card.username,
                DateFormat.yMMMM(
                  Localizations.localeOf(context).toString(),
                ).format(card.joined),
              ),
              textAlign: TextAlign.center,
              style: percolateSoft(context),
            ),
            if (card.bio.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 10, 32, 0),
                child: Text(card.bio, textAlign: TextAlign.center),
              ),
          ],
          if (card?.stats case final stats? when !hidden.contains('stats')) ...[
            if (card!.picks.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final stat in card.picks)
                      _Number(
                        percolateStatValue(l10n, stat, stats[stat] ?? 0),
                        percolateStatLabel(l10n, stat),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                percolateRangeName(l10n, card.range),
                textAlign: TextAlign.center,
                style: percolateSoft(context).copyWith(fontSize: 13),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (_mine && card != null)
            PercolateRows(
              children: [
                PercolateRow(
                  leading: const Icon(Icons.edit_outlined),
                  title: l10n.percolateEditProfile,
                  onTap: () async {
                    await percolateOpen(
                      context,
                      PercolateEditProfileScreen(api: api, card: card),
                    );
                    await act(() async {});
                  },
                ),
                PercolateRow(
                  leading: const Icon(Icons.bar_chart_outlined),
                  title: l10n.percolateChooseStats,
                  onTap: () =>
                      open(PercolateStatPicksScreen(api: api, card: card)),
                ),
                PercolateRow(
                  leading: const Icon(Icons.lock_outline),
                  title: l10n.percolateWhoSees,
                  subtitle: l10n.percolateOwnProfileNote,
                  onTap: () async {
                    await percolateOpen(
                      context,
                      PercolatePrivacyScreen(api: api),
                    );
                    await act(() async {});
                  },
                ),
              ],
            )
          else if (!_mine)
            _Actions(
              api: api,
              person: person,
              name: shown,
              friendship: data.friendship,
              act: act,
            ),
          if (reading.isEmpty &&
              !showToBeRead &&
              !showRead &&
              named.isEmpty &&
              reviews.isEmpty &&
              wishes.isEmpty)
            PercolateNote(l10n.percolateNothingShared),
          if (reading.isNotEmpty)
            _Folding(
              title: l10n.percolateReadingNow,
              count: reading.length,
              child: PercolateRows(
                children: [
                  for (final r in reading)
                    PercolateRow(
                      title: data.titles[r.book] ?? r.title,
                      onTap: percolateOpensBook(context, api, id: r.book),
                      subtitle: switch (data.places[(person, r.work)]) {
                        final place? => percolatePlaceText(l10n, place),
                        null => l10n.percolatePercent(r.percent.round()),
                      },
                      below: PercolateProgress(r.percent),
                    ),
                ],
              ),
            ),
          if (showToBeRead || showRead || named.isNotEmpty || _mine) ...[
            PercolateHeading(l10n.percolateShelves),
            PercolateRows(
              children: [
                if (showToBeRead)
                  shelf(
                    leading: const Icon(Icons.bookmark_outline),
                    title: l10n.percolateToBeRead,
                    books: known(toBeRead),
                    scope: toBeRead?.scope ?? 'private',
                    onScope: (scope) =>
                        act(() => api.setToBeReadScope(toBeRead, scope)),
                    page: PercolateListScreen.toBeRead(api: api),
                  ),
                if (showRead)
                  shelf(
                    leading: const Icon(Icons.check),
                    title: l10n.percolateReadShelf,
                    books: read,
                    scope: data.readScope,
                    onScope: (scope) =>
                        act(() => api.setSharingChoice('read_scope', scope)),
                    page: PercolateReadScreen(api: api),
                  ),
                // mine is listed even while empty, to add to
                if (_mine)
                  PercolateRow(
                    leading: const PatchIcon(PatchIcons.favorite),
                    title: l10n.percolateWishes,
                    subtitle: l10n.percolateBookCount(data.wishes.length),
                    onTap: () => open(PercolateWishesScreen(api: api)),
                  ),
                for (final s in named)
                  shelf(
                    leading: percolateShelfIcon(s.icon),
                    title: s.name,
                    books: known(s),
                    scope: s.scope,
                    onScope: (scope) =>
                        act(() => api.setShelfScope(s.id, scope)),
                    page: PercolateListScreen.shelf(api: api, id: s.id),
                  ),
              ],
            ),
          ],
          if (reviews.isNotEmpty) ...[
            PercolateHeading(l10n.percolateReviews),
            PercolateRows(
              children: [
                for (final (title, stars, body, spoiler) in reviews)
                  PercolateRow(
                    title: title,
                    onTap: percolateOpensBook(context, api, title: title),
                    subtitle: [
                      l10n.percolateRating(percolateStars(stars)),
                      if (body.isNotEmpty && !spoiler) body,
                    ].join('\n'),
                  ),
              ],
            ),
          ],
          if (!_mine && wishes.isNotEmpty) ...[
            PercolateHeading(l10n.percolateWishes),
            PercolateRows(
              children: [
                for (final (title, author) in wishes)
                  PercolateRow(title: title, subtitle: author),
              ],
            ),
          ],
        ];
      },
    );
  }
}

/// Someone else's shelf, or one of mine that has no page of its own.
class PercolateShelfBooks extends StatelessWidget {
  const PercolateShelfBooks({
    required this.api,
    required this.title,
    required this.books,
    this.papers = const {},
    super.key,
  });

  final PercolateApi api;
  final String title;
  final List<String> books;

  /// Those of them that are someone else's printed copies, by id.
  final Map<String, PercolateListed> papers;

  static PercolateBook _paper(PercolateListed b) => PercolateBook(
    id: b.id,
    title: b.title,
    authors: b.authors,
    workId: b.work,
    isPaper: true,
  );

  @override
  Widget build(BuildContext context) => PercolatePage<List<PercolateBook>>(
    title: title,
    load: () async {
      final all = {for (final b in await api.books()) b.id: b};
      return [
        for (final id in books)
          ?all[id] ??
              switch (papers[id]) {
                final b? => _paper(b),
                null => null,
              },
      ];
    },
    builder: (context, found, act) => [
      if (found.isEmpty) PercolateNote(context.l10n.percolateShelfEmpty),
      if (found.isNotEmpty)
        PercolateRows(
          children: [
            for (final b in found)
              PercolateRow(
                leading: PercolateThumb(
                  child: PercolateCover(api: api, book: b, label: false),
                ),
                title: b.title,
                subtitle: [
                  if (b.authors.isNotEmpty) b.authors,
                  if (b.isPaper) context.l10n.percolatePaperBook,
                ].join(' · '),
                // their copy can't be opened, but I may have one of my own
                onTap:
                    percolateOpensBook(context, api, id: b.id) ??
                    (b.workId == null
                        ? null
                        : percolateOpensBook(context, api, work: b.workId)),
              ),
          ],
        ),
    ],
  );
}

/// A section under a heading that folds away, and stays as it was left.
class _Folding extends ConsumerStatefulWidget {
  const _Folding({
    required this.title,
    required this.count,
    required this.child,
  });

  final String title;
  final int count;
  final Widget child;

  @override
  ConsumerState<_Folding> createState() => _FoldingState();
}

class _FoldingState extends ConsumerState<_Folding> {
  static const _key = 'percolate_profile_reading_closed';
  bool _open = true;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final db = ref.read(appDatabaseProvider);
    final row = await (db.select(
      db.keyValueEntries,
    )..where((t) => t.key.equals(_key))).getSingleOrNull();
    if (row?.value == 'yes' && mounted) setState(() => _open = false);
  }

  Future<void> _toggle() async {
    setState(() => _open = !_open);
    final db = ref.read(appDatabaseProvider);
    await db
        .into(db.keyValueEntries)
        .insertOnConflictUpdate(
          KeyValueEntriesCompanion.insert(
            key: _key,
            value: _open ? 'no' : 'yes',
          ),
        );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        expanded: _open,
        child: InkWell(
          onTap: _toggle,
          child: Row(
            children: [
              Expanded(child: PercolateHeading(widget.title)),
              Text('${widget.count}', style: percolateSoft(context)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Icon(_open ? Icons.expand_more : Icons.chevron_right),
              ),
            ],
          ),
        ),
      ),
      if (_open) widget.child,
    ],
  );
}

class _Number extends StatelessWidget {
  const _Number(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: MergeSemantics(
      child: Column(
        children: [
          Text(
            value,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge!.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: percolateSoft(context).copyWith(fontSize: 13),
          ),
        ],
      ),
    ),
  );
}

/// What can be done about someone else.
class _Actions extends StatelessWidget {
  const _Actions({
    required this.api,
    required this.person,
    required this.name,
    required this.friendship,
    required this.act,
  });

  final PercolateApi api;
  final String person;
  final String name;
  final PercolateFriend? friendship;
  final Future<void> Function(Future<void> Function()) act;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final friend = friendship;
    return PercolateRows(
      children: [
        if (friend == null || (!friend.accepted && !friend.askedByMe))
          PercolateRow(
            leading: const Icon(Icons.add),
            title: friend == null
                ? l10n.percolateAddFriend
                : l10n.percolateAccept,
            onTap: () => act(() => api.requestFriend(person)),
          )
        else
          PercolateRow(
            title: friend.accepted
                ? l10n.percolateRemoveFriend(name)
                : l10n.percolateRequestSent,
            onTap: !friend.accepted
                ? null
                : () async {
                    if (await percolateConfirm(
                      context,
                      title: l10n.percolateRemoveFriend(name),
                      body: l10n.percolateRemoveFriendBody,
                      action: l10n.percolateRemove,
                    )) {
                      await act(() => api.removeFriend(person));
                    }
                  },
          ),
        PercolateRow(
          title: l10n.percolateReport,
          onTap: () async {
            final reason = await percolateAsk(
              context,
              l10n.percolateReportWhy,
              maxLength: 500,
            );
            if (reason == null || !context.mounted) return;
            await act(() async {
              await api.report('profile', person, reason);
              if (context.mounted) {
                percolateSay(context, l10n.percolateReported);
              }
            });
          },
        ),
        PercolateRow(
          title: l10n.percolateBlock(name),
          danger: true,
          onTap: () async {
            if (await percolateConfirm(
                  context,
                  title: l10n.percolateBlock(name),
                  body: l10n.percolateBlockBody,
                  action: l10n.percolateBlock(name),
                ) &&
                context.mounted) {
              final navigator = Navigator.of(context);
              await act(() => api.block(person));
              navigator.pop();
            }
          },
        ),
      ],
    );
  }
}

/// My picture, name, a few words, and which parts my page shows.
class PercolateEditProfileScreen extends StatefulWidget {
  const PercolateEditProfileScreen({
    required this.api,
    required this.card,
    super.key,
  });

  final PercolateApi api;
  final PercolateProfileCard card;

  @override
  State<PercolateEditProfileScreen> createState() =>
      _PercolateEditProfileScreenState();
}

class _PercolateEditProfileScreenState
    extends State<PercolateEditProfileScreen> {
  late final _name = TextEditingController(text: widget.card.name);
  late final _username = TextEditingController(text: widget.card.username);
  late final _bio = TextEditingController(text: widget.card.bio);
  late String? _emoji = widget.card.emoji;
  late int? _color = widget.card.color;
  late final _hidden = {...widget.card.hidden};
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  static final _allowed = RegExp(r'^[a-z0-9_]{3,30}$');

  String get _typed => _username.text.trim().toLowerCase();

  Future<void> _save() async {
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final saved = await percolateTry(
      context,
      () => widget.api.saveProfile(
        name: _name.text.trim(),
        bio: _bio.text.trim(),
        emoji: _emoji,
        color: _color,
        hidden: _hidden,
        username: _typed == widget.card.username ? null : _typed,
      ),
    );
    if (saved) return navigator.pop();
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget face(Widget child, bool picked, VoidCallback onTap, String label) =>
        Semantics(
          button: true,
          selected: picked,
          label: label,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: picked
                      ? Theme.of(context).colorScheme.primary
                      : Colors.transparent,
                  width: 3,
                ),
              ),
              // the label says it once
              child: ExcludeSemantics(child: child),
            ),
          ),
        );
    const sections = ['stats', 'reading', 'shelves', 'reviews', 'wishes'];
    final names = [
      l10n.percolateStats,
      l10n.percolateReadingNow,
      l10n.percolateShelves,
      l10n.percolateReviews,
      l10n.percolateWishes,
    ];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PercolateBar(title: l10n.percolateEditProfile),
      body: Builder(
        builder: (context) => percolateList(context, [
          Center(
            child: PercolateFace(
              name: _name.text,
              emoji: _emoji,
              color: _color,
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                TextField(
                  controller: _name,
                  maxLength: 80,
                  decoration: InputDecoration(
                    labelText: l10n.percolateYourName,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                ValueListenableBuilder(
                  valueListenable: _username,
                  builder: (context, value, _) => TextField(
                    controller: _username,
                    maxLength: 30,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: l10n.percolateUsername,
                      helperText: l10n.percolateUsernameRule,
                      helperMaxLines: 2,
                      errorText: _allowed.hasMatch(_typed)
                          ? null
                          : l10n.percolateUsernameRule,
                      errorMaxLines: 2,
                    ),
                  ),
                ),
                TextField(
                  controller: _bio,
                  maxLength: 500,
                  minLines: 2,
                  maxLines: 5,
                  decoration: InputDecoration(
                    labelText: l10n.percolateAboutYou,
                  ),
                ),
              ],
            ),
          ),
          PercolateHeading(l10n.percolatePicture),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                face(
                  const Icon(Icons.person_outline),
                  _emoji == null,
                  () => setState(() => _emoji = null),
                  l10n.percolateYourInitial,
                ),
                for (final e in _faces)
                  face(
                    Text(e, style: const TextStyle(fontSize: 24)),
                    _emoji == e,
                    () => setState(() => _emoji = e),
                    e,
                  ),
              ],
            ),
          ),
          PercolateHeading(l10n.percolateColor),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final (i, c) in percolateProfileColors.indexed)
                  face(
                    CircleAvatar(backgroundColor: c, radius: 17),
                    _color == i,
                    () => setState(() => _color = i),
                    l10n.percolateColorNumber(i + 1),
                  ),
              ],
            ),
          ),
          PercolateHeading(l10n.percolateOnProfile),
          PercolateRows(
            children: [
              for (final (i, section) in sections.indexed)
                SwitchListTile(
                  title: Text(names[i]),
                  value: !_hidden.contains(section),
                  onChanged: (on) => setState(
                    () => on ? _hidden.remove(section) : _hidden.add(section),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Text(
              l10n.percolateHideNote,
              style: percolateSoft(context).copyWith(fontSize: 13),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ListenableBuilder(
              listenable: Listenable.merge([_name, _username]),
              builder: (context, _) => PercolateMainButton(
                label: l10n.percolateSave,
                onPressed:
                    _saving ||
                        _name.text.trim().isEmpty ||
                        !_allowed.hasMatch(_typed)
                    ? null
                    : _save,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
