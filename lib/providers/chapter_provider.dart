import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import '../data/entities/book_chapter.dart';
import '../data/entities/book.dart';
import '../data/entities/book_source.dart';
import '../data/entities/search_book.dart';
import '../data/dao/cache_dao.dart';
import '../data/dao/book_source_dao.dart';
import '../data/database/app_database.dart' hide Book, BookSource;
import '../model/chapter_service.dart';
import '../model/memory_store.dart';
import '../utils/logger.dart';

// ============================================================
// 状态枚举（唯一状态源）
// ============================================================

enum ChapterLoadState {
  idle,     // 未加载
  loading,  // 加载中
  success,  // 成功
  failed,   // 失败（可恢复）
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

  // ---- 排序状态 ----
  bool _isDescending = false;
  bool get isDescending => _isDescending;

  // ---- 缓存状态（云图标） ----
  final Map<String, bool> _cacheStatus = {};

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
    bool forceRefresh = false,
  }) async {
    LogHelper.info('[ChapterProvider] loadChapters 入口: bookUrl=${book.bookUrl}, source=${source?.bookSourceUrl ?? "null"}, forceRefresh=$forceRefresh');

    // 如果未传入 source，从数据库查找
    source ??= await _findSource(book.origin) as BookSource?;
    if (source == null) {
      LogHelper.error('[ChapterProvider] 找不到书源: ${book.origin}');
      _cache[book.bookUrl] = ChapterStateModel.failed('找不到书源', 0);
      notifyListeners();
      return;
    }
    final bookUrl = book.bookUrl;
    _currentBookUrl = bookUrl;

    // ---- 内存命中：直接 success ----
    if (!forceRefresh) {
      final cached = MemoryStore.get(bookUrl);
      if (cached != null && cached.isNotEmpty) {
        _cache[bookUrl] = ChapterStateModel.success(cached);
        LogHelper.debug('[ChapterProvider] 内存命中: ${cached.length}章');
        notifyListeners();
        // 后台静默刷新（不阻塞 UI）
        _backgroundRefresh(book: book, source: source);
        return;
      }
    }

    // ---- 进入 loading 状态 ----
    final oldCount = getState(bookUrl).chapters?.length ?? 0;
    _cache[bookUrl] = ChapterStateModel.loading();
    notifyListeners();

    try {
      LogHelper.info('[ChapterProvider] 调用 ChapterService.fetch, bookUrl=$bookUrl');
      final chapters = await ChapterService.fetch(
        source: source,
        book: book,
        forceRefresh: forceRefresh,
      );
      LogHelper.info('[ChapterProvider] ChapterService.fetch 返回: ${chapters.length}章');

      _cache[bookUrl] = ChapterStateModel.success(chapters);
      _isDescending = false;

      // 变更日志
      final newCount = chapters.length;
      if (forceRefresh && oldCount > 0 && newCount != oldCount) {
        LogHelper.info('[TOC] 章节变化: $oldCount → $newCount');
        if (newCount > oldCount) {
          LogHelper.info('[TOC] 新增章节: ${newCount - oldCount}');
        }
      }
      LogHelper.debug('[ChapterProvider] 加载成功: ${chapters.length}章, forceRefresh=$forceRefresh');
    } catch (e) {
      _cache[bookUrl] = ChapterStateModel.failed(e.toString(), 0);
      LogHelper.error('[ChapterProvider] 加载失败: $e');
    }

    notifyListeners();
  }

  // ============================================================
  // 核心方法：retry（失败重试）
  // ============================================================

  Future<void> retryChapters({
    required Book book,
    BookSource? source,
  }) async {
    source ??= await _findSource(book.origin) as BookSource?;
    if (source == null) {
      LogHelper.error('[ChapterProvider] 重试失败: 找不到书源');
      return;
    }

    final bookUrl = book.bookUrl;
    _currentBookUrl = bookUrl;

    final old = getState(bookUrl);
    final retryCount = old.retryCount + 1;

    _cache[bookUrl] = ChapterStateModel.loading();
    notifyListeners();

    try {
      final chapters = await ChapterService.fetch(
        source: source,
        book: book,
        forceRefresh: true,
      );

      _cache[bookUrl] = ChapterStateModel.success(chapters);
      _isDescending = false;
      LogHelper.debug('[ChapterProvider] 重试成功: ${chapters.length}章');
    } catch (e) {
      _cache[bookUrl] = ChapterStateModel.failed(e.toString(), retryCount);
      LogHelper.error('[ChapterProvider] 重试失败($retryCount): $e');
    }

    notifyListeners();
  }

  // ============================================================
  // 刷新（用户主动下拉刷新）
  // ============================================================

  Future<void> refreshChapters({
    required Book book,
    BookSource? source,
  }) async {
    await loadChapters(
      book: book,
      source: source,
      forceRefresh: true,
    );
  }

  // ============================================================
  // 后台静默刷新（不阻塞 UI，diff 才更新）
  // ============================================================

  Future<void> _backgroundRefresh({
    required Book book,
    BookSource? source,
  }) async {
    source ??= await _findSource(book.origin) as BookSource?;
    if (source == null) return;
    final bookUrl = book.bookUrl;
    final oldChapters = MemoryStore.get(bookUrl);
    final oldCount = oldChapters?.length ?? 0;

    try {
      final newChapters = await ChapterService.fetch(
        source: source,
        book: book,
        forceRefresh: true,
      );

      final newCount = newChapters.length;
      final oldUrls = oldChapters?.map((c) => c.url).toSet() ?? {};
      final hasNewChapters = newChapters.any((c) => !oldUrls.contains(c.url));

      // 只在有变化时更新 UI
      if (newCount != oldCount || hasNewChapters) {
        _cache[bookUrl] = ChapterStateModel.success(newChapters);
        LogHelper.debug(
          '[ChapterProvider] 后台刷新: $oldCount→$newCount章',
        );
        notifyListeners();
      }
    } catch (e) {
      // 后台刷新失败不影响当前状态
      LogHelper.debug('[ChapterProvider] 后台刷新失败（静默）: $e');
    }
  }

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
      return await dao.getBookSourceByUrl(origin);
    } catch (e) {
      LogHelper.error('[ChapterProvider] 查找书源失败: $origin', error: e);
      return null;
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

    _cacheStatus.clear();

    for (var chapter in chapterList) {
      try {
        final key = _contentCacheKey(bookUrl, chapter.url);
        final cached = await cacheDao.getCacheValue(key);
        _cacheStatus[chapter.url] = cached != null && cached.isNotEmpty;
      } catch (_) {
        _cacheStatus[chapter.url] = false;
      }
    }
    notifyListeners();
  }

  /// 生成正文缓存 key（与 BookContentService._cacheKey 一致）
  static String _contentCacheKey(String bookUrl, String chapterUrl) {
    final hash = md5.convert(utf8.encode('$bookUrl|$chapterUrl')).toString().substring(0, 12);
    return 'content_$hash';
  }

  // ============================================================
  // 清理
  // ============================================================

  void clearBook(String bookUrl) {
    _cache.remove(bookUrl);
    MemoryStore.clear(bookUrl);
    if (_currentBookUrl == bookUrl) {
      _currentBookUrl = null;
    }
  }

  void clearAll() {
    _cache.clear();
    _cacheStatus.clear();
    MemoryStore.clearAll();
    _currentBookUrl = null;
  }
}
