import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_sharing.dart';
import 'percolate_widgets.dart';

/// What each spice level means.
String percolateSpice(AppLocalizations l10n, int level) => switch (level) {
  0 => l10n.percolateSpice0,
  1 => l10n.percolateSpice1,
  2 => l10n.percolateSpice2,
  3 => l10n.percolateSpice3,
  4 => l10n.percolateSpice4,
  _ => l10n.percolateSpice5,
};

String percolateAudience(AppLocalizations l10n, String audience) =>
    switch (audience) {
      'children' => l10n.percolateAudienceChildren,
      'middle_grade' => l10n.percolateAudienceMiddle,
      'young_adult' => l10n.percolateAudienceYoung,
      'new_adult' => l10n.percolateAudienceNew,
      _ => l10n.percolateAudienceAdult,
    };

String _sourceName(String source) => switch (source) {
  'openlibrary' => 'Open Library',
  'hardcover' => 'Hardcover',
  'googlebooks' => 'Google Books',
  _ => source,
};

class _Data {
  _Data({
    required this.details,
    required this.reviews,
    required this.follows,
    required this.followable,
    required this.notes,
    required this.choices,
    required this.shares,
    required this.friends,
    required this.circles,
    required this.admin,
  });
  final PercolateBookDetails details;
  final List<PercolateReview> reviews;
  final List<PercolateFollow> follows;
  final List<(String, String, bool)> followable;
  final List<PercolateShared> notes;
  final ({bool own, bool others}) choices;
  final Set<String> shares;
  final List<PercolateFriend> friends;
  final List<PercolateCircle> circles;
  final bool admin;
}

/// A book's own page: what it is, what's in it, and what people shared.
class PercolateBookScreen extends StatefulWidget {
  const PercolateBookScreen({required this.api, required this.book, super.key});

  final PercolateApi api;
  final PercolateBook book;

  @override
  State<PercolateBookScreen> createState() => _PercolateBookScreenState();
}

class _PercolateBookScreenState extends State<PercolateBookScreen> {
  bool _warningsShown = false;

  PercolateApi get api => widget.api;
  PercolateBook get book => widget.book;

