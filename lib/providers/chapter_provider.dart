import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import '../data/entities/book_chapter.dart';
import '../data/entities/book.dart';
import '../data/entities/book_source.dart';
import '../data/dao/cache_dao.dart';
import '../data/dao/book_source_dao.dart';
import '../data/database/app_database.dart' hide Book, BookSource;
import '../model/chapter_service.dart';
import '../model/book_chapter_list.dart';
import '../model/memory_store.dart';
import '../model/web_service_book_binding.dart';
import '../model/web_service_reader_service.dart';
import '../utils/logger.dart';
import '../utils/source_url_utils.dart';
import '../utils/source_variable_utils.dart';

// ============================================================
// 状态枚举（唯一状态源）
// ============================================================

enum ChapterLoadState {
  idle, // 未加载
  loading, // 加载中
  success, // 成功
  failed, // 失败（可恢复）
}

// ============================================================
// 状态模型（不可变）
// ============================================================

class ChapterStateModel {
  final ChapterLoadState state;
  final List<BookChapter>? chapters;
  final String? error;
  final int retryCount;

  bool get isReady =>
      state == ChapterLoadState.success &&
      chapters != null &&
      chapters!.isNotEmpty;

  const ChapterStateModel({
    required this.state,
    this.chapters,
    this.error,
    this.retryCount = 0,
  });

  factory ChapterStateModel.idle() =>
      const ChapterStateModel(state: ChapterLoadState.idle);

  factory ChapterStateModel.loading() =>
      const ChapterStateModel(state: ChapterLoadState.loading);

  factory ChapterStateModel.success(List<BookChapter> data) =>
      ChapterStateModel(state: ChapterLoadState.success, chapters: data);

  factory ChapterStateModel.failed(String error, int retryCount) =>
      ChapterStateModel(
        state: ChapterLoadState.failed,
        error: error,
        retryCount: retryCount,
      );
}

// ============================================================
// ChapterProvider（唯一控制器 —— 薄封装）
// ============================================================

class ChapterProvider extends ChangeNotifier {
  // ---- 数据库引用（用于缓存状态查询） ----
  final AppDatabase _database;

  ChapterProvider(this._database);

  // ---- 多书状态缓存 ----
  final Map<String, ChapterStateModel> _cache = {};
  final Map<String, int> _loadGenerations = {};

  // ---- 排序状态 ----
  bool _isDescending = false;
  bool get isDescending => _isDescending;

  // ---- 缓存状态（云图标） ----
  final Map<String, bool> _cacheStatus = {};
  int _cacheStatusGeneration = 0;
  bool _disposed = false;

  // ============================================================
  // 公共读接口
  // ============================================================

  /// 获取某本书的状态
  ChapterStateModel getState(String bookUrl) {
    return _cache[bookUrl] ?? ChapterStateModel.idle();
  }

  /// 当前加载状态（兼容旧代码，取最近一次 load 的书）
  ChapterLoadState get loadState => _currentBookUrl != null
      ? getState(_currentBookUrl!).state
      : ChapterLoadState.idle;

  /// 是否可打开目录
  bool get canOpenChapterList =>
      _currentBookUrl != null && getState(_currentBookUrl!).isReady;

  /// 是否正在加载（UI 兼容）
  bool get isLoading =>
      _currentBookUrl != null &&
      getState(_currentBookUrl!).state == ChapterLoadState.loading;

  /// 错误信息（UI 兼容）
  String? get errorMessage =>
      _currentBookUrl == null ? null : getState(_currentBookUrl!).error;

  /// 章节总数（UI 兼容）
  int get totalChapters => rawChapters.length;

  /// 是否正序（UI 兼容）
  bool get isAscending => !_isDescending;

  /// 新章节数（UI 兼容 —— 简单实现：rawChapters.length 与上次对比）
  int get _newChapterCount {
    if (_currentBookUrl == null) return 0;
    final state = getState(_currentBookUrl!);
    if (state.state != ChapterLoadState.success) return 0;
    // 简化：返回 0，由后台刷新逻辑决定是否提示
    return 0;
  }

  int get newChapterCount => _newChapterCount;

  /// 章节列表（当前书，排序后）
  List<BookChapter> get chapters {
    if (_currentBookUrl == null) return [];
    final raw = getState(_currentBookUrl!).chapters ?? [];
    if (_isDescending) {
      return raw.reversed.toList();
    }
    return raw;
  }

  /// 原始章节列表（不排序）
  List<BookChapter> get rawChapters {
    if (_currentBookUrl == null) return [];
    return getState(_currentBookUrl!).chapters ?? [];
  }

  String? _currentBookUrl;
  String? get currentBookUrl => _currentBookUrl;

  // ============================================================
  // 核心方法：load（首次加载）
  // ============================================================

