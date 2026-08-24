import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../data/entities/book_source.dart';
import '../data/dao/cache_dao.dart';
import '../model/book_content.dart';
import '../utils/logger.dart';
import '../utils/source_type_utils.dart';

typedef ChapterContentLoader =
    Future<String?> Function(
      BookSource source,
      Book book,
      BookChapter chapter,
      CacheDao? cacheDao,
      String? nextChapterUrl,
    );

class BatchCacheResult {
  const BatchCacheResult({
    required this.total,
    required this.processed,
    required this.skipped,
    required this.downloaded,
    required this.failed,
    required this.cancelled,
  });

  final int total;
  final int processed;
  final int skipped;
  final int downloaded;
  final int failed;
  final bool cancelled;
}

class ChapterPreloader {
  ChapterPreloader([this._defaultContentLoader]);

  int _maxPreloadCount = 3;
  static const int _maxCacheSize = 10;
  static const Duration _betweenChapterPreloadDelay = Duration(
    milliseconds: 140,
  );
  static final RegExp _webViewMarker = RegExp(
    r'"webview"\s*:\s*true',
    caseSensitive: false,
  );

  final Map<String, String> _contentCache = {};
  final Map<String, DateTime> _cacheTimestamps = {};
  final Set<String> _loadingUrls = {};
  final ChapterContentLoader? _defaultContentLoader;
  ChapterContentLoader? _configuredContentLoader;

  ChapterContentLoader? get _contentLoader =>
      _configuredContentLoader ?? _defaultContentLoader;
  Future<void> _preloadQueue = Future<void>.value();
  int _preloadGeneration = 0;

  BookSource? _source;
  Book? _book;
  CacheDao? _cacheDao;
  Future<void> Function(Map<String, String> variables)?
  _onSourceVariablesStored;
  bool _preloadDisabled = false;

  void configure({
    required BookSource source,
    required Book book,
    CacheDao? cacheDao,
    int preloadCount = 3,
    ChapterContentLoader? contentLoader,
    Future<void> Function(Map<String, String> variables)?
    onSourceVariablesStored,
  }) {
    _source = source;
    _book = book;
    _cacheDao = cacheDao;
    _configuredContentLoader = contentLoader;
    _onSourceVariablesStored = onSourceVariablesStored;
    _maxPreloadCount = preloadCount.clamp(0, 10);
    _preloadDisabled = SourceTypeUtils.isVideoBook(book: book, source: source);
  }

  Future<String?> getContent(BookChapter chapter) async {
    final cacheKey = chapter.url;

    if (_contentCache.containsKey(cacheKey)) {
      Logger.module('preload', '命中缓存: ${chapter.title}', tag: 'Preload');
      return _contentCache[cacheKey];
    }

    if (_loadingUrls.contains(cacheKey)) {
      Logger.module('preload', '正在加载中: ${chapter.title}', tag: 'Preload');
      return null;
    }

    return await _fetchAndCache(chapter);
  }

  Future<String?> _fetchAndCache(
    BookChapter chapter, {
    String? nextChapterUrl,
  }) async {
    if (_source == null || _book == null) return null;

    final cacheKey = chapter.url;
    _loadingUrls.add(cacheKey);

    try {
      final contentLoader = _contentLoader;
      final content = contentLoader != null
          ? await contentLoader(
              _source!,
              _book!,
              chapter,
              _cacheDao,
              nextChapterUrl,
            )
          : await BookContentService.getContent(
              source: _source!,
              book: _book!,
              chapter: chapter,
              cacheDao: _cacheDao,
              nextChapterUrl: nextChapterUrl,
              onSourceVariablesStored: _onSourceVariablesStored,
            );

      if (content != null && content.isNotEmpty) {
        _addToCache(cacheKey, content);
      }

      return content;
    } catch (e) {
      Logger.error('加载失败: ${chapter.title}', tag: 'Preload', error: e);
      return null;
    } finally {
      _loadingUrls.remove(cacheKey);
    }
  }

  void _addToCache(String key, String content) {
    _cleanupCache();
    _contentCache[key] = content;
    _cacheTimestamps[key] = DateTime.now();
  }

  void _cleanupCache() {
    if (_contentCache.length >= _maxCacheSize) {
      final sortedKeys = _cacheTimestamps.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));

