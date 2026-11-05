import '../data/entities/book_chapter.dart';
import '../data/entities/book.dart';
import '../data/entities/book_source.dart';
import '../data/dao/cache_dao.dart';
import 'book_chapter_list.dart';
import 'memory_store.dart';
import '../utils/logger.dart';

/// 章节服务 —— 唯一数据入口
///
/// 核心规则：
/// - 所有章节获取必须调用 ChapterService.fetch()
/// - 封装 BookChapterListService，过滤非法 URL
/// - 加载成功后自动写入 MemoryStore
class ChapterService {
  /// 获取章节列表（首次加载 / 重试统一入口）
  ///
  /// 1. 调用 BookChapterListService.getChapterList（内部处理 memory → network → DB）
  /// 2. 过滤无效 URL
  /// 3. 写入 MemoryStore
  static Future<List<BookChapter>> fetch({
    required BookSource source,
    required Book book,
    CacheDao? cacheDao,
    bool forceRefresh = false,
    Future<void> Function(Map<String, String> variables)?
    onSourceVariablesStored,
  }) async {
    // 归属固定在请求发起时的 DAO，异步返回后不读取全局当前资料库。
    final database = cacheDao?.attachedDatabase;
    // 强制刷新时，先清除 LRU 内存缓存，确保不走旧数据
    if (forceRefresh) {
      BookChapterListService.clearCache(book.bookUrl, cacheDao: cacheDao);
      LogHelper.debug('[ChapterService] 强制刷新，已清除 LRU 缓存');
    }

    LogHelper.info(
      '[ChapterService] 开始获取: bookUrl=${book.bookUrl}, forceRefresh=$forceRefresh',
    );
    final chapters = await BookChapterListService.getChapterList(
      source: source,
      book: book,
      cacheDao: cacheDao,
      forceRefresh: forceRefresh,
      onSourceVariablesStored: onSourceVariablesStored,
    );
    LogHelper.info('[ChapterService] getChapterList 返回: ${chapters.length}章');

    // 过滤非法 URL
    final valid = chapters.where((c) {
      return c.url.isNotEmpty && !c.url.contains('/null');
    }).toList();

    if (valid.length != chapters.length) {
      LogHelper.warning(
        '[ChapterService] URL过滤: ${chapters.length} → ${valid.length}, 丢弃${chapters.length - valid.length}章',
      );
    }

    // 写入 MemoryStore
    if (database != null) {
      MemoryStore.set(database, book.bookUrl, valid);
    }
    LogHelper.info('[ChapterService] fetch 返回: ${valid.length}章');

    return valid;
  }
}