  Future<_Data> _load() async => _Data(
    details: await api.bookDetails(book.id, book.workId),
    reviews: book.workId == null ? const [] : await api.reviews(book.workId!),
    follows: await api.follows(),
    followable: await api.followable(book.id),
    notes: await api.sharedNotes(book.id),
    choices: await api.highlightChoices(),
    shares: await api.progressShares(book.id),
    friends: [
      for (final f in await api.friends())
        if (f.accepted) f,
    ],
    circles: [
      for (final c in await api.circles())
        if (c.joined) c,
    ],
    admin: await api.isAdmin(),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<_Data>(
      title: book.title,
      load: _load,
      builder: (context, data, act) {
        final d = data.details;
        final mine = d.row['owner_id'] == api.me;
        final canEdit = mine || data.admin;
        final ratings = [for (final r in data.reviews) r.rating];
        return ListView(
          children: [
            ListTile(
              title: Text(
                d.text('title'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              subtitle: Text(
                [
                  if (d.text('subtitle').isNotEmpty) d.text('subtitle'),
                  if (book.authors.isNotEmpty) book.authors,
                  ?book.seriesLabel,
                ].join('\n'),
              ),
            ),
            if (d.text('description').isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(d.text('description')),
              ),
            PercolateHeading(l10n.percolateRatings),
            if (ratings.isEmpty && d.outside.isEmpty)
              ListTile(title: Text(l10n.percolateNoRatings)),
            if (ratings.isNotEmpty)
              ListTile(
                title: Text(l10n.percolateMembers),
                subtitle: Text(
                  l10n.percolateRatingCount(
                    (ratings.reduce((a, b) => a + b) / ratings.length)
                        .toStringAsFixed(1),
                    ratings.length,
                  ),
                ),
              ),
            for (final (source, average, votes) in d.outside)
              ListTile(
                title: Text(_sourceName(source)),
                subtitle: Text(
                  l10n.percolateRatingCount(average.toStringAsFixed(1), votes),
                ),
              ),
            ..._content(context, data, act, mine),
            if (data.followable.isNotEmpty) ...[
              PercolateHeading(l10n.percolateNewReleases),
              for (final (id, name, series) in data.followable)
                if (data.follows
                        .where((f) => f.person == id || f.series == id)
                        .firstOrNull
                    case final follow)
                  SwitchListTile(
                    title: Text(l10n.percolateFollow(name)),
                    value: follow != null,
                    onChanged: (v) => act(
                      () => v
                          ? api.follow(id, series: series)
                          : api.unfollow(follow!.id),
                    ),
                  ),
            ],
            if (data.friends.isNotEmpty || data.circles.isNotEmpty) ...[
              PercolateHeading(l10n.percolateShareProgress),
              for (final f in data.friends)
                SwitchListTile(
                  title: Text(f.name),
                  value: data.shares.contains(f.id),
                  onChanged: (v) => act(
                    () => api.setProgressShare(book.id, friend: f.id, on: v),
                  ),
                ),
              for (final c in data.circles)
                SwitchListTile(
                  title: Text(c.name),
                  value: data.shares.contains(c.id),
                  onChanged: (v) => act(
                    () => api.setProgressShare(book.id, circle: c.id, on: v),
                  ),
                ),
            ],
            ..._notes(context, data, act),
            if (canEdit) ...[
              PercolateHeading(l10n.percolateManage),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(l10n.percolateEditDetails),
                onTap: () async {
                  await percolateOpen(
                    context,
                    PercolateEditBookScreen(
                      api: api,
                      book: book.id,
                      details: d,
                      owner: mine,
                    ),
                  );
                  await act(() async {});
                },
              ),
              if (mine) ...[
                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: Text(l10n.percolateWhoCanSee),
                  onTap: () => percolateOpen(
                    context,
                    PercolateBookAccessScreen(api: api, book: book),
                  ),
                ),
                SwitchListTile(
                  title: Text(l10n.percolateLendable),
                  subtitle: Text(l10n.percolateLendableBody),
                  value: d.row['lendable'] != false,
                  onChanged: (v) =>
                      act(() => api.editBook(book.id, {'lendable': v})),
                ),
                SwitchListTile(
                  title: Text(l10n.percolateKindleAllowed),
                  value: d.row['kindle_allowed'] == true,
                  onChanged: (v) =>
                      act(() => api.editBook(book.id, {'kindle_allowed': v})),
                ),
              ],
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(l10n.percolateDeleteBook),
                onTap: () async {
                  if (!await percolateConfirm(
                    context,
                    title: l10n.percolateDeleteBook,
                    body: l10n.percolateDeleteBookBody,
                    action: l10n.percolateDelete,
                  )) {
                    return;
                  }
                  await act(() async {
                    await api.trashBook(book.id);
                    if (context.mounted) Navigator.pop(context);
                  });
                },
              ),
            ],
          ],
        );
      },
    );
  }

  /// Audience, spice, warnings and readers' suggestions.
  List<Widget> _content(
    BuildContext context,
    _Data data,
    Future<void> Function(Future<void> Function()) act,
    bool mine,
  ) {
    final l10n = context.l10n;
    final d = data.details;
    final audience = d.row['audience'] as String?;
    String suggestion(String? warning, int? spice) => warning != null
        ? d.warningNames[warning] ?? warning
        : percolateSpice(l10n, spice ?? 0);
    return [
      PercolateHeading(l10n.percolateWhatsInIt),
      ListTile(
        title: Text(
          d.age == null ? l10n.percolateUnrated : l10n.percolateAge(d.age!),
        ),
        subtitle: Text(
          [
            if (audience != null) percolateAudience(l10n, audience),
            if (d.spice != null) percolateSpice(l10n, d.spice!),
            ...d.tags,
          ].join(' · '),
        ),
      ),
      // warnings can spoil the story, so they wait to be asked for
      if (!_warningsShown)
        TextButton(
          onPressed: () => setState(() => _warningsShown = true),
          child: Text(l10n.percolateShowWarnings),
        )
      else ...[
        if (d.warnings.isEmpty) ListTile(title: Text(l10n.percolateNoWarnings)),
        for (final w in d.warnings)
          ListTile(
            leading: const Icon(Icons.warning_amber_outlined),
            title: Text(d.warningNames[w] ?? w),
          ),
      ],
      if (mine)
        for (final (id, warning, spice) in d.suggestions)
          ListTile(
            title: Text(l10n.percolateSuggested(suggestion(warning, spice))),
            trailing: Wrap(
              children: [
                TextButton(
                  onPressed: () => act(() => api.decideSuggestion(id, true)),
                  child: Text(l10n.percolateAccept),
                ),
                TextButton(
                  onPressed: () => act(() => api.decideSuggestion(id, false)),
                  child: Text(l10n.percolateDecline),
                ),
              ],
            ),
          )
      else
        TextButton(
          onPressed: () async {
            final choice = await percolatePick<String>(context, [
              for (final MapEntry(:key, :value) in d.warningNames.entries)
                if (!d.warnings.contains(key)) (key, value),
              for (var i = 0; i <= 5; i++) ('$i', percolateSpice(l10n, i)),
            ]);
            if (choice == null) return;
            final level = int.tryParse(choice);
            await act(() async {
              await api.suggestRating(
                book.id,
                warning: level == null ? choice : null,
                spice: level,
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.percolateSuggestionSent)),
                );
              }
            });
          },
          child: Text(l10n.percolateSuggest),
        ),
    ];
  }

  List<Widget> _notes(
    BuildContext context,
    _Data data,
    Future<void> Function(Future<void> Function()) act,
  ) {
    final l10n = context.l10n;
    if (data.notes.isEmpty) return const [];
    String scope(PercolateShared n) => switch (n.scope) {
      'friends' => l10n.percolateScopeFriends,
      'public' => l10n.percolateScopeEveryone,
      'group' =>
        data.circles.where((c) => c.id == n.group).firstOrNull?.name ??
            l10n.percolateCircles,
      _ => l10n.percolateScopeMe,
    };
    final shown = [
      for (final n in data.notes)
        if (n.mine ? data.choices.own : data.choices.others) n,
    ];
    return [
      PercolateHeading(l10n.percolateHighlightsNotes),
      SwitchListTile(
        title: Text(l10n.percolateShowMine),
        value: data.choices.own,
        onChanged: (v) =>
            act(() => api.setPreference('show_own_highlights', v)),
      ),
      SwitchListTile(
        title: Text(l10n.percolateShowOthers),
        value: data.choices.others,
        onChanged: (v) =>
            act(() => api.setPreference('show_others_highlights', v)),
      ),
      for (final n in shown)
        ListTile(
          title: Text(n.quote.isNotEmpty ? n.quote : n.note),
          subtitle: Text(
            [
              if (n.quote.isNotEmpty && n.note.isNotEmpty) n.note,
              n.mine ? scope(n) : n.who,
            ].join('\n'),
          ),
          trailing: !n.mine
              ? null
              : TextButton(
                  onPressed: () async {
                    final choice = await percolatePick<(String, String?)>(
                      context,
                      [
                        (('private', null), l10n.percolateScopeMe),
                        (('friends', null), l10n.percolateScopeFriends),
                        for (final c in data.circles) (('group', c.id), c.name),
                        (('public', null), l10n.percolateScopeEveryone),
                      ],
                      current: (n.scope, n.group),
                    );
                    if (choice == null) return;
                    await act(
                      () => api.shareNote(
                        n.table,
                        n.id,
                        scope: choice.$1,
                        circle: choice.$2,
                      ),
                    );
                  },
                  child: Text(l10n.percolateShare),
                ),
        ),
    ];
  }
}

