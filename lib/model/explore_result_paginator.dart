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

/// Tracks successful and failed discovery page requests.
///
/// A failed request does not advance [currentPage], so retrying requests the
/// same page instead of silently skipping content.
class ExplorePaginationState {
  ExplorePaginationState({int initialPage = 1})
    : assert(initialPage > 0),
      _initialPage = initialPage,
      _currentPage = initialPage;

  final int _initialPage;
  int _currentPage;
  int? _failedPage;

  int get currentPage => _currentPage;

  int get nextPage => _failedPage ?? _currentPage + 1;

  int get retryPage => _failedPage ?? _currentPage;

  void markLoaded(int page) {
    _validatePage(page);
    _currentPage = page;
    _failedPage = null;
  }

  void markFailed(int page) {
    _validatePage(page);
    _failedPage = page;
  }

  void reset() {
    _currentPage = _initialPage;
    _failedPage = null;
  }

  void _validatePage(int page) {
    if (page < 1) {
      throw ArgumentError.value(page, 'page', 'must be greater than zero');
    }
  }
}