  Future<void> loadChapters({
    required Book book,
    BookSource? source,
    WebServiceBookBinding? binding,
    bool forceRefresh = false,
  }) async {
    LogHelper.info(
      '[ChapterProvider] loadChapters 入口: bookUrl=${book.bookUrl}, source=${source?.bookSourceUrl ?? "null"}, forceRefresh=$forceRefresh',
    );

    final bookUrl = book.bookUrl;
    _currentBookUrl = bookUrl;
    final generation = _nextLoadGeneration(bookUrl);
    final cacheDao = CacheDao(_database);
    final selectedBinding =
        binding ?? await WebServiceReaderService.getBinding(cacheDao, bookUrl);
    if (!_isCurrentLoad(bookUrl, generation)) return;
    if (selectedBinding != null) {
      await _loadBoundChapters(
        book: book,
        binding: selectedBinding,
        generation: generation,
        forceRefresh: forceRefresh,
      );
      return;
    }

    // 如果未传入 source，从数据库查找
    source ??= await _findSource(book.origin) as BookSource?;
    if (!_isCurrentLoad(bookUrl, generation)) return;
    if (source == null) {
      LogHelper.error('[ChapterProvider] 找不到书源: ${book.origin}');
      _cache[book.bookUrl] = ChapterStateModel.failed('找不到书源', 0);
      notifyListeners();
      return;
    }

    // ---- 内存命中：直接 success ----
    if (!forceRefresh) {
      final cached = MemoryStore.get(_database, bookUrl);
      if (cached != null && cached.isNotEmpty) {
        _cache[bookUrl] = ChapterStateModel.success(cached);
        await _syncChapterTotal(book, cached);
        LogHelper.debug('[ChapterProvider] 内存命中: ${cached.length}章');
        notifyListeners();
        return;
      }
    }

    // ---- 进入 loading 状态 ----
    final oldCount = getState(bookUrl).chapters?.length ?? 0;
    _cache[bookUrl] = ChapterStateModel.loading();
    notifyListeners();

    try {
      LogHelper.info(
        '[ChapterProvider] 调用 ChapterService.fetch, bookUrl=$bookUrl',
      );
      final chapters = await ChapterService.fetch(
        source: source,
        book: book,
        cacheDao: CacheDao(_database),
        forceRefresh: forceRefresh,
        onSourceVariablesStored: (variables) =>
            _persistSourceVariables(source!, variables),
      );
      LogHelper.info(
        '[ChapterProvider] ChapterService.fetch 返回: ${chapters.length}章',
      );
      if (!_isCurrentLoad(bookUrl, generation)) return;

      _cache[bookUrl] = ChapterStateModel.success(chapters);
      _isDescending = false;
      await _syncChapterTotal(book, chapters);

      // 变更日志
      final newCount = chapters.length;
      if (forceRefresh && oldCount > 0 && newCount != oldCount) {
        LogHelper.info('[TOC] 章节变化: $oldCount → $newCount');
        if (newCount > oldCount) {
          LogHelper.info('[TOC] 新增章节: ${newCount - oldCount}');
        }
      }
      LogHelper.debug(
        '[ChapterProvider] 加载成功: ${chapters.length}章, forceRefresh=$forceRefresh',
      );
    } catch (e) {
      if (!_isCurrentLoad(bookUrl, generation)) return;
      _cache[bookUrl] = ChapterStateModel.failed(e.toString(), 0);
      LogHelper.error('[ChapterProvider] 加载失败: $e');
    }

    notifyListeners();
  }

  // ============================================================
  // 核心方法：retry（失败重试）
  // ============================================================

  Future<void> retryChapters({required Book book, BookSource? source}) async {
    final bookUrl = book.bookUrl;
    _currentBookUrl = bookUrl;
    final generation = _nextLoadGeneration(bookUrl);
    final cacheDao = CacheDao(_database);
    final binding = await WebServiceReaderService.getBinding(cacheDao, bookUrl);
    if (!_isCurrentLoad(bookUrl, generation)) return;
    if (binding != null) {
      await _loadBoundChapters(
        book: book,
        binding: binding,
        generation: generation,
        forceRefresh: true,
        incrementRetryCount: true,
      );
      return;
    }

    source ??= await _findSource(book.origin) as BookSource?;
    if (!_isCurrentLoad(bookUrl, generation)) return;
    if (source == null) {
      LogHelper.error('[ChapterProvider] 重试失败: 找不到书源');
      return;
    }

    final old = getState(bookUrl);
    final retryCount = old.retryCount + 1;

    _cache[bookUrl] = ChapterStateModel.loading();
    notifyListeners();

    try {
      final chapters = await ChapterService.fetch(
        source: source,
        book: book,
        cacheDao: CacheDao(_database),
        forceRefresh: true,
        onSourceVariablesStored: (variables) =>
            _persistSourceVariables(source!, variables),
      );
      if (!_isCurrentLoad(bookUrl, generation)) return;

      _cache[bookUrl] = ChapterStateModel.success(chapters);
      _isDescending = false;
      await _syncChapterTotal(book, chapters);
      LogHelper.debug('[ChapterProvider] 重试成功: ${chapters.length}章');
    } catch (e) {
      if (!_isCurrentLoad(bookUrl, generation)) return;
      _cache[bookUrl] = ChapterStateModel.failed(e.toString(), retryCount);
      LogHelper.error('[ChapterProvider] 重试失败($retryCount): $e');
    }

    notifyListeners();
  }

