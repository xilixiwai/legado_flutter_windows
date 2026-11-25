import 'dart:async';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/database/app_database.dart';
import '../data/dao/subscription_source_dao.dart';
import '../data/dao/subscription_article_dao.dart';
import '../data/dao/cache_dao.dart';
import '../model/subscription/subscription_parser.dart';
import '../utils/logger.dart';
import '../utils/source_login_header_store.dart';

class SubscriptionProvider extends ChangeNotifier {
  static const _builtInSourceUrl = 'http://yckceo.vip';
  static const _builtInSourceName =
      '\u6e90\u4ed3\u5e93(\u5b98\u65b9\u7eaf\u51c0)';
  static const _builtInSourceGroup = '\u6e90\u4ed3\u5e93';
  static const _builtInSuppressedKey = 'subscription_builtin_source_suppressed';

  final AppDatabase _database;
  late final SubscriptionSourceDao _sourceDao;
  late final SubscriptionArticleDao _articleDao;
  late final CacheDao _cacheDao;

  List<SubscriptionSource> _sources = [];
  List<SubscriptionArticle> _articles = [];
  bool _isLoading = false;
  bool _isRefreshing = false;
  String? _errorMessage;
  String? _currentSourceUrl;

  // 分页相关
  String? _nextPageUrl;
  bool _isLoadingMore = false;
  bool _hasMore = false;
  int _currentPage = 1;
  final Set<String> _loadedRequestKeys = {};
  final Map<String, String> _articleSourceRules = {};

  // 请求取消
  CancelToken? _refreshCancelToken;
  final Map<String, Future<SubscriptionArticle>> _contentLoads = {};

  SubscriptionProvider(this._database) {
    _sourceDao = SubscriptionSourceDao(_database);
    _articleDao = SubscriptionArticleDao(_database);
    _cacheDao = CacheDao(_database);
    loadSources();
  }

  // ========== Getters ==========

  List<SubscriptionSource> get sources => _sources;
  List<SubscriptionArticle> get articles => _articles;
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
  String? get errorMessage => _errorMessage;
  String? get currentSourceUrl => _currentSourceUrl;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;

  // ========== 订阅源管理 ==========

