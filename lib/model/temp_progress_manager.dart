/// 临时书籍进度管理器
/// 用于保存未加入书架的书籍的阅读进度（内存中）
/// 加入书架后，进度会迁移到数据库
class TempProgressManager {
  static final TempProgressManager _instance = TempProgressManager._();
  factory TempProgressManager() => _instance;
  TempProgressManager._();

  /// 内存临时进度存储: bookUrl -> {chapterIndex, chapterPos, chapterTitle}
  final Map<String, Map<String, dynamic>> _tempProgress = {};

  /// 保存临时进度
  void saveProgress(String bookUrl, int chapterIndex, int chapterPos, [String? chapterTitle]) {
    _tempProgress[bookUrl] = {
      'chapterIndex': chapterIndex,
      'chapterPos': chapterPos,
      'chapterTitle': chapterTitle,
    };
  }

  /// 获取临时进度
  Map<String, dynamic>? getProgress(String bookUrl) {
    return _tempProgress[bookUrl];
  }

  /// 获取临时进度的章节索引
  int getChapterIndex(String bookUrl) {
    return _tempProgress[bookUrl]?['chapterIndex'] as int? ?? 0;
  }

  /// 获取临时进度的页面位置
  int getChapterPos(String bookUrl) {
    return _tempProgress[bookUrl]?['chapterPos'] as int? ?? 0;
  }

  /// 是否有临时进度
  bool hasProgress(String bookUrl) {
    return _tempProgress.containsKey(bookUrl);
  }

  /// 清除临时进度（加入书架后调用）
  void clear(String bookUrl) {
    _tempProgress.remove(bookUrl);
  }
}