  // ============================================================
  // 刷新（用户主动下拉刷新）
  // ============================================================

  Future<void> refreshChapters({required Book book, BookSource? source}) async {
    await loadChapters(book: book, source: source, forceRefresh: true);
  }

  int _nextLoadGeneration(String bookUrl) {
    final generation = (_loadGenerations[bookUrl] ?? 0) + 1;
    _loadGenerations[bookUrl] = generation;
    return generation;
  }

  bool _isCurrentLoad(String bookUrl, int generation) =>
      !_disposed && _loadGenerations[bookUrl] == generation;

  Future<void> _loadBoundChapters({
    required Book book,
    required WebServiceBookBinding binding,
    required int generation,
    required bool forceRefresh,
    bool incrementRetryCount = false,
  }) async {
    final bookUrl = book.bookUrl;
    final cacheDao = CacheDao(_database);
    final service = WebServiceReaderService();
    final oldState = getState(bookUrl);
    final retryCount = oldState.retryCount + (incrementRetryCount ? 1 : 0);

    // Bound books always consult their server-scoped snapshot before any
    // ordinary source cache or MemoryStore entry can supply a different TOC.
    if (!forceRefresh) {
      final cached = await WebServiceReaderService.getCachedChapters(
        cacheDao,
        bookUrl: bookUrl,
        binding: binding,
      );
      if (!_isCurrentLoad(bookUrl, generation)) return;
      if (cached.isNotEmpty) {
        if (!await _isActiveBindingLoad(bookUrl, binding, generation)) return;
        _cache[bookUrl] = ChapterStateModel.success(cached);
        MemoryStore.set(_database, bookUrl, cached);
        _isDescending = false;
        _cacheStatus.clear();
        notifyListeners();
        return;
      }
    }

    _cache[bookUrl] = ChapterStateModel.loading();
    notifyListeners();

    try {
      final chapters = await service.fetchChapters(
        serverUrl: binding.serverUrl,
        book: book,
        binding: binding,
      );
      if (!await _isActiveBindingLoad(bookUrl, binding, generation)) return;

      await WebServiceReaderService.saveCachedChapters(
        cacheDao,
        bookUrl: bookUrl,
        chapters: chapters,
        binding: binding,
      );
      if (!await _isActiveBindingLoad(bookUrl, binding, generation)) return;

      _cache[bookUrl] = ChapterStateModel.success(chapters);
      MemoryStore.set(_database, bookUrl, chapters);
      _isDescending = false;
      _cacheStatus.clear();
      LogHelper.info(
        '[ChapterProvider] Web Service 目录加载成功: ${chapters.length}章',
      );
    } catch (error) {
      if (!await _isActiveBindingLoad(bookUrl, binding, generation)) return;
      _cache[bookUrl] = ChapterStateModel.failed(error.toString(), retryCount);
      LogHelper.error('[ChapterProvider] Web Service 目录加载失败', error: error);
    }

    if (_isCurrentLoad(bookUrl, generation)) notifyListeners();
  }

  Future<bool> _isActiveBindingLoad(
    String bookUrl,
    WebServiceBookBinding expected,
    int generation,
  ) async {
    if (!_isCurrentLoad(bookUrl, generation)) return false;
    final current = await WebServiceReaderService.getBinding(
      CacheDao(_database),
      bookUrl,
    );
    return _isCurrentLoad(bookUrl, generation) &&
        current?.serverUrl == expected.serverUrl &&
        current?.remoteBookUrl == expected.remoteBookUrl;
  }

  Future<void> _syncChapterTotal(Book book, List<BookChapter> chapters) =>
      BookChapterListService.syncChapterTotal(
        book,
        chapters,
        CacheDao(_database),
      );

  // ============================================================
  // 排序切换
  // ============================================================

  void toggleOrder() {
    _isDescending = !_isDescending;
    notifyListeners();
  }

  // ============================================================
  // 章节访问器
  // ============================================================

  BookChapter? getChapterByIndex(int index) {
    final list = chapters;
    if (index < 0 || index >= list.length) return null;
    return list[index];
  }

