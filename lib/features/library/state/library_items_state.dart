import '../../../models/library_item.dart';

class LibraryItemsState {
  const LibraryItemsState({
    required this.items,
    required this.total,
    int? fetched,
    required this.page,
    required this.isLoading,
    required this.error,
  }) : _fetched = fetched;

  const LibraryItemsState.initial()
    : items = const [],
      total = 0,
      _fetched = null,
      page = -1,
      isLoading = true,
      error = null;

  final List<LibraryItem> items;
  final int total;

  /// How many the server sent, where the app shows only some of them.
  final int? _fetched;
  final int page;
  final bool isLoading;
  final String? error;

  bool get hasMore => (_fetched ?? items.length) < total;

  /// With the pages in [next] after what is here.
  LibraryItemsState withMore(LibraryItemsState next) => LibraryItemsState(
    items: [...items, ...next.items],
    total: next.total,
    fetched: next._fetched == null ? null : (_fetched ?? 0) + next._fetched,
    page: next.page,
    isLoading: false,
    error: null,
  );

  LibraryItemsState copyWith({
    List<LibraryItem>? items,
    int? total,
    int? fetched,
    int? page,
    bool? isLoading,
    String? error,
  }) {
    return LibraryItemsState(
      items: items ?? this.items,
      total: total ?? this.total,
      fetched: fetched ?? _fetched,
      page: page ?? this.page,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}
