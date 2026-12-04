import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import '../data/database/app_database.dart' hide RssSource, RssArticle;
import '../data/dao/rss_source_dao.dart';
import '../data/dao/rss_article_dao.dart';
import '../data/dao/rss_read_record_dao.dart';
import '../data/entities/rss_source.dart';
import '../data/entities/rss_article.dart';
import '../model/rss_service.dart';
import '../utils/logger.dart';

class RssProvider extends ChangeNotifier {
  final RssSourceDao _sourceDao;
  final RssArticleDao _articleDao;
  final RssReadRecordDao _recordDao;

  List<RssSource> _sources = [];
  List<RssArticle> _articles = [];
  String? _currentSourceUrl;
  bool _isLoading = false;
  bool _isLoadingArticles = false;
  bool _articleLoadFailed = false;
  Object? _articleLoadRequest;
  String? _errorMessage;

  RssProvider(AppDatabase db)
    : _sourceDao = RssSourceDao(db),
      _articleDao = RssArticleDao(db),
      _recordDao = RssReadRecordDao(db);

  List<RssSource> get sources => _sources;
  List<RssArticle> get articles => _articles;
  String? get currentSourceUrl => _currentSourceUrl;
  bool get isLoading => _isLoading;
  bool get isLoadingArticles => _isLoadingArticles;
  bool get articleLoadFailed => _articleLoadFailed;
  String? get errorMessage => _errorMessage;

  // === 源管理 ===

  Future<void> loadSources() async {
    final dbSources = await _sourceDao.getAllRssSources();
    _sources = dbSources
        .map(
          (db) => RssSource(
            sourceUrl: db.sourceUrl,
            sourceName: db.sourceName,
            sourceIcon: db.sourceIcon,
            enabledCookieJar: db.enabledCookieJar,
            sourceGroup: db.sourceGroup,
            customOrder: db.customOrder,
            enabled: db.enabled,
            singleUrl: db.singleUrl,
            lastUpdateTime: db.lastUpdateTime,
            sort: db.sort,
            concurrentRate: db.concurrentRate,
            header: db.header,
            loginUrl: db.loginUrl,
            variable: db.variable,
            jsLib: db.jsLib,
          ),
        )
        .toList();
    notifyListeners();
  }

  Future<void> backToSourceList() async {
    _currentSourceUrl = null;
    _articles = [];
    _articleLoadRequest = null;
    _isLoadingArticles = false;
    notifyListeners();
    await loadSources();
  }

  Future<void> addSource(String url, {String? name}) async {
    final existing = await _sourceDao.getRssSourceByUrl(url);
    if (existing != null) return;

    final source = RssSourcesCompanion.insert(
      sourceUrl: url,
      sourceName: Value(name ?? _extractNameFromUrl(url)),
    );
    await _sourceDao.insertRssSource(source);
    LogHelper.info('[RSS] 添加源: $url');
    await loadSources();
  }

  Future<void> deleteSource(String url) async {
    await _sourceDao.deleteRssSource(url);
    await _articleDao.deleteRssArticlesByOrigin(url);
    await _recordDao.deleteRssReadRecordsByOrigin(url);
    LogHelper.info('[RSS] 删除源: $url');
    if (_currentSourceUrl == url) {
      _currentSourceUrl = null;
      _articles = [];
      _articleLoadRequest = null;
      _isLoadingArticles = false;
    }
    await loadSources();
  }

  Future<void> toggleEnabled(String url, bool enabled) async {
    await _sourceDao.enableRssSource(url, enabled);
    await loadSources();
  }

  // === 文章管理 ===

