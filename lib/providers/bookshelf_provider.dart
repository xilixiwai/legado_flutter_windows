import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/database/app_database.dart' hide Book, BookGroup;
import '../data/dao/book_dao.dart';
import '../data/dao/book_chapter_dao.dart';
import '../data/dao/book_group_dao.dart';
import '../data/entities/book.dart';
import '../data/entities/book_group.dart';
import '../model/local_book/local_book_import_service.dart';
import '../model/local_book/local_book_result.dart';
import '../utils/logger.dart';
import '../utils/path_utils.dart';

enum BookshelfSort { manual, lastRead, lastAdded, name }

enum BookshelfView { grid, list }

class BookshelfProvider extends ChangeNotifier {
  final AppDatabase _database;
  late final BookDao _bookDao;
  late final BookChapterDao _chapterDao;
  late final BookGroupDao _groupDao;
  late final LocalBookImportService _importService;

  List<Book> _books = [];
  List<Book> _allBooks = [];  // 全量书籍缓存
  List<BookGroup> _groups = [];
  int _selectedGroupId = BookGroup.idAll;
  BookshelfSort _sortBy = BookshelfSort.lastRead;
  BookshelfView _viewMode = BookshelfView.grid;
  bool _isLoading = false;
  bool _isImporting = false;
  int _gridColumnCount = 4;
  String _searchKeyword = '';
  int _rebuildGeneration = 0; // 用于异步重建的版本号，防止过时回调覆盖新数据

  BookshelfProvider(this._database) {
    _bookDao = BookDao(_database);
    _chapterDao = BookChapterDao(_database);
    _groupDao = BookGroupDao(_database);
    _importService = LocalBookImportService(_database);
    loadBooks();
    loadGroups();
    _loadSettings();
  }

  List<Book> get books => _books;
  bool get isLoading => _isLoading;
  bool get isImporting => _isImporting;
  BookshelfSort get sortBy => _sortBy;
  BookshelfView get viewMode => _viewMode;
  int get gridColumnCount => _gridColumnCount;
  List<BookGroup> get groups => _groups;
  int get selectedGroupId => _selectedGroupId;
  String get searchKeyword => _searchKeyword;

  /// 顶部快捷分组栏：系统分组 + 前5个用户自定义分组
  List<BookGroup> get topGroups {
    final system = _groups.where((g) => g.isSystem).toList();
    final user = _groups.where((g) => !g.isSystem).take(5).toList();
    return [...system, ...user];
  }

