import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import '../data/dao/book_source_dao.dart';
import '../data/database/app_database.dart' hide BookSource;
import '../data/dao/search_keyword_dao.dart';
import '../data/dao/search_book_dao.dart';
import '../data/entities/book_source.dart';
import '../data/entities/search_book.dart';
import '../model/web_book.dart';
import '../model/search_result_aggregator.dart';
import '../utils/logger.dart';
import '../utils/source_variable_utils.dart';

class SearchProvider extends ChangeNotifier {
  final AppDatabase _database;
  late final SearchKeywordDao _keywordDao;
  late final SearchBookDao _searchBookDao;
  late final BookSourceDao _bookSourceDao;

  List<SearchBook> _searchResults = [];
  List<String> _searchHistory = [];
  String _currentKeyword = '';
  bool _isSearching = false;
  bool _hasMore = true;
  int _currentPage = 1;
  int _searchGeneration = 0;
  String? _errorMessage;
  bool _isDisposed = false;

  SearchProvider(this._database) {
    _keywordDao = SearchKeywordDao(_database);
    _searchBookDao = SearchBookDao(_database);
    _bookSourceDao = BookSourceDao(_database);
    _loadSearchHistory();
  }

  List<SearchBook> get searchResults => _searchResults;
  List<String> get searchHistory => _searchHistory;
  String get currentKeyword => _currentKeyword;
  bool get isSearching => _isSearching;
  bool get hasMore => _hasMore;
  String? get errorMessage => _errorMessage;

  bool _isActive(int generation) =>
      !_isDisposed && generation == _searchGeneration;

  Future<void> _loadSearchHistory() async {
    if (_isDisposed) return;
    try {
      final keywords = await _keywordDao.getRecentSearchKeywords(20);
      if (_isDisposed) return;
      _searchHistory = keywords.map((k) => k.word).toList();
      notifyListeners();
    } catch (e) {
      if (_isDisposed) return;
      LogHelper.error('加载搜索历史失败', error: e);
    }
  }

