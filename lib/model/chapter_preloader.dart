import 'dart:async';
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../data/entities/book_source.dart';
import '../data/dao/cache_dao.dart';
import '../model/book_content.dart';
import '../utils/logger.dart';

class ChapterPreloader {
  int _maxPreloadCount = 3;
  static const int _maxCacheSize = 10;

  final Map<String, String> _contentCache = {};
  final Map<String, DateTime> _cacheTimestamps = {};
  final Set<String> _loadingUrls = {};

  BookSource? _source;
  Book? _book;
  CacheDao? _cacheDao;

  void configure({required BookSource source, required Book book, CacheDao? cacheDao, int preloadCount = 3}) {
    _source = source;
    _book = book;
    _cacheDao = cacheDao;
    _maxPreloadCount = preloadCount.clamp(1, 10);
  }

  Future<String?> getContent(BookChapter chapter) async {
    final cacheKey = chapter.url;

    if (_contentCache.containsKey(cacheKey)) {
      LogHelper.debug('[预加载] 命中缓存: ${chapter.title}');
      return _contentCache[cacheKey];
    }

    if (_loadingUrls.contains(cacheKey)) {
      LogHelper.debug('[预加载] 正在加载中: ${chapter.title}');
      return null;
    }

    return await _fetchAndCache(chapter);
  }

  Future<String?> _fetchAndCache(BookChapter chapter) async {
    if (_source == null || _book == null) return null;

    final cacheKey = chapter.url;
    _loadingUrls.add(cacheKey);

    try {
      final content = await BookContentService.getContent(
        source: _source!,
        book: _book!,
        chapter: chapter,
        cacheDao: _cacheDao,
      );

      if (content != null && content.isNotEmpty) {
        _addToCache(cacheKey, content);
      }

      return content;
    } catch (e) {
      LogHelper.error('[预加载] 加载失败: ${chapter.title}', error: e);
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

      final keysToRemove = sortedKeys.take(_contentCache.length - _maxCacheSize + 1);
      for (final entry in keysToRemove) {
        _contentCache.remove(entry.key);
        _cacheTimestamps.remove(entry.key);
      }
    }
  }

  Future<void> preloadNextChapters(List<BookChapter> chapters, int currentIndex) async {
    if (_source == null || _book == null) return;

    final startIndex = currentIndex + 1;
    final endIndex = (startIndex + _maxPreloadCount).clamp(0, chapters.length);

    int newCount = 0;
    int cachedCount = 0;
    int loadingCount = 0;

    for (var i = startIndex; i < endIndex; i++) {
      final chapter = chapters[i];
      if (chapter.isVolume) continue; // 跳过卷标题

      final cacheKey = chapter.url;

      if (_contentCache.containsKey(cacheKey)) {
        cachedCount++;
      } else if (_loadingUrls.contains(cacheKey)) {
        loadingCount++;
      } else {
        newCount++;
        unawaited(_fetchAndCache(chapter));
      }
    }

    LogHelper.debug('[预加载] 章节 $currentIndex → 预加载范围 [$startIndex-$endIndex), 新加载=$newCount, 已缓存=$cachedCount, 加载中=$loadingCount');
  }

  void clearCache() {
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
    LogHelper.debug('[预加载] 已清除章节缓存: ${chapter.title}');
  }

  void clearBookCache(String bookUrl) {
    _contentCache.removeWhere((key, _) => key.startsWith(bookUrl));
    _cacheTimestamps.removeWhere((key, _) => key.startsWith(bookUrl));
    LogHelper.debug('[预加载] 书籍缓存已清除: $bookUrl');
  }

  int get cacheSize => _contentCache.length;

  /// 仅查询缓存，不触发网络请求
  String? getCachedContent(BookChapter chapter) {
    final cacheKey = chapter.url;
    final cached = _contentCache[cacheKey];
    if (cached != null) {
      LogHelper.debug('[预加载] 缓存命中: ${chapter.title}, 长度=${cached.length}');
    } else {
      LogHelper.debug('[预加载] 缓存未命中: ${chapter.title}, key=$cacheKey, 已缓存key=${_contentCache.keys.toList()}');
    }
    return cached;
  }

  bool isCached(BookChapter chapter) {
    return _contentCache.containsKey(chapter.url);
  }
}