  int getChapterIndex(String chapterUrl) {
    final list = chapters;
    for (int i = 0; i < list.length; i++) {
      if (list[i].url == chapterUrl) return i;
    }
    return -1;
  }

  // ============================================================
  // 书源查找
  // ============================================================

  Future<dynamic> _findSource(String origin) async {
    try {
      final dao = BookSourceDao(_database);
      final exact = await dao.getBookSourceByUrl(origin);
      if (exact != null) return exact;

      final originBaseUrl = SourceUrlUtils.normalizeSourceLookupUrl(origin);
      final sources = await dao.getAllBookSources();
      for (final source in sources) {
        if (SourceUrlUtils.normalizeSourceLookupUrl(source.bookSourceUrl) ==
            originBaseUrl) {
          LogHelper.info(
            '[ChapterProvider] 书源后缀兼容匹配: origin=$origin -> ${source.bookSourceUrl}',
          );
          return source;
        }
      }
      return null;
    } catch (e) {
      LogHelper.error('[ChapterProvider] 查找书源失败: $origin', error: e);
      return null;
    }
  }

  @visibleForTesting
  static String normalizeSourceLookupUrlForTest(String url) =>
      SourceUrlUtils.normalizeSourceLookupUrl(url);

  Future<void> _persistSourceVariables(
    BookSource source,
    Map<String, String> variables,
  ) async {
    if (variables.isEmpty) return;
    try {
      final dao = BookSourceDao(_database);
      final latest = await dao.getBookSourceByUrl(source.bookSourceUrl);
      final merged = SourceVariableUtils.merge(
        latest?.variable ?? source.variable,
        variables,
      );
      await dao.updateBookSourceVariable(source.bookSourceUrl, merged);
      LogHelper.debug(
        '[ChapterProvider] 已持久化书源变量: ${source.bookSourceName}, keys=${variables.keys.toList()}',
      );
    } catch (e) {
      LogHelper.warning(
        '[ChapterProvider] 持久化书源变量失败: ${source.bookSourceUrl}',
        error: e,
      );
    }
  }

  // ============================================================
  // 缓存状态（云图标）
  // ============================================================

  bool isChapterCached(String chapterUrl) {
    return _cacheStatus[chapterUrl] ?? false;
  }

  /// 无参版本（UI 直接调用）
  Future<void> checkCacheStatus() async {
    if (_currentBookUrl == null) return;
    final cacheDao = CacheDao(_database);
    await checkCacheStatusWithDao(
      cacheDao: cacheDao,
      bookUrl: _currentBookUrl!,
    );
  }

  /// 带参版本（显式传入）
  Future<void> checkCacheStatusWithDao({
    required CacheDao cacheDao,
    required String bookUrl,
  }) async {
    final chapterList = getState(bookUrl).chapters;
    if (chapterList == null || chapterList.isEmpty) return;

    final generation = ++_cacheStatusGeneration;
    bool isCancelled() =>
        _disposed ||
        generation != _cacheStatusGeneration ||
        !identical(getState(bookUrl).chapters, chapterList);
    _cacheStatus.clear();

    var cached = <String, int>{};
    try {
      cached = await cacheDao.getValidCacheMetadata(
        chapterList.map((chapter) => _contentCacheKey(bookUrl, chapter.url)),
        isCancelled: isCancelled,
      );
    } catch (_) {
      // 查询失败仍按未缓存展示，保持目录可用。
    }
    if (isCancelled()) return;
    for (final chapter in chapterList) {
      _cacheStatus[chapter.url] = cached.containsKey(
        _contentCacheKey(bookUrl, chapter.url),
      );
    }
    notifyListeners();
  }

  /// 生成正文缓存 key（与 BookContentService._cacheKey 一致）
  static String _contentCacheKey(String bookUrl, String chapterUrl) {
    final hash = md5
        .convert(utf8.encode('$bookUrl|$chapterUrl'))
        .toString()
        .substring(0, 12);
    return 'content_$hash';
  }

  // ============================================================
  // 清理
  // ============================================================

  @override
  void dispose() {
    _disposed = true;
    _cacheStatusGeneration++;
    super.dispose();
  }

  void clearBook(String bookUrl) {
    _nextLoadGeneration(bookUrl);
    _cache.remove(bookUrl);
    MemoryStore.clear(_database, bookUrl);
    if (_currentBookUrl == bookUrl) {
      _currentBookUrl = null;
    }
  }

  void clearAll() {
    for (final bookUrl in _loadGenerations.keys.toList()) {
      _nextLoadGeneration(bookUrl);
    }
    _cache.clear();
    _cacheStatus.clear();
    MemoryStore.clearAll(_database);
    _currentBookUrl = null;
  }
}