  /// 加载所有书籍
  Future<void> loadBooks() async {
    _isLoading = true;
    notifyListeners();

    try {
      final dbBooks = await _bookDao.getAllBooks();
      _allBooks = dbBooks.map((db) => _fromDbModel(db)).toList();
      await _applyGroupFilter();
      LogHelper.info('加载书架: ${_allBooks.length} 本书');
    } catch (e) {
      LogHelper.error('加载书架失败', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// 加载分组列表
  Future<void> loadGroups() async {
    try {
      _groups = await _groupDao.getAllGroupsSorted();
      notifyListeners();
    } catch (e) {
      LogHelper.error('加载分组失败', error: e);
    }
  }

  /// 切换选中分组
  Future<void> selectGroup(int groupId) async {
    _rebuildGeneration++;
    final gen = _rebuildGeneration;
    LogHelper.info('[书架] 切换分组(#$gen): $_selectedGroupId -> $groupId, 当前搜索: "$_searchKeyword"');
    _selectedGroupId = groupId;
    await _applyGroupFilter(gen);
    if (gen == _rebuildGeneration) {
      notifyListeners();
    } else {
      LogHelper.info('[书架] 切换分组(#$gen) notifyListeners 跳过: 已被 #$_rebuildGeneration 取代');
    }
  }

  /// 刷新书籍列表（分组变更后调用）
  Future<void> refreshBooks() async {
    await loadBooks();
    await loadGroups();
  }

  /// 根据选中分组筛选书籍
  Future<void> _applyGroupFilter([int? gen]) async {
    final beforeCount = _books.length;
    if (_selectedGroupId == BookGroup.idAll) {
      _books = List.from(_allBooks);
    } else {
      final bookUrls = await _groupDao.getBookUrlsInGroup(_selectedGroupId);

      // 检查是否已过时
      if (gen != null && gen != _rebuildGeneration) {
        LogHelper.info('[书架] 分组筛选取消(#$gen): 已被 #$_rebuildGeneration 取代');
        return;
      }

      final urlSet = bookUrls.toSet();
      _books = _allBooks.where((b) => urlSet.contains(b.bookUrl)).toList();
    }
    LogHelper.info('[书架] 分组筛选${gen != null ? "(#$gen)" : ""}: groupId=$_selectedGroupId, 全量=${_allBooks.length}, 分组后=${_books.length}');
    _applySearchFilter();
    _applySorting();
    LogHelper.info('[书架] 最终列表${gen != null ? "(#$gen)" : ""}: ${_books.length} 本 (搜索词: "$_searchKeyword", 筛选前: $beforeCount)');
  }

  void _applySorting() {
    _books.sort((a, b) {
      switch (_sortBy) {
        case BookshelfSort.manual:
          return a.order.compareTo(b.order);
        case BookshelfSort.lastRead:
          return b.durChapterTime.compareTo(a.durChapterTime);
        case BookshelfSort.lastAdded:
          return b.lastCheckTime.compareTo(a.lastCheckTime);
        case BookshelfSort.name:
          return a.name.compareTo(b.name);
      }
    });
  }

  /// 搜索过滤
  void setSearchKeyword(String keyword) {
    LogHelper.info('[书架] 设置搜索词: "$_searchKeyword" -> "$keyword", 分组=$_selectedGroupId, 全量=${_allBooks.length}');
    _searchKeyword = keyword;
    _rebuildBooksList();
  }

  /// 清除搜索
  void clearSearch() {
    LogHelper.info('[书架] 清除搜索: "$_searchKeyword" -> "", 分组=$_selectedGroupId');
    _searchKeyword = '';
    _rebuildBooksList();
  }

  /// 重新构建书籍列表（先分组筛选，再搜索过滤，最后排序）
  void _rebuildBooksList() {
    _rebuildGeneration++;
    final gen = _rebuildGeneration;
    LogHelper.info('[书架] 重建列表(#$gen): 分组=$_selectedGroupId, 搜索="$_searchKeyword", 全量=${_allBooks.length}');
    // 从全量列表重新分组筛选
    if (_selectedGroupId == BookGroup.idAll) {
      _books = List.from(_allBooks);
      _applySearchFilter();
      _applySorting();
      LogHelper.info('[书架] 重建完成(#$gen): ${_books.length} 本');
      notifyListeners();
    } else {
      // 分组筛选需要异步查询，使用 generation 防止过时回调
      _rebuildBooksListAsync(gen);
    }
  }

  Future<void> _rebuildBooksListAsync(int gen) async {
    LogHelper.info('[书架] 异步重建开始(#$gen): 分组=$_selectedGroupId, 搜索="$_searchKeyword"');
    final bookUrls = await _groupDao.getBookUrlsInGroup(_selectedGroupId);
    final urlSet = bookUrls.toSet();

    // 检查是否已过时（期间有新的重建请求）
    if (gen != _rebuildGeneration) {
      LogHelper.info('[书架] 异步重建取消(#$gen): 已被 #$_rebuildGeneration 取代');
      return;
    }

    _books = _allBooks.where((b) => urlSet.contains(b.bookUrl)).toList();
    _applySearchFilter();
    _applySorting();
    LogHelper.info('[书架] 异步重建完成(#$gen): ${_books.length} 本');
    notifyListeners();
  }

  void _applySearchFilter() {
    if (_searchKeyword.isNotEmpty) {
      final beforeCount = _books.length;
      final query = _searchKeyword.toLowerCase();
      _books = _books.where((book) =>
        book.name.toLowerCase().contains(query) ||
        book.author.toLowerCase().contains(query)
      ).toList();
      LogHelper.info('[书架] 搜索过滤: "$_searchKeyword", $beforeCount -> ${_books.length} 本');
    }
  }

  static const _keyViewMode = 'bookshelf_view_mode';
  static const _keyGridColumnCount = 'bookshelf_grid_columns';

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final viewModeIndex = prefs.getInt(_keyViewMode) ?? 0;
      if (viewModeIndex >= 0 && viewModeIndex < BookshelfView.values.length) {
        _viewMode = BookshelfView.values[viewModeIndex];
      }
      _gridColumnCount = (prefs.getInt(_keyGridColumnCount) ?? 4).clamp(3, 10);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _saveSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keyViewMode, _viewMode.index);
      await prefs.setInt(_keyGridColumnCount, _gridColumnCount);
    } catch (_) {}
  }

  Book _fromDbModel(dynamic dbBook) {
    return Book(
      bookUrl: dbBook.bookUrl ?? '',
      tocUrl: dbBook.tocUrl ?? '',
      origin: dbBook.origin ?? 'loc_book',
      originName: dbBook.originName ?? '',
      name: dbBook.name ?? '',
      author: dbBook.author ?? '',
      kind: dbBook.kind,
      customTag: dbBook.customTag,
      coverUrl: dbBook.coverUrl,
      customCoverUrl: dbBook.customCoverUrl,
      intro: dbBook.intro,
      customIntro: dbBook.customIntro,
      charset: dbBook.charset,
      type: dbBook.type ?? 0,
      group: dbBook.group ?? 0,
      latestChapterTitle: dbBook.latestChapterTitle,
      latestChapterTime: dbBook.latestChapterTime ?? 0,
      lastCheckTime: dbBook.lastCheckTime ?? 0,
      lastCheckCount: dbBook.lastCheckCount ?? 0,
      totalChapterNum: dbBook.totalChapterNum ?? 0,
      durChapterTitle: dbBook.durChapterTitle,
      durChapterIndex: dbBook.durChapterIndex ?? 0,
      durChapterPos: dbBook.durChapterPos ?? 0,
      durChapterTime: dbBook.durChapterTime ?? 0,
      wordCount: dbBook.wordCount,
      canUpdate: dbBook.canUpdate ?? true,
      order: dbBook.order ?? 0,
      originOrder: dbBook.originOrder ?? 0,
      variable: dbBook.variable,
      readConfig: dbBook.readConfig,
      syncTime: dbBook.syncTime ?? 0,
    );
  }

