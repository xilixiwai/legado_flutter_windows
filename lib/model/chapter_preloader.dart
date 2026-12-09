import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../data/entities/book_source.dart';
import '../data/dao/cache_dao.dart';
import '../loader/web_view_loader.dart';
import '../model/book_content.dart';
import '../utils/logger.dart';
import '../utils/close_diagnostics.dart';
import '../utils/source_type_utils.dart';

typedef ChapterContentLoader =
    Future<String?> Function(
      BookSource source,
      Book book,
      BookChapter chapter,
      CacheDao? cacheDao,
      String? nextChapterUrl,
    );

typedef RemoteChapterContentLoader =
    Future<String?> Function(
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

  /// 自动预加载连续失败多少次后放弃该章节，与上游 `ReadBook.preDownload` 一致。
  ///
  /// 站点挡住某一章时重试通常还是同样的结果，无上限重试会让每次翻页都
  /// 重新排一遍注定失败的请求。用户主动打开该章仍会照常请求，不受此限。
  static const int _maxPreloadFailures = 3;

  final Map<String, String> _contentCache = {};
  final Map<String, DateTime> _cacheTimestamps = {};
  final Set<String> _loadingUrls = {};
  final Map<String, int> _preloadFailures = {};
  final ChapterContentLoader? _defaultContentLoader;
  ChapterContentLoader? _configuredContentLoader;
  RemoteChapterContentLoader? _remoteContentLoader;
  String Function(BookChapter chapter)? _configuredContentCacheKey;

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
    BookSource? source,
    required Book book,
    CacheDao? cacheDao,
    int preloadCount = 3,
    ChapterContentLoader? contentLoader,
    RemoteChapterContentLoader? remoteContentLoader,
    String Function(BookChapter chapter)? contentCacheKey,
    Future<void> Function(Map<String, String> variables)?
    onSourceVariablesStored,
  }) {
    _source = source;
    _book = book;
    _cacheDao = cacheDao;
    _configuredContentLoader = contentLoader;
    _remoteContentLoader = remoteContentLoader;
    _configuredContentCacheKey = contentCacheKey;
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

    final content = await _fetchAndCache(chapter);
    // 用户打开这一章成功了，说明站点不再拒绝它：清掉预加载退避计数，否则
    // 内存缓存被挤出后这一章会一直进不了预加载。
    if (content != null && content.isNotEmpty) {
      _preloadFailures.remove(cacheKey);
    }
    return content;
  }

  Future<String?> _fetchAndCache(
    BookChapter chapter, {
    String? nextChapterUrl,
  }) async {
    if (_book == null || (_source == null && _remoteContentLoader == null)) {
      return null;
    }

    final cacheKey = chapter.url;
    _loadingUrls.add(cacheKey);

    try {
      final contentLoader = _contentLoader;
      final remoteContentLoader = _remoteContentLoader;
      String? content;
      if (remoteContentLoader != null) {
        content = await remoteContentLoader(
          _book!,
          chapter,
          _cacheDao,
          nextChapterUrl,
        );
      }
      if ((content == null || content.isEmpty) && _source != null) {
        content = contentLoader != null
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
      }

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
    return CloseDiagnostics.observe('chapter_preload', task);
  }

  Future<void> _runPreloadNextChapters(
    List<BookChapter> chapters,
    int currentIndex,
    int generation,
  ) async {
    if (_book == null || (_source == null && _remoteContentLoader == null)) {
      return;
    }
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
      if (_shouldSkipWebViewPreload(chapter)) {
        Logger.module(
          'preload',
          'Skip WebView chapter auto-preload: ${chapter.title}',
          tag: 'Preload',
        );
        continue;
      }

      final cacheKey = chapter.url;

      if ((_preloadFailures[cacheKey] ?? 0) >= _maxPreloadFailures) {
        Logger.module(
          'preload',
          '连续失败 $_maxPreloadFailures 次，不再自动预加载: ${chapter.title}',
          tag: 'Preload',
        );
        continue;
      }

      if (_contentCache.containsKey(cacheKey)) {
        cachedCount++;
      } else if (_loadingUrls.contains(cacheKey)) {
        loadingCount++;
      } else {
        newCount++;
        final content = await _fetchAndCache(
          chapter,
          nextChapterUrl: _nextReadableChapterUrl(chapters, i),
        );
        // 任务被新的阅读位置取代时不记失败：那不是站点拒绝，是我们主动放弃。
        if (generation == _preloadGeneration) {
          if (content == null || content.isEmpty) {
            _preloadFailures[cacheKey] = (_preloadFailures[cacheKey] ?? 0) + 1;
          } else {
            _preloadFailures.remove(cacheKey);
          }
        }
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

  /// 是否跳过这一章的自动预加载。
  ///
  /// 桌面端把 WebView2 的创建、加载、销毁全局串成了一条队列（见
  /// `WebViewLoader.load`），因为并发操作 controller 会让阅读器进程崩掉。
  /// 代价是后台预载的 WebView 会顶住前台正在读的那一章 —— 队头阻塞，所以
  /// 带 WebView 标记的章节此前一律不预载。
  ///
  /// 但主机一旦被判定过不了无头安全验证，`WebViewFallbackRequest` 就不再起
  /// WebView，直接走普通请求。这种章节压根不进那条队列，堵不到任何人，跳过
  /// 它只是白白丢掉预加载。上游没有这条跳过（`ReadBook.preDownload` 对
  /// webView 章节一视同仁），因为它每个请求 new 一个自己的 WebView，没有
  /// 全局队列可堵。
  ///
  /// 地址里的 `,{...}` 配置后缀会先截掉：`isChallengeBlocked` 靠
  /// `Uri.parse` 取 host，带上后缀未必解得出来。解不出 host 时它返回
  /// false，落回跳过，是安全的方向。
  static bool _shouldSkipWebViewPreload(BookChapter chapter) {
    if (!_usesWebView(chapter)) return false;
    return !WebViewLoader.isChallengeBlocked(_urlWithoutOptions(chapter.url));
  }

  /// 去掉 `url,{"webView":true}` 里的配置部分，只留地址。
  static String _urlWithoutOptions(String url) {
    final match = RegExp(r'\s*,\s*(?=\{)').firstMatch(url);
    if (match == null) return url;
    return url.substring(0, match.start);
  }

  void cancelPendingPreloads() {
    _preloadGeneration++;
  }

  void clearCache() {
    cancelPendingPreloads();
    _contentCache.clear();
    _cacheTimestamps.clear();
    _loadingUrls.clear();
    _preloadFailures.clear();
  }

  /// 清除指定章节的缓存，下次加载时会重新请求网络
  void invalidate(BookChapter chapter) {
    final cacheKey = chapter.url;
    _contentCache.remove(cacheKey);
    _cacheTimestamps.remove(cacheKey);
    _loadingUrls.remove(cacheKey);
    // 用户主动要求重新抓这一章，失败计数一并归零，否则退避会一直挡着。
    _preloadFailures.remove(cacheKey);
    Logger.module('preload', '已清除章节缓存: ${chapter.title}', tag: 'Preload');
  }

  void clearBookCache(String bookUrl) {
    _contentCache.removeWhere((key, _) => key.startsWith(bookUrl));
    _cacheTimestamps.removeWhere((key, _) => key.startsWith(bookUrl));
    _preloadFailures.removeWhere((key, _) => key.startsWith(bookUrl));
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
    final remoteLoader = _remoteContentLoader;
    if (remoteLoader != null) {
      final content = await remoteLoader(
        _book!,
        chapter,
        cacheDao,
        nextChapterUrl,
      );
      if (content != null && content.isNotEmpty) return content;
    }
    if (_source == null) return null;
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

    if (_book == null || (_source == null && _remoteContentLoader == null)) {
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

    var checkedThrough = start - 1;
    var cached = <String, int>{};
    final checkedKeys = <String>{};
    String contentKey(BookChapter chapter) =>
        _configuredContentCacheKey?.call(chapter) ??
        BookContentService.contentCacheKey(_book!.bookUrl, chapter.url);

    Future<void> checkWindow(int from) async {
      final windowEnd = from + CacheDao.presenceBatchSize - 1;
      checkedThrough = windowEnd < end ? windowEnd : end;
      cached = await cacheDao.getValidCacheMetadata([
        for (var j = from; j <= checkedThrough; j++)
          if (!chapters[j].isVolume) contentKey(chapters[j]),
      ], isCancelled: isCancelled);
      checkedKeys.clear();
    }

    bool hasExpired(int? deadline) =>
        deadline != null &&
        deadline > 0 &&
        deadline < DateTime.now().millisecondsSinceEpoch;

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

      // 按窗口检查持久化缓存，不把已缓存章节的完整正文读回 Dart。
      final cacheKey = contentKey(chapter);
      final deadline = cached[cacheKey];
      if (i > checkedThrough ||
          (checkedKeys.contains(cacheKey) && !cached.containsKey(cacheKey)) ||
          hasExpired(deadline)) {
        // 重复 URL 或等待下载时到期的键重新查询，避免全书快照漏掉
        // 前一次下载的落库结果，或跳过已经过期的正文。
        await checkWindow(i);
      }
      if (isCancelled()) {
        return finish(cancelled: true);
      }
      // 首次窗口的事务或等待本身也可能跨过 deadline。
      if (hasExpired(cached[cacheKey])) {
        await checkWindow(i);
      }
      if (isCancelled()) {
        return finish(cancelled: true);
      }
      checkedKeys.add(cacheKey);
      if (cached.containsKey(cacheKey) && !hasExpired(cached[cacheKey])) {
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
