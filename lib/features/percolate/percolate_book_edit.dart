import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'percolate_api.dart';
import 'percolate_widgets.dart';
import 'percolate_book.dart';

/// Who may see how far I am in a book.
class PercolateProgressSharesScreen extends StatelessWidget {
  const PercolateProgressSharesScreen({
    required this.api,
    required this.book,
    super.key,
  });

  final PercolateApi api;
  final PercolateBook book;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<
      (Set<String>, List<PercolateFriend>, List<PercolateCircle>, bool)
    >(
      title: l10n.percolateShareProgress,
      load: () async => (
        await api.progressShares(book.id),
        [
          for (final f in await api.friends())
            if (f.accepted) f,
        ],
        [
          for (final c in await api.circles())
            if (c.joined) c,
        ],
        await api.progressSharedWithFriends(book.id),
      ),
      builder: (context, data, act) {
        final (shares, friends, circles, everyFriend) = data;
        if (friends.isEmpty && circles.isEmpty && !everyFriend) {
          return [PercolateNote(l10n.percolateNoFriends)];
        }
        return [
          PercolateRows(
            children: [
              if (friends.isNotEmpty || everyFriend)
                SwitchListTile(
                  title: Text(l10n.percolateAllFriends),
                  subtitle: Text(l10n.percolateAllFriendsHint),
                  value: everyFriend,
                  onChanged: (v) =>
                      act(() => api.setProgressFriendsShare(book.id, on: v)),
                ),
              // one by one only matters while not all of them
              for (final f in everyFriend ? const <PercolateFriend>[] : friends)
                SwitchListTile(
                  secondary: PercolateAvatar(f.name, size: 32),
                  title: Text(f.name),
                  value: shares.contains(f.id),
                  onChanged: (v) => act(
                    () => api.setProgressShare(book.id, friend: f.id, on: v),
                  ),
                ),
              for (final c in circles)
                SwitchListTile(
                  secondary: PercolateAvatar(c.name, size: 32),
                  title: Text(c.name),
                  value: shares.contains(c.id),
                  onChanged: (v) => act(
                    () => api.setProgressShare(book.id, circle: c.id, on: v),
                  ),
                ),
            ],
          ),
        ];
      },
    );
  }
}

/// Follows a book's authors and series, to hear about new books.
class PercolateFollowScreen extends StatelessWidget {
  const PercolateFollowScreen({
    required this.api,
    required this.book,
    super.key,
  });