  /// 加载所有订阅源
  Future<void> loadSources() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _ensureBuiltInSources();
      _sources = await _sourceDao.getAllSources();
      LogHelper.info('[订阅源] 加载完成: ${_sources.length} 个');
    } catch (e) {
      _errorMessage = '加载订阅源失败: $e';
      LogHelper.error('[订阅源] 加载失败', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// 添加订阅源

  Future<void> _ensureBuiltInSources() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_builtInSuppressedKey) ?? false) return;

    final existing = await _sourceDao.getSourceByUrl(_builtInSourceUrl);
    if (existing != null) return;

    await _sourceDao.insertSource(
      SubscriptionSourcesCompanion.insert(
        sourceUrl: _builtInSourceUrl,
        sourceName: const Value(_builtInSourceName),
        sourceGroup: const Value(_builtInSourceGroup),
        enableJs: const Value(true),
        singleUrl: const Value(true),
        lastUpdateTime: Value(DateTime.now().millisecondsSinceEpoch),
        customOrder: const Value(-1000),
      ),
    );
    LogHelper.info('[Subscription] Built-in source repository added');
  }

  Future<bool> addSource({
    required String name,
    required String url,
    String? group,
    String? header,
    bool enableJs = false,
    bool enabledCookieJar = false,
    bool loadWithBaseUrl = false,
    bool singleUrl = false,
  }) async {
    LogHelper.info('[订阅源] 添加: $name ($url)');

    try {
      // 检查是否已存在
      final existing = await _sourceDao.getSourceByUrl(url);
      if (existing != null) {
        _errorMessage = '该订阅源已存在';
        notifyListeners();
        return false;
      }

      final companion = SubscriptionSourcesCompanion.insert(
        sourceUrl: url,
        sourceName: Value(name),
        sourceGroup: Value(group),
        header: Value(header),
        enableJs: Value(enableJs),
        enabledCookieJar: Value(enabledCookieJar),
        loadWithBaseUrl: Value(loadWithBaseUrl),
        singleUrl: Value(singleUrl),
        lastUpdateTime: Value(DateTime.now().millisecondsSinceEpoch),
      );

      await _sourceDao.insertSource(companion);
      await loadSources();
      LogHelper.info('[订阅源] 添加成功: $name');
      return true;
    } catch (e) {
      _errorMessage = '添加订阅源失败: $e';
      LogHelper.error('[订阅源] 添加失败', error: e);
      notifyListeners();
      return false;
    }
  }

  /// 从 Companion 直接添加订阅源（用于完整表单）
  Future<bool> addSourceFromCompanion(
    SubscriptionSourcesCompanion companion,
  ) async {
    LogHelper.info(
      '[订阅源] 添加: ${companion.sourceName.value} (${companion.sourceUrl.value})',
    );

    try {
      final existing = await _sourceDao.getSourceByUrl(
        companion.sourceUrl.value,
      );
      if (existing != null) {
        _errorMessage = '该订阅源已存在';
        notifyListeners();
        return false;
      }

      await _sourceDao.insertSource(companion);
      await loadSources();
      LogHelper.info('[订阅源] 添加成功: ${companion.sourceName.value}');
      return true;
    } catch (e) {
      _errorMessage = '添加订阅源失败: $e';
      LogHelper.error('[订阅源] 添加失败', error: e);
      notifyListeners();
      return false;
    }
  }

  /// 从 JSON 配置批量导入订阅源
  Future<int> importFromJson(List<SubscriptionSourceConfig> configs) async {
    LogHelper.info('[订阅源] 批量导入: ${configs.length} 个');

    int imported = 0;
    for (final config in configs) {
      try {
        // 检查是否已存在
        final existing = await _sourceDao.getSourceByUrl(config.sourceUrl);
        if (existing != null) {
          LogHelper.debug('[订阅源] 已存在，跳过: ${config.sourceName}');
          continue;
        }

        final companion = SubscriptionParser.configToCompanion(config);
        await _sourceDao.insertSource(companion);
        imported++;
      } catch (e) {
        LogHelper.error('[订阅源] 导入失败: ${config.sourceName}', error: e);
      }
    }

    await loadSources();
    LogHelper.info('[订阅源] 导入完成: $imported/${configs.length}');
    return imported;
  }

  /// 更新订阅源
  Future<bool> updateSource(SubscriptionSourcesCompanion source) async {
    LogHelper.info('[订阅源] 更新: ${source.sourceUrl.value}');

    try {
      await _sourceDao.updateSource(source);
      await loadSources();
      LogHelper.info('[订阅源] 更新成功');
      return true;
    } catch (e) {
      _errorMessage = '更新订阅源失败: $e';
      LogHelper.error('[订阅源] 更新失败', error: e);
      notifyListeners();
      return false;
    }
  }

  /// 删除订阅源
  Future<bool> deleteSource(String sourceUrl) async {
    LogHelper.info('[订阅源] 删除: $sourceUrl');

    try {
      if (sourceUrl == _builtInSourceUrl) {
        await _setBuiltInSuppressed(true);
      }
      // 同时删除关联的文章
      await _articleDao.deleteArticlesBySource(sourceUrl);
      await _sourceDao.deleteSource(sourceUrl);
      await loadSources();

      // 如果删除的是当前查看的源，清空文章列表
      if (_currentSourceUrl == sourceUrl) {
        _articles.clear();
        _currentSourceUrl = null;
      }

      LogHelper.info('[订阅源] 删除成功');
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = '删除订阅源失败: $e';
      LogHelper.error('[订阅源] 删除失败', error: e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteAllSources() async {
    LogHelper.info('[订阅源] 清空所有订阅源');

    try {
      await _setBuiltInSuppressed(true);
      await _articleDao.deleteAllArticles();
      await _sourceDao.deleteAllSources();
      _articles.clear();
      _currentSourceUrl = null;
      await loadSources();
      LogHelper.info('[订阅源] 清空所有订阅源成功');
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = '清空订阅源失败: $e';
      LogHelper.error('[订阅源] 清空所有订阅源失败', error: e);
      notifyListeners();
      return false;
    }
  }

  Future<void> _setBuiltInSuppressed(bool suppressed) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_builtInSuppressedKey, suppressed);
  }

  /// 启用/禁用订阅源
  Future<void> toggleSource(String sourceUrl, bool enabled) async {
    await _sourceDao.enableSource(sourceUrl, enabled);
    await loadSources();
  }

  // ========== 文章管理 ==========

  /// 加载指定订阅源的文章
  Future<void> loadArticles(
    String sourceUrl, {
    String? sourceRuleUrl,
    bool resetPagination = true,
  }) async {
    _currentSourceUrl = sourceUrl;
    if (sourceRuleUrl != null) {
      _articleSourceRules[sourceUrl] = sourceRuleUrl;
    }
    if (resetPagination) _resetPagination();
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _articles = await _articleDao.getArticlesBySource(sourceUrl);
      LogHelper.info('[订阅源] 加载文章: ${_articles.length} 篇');
    } catch (e) {
      _errorMessage = '加载文章失败: $e';
      LogHelper.error('[订阅源] 加载文章失败', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Load category rules with the current persisted login headers.
  Future<List<SourceEntry>> loadSourceEntries(String sourceUrl) async {
    final source = await _sourceDao.getSourceByUrl(sourceUrl);
    if (source == null) throw StateError('订阅源不存在');
    await SourceLoginHeaderStore.load(_cacheDao, source.sourceUrl);
    return SubscriptionParser.resolveSortUrl(source);
  }

  /// 刷新订阅源（抓取新文章）
  Future<void> refreshSource(
    String sourceUrl, {
    String? requestUrl,
    String? articleSourceUrl,
  }) async {
    // 取消之前的请求
    _refreshCancelToken?.cancel('用户取消');
    _refreshCancelToken = CancelToken();

    _isRefreshing = true;
    _errorMessage = null;
    _resetPagination();
    notifyListeners();

    try {
      // 获取订阅源信息
      final source = await _sourceDao.getSourceByUrl(sourceUrl);
      if (source == null) {
        _errorMessage = '订阅源不存在';
        _isRefreshing = false;
        notifyListeners();
        return;
      }

      final storageSourceUrl = articleSourceUrl ?? sourceUrl;
      await SourceLoginHeaderStore.load(_cacheDao, source.sourceUrl);
      final entries = requestUrl == null
          ? await SubscriptionParser.resolveSortUrl(source)
          : const <SourceEntry>[];
      final pageUrl =
          requestUrl ??
          (entries.isNotEmpty ? entries.first.requestUrl : sourceUrl);
      _articleSourceRules[storageSourceUrl] = sourceUrl;

      // 抓取第一页
      final result = await SubscriptionParser.fetchArticlesPage(
        sourceUrl: pageUrl,
        header: source.header,
        sourceRule: source,
        page: _currentPage,
        articleSourceUrl: storageSourceUrl,
        pageTemplateUrl: pageUrl,
      );
      final articles = result.articles;

      // 检查是否被取消
      if (_refreshCancelToken?.isCancelled ?? false) {
        LogHelper.debug('[订阅源] 请求已取消');
        return;
      }

      _loadedRequestKeys.addAll(result.requestKeys);
      _nextPageUrl = result.nextPageUrl;
      _hasMore = articles.isNotEmpty && _hasUsableNextPage();

      if (articles.isEmpty) {
        LogHelper.info('[订阅源] 未发现新文章');
        _isRefreshing = false;
        notifyListeners();
        return;
      }

      // 保存到数据库
      final companions = articles
          .map(
            (a) => SubscriptionArticlesCompanion.insert(
              sourceUrl: a.sourceUrl,
              title: a.title,
              articleUrl: a.articleUrl,
              description: Value(a.description),
              content: Value(a.content),
              imageUrl: Value(a.imageUrl),
              publishTime: Value(a.publishTime),
            ),
          )
          .toList();

      await _articleDao.importArticles(companions);

      // 更新最后刷新时间
      await _sourceDao.updateLastUpdateTime(sourceUrl);

      // 重新加载文章列表
      await loadArticles(
        storageSourceUrl,
        sourceRuleUrl: sourceUrl,
        resetPagination: false,
      );

      LogHelper.info('[订阅源] 刷新完成: ${articles.length} 篇文章');
    } catch (e) {
      _errorMessage = '刷新订阅源失败: $e';
      LogHelper.error('[订阅源] 刷新失败', error: e);
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  /// 加载更多文章（分页）
  Future<void> loadMore(String sourceUrl, {String? articleSourceUrl}) async {
    if (!_hasMore || _nextPageUrl == null || _isLoadingMore) return;

    _isLoadingMore = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // 获取订阅源信息
      final source = await _sourceDao.getSourceByUrl(sourceUrl);
      if (source == null) {
        _hasMore = false;
        _errorMessage = '订阅源不存在';
        _isLoadingMore = false;
        notifyListeners();
        return;
      }

      final storageSourceUrl = articleSourceUrl ?? sourceUrl;
      _articleSourceRules[storageSourceUrl] = sourceUrl;
      await SourceLoginHeaderStore.load(_cacheDao, source.sourceUrl);
      final nextPage = _currentPage + 1;
      final nextUrl = _nextPageUrl!;
      // 抓取下一页
      final result = await SubscriptionParser.fetchArticlesPage(
        sourceUrl: nextUrl,
        header: source.header,
        sourceRule: source,
        page: nextPage,
        articleSourceUrl: storageSourceUrl,
        pageTemplateUrl: nextUrl,
        loadedRequestKeys: _loadedRequestKeys,
      );
      final articles = result.articles;
      _currentPage = nextPage;
      _loadedRequestKeys.addAll(result.requestKeys);
      _nextPageUrl = result.nextPageUrl;
      _hasMore = articles.isNotEmpty && _hasUsableNextPage();

      if (articles.isEmpty) {
        _hasMore = false;
        return;
      }

      // 保存到数据库
      final companions = articles
          .map(
            (a) => SubscriptionArticlesCompanion.insert(
              sourceUrl: a.sourceUrl,
              title: a.title,
              articleUrl: a.articleUrl,
              description: Value(a.description),
              content: Value(a.content),
              imageUrl: Value(a.imageUrl),
              publishTime: Value(a.publishTime),
            ),
          )
          .toList();

      await _articleDao.importArticles(companions);

      // 重新加载文章列表
      await loadArticles(
        storageSourceUrl,
        sourceRuleUrl: sourceUrl,
        resetPagination: false,
      );

      LogHelper.info('[订阅源] 加载更多: ${articles.length} 篇文章');
    } catch (e) {
      _errorMessage = '加载更多失败: $e';
      LogHelper.error('[订阅源] 加载更多失败', error: e);
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  /// 设置下一页 URL
  void setNextPageUrl(String? url) {
    _nextPageUrl = url;
    _hasMore = url != null && url.isNotEmpty;
  }

  void _resetPagination() {
    _nextPageUrl = null;
    _hasMore = false;
    _currentPage = 1;
    _loadedRequestKeys.clear();
  }

  bool _hasUsableNextPage() {
    final nextPageUrl = _nextPageUrl;
    if (nextPageUrl == null || nextPageUrl.trim().isEmpty) return false;
    // Dynamic rules are only evaluated when loading the page, inside the
    // source-library context. The parser checks the prepared request before IO.
    return true;
  }

  /// 标记文章已读
  Future<void> markAsRead(
    String sourceUrl,
    String articleUrl,
    bool isRead,
  ) async {
    await _articleDao.markAsRead(sourceUrl, articleUrl, isRead);
    // 更新本地列表
    final index = _articles.indexWhere((a) => a.articleUrl == articleUrl);
    if (index >= 0) {
      // drift 对象是不可变的，需要重新加载
      await loadArticles(sourceUrl);
    }
  }

  /// 切换收藏状态
  Future<void> toggleStar(
    String sourceUrl,
    String articleUrl,
    bool isStarred,
  ) async {
    await _articleDao.toggleStar(sourceUrl, articleUrl, isStarred);
    await loadArticles(sourceUrl);
  }

  Future<SubscriptionArticle> loadArticleContent(SubscriptionArticle article) {
    if (article.content?.trim().isNotEmpty == true) {
      return Future.value(article);
    }
    final key = '${article.sourceUrl}|${article.articleUrl}';
    return _contentLoads.putIfAbsent(key, () async {
      try {
        final sourceUrl =
            _articleSourceRules[article.sourceUrl] ?? article.sourceUrl;
        final source = await _sourceDao.getSourceByUrl(sourceUrl);
        if (source == null) return article;
        await SourceLoginHeaderStore.load(_cacheDao, sourceUrl);
        final content = await SubscriptionParser.fetchArticleContent(
          articleUrl: article.articleUrl,
          source: source,
        );
        if (content.isEmpty) return article;
        await _articleDao.updateContent(
          article.sourceUrl,
          article.articleUrl,
          content,
        );
        final updated = await _articleDao.getArticleByUrl(
          article.sourceUrl,
          article.articleUrl,
        );
        if (updated == null) return article;
        final index = _articles.indexWhere(
          (item) =>
              item.sourceUrl == article.sourceUrl &&
              item.articleUrl == article.articleUrl,
        );
        if (index >= 0) {
          _articles[index] = updated;
          notifyListeners();
        }
        return updated;
      } finally {
        _contentLoads.remove(key);
      }
    });
  }

  /// 获取未读文章数
  Future<int> getUnreadCount(String sourceUrl) async {
    return await _articleDao.getUnreadCount(sourceUrl);
  }

  /// 清除错误信息
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