/// Changes a book's details, rating and warnings. Only its owner may change
/// the warnings and tags.
class PercolateEditBookScreen extends StatefulWidget {
  const PercolateEditBookScreen({
    required this.api,
    required this.book,
    required this.details,
    required this.owner,
    super.key,
  });

  final PercolateApi api;
  final String book;
  final PercolateBookDetails details;
  final bool owner;

  @override
  State<PercolateEditBookScreen> createState() =>
      _PercolateEditBookScreenState();
}

class _PercolateEditBookScreenState extends State<PercolateEditBookScreen> {
  late final d = widget.details;
  late final _title = TextEditingController(text: d.text('title'));
  late final _subtitle = TextEditingController(text: d.text('subtitle'));
  late final _description = TextEditingController(text: d.text('description'));
  late final _language = TextEditingController(text: d.text('language'));
  late final _age = TextEditingController(
    text: d.row['min_age']?.toString() ?? '',
  );
  late final _tags = TextEditingController(text: d.tags.join(', '));
  late String? _audience = d.row['audience'] as String?;
  late int? _spice = d.spice;
  late final _warnings = {...d.warnings};
  String? _error;
  bool _busy = false;

  /// The match picked from a lookup, for its ISBN and ratings.
  PercolateFound? _found;
  bool _canLookUp = false;