  final PercolateApi api;
  final PercolateBook book;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PercolatePage<(List<(String, String, bool)>, List<PercolateFollow>)>(
      title: l10n.percolateNewReleases,
      load: () async => (await api.followable(book.id), await api.follows()),
      builder: (context, data, act) => [
        if (data.$1.isEmpty) PercolateNote(l10n.percolateNoneToFollow),
        PercolateRows(
          children: [
            for (final (id, name, series) in data.$1)
              if (data.$2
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
        ),
      ],
    );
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

  /// The year field shows once the server has said it keeps one.
  final _year = TextEditingController();
  bool _keepsYear = false;
  int? _wasYear;

  /// The page count, likewise.
  final _pageCount = TextEditingController();
  bool _keepsPages = false;
  int? _wasPages;

  @override
  void initState() {
    super.initState();
    if (widget.owner) _loadCredits();
    _loadYear();
    _loadPages();
    widget.api.features().then((can) {
      if (mounted && can.lookup) setState(() => _canLookUp = true);
    });
  }

  Future<void> _loadYear() async {
    try {
      final year = await widget.api.publishedYear(widget.book);
      if (!mounted) return;
      _wasYear = year;
      _year.text = year?.toString() ?? '';
      setState(() => _keepsYear = true);
    } on PercolateException {
      // an older server: no year to edit
    }
  }

  Future<void> _loadPages() async {
    try {
      final pages = await widget.api.pageCount(widget.book);
      if (!mounted) return;
      _wasPages = pages;
      _pageCount.text = pages?.toString() ?? '';
      setState(() => _keepsPages = true);
    } on PercolateException {
      // an older server: no page count to edit
    }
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
      ], title: l10n.percolateLookUp);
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
        if (pick.year case final year? when _keepsYear) {
          _year.text = '$year';
        }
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
      _year,
      _pageCount,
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
    final year = int.tryParse(_year.text.trim());
    final pages = int.tryParse(_pageCount.text.trim());
    if (_title.text.trim().isEmpty ||
        (_pageCount.text.trim().isNotEmpty &&
            (pages == null || pages < 1 || pages > 100000)) ||
        (_year.text.trim().isNotEmpty &&
            (year == null || year < 1 || year > 9999)) ||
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
        if (_keepsYear && year != _wasYear) 'published_year': year,
        if (_keepsPages && pages != _wasPages) 'page_count': pages,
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

  /// Looks like a field, and opens a list to choose from.
  Widget _choice(String label, String value, {required VoidCallback onTap}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: label,
                suffixIcon: const Icon(Icons.expand_more),
              ),
              // the colours of the paper it's on, not of the page around it
              child: Builder(
                builder: (context) =>
                    Text(value, style: Theme.of(context).textTheme.bodyLarge),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PercolateBar(title: l10n.percolateEditDetails),
      body: Builder(
        builder: (context) => percolateList(context, [
          PercolatePad(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _field(_title, l10n.percolateTitleField),
                if (_canLookUp)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      style: percolateFlush,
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
                if (_keepsYear)
                  _field(
                    _year,
                    l10n.percolateYearField,
                    keyboard: TextInputType.number,
                  ),
                if (_keepsPages)
                  _field(
                    _pageCount,
                    l10n.percolatePagesField,
                    keyboard: TextInputType.number,
                  ),
                _choice(
                  l10n.percolateAudienceField,
                  _audience == null
                      ? l10n.percolateNotSaid
                      : percolateAudience(l10n, _audience!),
                  onTap: () async {
                    final choice = await percolatePick<String>(
                      context,
                      [
                        ('', l10n.percolateNotSaid),
                        for (final a in percolateAudiences)
                          (a, percolateAudience(l10n, a)),
                      ],
                      current: _audience ?? '',
                      title: l10n.percolateAudienceField,
                    );
                    if (choice != null) {
                      setState(
                        () => _audience = choice.isEmpty ? null : choice,
                      );
                    }
                  },
                ),
                _choice(
                  l10n.percolateSpiceField,
                  _spice == null
                      ? l10n.percolateNotSaid
                      : percolateSpice(l10n, _spice!),
                  onTap: () async {
                    final choice = await percolatePick<int>(
                      context,
                      [
                        (-1, l10n.percolateNotSaid),
                        for (var i = 0; i <= 5; i++)
                          (i, percolateSpice(l10n, i)),
                      ],
                      current: _spice ?? -1,
                      title: l10n.percolateSpiceField,
                    );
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
                if (widget.owner) ...[_field(_tags, l10n.percolateTagsField)],
              ],
            ),
          ),
          if (widget.owner && d.warningNames.isNotEmpty) ...[
            PercolateHeading(l10n.percolateWarnings),
            PercolateRows(
              children: [
                for (final MapEntry(:key, :value) in d.warningNames.entries)
                  CheckboxListTile(
                    title: Text(value),
                    value: _warnings.contains(key),
                    onChanged: (v) => setState(
                      () => v == true
                          ? _warnings.add(key)
                          : _warnings.remove(key),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          if (_error != null) PercolateNote(_error!, error: true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: PercolateMainButton(
              label: l10n.save,
              onPressed: _busy ? null : _save,
            ),
          ),
        ]),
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
      builder: (context, books, act) => [
        PercolateNote(
          [
            if (books.isEmpty) l10n.percolateNoDeleted,
            l10n.percolateDeletedKept,
          ].join(' '),
        ),
        if (books.isNotEmpty)
          PercolateRows(
            children: [
              for (final (id, title, at) in books)
                PercolateRow(
                  title: title,
                  subtitle: MaterialLocalizations.of(
                    context,
                  ).formatMediumDate(at),
                  trailing: TextButton(
                    onPressed: () =>
                        act(() => api.trashBook(id, restore: true)),
                    child: Text(l10n.percolateRestore),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