  Future<void> loadArticles(String sourceUrl) async {
    final request = Object();
    _articleLoadRequest = request;
    if (_currentSourceUrl != sourceUrl) _articles = [];
    _currentSourceUrl = sourceUrl;
    _isLoadingArticles = true;
    _articleLoadFailed = false;
    notifyListeners();

    try {
      final articles = await _articleDao.getRssArticlesByOrigin(sourceUrl);
      if (_articleLoadRequest == request) _articles = _convertArticles(articles);
    } catch (e) {
      if (_articleLoadRequest == request) {
        _articleLoadFailed = true;
        _errorMessage = '加载文章失败: $e';
      }
      LogHelper.error('[RSS] 加载文章失败', error: e);
    } finally {
      if (_articleLoadRequest == request) {
        _isLoadingArticles = false;
        notifyListeners();
      }
    }
  }

  /// 刷新指定源的文章
  Future<int> refreshArticles(String sourceUrl) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final source = await _sourceDao.getRssSourceByUrl(sourceUrl);
      if (source == null) throw Exception('RSS 源不存在');

      final articles = await RssService.fetchFeed(
        sourceUrl,
        header: source.header,
        concurrentRate: source.concurrentRate,
        enabledCookieJar: source.enabledCookieJar,
        jsLib: source.jsLib,
        sourceInfo: source.toJson(),
      );

      if (articles.isNotEmpty) {
        await _articleDao.importRssArticles(
          articles
              .map(
                (a) => RssArticlesCompanion.insert(
                  origin: a.origin,
                  title: a.title,
                  link: a.link,
                  description: Value(a.description),
                  image: Value(a.image),
                  content: Value(a.content),
                  pubDate: Value(a.pubDate),
                ),
              )
              .toList(),
        );
        await _sourceDao.updateLastUpdateTime(sourceUrl);
      }

      // 重新加载文章列表
      if (_currentSourceUrl == sourceUrl) {
        final request = _articleLoadRequest;
        final articles = await _articleDao.getRssArticlesByOrigin(sourceUrl);
        if (_currentSourceUrl == sourceUrl && _articleLoadRequest == request) {
          _articles = _convertArticles(articles);
          _articleLoadFailed = false;
        }
      }

      _isLoading = false;
      notifyListeners();
      return articles.length;
    } catch (e) {
      _isLoading = false;
      _errorMessage = '刷新失败: $e';
      notifyListeners();
      rethrow;
    }
  }

  /// 刷新所有启用的源
  Future<int> refreshAllEnabled() async {
    final enabledSources = _sources.where((s) => s.enabled).toList();
    var totalCount = 0;

    for (final source in enabledSources) {
      try {
        final count = await refreshArticles(source.sourceUrl);
        totalCount += count;
      } catch (e) {
        LogHelper.warning('[RSS] 刷新源失败: ${source.sourceUrl}', error: e);
      }
    }

    return totalCount;
  }

  // === 已读记录 ===

  Stream<Set<String>> watchReadLinks(String origin) =>
      _recordDao.watchReadLinks(origin);

  Future<bool> isRead(String origin, String link) async {
    return await _recordDao.isRssArticleRead(origin, link);
  }

  Future<void> markAsRead(String origin, String link) async {
    await _recordDao.markRssArticleAsRead(origin, link);
    notifyListeners();
  }

  Future<void> markAsUnread(String origin, String link) async {
    await _recordDao.deleteRssReadRecord(origin, link);
    notifyListeners();
  }

  Future<void> clearReadRecordsByOrigin(String origin) async {
    await _recordDao.deleteRssReadRecordsByOrigin(origin);
    notifyListeners();
  }

  Future<void> clearAllReadRecords() async {
    await _recordDao.deleteAllRssReadRecords();
    notifyListeners();
  }

  // === 工具方法 ===

  List<RssArticle> _convertArticles(List<dynamic> dbArticles) {
    return dbArticles
        .map(
          (db) => RssArticle(
            origin: db.origin,
            title: db.title,
            link: db.link,
            description: db.description,
            image: db.image,
            content: db.content,
            sort: db.sort,
            variable: db.variable,
            pubDate: db.pubDate,
          ),
        )
        .toList();
  }

  String _extractNameFromUrl(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.host;
    } catch (_) {
      return url.length > 20 ? '${url.substring(0, 20)}...' : url;
    }
  }
}
