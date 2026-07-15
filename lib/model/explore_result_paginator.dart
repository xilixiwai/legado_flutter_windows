import '../data/entities/search_book.dart';

/// Keeps discovery pagination stable when a source repeats books across pages.
class ExploreResultPaginator {
  const ExploreResultPaginator._();

  /// Merges [incoming] after [existing], preserving the first appearance of
  /// every book URL. A repeated page therefore does not keep the discovery
  /// view loading forever.
  static ExplorePageMergeResult merge(
    List<SearchBook> existing,
    List<SearchBook> incoming,
  ) {
    final knownUrls = <String>{for (final book in existing) book.bookUrl};
    final merged = List<SearchBook>.of(existing);
    var addedCount = 0;

    for (final book in incoming) {
      if (knownUrls.add(book.bookUrl)) {
        merged.add(book);
        addedCount++;
      }
    }

    return ExplorePageMergeResult(books: merged, addedCount: addedCount);
  }
}

class ExplorePageMergeResult {
  final List<SearchBook> books;
  final int addedCount;

  const ExplorePageMergeResult({required this.books, required this.addedCount});

  bool get hasNewBooks => addedCount > 0;
}