      final keysToRemove = sortedKeys.take(
        _contentCache.length - _maxCacheSize + 1,
      );
      for (final entry in keysToRemove) {
        _contentCache.remove(entry.key);
        _cacheTimestamps.remove(entry.key);
      }
    }
  }

  Future<void> preloadNextChapters(
    List<BookChapter> chapters,
    int currentIndex,
  ) {
    final generation = ++_preloadGeneration;
    final previousTask = _preloadQueue;
    final task = () async {
      try {
        await previousTask;
      } catch (e) {
        Logger.warning('等待上一批预加载任务失败', tag: 'Preload', error: e);
      }
      if (generation != _preloadGeneration) return;
      await _runPreloadNextChapters(chapters, currentIndex, generation);
    }();
    _preloadQueue = task;
    return task;
  }

  Future<void> _runPreloadNextChapters(
    List<BookChapter> chapters,
    int currentIndex,
    int generation,
  ) async {
    if (_source == null || _book == null) return;
    if (_preloadDisabled ||
        SourceTypeUtils.isVideoBook(
          book: _book!,
          source: _source,
          chapter: currentIndex >= 0 && currentIndex < chapters.length
              ? chapters[currentIndex]
              : null,
        )) {
      Logger.module(
        'preload',
        '跳过视频源正文预加载: chapter=$currentIndex',
        tag: 'Preload',
      );
      return;
    }

    final startIndex = currentIndex + 1;
    final endIndex = (startIndex + _maxPreloadCount).clamp(0, chapters.length);

    int newCount = 0;
    int cachedCount = 0;
    int loadingCount = 0;

    for (var i = startIndex; i < endIndex; i++) {
      if (generation != _preloadGeneration) {
        Logger.module('preload', '停止过期的章节预加载任务', tag: 'Preload');
        break;
      }
      final chapter = chapters[i];
      if (chapter.isVolume) continue; // 跳过卷标题
      if (_usesWebView(chapter)) {
        Logger.module(
          'preload',
          'Skip WebView chapter auto-preload: ${chapter.title}',
          tag: 'Preload',
        );
        continue;
      }

      final cacheKey = chapter.url;

      if (_contentCache.containsKey(cacheKey)) {
        cachedCount++;
      } else if (_loadingUrls.contains(cacheKey)) {
        loadingCount++;
      } else {
        newCount++;
        await _fetchAndCache(
          chapter,
          nextChapterUrl: _nextReadableChapterUrl(chapters, i),
        );
        if (i + 1 < endIndex && generation == _preloadGeneration) {
          // Yield before the next chapter to keep foreground reading responsive.
          await Future<void>.delayed(_betweenChapterPreloadDelay);
        }
      }
    }

    Logger.module(
      'preload',
      '章节 $currentIndex → 预加载范围 [$startIndex-$endIndex), 新=$newCount, 缓存=$cachedCount, 加载中=$loadingCount',
      tag: 'Preload',
    );
  }

  static bool _usesWebView(BookChapter chapter) =>
      _webViewMarker.hasMatch(chapter.url);

  void cancelPendingPreloads() {
    _preloadGeneration++;
  }

  void clearCache() {
    cancelPendingPreloads();
    _contentCache.clear();
    _cacheTimestamps.clear();
    _loadingUrls.clear();
  }

  /// 清除指定章节的缓存，下次加载时会重新请求网络
  void invalidate(BookChapter chapter) {
    final cacheKey = chapter.url;
    _contentCache.remove(cacheKey);
    _cacheTimestamps.remove(cacheKey);
    _loadingUrls.remove(cacheKey);
    Logger.module('preload', '已清除章节缓存: ${chapter.title}', tag: 'Preload');
  }

  void clearBookCache(String bookUrl) {
    _contentCache.removeWhere((key, _) => key.startsWith(bookUrl));
    _cacheTimestamps.removeWhere((key, _) => key.startsWith(bookUrl));
    Logger.module('preload', '书籍缓存已清除', tag: 'Preload');
  }

  int get cacheSize => _contentCache.length;

  /// 仅查询缓存，不触发网络请求
  String? getCachedContent(BookChapter chapter) {
    return _contentCache[chapter.url];
  }

  bool isCached(BookChapter chapter) {
    return _contentCache.containsKey(chapter.url);
  }

  String? _nextReadableChapterUrl(List<BookChapter> chapters, int from) {
    for (var i = from + 1; i < chapters.length; i++) {
      final chapter = chapters[i];
      if (chapter.isVolume) continue;
      final url = chapter.url.trim();
      if (url.isNotEmpty) return url;
    }
    return null;
  }

  // ===== 批量缓存 =====

  /// 批量缓存会优先使用阅读页配置的加载器。
  ///
  /// Web Service 阅读会在这里先请求手机端服务（手机缓存未命中时由手机
  /// 继续按书源抓取）；仅当服务端没有正文或不可用时，用户主动发起的
  /// 批量缓存才回退到电脑端书源，保证缓存任务可补齐章节。
  Future<String?> _loadBatchContent({
    required BookChapter chapter,
    required CacheDao cacheDao,
    required String? nextChapterUrl,
  }) async {
    final configuredLoader = _configuredContentLoader;
    if (configuredLoader != null) {
      final primaryContent = await configuredLoader(
        _source!,
        _book!,
        chapter,
        cacheDao,
        nextChapterUrl,
      );
      if (primaryContent != null && primaryContent.isNotEmpty) {
        return primaryContent;
      }
      Logger.info('批量缓存主加载器无正文，回退书源: ${chapter.title}', tag: 'Cache');
    }

    final fallbackLoader = _defaultContentLoader;
    if (fallbackLoader != null) {
      return fallbackLoader(
        _source!,
        _book!,
        chapter,
        cacheDao,
        nextChapterUrl,
      );
    }

    return BookContentService.getContent(
      source: _source!,
      book: _book!,
      chapter: chapter,
      cacheDao: cacheDao,
      nextChapterUrl: nextChapterUrl,
      onSourceVariablesStored: _onSourceVariablesStored,
    );
  }

  int _batchCacheGeneration = 0;

  /// 取消正在进行的批量缓存
  void cancelBatchCache() {
    _batchCacheGeneration++;
  }

  /// 批量缓存指定范围的章节
  /// [start] 起始章节索引（含）
  /// [end] 结束章节索引（含）
  /// [onProgress] 进度回调 (current, total, skipped, downloaded, failed)
  Future<BatchCacheResult> batchCache({
    required List<BookChapter> chapters,
    required int start,
    required int end,
    required CacheDao cacheDao,
    void Function(
      int current,
      int total,
      int skipped,
      int downloaded,
      int failed,
    )?
    onProgress,
  }) async {
    final batchGeneration = ++_batchCacheGeneration;
    bool isCancelled() => batchGeneration != _batchCacheGeneration;

    if (_source == null || _book == null) {
      return const BatchCacheResult(
        total: 0,
        processed: 0,
        skipped: 0,
        downloaded: 0,
        failed: 0,
        cancelled: false,
      );
    }
    if (_preloadDisabled ||
        SourceTypeUtils.isVideoBook(book: _book!, source: _source)) {
      Logger.info('视频源不执行正文批量缓存', tag: 'Cache');
      onProgress?.call(0, 0, 0, 0, 0);
      return const BatchCacheResult(
        total: 0,
        processed: 0,
        skipped: 0,
        downloaded: 0,
        failed: 0,
        cancelled: false,
      );
    }

    final total = end - start + 1;
    var skipped = 0;
    var downloaded = 0;
    var failed = 0;
    var processed = 0;

    BatchCacheResult finish({required bool cancelled}) {
      final result = BatchCacheResult(
        total: total,
        processed: processed,
        skipped: skipped,
        downloaded: downloaded,
        failed: failed,
        cancelled: cancelled,
      );
      final summary =
          'processed=${result.processed}/${result.total}, '
          'skipped=${result.skipped}, downloaded=${result.downloaded}, '
          'failed=${result.failed}';
      Logger.info(
        cancelled ? '批量缓存已取消: $summary' : '批量缓存完成: $summary',
        tag: 'Cache',
      );
      return result;
    }

    Logger.info('批量缓存开始: chapters[$start-$end], total=$total', tag: 'Cache');

    for (var i = start; i <= end; i++) {
      if (isCancelled()) {
        return finish(cancelled: true);
      }

      final chapter = chapters[i];
      if (chapter.isVolume) {
        skipped++;
        processed++;
        onProgress?.call(i - start + 1, total, skipped, downloaded, failed);
        continue;
      }

      // 检查持久化缓存是否已存在
      final cacheKey = BookContentService.contentCacheKey(
        _book!.bookUrl,
        chapter.url,
      );
      final existing = await cacheDao.getCacheValue(cacheKey);
      if (isCancelled()) {
        return finish(cancelled: true);
      }
      if (existing != null && existing.isNotEmpty) {
        skipped++;
        processed++;
        onProgress?.call(i - start + 1, total, skipped, downloaded, failed);
        continue;
      }

      try {
        final content = await _loadBatchContent(
          chapter: chapter,
          cacheDao: cacheDao,
          nextChapterUrl: _nextReadableChapterUrl(chapters, i),
        );
        if (isCancelled()) {
          return finish(cancelled: true);
        }
        if (content != null && content.isNotEmpty) {
          downloaded++;
          // 同时写入内存缓存
          _addToCache(chapter.url, content);
        } else {
          failed++;
        }
      } catch (e) {
        failed++;
        Logger.warning('批量缓存失败: ${chapter.title}', tag: 'Cache', error: e);
      }

      processed++;
      if (isCancelled()) {
        return finish(cancelled: true);
      }
      onProgress?.call(i - start + 1, total, skipped, downloaded, failed);
    }

    return finish(cancelled: false);
  }
}