  /// Null until loaded; only the owner edits who wrote the book.
  PercolateCredits? _credits;
  final _authors = TextEditingController();
  final _narrators = TextEditingController();
  final _series = TextEditingController();
  final _number = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.owner) _loadCredits();
    widget.api.features().then((can) {
      if (mounted && can.lookup) setState(() => _canLookUp = true);
    });
  }

  /// Fills the fields from a match, for checking before saving.
  Future<void> _lookUp() async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final found = await widget.api.lookup(
        widget.book,
        title: _title.text.trim(),
        author: _authors.text.split('\n').first.trim(),
      );
      if (!mounted) return;
      if (found.isEmpty) {
        setState(() => _error = l10n.percolateNothingFound);
        return;
      }
      final pick = await percolatePick<PercolateFound>(context, [
        for (final f in found)
          (
            f,
            [
              f.title,
              f.authors.join(', '),
              ?f.year?.toString(),
            ].where((s) => s.isNotEmpty).join(' · '),
          ),
      ]);
      if (pick == null) return;
      var about = pick.description;
      if (about.isEmpty && pick.source == 'openlibrary') {
        about = await widget.api.workDescription(pick.id);
      }
      if (!mounted) return;
      setState(() {
        _found = pick;
        if (pick.title.isNotEmpty) _title.text = pick.title;
        if (pick.subtitle.isNotEmpty) _subtitle.text = pick.subtitle;
        if (about.isNotEmpty) _description.text = about;
        if (_credits != null && pick.authors.isNotEmpty) {
          _authors.text = pick.authors.join('\n');
        }
      });
    } on PercolateException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadCredits() async {
    try {
      final c = await widget.api.bookCredits(widget.book);
      if (!mounted) return;
      _authors.text = c.authors.join('\n');
      _narrators.text = c.narrators.join('\n');
      _series.text = c.series;
      _number.text = _numbered(c.sequence);
      setState(() => _credits = c);
    } on PercolateException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  static String _numbered(num? n) => n == null
      ? ''
      : n == n.roundToDouble()
      ? '${n.round()}'
      : '$n';

  Future<void> _saveCredits() async {
    final c = _credits;
    if (c == null) return;
    List<String>? changed(TextEditingController field, List<String> was) {
      final now = [
        for (final line in field.text.split('\n'))
          if (line.trim().isNotEmpty) line.trim(),
      ];
      return now.join('\n') == was.join('\n') ? null : now;
    }

    final authors = changed(_authors, c.authors);
    final narrators = changed(_narrators, c.narrators);
    final number = num.tryParse(_number.text.trim());
    final series =
        _series.text.trim() != c.series ||
        _number.text.trim() != _numbered(c.sequence);
    if (authors == null && narrators == null && !series) return;
    await widget.api.setBookCredits(
      widget.book,
      authors: authors,
      narrators: narrators,
      series: series ? _series.text.trim() : null,
      sequence: series ? number : null,
    );
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _subtitle,
      _description,
      _language,
      _age,
      _tags,
      _authors,
      _narrators,
      _series,
      _number,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final age = int.tryParse(_age.text.trim());
    if (_title.text.trim().isEmpty ||
        (_age.text.trim().isNotEmpty && (age == null || age < 0 || age > 18))) {
      setState(() => _error = l10n.percolateCheckDetails);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    String? value(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    try {
      await widget.api.editBook(widget.book, {
        'title': _title.text.trim(),
        'subtitle': value(_subtitle),
        'description': value(_description),
        'language': value(_language),
        'audience': _audience,
        'spice': _spice,
        'min_age': age,
      });
      if (widget.owner) {
        for (final w in {...d.warnings, ..._warnings}) {
          if (d.warnings.contains(w) != _warnings.contains(w)) {
            await widget.api.setWarning(widget.book, w, _warnings.contains(w));
          }
        }
        final tags = {
          for (final t in _tags.text.split(','))
            if (t.trim().isNotEmpty) t.trim().toLowerCase(),
        };
        if (tags.length != d.tags.length || !tags.containsAll(d.tags)) {
          await widget.api.setTags(widget.book, tags);
        }
        await _saveCredits();
      }
      final found = _found;
      if (found != null) {
        await widget.api.linkDetails(
          widget.book,
          isbn: found.isbn,
          work: found.source == 'openlibrary' ? found.id : '',
        );
      }
      if (mounted) Navigator.pop(context);
    } on PercolateException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    int lines = 1,
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      controller: c,
      minLines: 1,
      maxLines: lines,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: label),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.percolateEditDetails)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _field(_title, l10n.percolateTitleField),
            if (_canLookUp)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: _busy ? null : _lookUp,
                  child: Text(l10n.percolateLookUp),
                ),
              ),
            _field(_subtitle, l10n.percolateSubtitleField),
            if (_credits != null) ...[
              _field(_authors, l10n.percolateAuthorsField, lines: 5),
              _field(_narrators, l10n.percolateNarratorsField, lines: 5),
              _field(_series, l10n.percolateSeriesField),
              _field(
                _number,
                l10n.percolateSeriesNumber,
                keyboard: TextInputType.number,
              ),
            ],
            _field(_description, l10n.percolateDescriptionField, lines: 6),
            _field(_language, l10n.percolateLanguageField),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.percolateAudienceField),
              subtitle: Text(
                _audience == null
                    ? l10n.percolateNotSaid
                    : percolateAudience(l10n, _audience!),
              ),
              onTap: () async {
                final choice = await percolatePick<String>(context, [
                  ('', l10n.percolateNotSaid),
                  for (final a in percolateAudiences)
                    (a, percolateAudience(l10n, a)),
                ]);
                if (choice != null) {
                  setState(() => _audience = choice.isEmpty ? null : choice);
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.percolateSpiceField),
              subtitle: Text(
                _spice == null
                    ? l10n.percolateNotSaid
                    : percolateSpice(l10n, _spice!),
              ),
              onTap: () async {
                final choice = await percolatePick<int>(context, [
                  (-1, l10n.percolateNotSaid),
                  for (var i = 0; i <= 5; i++) (i, percolateSpice(l10n, i)),
                ]);
                if (choice != null) {
                  setState(() => _spice = choice < 0 ? null : choice);
                }
              },
            ),
            _field(
              _age,
              l10n.percolateAgeField,
              keyboard: TextInputType.number,
            ),
            if (widget.owner) ...[
              _field(_tags, l10n.percolateTagsField),
              PercolateHeading(l10n.percolateWarnings),
              for (final MapEntry(:key, :value) in d.warningNames.entries)
                CheckboxListTile(
                  title: Text(value),
                  value: _warnings.contains(key),
                  onChanged: (v) => setState(
                    () =>
                        v == true ? _warnings.add(key) : _warnings.remove(key),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}

/// Books deleted in the last 30 days, which can still come back.
class PercolateDeletedScreen extends StatelessWidget {
  const PercolateDeletedScreen({required this.api, super.key});

  final PercolateApi api;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<List<(String, String, DateTime)>>(
      title: l10n.percolateDeletedBooks,
      load: api.deletedBooks,
      builder: (context, books, act) => ListView(
        children: [
          ListTile(title: Text(l10n.percolateDeletedKept)),
          if (books.isEmpty) ListTile(title: Text(l10n.percolateNoDeleted)),
          for (final (id, title, at) in books)
            ListTile(
              title: Text(title),
              subtitle: Text(
                MaterialLocalizations.of(context).formatMediumDate(at),
              ),
              trailing: TextButton(
                onPressed: () => act(() => api.trashBook(id, restore: true)),
                child: Text(l10n.percolateRestore),
              ),
            ),
        ],
      ),
    );
  }
}
