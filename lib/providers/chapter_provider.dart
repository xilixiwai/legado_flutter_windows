import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import '../config/app_constants.dart';
import '../data/database/app_database.dart' hide Book, BookSource;
import '../data/dao/book_chapter_dao.dart';
import '../data/dao/book_dao.dart';
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../data/entities/book_source.dart';
import '../model/book_chapter_list.dart';
import '../data/dao/cache_dao.dart';
import '../utils/logger.dart';

/// 章节加载状态（门禁系统）
enum ChapterLoadState {
  initial,   // 初始状态，未加载
  loading,   // 正在加载目录
  success,   // 已加载完成，可以打开目录页
  failed     // 加载失败
}

class ChapterProvider extends ChangeNotifier {
  final AppDatabase _database;
  late final BookChapterDao _chapterDao;
  late final BookDao _bookDao;
  late final CacheDao _cacheDao;

  List<BookChapter> _chapters = [];
  List<BookChapter>? _cachedReversedChapters;
  bool _isLoading = false;
  bool _isAscending = true;
  int _newChapterCount = 0;
  String? _errorMessage;
  Book? _currentBook;

  /// 章节加载状态（门禁）
  ChapterLoadState _loadState = ChapterLoadState.initial;
  ChapterLoadState get loadState => _loadState;

  /// 章节缓存状态：true=已缓存，false=未缓存
  final Map<int, bool> _cacheStatus = {};
  Map<int, bool> get cacheStatus => _cacheStatus;

  ChapterProvider(this._database) {
    _chapterDao = BookChapterDao(_database);
    _bookDao = BookDao(_database);
    _cacheDao = CacheDao(_database);
  }

  List<BookChapter> get chapters {
    if (_isAscending) return _chapters;
    return _cachedReversedChapters ??= _chapters.reversed.toList();
  }
  bool get isLoading => _isLoading;
  bool get isAscending => _isAscending;
  int get newChapterCount => _newChapterCount;
  String? get errorMessage => _errorMessage;
  Book? get currentBook => _currentBook;
  int get totalChapters => _chapters.length;

  /// 是否可以打开目录页（门禁检查）
  bool get canOpenChapterList => _loadState == ChapterLoadState.success && _chapters.isNotEmpty;

