import '../data/database/app_database.dart' show AppDatabase;
import '../data/entities/book_chapter.dart';
import '../utils/logger.dart';

/// 纯内存缓存 —— UI 唯一数据源
///
/// 核心规则：
/// - 只有 ChapterProvider.load/retry 成功后才写入
/// - ChapterListPage 只从这里读，不触发任何加载
/// - 换书 / 清理时调用 clear
class MemoryStore {
  // 使用数据库实例身份，DAO/Provider 重建仍共享本库缓存；数据库释放后可回收。
  static final _data = Expando<Map<String, List<BookChapter>>>();

  /// 写入章节列表（成功加载后调用）
  static void set(
    AppDatabase database,
    String bookUrl,
    List<BookChapter> chapters,
  ) {
    (_data[database] ??= {})[bookUrl] = chapters;
    LogHelper.info('[MemoryStore] set key=$bookUrl count=${chapters.length}');
  }

  /// 读取章节列表（UI 消费）
  static List<BookChapter>? get(AppDatabase database, String bookUrl) {
    final data = _data[database]?[bookUrl];
    LogHelper.info('[MemoryStore] get key=$bookUrl count=${data?.length ?? 0}');
    return data;
  }

  /// 判断某本书的目录是否就绪
  static bool isReady(AppDatabase database, String bookUrl) {
    final d = _data[database]?[bookUrl];
    return d != null && d.isNotEmpty;
  }

  /// 清除单本书缓存
  static void clear(AppDatabase database, String bookUrl) {
    _data[database]?.remove(bookUrl);
    LogHelper.info('[MemoryStore] clear key=$bookUrl');
  }

  /// 清除本数据库的全部缓存
  static void clearAll(AppDatabase database) {
    _data[database]?.clear();
    LogHelper.info('[MemoryStore] clearAll');
  }
}