  void setSortBy(BookshelfSort sort) {
    _sortBy = sort;
    _applySorting();
    notifyListeners();
  }

  void setViewMode(BookshelfView mode) {
    _viewMode = mode;
    _saveSettings();
    notifyListeners();
  }

  void setGridColumnCount(int count) {
    _gridColumnCount = count.clamp(3, 10);
    _saveSettings();
    notifyListeners();
  }

  Future<LocalBookResult?> importLocalBook() async {
    _isImporting = true;
    notifyListeners();

    try {
      final book = await _importService.pickAndAddBook();
      if (book != null) {
        await loadBooks();
        return LocalBookResult(book: book, chapters: [], fullContent: '');
      }
      return null;
    } catch (e) {
      LogHelper.error('导入本地书籍失败', error: e);
      return null;
    } finally {
      _isImporting = false;
      notifyListeners();
    }
  }

  Future<LocalBookResult?> importFromFile(File file) async {
    _isImporting = true;
    notifyListeners();

    try {
      final book = await _importService.addBookFromFile(file);
      if (book != null) {
        await loadBooks();
        return LocalBookResult(book: book, chapters: [], fullContent: '');
      }
      return null;
    } catch (e) {
      LogHelper.error('导入文件失败', error: e);
      return null;
    } finally {
      _isImporting = false;
      notifyListeners();
    }
  }

  /// 批量导入多个文件，返回 (成功数, 失败数)
  Future<(int, int)> batchImportFiles(List<File> files) async {
    _isImporting = true;
    notifyListeners();

    int success = 0;
    int fail = 0;
    try {
      for (final file in files) {
        try {
          final book = await _importService.addBookFromFile(file);
          if (book != null) {
            success++;
          } else {
            fail++;
          }
        } catch (e) {
          LogHelper.error('导入文件失败: ${file.path}', error: e);
          fail++;
        }
      }
      await loadBooks();
    } finally {
      _isImporting = false;
      notifyListeners();
    }
    return (success, fail);
  }

  void updateBookProgress(String bookUrl, int chapterIndex, int chapterPos, String? chapterTitle) {
    final index = _allBooks.indexWhere((b) => b.bookUrl == bookUrl);
    if (index >= 0) {
      _allBooks[index] = _allBooks[index].copyWith(
        durChapterIndex: chapterIndex,
        durChapterPos: chapterPos,
        durChapterTitle: chapterTitle,
        durChapterTime: DateTime.now().millisecondsSinceEpoch,
      );
      // 同步更新筛选列表
      final filteredIndex = _books.indexWhere((b) => b.bookUrl == bookUrl);
      if (filteredIndex >= 0) {
        _books[filteredIndex] = _allBooks[index];
      }
      notifyListeners();
    }
  }

  Future<void> deleteBook(String bookUrl) async {
    try {
      // 事务内完成所有数据库清理
      await _database.transaction(() async {
        await _bookDao.deleteBook(bookUrl);
        await _chapterDao.deleteChaptersByBookUrl(bookUrl);
        await _database.customStatement(
          'DELETE FROM book_group_relations WHERE book_url = ?', [bookUrl],
        );
        await _database.customStatement(
          'DELETE FROM bookmarks WHERE book_url = ?', [bookUrl],
        );
        await _database.customStatement(
          'DELETE FROM read_records WHERE book_url = ?', [bookUrl],
        );
      });
      _allBooks.removeWhere((b) => b.bookUrl == bookUrl);
      _books.removeWhere((b) => b.bookUrl == bookUrl);
      notifyListeners();
      LogHelper.info('删除书籍: $bookUrl');
      _deleteCacheFile(bookUrl);
    } catch (e) {
      LogHelper.error('删除书籍失败', error: e);
    }
  }

  void _deleteCacheFile(String bookUrl) {
    try {
      // TXT 缓存
      final txtCache = File(PathUtils.getBookCachePath(bookUrl));
      if (txtCache.existsSync()) {
        txtCache.deleteSync();
      }
      // EPUB 缓存
      final epubCache = File(PathUtils.getEpubCachePath(bookUrl));
      if (epubCache.existsSync()) {
        epubCache.deleteSync();
      }
    } catch (e) {
      LogHelper.warning('清理缓存文件失败', error: e);
    }
  }

  Future<void> updateBookGroup(String bookUrl, int group) async {
    try {
      await _bookDao.updateBookGroup(bookUrl, group);
      final index = _allBooks.indexWhere((b) => b.bookUrl == bookUrl);
      if (index >= 0) {
        _allBooks[index] = _allBooks[index].copyWith(group: group);
        notifyListeners();
      }
    } catch (e) {
      LogHelper.error('更新书籍分组失败', error: e);
    }
  }

  List<String> get supportedExtensions => ['txt'];
}