  Future<void> loadChapters({
    required Book book,
    BookSource? source,
    bool forceRefresh = false,
  }) async {
    final requestId = DateTime.now().microsecondsSinceEpoch;
    LogHelper.info('[loadChapters][$requestId] START book=${book.name}, forceRefresh=$forceRefresh, source=${source?.bookSourceUrl ?? "null"}');

    _currentBook = book;
    _isLoading = true;
    _loadState = ChapterLoadState.loading; // 设置门禁状态
    _errorMessage = null;
    _cacheStatus.clear(); // 切换书籍时清除旧的缓存状态，避免显示错误的云图标
    notifyListeners();

    try {
      // ===== MVA 架构: memory → UI（立即显示），network → diff 更新 memory，DB → 冷启动补充 memory =====

      // L1: 检查内存缓存（唯一 UI 数据源，立即显示）
      final cachedChapters = BookChapterListService.getCachedChapters(book.bookUrl);
      if (cachedChapters != null && cachedChapters.isNotEmpty) {
        _chapters = cachedChapters;
        _loadState = ChapterLoadState.success; // 门禁：可以打开目录页
        LogHelper.info('[loadChapters][$requestId] source=memory, count=${_chapters.length}');
        _isLoading = false;
        notifyListeners(); // 立即显示 memory 数据

        // 异步 diff 更新 network（不阻塞 UI，仅变化时刷新）
        if (source != null) {
          _backgroundDiffUpdate(book, source, requestId);
        }
        LogHelper.info('[loadChapters][$requestId] FINISH (memory, network 异步 diff 更新中)');
        return;
      }

      // L2: 内存缓存未命中，尝试从网络获取
      if (source != null) {
        LogHelper.info('[loadChapters][$requestId] memory 未命中，从 network 获取...');
        await _fetchChapters(book, source);
        if (_chapters.isNotEmpty) {
          _loadState = ChapterLoadState.success; // 门禁：可以打开目录页
          LogHelper.info('[loadChapters][$requestId] source=network, count=${_chapters.length}');
          _isLoading = false;
          notifyListeners();
          LogHelper.info('[loadChapters][$requestId] FINISH (network)');
          return;
        }
      }

      // L3: 网络失败或无书源，冷启动从 DB 补充 memory（仅在 version 不一致时执行）
      LogHelper.info('[loadChapters][$requestId] network 不可用，冷启动从 DB 补充 memory...');
      final dbResult = await _loadFromDbWithVersionCheck(book.bookUrl);
      if (dbResult != null && dbResult.isNotEmpty) {
        // DB 数据补充到 memory（UI 从 memory 读取）
        _chapters = dbResult;
        _loadState = ChapterLoadState.success; // 门禁：可以打开目录页
        LogHelper.info('[loadChapters][$requestId] source=db (冷启动补充 memory), count=${_chapters.length}');
        _isLoading = false;
        notifyListeners();

        // 异步尝试 network 更新（不阻塞 UI）
        if (source != null) {
          _backgroundDiffUpdate(book, source, requestId);
        }
        LogHelper.info('[loadChapters][$requestId] FINISH (db 冷启动补充 memory)');
        return;
      }

      // 所有来源均无数据
      _loadState = ChapterLoadState.failed; // 门禁：加载失败
      _errorMessage = source != null ? '网络获取章节失败' : '未提供书源，无法获取章节';
    } catch (e) {
      _loadState = ChapterLoadState.failed; // 门禁：加载失败
      _errorMessage = '加载章节失败: $e';
      LogHelper.error('[loadChapters][$requestId] ERROR: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
      LogHelper.info('[loadChapters][$requestId] FINISH, state=$_loadState, finalCount=${_chapters.length}');
    }
  }

  /// 后台 diff 更新（多条件判断，避免 UI 闪烁）
  Future<void> _backgroundDiffUpdate(Book book, BookSource source, int requestId) async {
    try {
      LogHelper.info('[loadChapters][$requestId] 后台 network diff 更新开始...');
      final oldCount = _chapters.length;
      final oldUrls = _chapters.map((c) => c.url).toSet();
      final oldHash = _computeChapterHash(_chapters);

      await _fetchChapters(book, source);

      if (_chapters.isEmpty) {
        LogHelper.warning('[loadChapters][$requestId] 后台 network 返回空，跳过 UI 更新');
        return;
      }

      // 完整 diff 判断：章节数量、新章节、版本、hash
      final newCount = _chapters.length;
      final newUrls = _chapters.map((c) => c.url).toSet();
      final newHash = _computeChapterHash(_chapters);
      final countChanged = newCount != oldCount;
      final hasNewChapters = newUrls.difference(oldUrls).isNotEmpty;
      final hashChanged = oldHash != newHash;

      if (countChanged || hasNewChapters || hashChanged) {
        LogHelper.info('[loadChapters][$requestId] 后台 diff 更新: count $oldCount → $newCount, 新章节=${newUrls.difference(oldUrls).length}, hash变化=$hashChanged');
        notifyListeners(); // 仅变化时更新 UI
      } else {
        LogHelper.info('[loadChapters][$requestId] 后台 diff 更新: 无变化，跳过 UI 更新');
      }
    } catch (e) {
      LogHelper.warning('[loadChapters][$requestId] 后台 network diff 更新失败: $e');
    }
  }

  /// 计算章节列表 hash（用于 diff 判断）
  String _computeChapterHash(List<BookChapter> chapters) {
    if (chapters.isEmpty) return '';
    final buffer = StringBuffer();
    for (final c in chapters) {
      buffer.write('${c.url}|${c.title}|');
    }
    // 简单 hash，避免耗时
    return buffer.length.toString();
  }

  /// 从 DB 加载章节（带版本检查，仅在 version 不一致时执行）
  Future<List<BookChapter>?> _loadFromDbWithVersionCheck(String bookUrl) async {
    try {
      final dbChapters = await _chapterDao.getChaptersByBookUrl(bookUrl);
      if (dbChapters.isEmpty) return null;

      // DB model → 必须经过 mapper 转换 → 再进入 memory
      final chapters = dbChapters.map((db) => _dbToChapter(db)).toList();

      // 校验转换后的章节
      final validChapters = chapters.where((c) {
        if (c.url.isEmpty || c.url.contains('/null')) {
          LogHelper.warning('[DB→Memory] 跳过无效章节: url=${c.url}, title=${c.title}');
          return false;
        }
        return true;
      }).toList();

      if (validChapters.isEmpty) return null;

      // 版本保护：检查 DB 数据是否与 memory 一致
      final currentMemory = BookChapterListService.getCachedChapters(bookUrl);
      if (currentMemory != null && currentMemory.isNotEmpty) {
        final memoryHash = _computeChapterHash(currentMemory);
        final dbHash = _computeChapterHash(validChapters);
        if (memoryHash == dbHash) {
          LogHelper.info('[DB→Memory] 版本一致，跳过 DB 数据加载');
          return null; // 版本一致，不覆盖 memory
        }
        LogHelper.info('[DB→Memory] 版本不一致: memory=$memoryHash, db=$dbHash');
      }

      LogHelper.info('[DB→Memory] 转换完成: ${dbChapters.length} → ${validChapters.length} 有效章节');
      return validChapters;
    } catch (e) {
      LogHelper.error('[DB→Memory] 加载失败: $e');
      return null;
    }
  }

  /// DB model → Chapter 转换器（禁止 DB model 直接进入 UI）
  BookChapter _dbToChapter(dynamic db) {
    return BookChapter(
      url: db.url ?? '',
      title: db.title ?? '',
      isVolume: db.isVolume ?? false,
      baseUrl: db.baseUrl ?? '',
      bookUrl: db.bookUrl ?? '',
      index: db.index ?? 0,
      isVip: db.isVip ?? false,
      isPay: db.isPay ?? false,
      resourceUrl: db.resourceUrl,
      tag: db.tag,
      wordCount: db.wordCount,
      start: db.start,
      end: db.end,
      startFragmentId: db.startFragmentId,
      endFragmentId: db.endFragmentId,
      level: db.level ?? 1,
      parentId: db.parentId,
      variable: db.variable,
      imageUrls: _parseImageUrls(db.imageUrls),
    );
  }

  /// 解析图片 URL 列表（从 JSON 字符串）
  List<String> _parseImageUrls(dynamic json) {
    if (json == null) return [];
    if (json is List) return json.map((e) => e.toString()).toList();
    if (json is String && json.isNotEmpty) {
      try {
        final list = jsonDecode(json);
        if (list is List) return list.map((e) => e.toString()).toList();
      } catch (_) {}
    }
    return [];
  }

  Future<void> _fetchChapters(Book book, BookSource source) async {
    LogHelper.info('获取章节: ${book.name}');

    final chapters = await BookChapterListService.getChapterList(
      source: source,
      book: book,
      cacheDao: _cacheDao,
    );

    if (chapters.isNotEmpty) {
      // ===== Chapter 对象强约束: 过滤无效章节 =====
      final validChapters = chapters.where((c) {
        if (c.url.isEmpty || c.url.contains('/null')) {
          LogHelper.warning('[章节验证] 跳过无效章节: url=${c.url}, title=${c.title}');
          return false;
        }
        return true;
      }).toList();

      if (validChapters.isEmpty) {
        LogHelper.error('[章节验证] 所有章节 URL 均无效');
        _errorMessage = '章节数据异常，请检查书源';
        return;
      }

      _chapters = validChapters;

      // 保存到数据库（仅有效章节）
      await _saveChapters(validChapters);

      // 更新书籍的最新章节信息
      await _updateBookLatestChapter(book, validChapters);
    }
  }

  Future<void> _saveChapters(List<BookChapter> chapters) async {
    try {
      LogHelper.debug('保存 ${chapters.length} 章到数据库');
      await _chapterDao.importChapters(
        chapters.map((c) => _toCompanion(c)).toList(),
      );
      LogHelper.debug('章节保存成功');
    } catch (e) {
      LogHelper.error('保存章节失败', error: e);
    }
  }

  Future<void> _updateBookLatestChapter(Book book, List<BookChapter> chapters) async {
    if (chapters.isEmpty) return;

    // 找到最后一个非卷章节
    BookChapter? latestChapter;
    for (var i = chapters.length - 1; i >= 0; i--) {
      if (!chapters[i].isVolume) {
        latestChapter = chapters[i];
        break;
      }
    }
    if (latestChapter == null) return;
    try {
      await _bookDao.updateBookCheck(
        book.bookUrl,
        DateTime.now().millisecondsSinceEpoch,
        chapters.length,
        latestChapter.title,
      );
      LogHelper.debug('更新书籍最新章节: ${latestChapter.title}');
    } catch (e) {
      LogHelper.error('更新书籍最新章节失败', error: e);
    }
  }

  Future<void> refreshChapters({
    required Book book,
    BookSource? source,
  }) async {
    LogHelper.info('刷新章节: ${book.name}');

    if (source == null) {
      LogHelper.warning('未提供书源，无法刷新章节');
      _errorMessage = '未提供书源';
      _isLoading = false;
      notifyListeners();
      return;
    }

    _isLoading = true;
    _newChapterCount = 0;
    notifyListeners();

    try {
      await _fetchChapters(book, source);
    } catch (e) {
      _errorMessage = '刷新章节失败: $e';
      LogHelper.error('刷新章节失败', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void toggleOrder() {
    _isAscending = !_isAscending;
    _cachedReversedChapters = null;
    LogHelper.debug('切换章节排序: ${_isAscending ? "正序" : "倒序"}');
    notifyListeners();
  }

  /// 批量查询所有章节的缓存状态
  Future<void> checkCacheStatus() async {
    if (_currentBook == null || _chapters.isEmpty) return;

    // 本地书籍默认全部已缓存
    if (_currentBook!.origin == AppConstants.localOrigin ||
        _currentBook!.origin == AppConstants.localBookOrigin) {
      for (int i = 0; i < _chapters.length; i++) {
        _cacheStatus[i] = true;
      }
      notifyListeners();
      return;
    }

    // 在线书籍：批量查询
    for (int i = 0; i < _chapters.length; i++) {
      final chapter = _chapters[i];
      final hash = md5.convert(utf8.encode('${_currentBook!.bookUrl}|${chapter.url}')).toString().substring(0, 12);
      final cacheKey = 'content_$hash';
      final cached = await _cacheDao.getCacheValue(cacheKey);
      _cacheStatus[i] = cached != null;
    }
    notifyListeners();
  }

  BookChapter? getChapterByIndex(int index) {
    if (index < 0 || index >= _chapters.length) {
      LogHelper.warning('章节索引越界: $index, 总数: ${_chapters.length}');
      return null;
    }
    return _chapters[index];
  }

  int getChapterIndex(String chapterUrl) {
    final index = _chapters.indexWhere((c) => c.url == chapterUrl);
    LogHelper.debug('查找章节索引: url=$chapterUrl, index=$index');
    return index;
  }

  Future<void> clearCache(String bookUrl) async {
    try {
      LogHelper.debug('清除章节缓存: $bookUrl');
      await _chapterDao.deleteChaptersByBookUrl(bookUrl);
      _chapters.clear();
      _newChapterCount = 0;
      notifyListeners();
      LogHelper.debug('章节缓存已清除');
    } catch (e) {
      LogHelper.error('清除章节缓存失败', error: e);
    }
  }

  ChaptersCompanion _toCompanion(BookChapter chapter) {
    return ChaptersCompanion.insert(
      url: chapter.url,
      title: chapter.title,
      baseUrl: chapter.baseUrl,
      bookUrl: chapter.bookUrl,
      index: chapter.index,
      isVip: Value(chapter.isVip),
      isPay: Value(chapter.isPay),
      resourceUrl: Value(chapter.resourceUrl),
      tag: Value(chapter.tag),
      wordCount: Value(chapter.wordCount),
      start: Value(chapter.start),
      end: Value(chapter.end),
      startFragmentId: Value(chapter.startFragmentId),
      endFragmentId: Value(chapter.endFragmentId),
      isVolume: Value(chapter.isVolume),
      level: Value(chapter.level),
      parentId: Value(chapter.parentId),
      variable: Value(chapter.variable),
      imageUrls: Value(_encodeImageUrls(chapter.imageUrls)),
    );
  }

  /// 编码图片 URL 列表为 JSON 字符串
  String? _encodeImageUrls(List<String> urls) {
    if (urls.isEmpty) return null;
    return jsonEncode(urls);
  }
}
