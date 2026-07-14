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

  Future<void> _loadSearchHistory() async {
    try {
      final keywords = await _keywordDao.getRecentSearchKeywords(20);
      _searchHistory = keywords.map((k) => k.word).toList();
      notifyListeners();
    } catch (e) {
      LogHelper.error('加载搜索历史失败', error: e);
    }
  }

  Future<void> search({
    required List<BookSource> sources,
    required String keyword,
    bool isNewSearch = true,
  }) async {
    if (keyword.isEmpty) return;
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
      await _keywordDao.updateSearchKeywordUsage(keyword);
      await _loadSearchHistory();
      if (generation != _searchGeneration) return;

      final sourcesToUse = await _withLatestSourceVariables(sources);
      if (generation != _searchGeneration) return;

      // 执行搜索
      final results = await WebBook.searchBookFromMultipleSources(
        sources: sourcesToUse,
        keyword: keyword,
        page: _currentPage,
        onSourceVariablesStored: _persistSourceVariables,
      );
      if (generation != _searchGeneration) return;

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
      if (generation != _searchGeneration) return;
      _errorMessage = '搜索失败: $e';
      LogHelper.error('搜索失败', error: e);
    } finally {
      if (generation == _searchGeneration) {
        _isSearching = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore({required List<BookSource> sources}) async {
    if (_isSearching || !_hasMore || _currentKeyword.isEmpty) return;

    await search(
      sources: sources,
      keyword: _currentKeyword,
      isNewSearch: false,
    );
  }

  void clearResults() {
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
    _searchHistory.remove(keyword);
    await _keywordDao.deleteSearchKeywordByWord(keyword);
    notifyListeners();
  }

  Future<void> clearHistory() async {
    _searchHistory.clear();
    await _keywordDao.deleteAllSearchKeywords();
    notifyListeners();
  }

  Future<List<SearchBook>> getSearchBooksByOrigin(String origin) async {
    try {
      final dbBooks = await _searchBookDao.getSearchBooksByOrigin(origin);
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
      LogHelper.error('查询搜索书籍失败', error: e);
      return [];
    }
  }

  Future<void> saveSearchBook(SearchBook book) async {
    try {
      await _searchBookDao.insertSearchBook(_toCompanion(book));
    } catch (e) {
      LogHelper.error('保存搜索书籍失败', error: e);
    }
  }

  Future<void> _persistSourceVariables(
    BookSource source,
    Map<String, String> variables,
  ) async {
    if (variables.isEmpty) return;
    try {
      final latest = await _bookSourceDao.getBookSourceByUrl(
        source.bookSourceUrl,
      );
      final merged = SourceVariableUtils.merge(
        latest?.variable ?? source.variable,
        variables,
      );
      await _bookSourceDao.updateBookSourceVariable(
        source.bookSourceUrl,
        merged,
      );
      LogHelper.debug(
        '[SearchProvider] 已持久化书源变量: ${source.bookSourceName}, keys=${variables.keys.toList()}',
      );
    } catch (e) {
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
      try {
        final latest = await _bookSourceDao.getBookSourceByUrl(
          source.bookSourceUrl,
        );
        updated.add(
          latest == null ? source : source.copyWith(variable: latest.variable),
        );
      } catch (_) {
        updated.add(source);
      }
    }
    return updated;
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
