import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/dao/reading_session_dao.dart';
import '../../data/database/app_database.dart';

/// 阅读页的会话追踪：累计「读了多久」和「读了多少字」，定期落库。
///
/// 从 read_page.dart 抽出来的第一簇状态。抽出的前提是这簇状态对页面状态
/// 只有一处依赖——原来的 _countPageWords 直接去读 _pages[_currentPageIndex]。
/// 这里把依赖方向反过来：页面翻页后把当页文本推给会话（[addPageText]），
/// 会话不认识页面。所以这个类不依赖 Widget，可以直接测。
///
/// 落库语义是「增量」：每次 [save] 插一行，写的是距上次保存的时长与字数，
/// 不是会话总量。统计侧用 SUM 聚合，所以行数不等于会话数——读 90 秒本来就
/// 会产生 3 行加退出时补的 1 行。
class ReadingSessionController {
  /// 会话期间自己持有 DB 引用。
  ///
  /// 不能在 dispose 时才去 `context.read<AppDatabase>()`——那时 context 已失效，
  /// 退出前最后一段时长会静默丢掉。
  AppDatabase? _db;
  String? _bookUrl;
  String? _bookName;

  DateTime? _start;
  int _words = 0;
  Timer? _timer;
  bool _active = false;

  /// 少于这个时长的片段不落库，避免快速翻页刷出一堆空记录。
  static const _minSaveDuration = Duration(seconds: 1);
  static const _saveInterval = Duration(seconds: 30);

  bool get isActive => _active;

  /// 距上次落库累计的字数，只给测试看。
  @visibleForTesting
  int get pendingWords => _words;

  /// 开始追踪。重复调用会被忽略——加载章节时每次都会调它，
  /// 而重入会把上次保存以来累计的时长和字数清零，等于静默丢数据。
  void start({
    required AppDatabase db,
    required String bookUrl,
    String? bookName,
  }) {
    if (_active) return;
    _active = true;
    _db = db;
    _bookUrl = bookUrl;
    _bookName = bookName;
    _start = DateTime.now();
    _words = 0;
    ReadingSessionDao(db).ensureReady().catchError((_) {});
    _timer = Timer.periodic(_saveInterval, (_) => save());
  }

  /// 把当前页的文本计入本次会话。翻页后由阅读页调用。
  void addPageText(String text) {
    if (!_active) return;
    _words += countChineseChars(text);
  }

  /// 落一条增量记录，并把计时与字数重新归零。
  ///
  /// 写库是 fire-and-forget：dispose 是同步的，不能 await。
  void save() {
    if (!_active || _start == null || _db == null) return;
    final elapsed = DateTime.now().difference(_start!).inMilliseconds;
    if (elapsed < _minSaveDuration.inMilliseconds) return;
    // 先重置状态，防止重复保存
    final db = _db!;
    final words = _words;
    final bookUrl = _bookUrl!;
    final bookName = _bookName;
    _start = DateTime.now();
    _words = 0;
    ReadingSessionDao(db)
        .insertSession(
          bookUrl: bookUrl,
          bookName: bookName,
          durationMs: elapsed,
          wordsRead: words,
        )
        .catchError((_) {});
  }

  /// 结束追踪，补最后一段。阅读页 dispose 时调用。
  void end() {
    save();
    _active = false;
    _timer?.cancel();
    _timer = null;
    _start = null;
    _db = null;
    _bookUrl = null;
    _bookName = null;
  }

  /// 统计中日韩汉字与全角标点，跳过空白和拉丁字母，
  /// 让「读了多少字」贴近中文读者的直觉。
  static int countChineseChars(String text) {
    if (text.isEmpty) return 0;
    int c = 0;
    for (final r in text.runes) {
      if ((r >= 0x4E00 && r <= 0x9FFF) ||
          (r >= 0x3400 && r <= 0x4DBF) ||
          (r >= 0x3000 && r <= 0x303F) ||
          (r >= 0xFF00 && r <= 0xFFEF)) {
        c++;
      }
    }
    return c;
  }
}
