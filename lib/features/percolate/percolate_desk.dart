import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'percolate_api.dart';
import 'percolate_book.dart';
import 'percolate_have.dart';
import 'percolate_providers.dart';
import 'percolate_titles.dart';
import 'percolate_widgets.dart';

/// What every page may want to know of the open account's library, so a row
/// anywhere can open its book, and a change made in one place shows in others.
class PercolateDesk {
  /// Every book I can open.
  final books = ValueNotifier<List<PercolateBook>>(const []);

  /// How far I am in each book; 100 when it is finished.
  final percents = ValueNotifier<Map<String, double>>(const {});

  /// The books I am or was in, the latest first.
  List<String> recent = const [];

  /// The books on my to-be-read list, in order. Null while it isn't known, or
  /// on a server without one.
  final toBeRead = ValueNotifier<List<String>?>(null);

  /// The library by title, with where I am in each.
  PercolateTitles get titles =>
      PercolateTitles(books.value, percents: percents.value, recent: recent);

  /// The copy of [book]'s title that is on my to-be-read list.
  PercolateBook? listed(PercolateBook book) {
    final list = toBeRead.value ?? const [];
    return titles.copies(book).where((b) => list.contains(b.id)).firstOrNull;
  }

  /// Whether something changed that the list of books shows.
  bool changed = false;

  /// Goes up with every change, for pages that show it.
  final changes = ValueNotifier(0);

  /// Notes a change.
  void touch() {
    changed = true;
    changes.value++;
  }

  /// Goes to a tab: 0 Home, 1 Library, 2 Together, on its friends if asked.
  void Function(int tab, {bool friends})? show;

  /// Opens the whole player.
  void Function()? player;

  /// The copy with this id, or the one of this story I would open.
  PercolateBook? book(String? id, {String? work}) => id != null
      ? books.value.where((b) => b.id == id).firstOrNull
      : work == null
      ? null
      : titles.once(books.value.where((b) => b.workId == work)).firstOrNull;

  /// The one book in the library with this title, for what names no book.
  PercolateBook? titled(String title, {String author = ''}) {
    String plain(String s) => s.toLowerCase().trim();
    final same = [
      for (final b in books.value)
        if (plain(b.title) == plain(title)) b,
    ];
    if (same.length > 1 && author.isNotEmpty) {
      same.retainWhere((b) => plain(b.authors).contains(plain(author)));
    }
    final once = titles.once(same);
    return once.length == 1 ? once.single : null;
  }

  PercolateHave? _have;

  /// The book in the library that something found elsewhere is.
  PercolateBook? have(String title, {String author = '', String isbn = ''}) {
    if (!identical(_have?.books, books.value)) {
      _have = PercolateHave(books.value);
    }
    return _have!.find(title, author: author, isbn: isbn);
  }

  /// Reads the to-be-read list again.
  Future<void> readList(PercolateApi api) async {
    final list = await api.toBeRead();
    toBeRead.value = api.hasToBeRead == true ? list?.books ?? const [] : null;
  }

  /// Reads how far I am in everything.
  Future<void> readPlaces(PercolateApi api) async {
    final found = <String, double>{};
    for (final r in await api.myReading()) {
      found[r.book] = r.finished
          ? 100
          : found[r.book] == 100
          ? 100
          : found[r.book] ?? r.percent;
    }
    recent = found.keys.toList();
    percents.value = found;
  }

  void dispose() {
    books.dispose();
    percents.dispose();
    toBeRead.dispose();
    changes.dispose();
  }
}

final percolateDeskProvider = Provider<PercolateDesk>((ref) {
  // each account has its own
  ref.watch(percolateAccountProvider.select((a) => a?.profileId));
  final desk = PercolateDesk();
  ref.onDispose(desk.dispose);
  return desk;
});

/// The desk, from a page that has no ref of its own; null outside the app.
PercolateDesk? percolateDesk(BuildContext context) {
  final scope = context
      .getElementForInheritedWidgetOfExactType<UncontrolledProviderScope>();
  return scope == null
      ? null
      : ProviderScope.containerOf(
          context,
          listen: false,
        ).read(percolateDeskProvider);
}

/// Opens a book's page from wherever its id or work is known; null when it
/// isn't in my library, so the row shows it can't be opened.
VoidCallback? percolateOpensBook(
  BuildContext context,
  PercolateApi api, {
  String? id,
  String? work,
  String? title,
  String author = '',
}) {
  final desk = percolateDesk(context);
  if (desk == null) return null;
  final book = title != null
      ? desk.titled(title, author: author)
      : desk.book(id, work: work);
  if (book == null) return null;
  return () => percolateOpen(
    context,
    PercolateBookScreen(api: api, book: book, books: desk.books.value),
  );
}