  Future<void> search({
    required List<BookSource> sources,
    required String keyword,
    bool isNewSearch = true,
  }) async {
    if (_isDisposed || keyword.isEmpty) return;
    LogHelper.info(
      '[SearchProvider] search called: keyword=$keyword, sources=${sources.length}, isNewSearch=$isNewSearch',
    );
    final generation = ++_searchGeneration;

    if (isNewSearch) {
      _currentPage = 1;
      _searchResults.clear();
      _hasMore = true;
    }

    _currentKeyword = keyword;
    _isSearching = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // 保存搜索关键词
      if (!_isActive(generation)) return;
      await _keywordDao.updateSearchKeywordUsage(keyword);
      if (!_isActive(generation)) return;
      await _loadSearchHistory();
      if (!_isActive(generation)) return;

      final sourcesToUse = await _withLatestSourceVariables(sources);
      if (!_isActive(generation)) return;

      // 执行搜索
      final results = await WebBook.searchBookFromMultipleSources(
        sources: sourcesToUse,
        keyword: keyword,
        page: _currentPage,
        onSourceVariablesStored: _persistSourceVariables,
      );
      if (!_isActive(generation)) return;

      // 构建源权重映射
      final sourceWeights = <String, int>{};
      for (final source in sources) {
        sourceWeights[source.bookSourceUrl] = source.weight;
      }

      // 去重、多源聚合、权重排序
      final aggregated = SearchResultAggregator.aggregate(
        results,
        keyword: keyword,
        sourceWeights: sourceWeights,
      );

      if (isNewSearch) {
        _searchResults = aggregated;
      } else {
        _searchResults = SearchResultAggregator.mergePages(
          _searchResults,
          aggregated,
          sourceWeights: sourceWeights,
        );
      }

      _hasMore = results.isNotEmpty;
      _currentPage++;
    } catch (e) {
      if (!_isActive(generation)) return;
      _errorMessage = '搜索失败: $e';
      LogHelper.error('搜索失败', error: e);
    } finally {
      if (_isActive(generation)) {
        _isSearching = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore({required List<BookSource> sources}) async {
    if (_isDisposed || _isSearching || !_hasMore || _currentKeyword.isEmpty) {
      return;
    }

    await search(
      sources: sources,
      keyword: _currentKeyword,
      isNewSearch: false,
    );
  }

  void clearResults() {
    if (_isDisposed) return;
    _searchGeneration++;
    _searchResults.clear();
    _currentKeyword = '';
    _currentPage = 1;
    _hasMore = true;
    _isSearching = false;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> deleteHistoryItem(String keyword) async {
    if (_isDisposed) return;
    _searchHistory.remove(keyword);
    await _keywordDao.deleteSearchKeywordByWord(keyword);
    if (_isDisposed) return;
    notifyListeners();
  }

  Future<void> clearHistory() async {
    if (_isDisposed) return;
    _searchHistory.clear();
    await _keywordDao.deleteAllSearchKeywords();
    if (_isDisposed) return;
    notifyListeners();
  }

  Future<List<SearchBook>> getSearchBooksByOrigin(String origin) async {
    if (_isDisposed) return const [];
    try {
      final dbBooks = await _searchBookDao.getSearchBooksByOrigin(origin);
      if (_isDisposed) return const [];
      return dbBooks
          .map(
            (db) => SearchBook(
              bookUrl: db.bookUrl,
              origin: db.origin,
              originName: db.originName,
              name: db.name,
              author: db.author,
              kind: db.kind,
              coverUrl: db.coverUrl,
              intro: db.intro,
              type: db.type,
              latestChapterTitle: db.latestChapterTitle,
              tocUrl: db.tocUrl,
              time: db.time,
              wordCount: db.wordCount,
              originOrder: db.originOrder,
              variable: db.variable,
            ),
          )
          .toList();
    } catch (e) {
      if (_isDisposed) return const [];
      LogHelper.error('查询搜索书籍失败', error: e);
      return [];
    }
  }

  Future<void> saveSearchBook(SearchBook book) async {
    if (_isDisposed) return;
    try {
      await _searchBookDao.insertSearchBook(_toCompanion(book));
    } catch (e) {
      if (_isDisposed) return;
      LogHelper.error('保存搜索书籍失败', error: e);
    }
  }

  Future<void> _persistSourceVariables(
    BookSource source,
    Map<String, String> variables,
  ) async {
    if (_isDisposed || variables.isEmpty) return;
    try {
      final latest = await _bookSourceDao.getBookSourceByUrl(
        source.bookSourceUrl,
      );
      if (_isDisposed) return;
      final merged = SourceVariableUtils.merge(
        latest?.variable ?? source.variable,
        variables,
      );
      await _bookSourceDao.updateBookSourceVariable(
        source.bookSourceUrl,
        merged,
      );
      if (_isDisposed) return;
      LogHelper.debug(
        '[SearchProvider] 已持久化书源变量: ${source.bookSourceName}, keys=${variables.keys.toList()}',
      );
    } catch (e) {
      if (_isDisposed) return;
      LogHelper.warning(
        '[SearchProvider] 持久化书源变量失败: ${source.bookSourceUrl}',
        error: e,
      );
    }
  }

  Future<List<BookSource>> _withLatestSourceVariables(
    List<BookSource> sources,
  ) async {
    final updated = <BookSource>[];
    for (final source in sources) {
      if (_isDisposed) return updated;
      try {
        final latest = await _bookSourceDao.getBookSourceByUrl(
          source.bookSourceUrl,
        );
        if (_isDisposed) return updated;
        updated.add(
          latest == null ? source : source.copyWith(variable: latest.variable),
        );
      } catch (_) {
        if (_isDisposed) return updated;
        updated.add(source);
      }
    }
    return updated;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _searchGeneration++;
    super.dispose();
  }

  SearchBooksCompanion _toCompanion(SearchBook book) {
    return SearchBooksCompanion.insert(
      bookUrl: book.bookUrl,
      origin: book.origin,
      originName: book.originName,
      name: Value(book.name),
      author: Value(book.author),
      kind: Value(book.kind),
      coverUrl: Value(book.coverUrl),
      intro: Value(book.intro),
      type: Value(book.type),
      latestChapterTitle: Value(book.latestChapterTitle),
      tocUrl: Value(book.tocUrl),
      time: Value(book.time),
      wordCount: Value(book.wordCount),
      originOrder: Value(book.originOrder),
      variable: Value(book.variable),
    );
  }
}
