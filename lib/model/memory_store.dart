import '../data/entities/book_chapter.dart';

/// 纯内存缓存 —— UI 唯一数据源
///
/// 核心规则：
/// - 只有 ChapterProvider.load/retry 成功后才写入
/// - ChapterListPage 只从这里读，不触发任何加载
/// - 换书 / 清理时调用 clear
class MemoryStore {
  static final Map<String, List<BookChapter>> _data = {};

  /// 写入章节列表（成功加载后调用）
  static void set(String bookUrl, List<BookChapter> chapters) {
    _data[bookUrl] = chapters;
  }

  /// 读取章节列表（UI 消费）
  static List<BookChapter>? get(String bookUrl) {
    return _data[bookUrl];
  }

  /// 判断某本书的目录是否就绪
  static bool isReady(String bookUrl) {
    final d = _data[bookUrl];
    return d != null && d.isNotEmpty;
  }

  /// 清除单本书缓存
  static void clear(String bookUrl) {
    _data.remove(bookUrl);
  }

  /// 清除全部缓存
  static void clearAll() {
    _data.clear();
  }
}
