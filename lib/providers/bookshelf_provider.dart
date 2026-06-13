import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/database/app_database.dart' hide Book;
import '../data/dao/book_dao.dart';
import '../data/dao/book_chapter_dao.dart';
import '../data/entities/book.dart';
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
  late final LocalBookImportService _importService;

  List<Book> _books = [];
  List<Book> _filteredBooks = [];
  String? _filterGroup;
  BookshelfSort _sortBy = BookshelfSort.lastRead;
  BookshelfView _viewMode = BookshelfView.grid;
  bool _isLoading = false;
  bool _isImporting = false;
  int _gridColumnCount = 4;
  String _searchKeyword = '';

  BookshelfProvider(this._database) {
    _bookDao = BookDao(_database);
    _chapterDao = BookChapterDao(_database);
    _importService = LocalBookImportService(_database);
    loadBooks();
    _loadSettings();
  }

  List<Book> get books => _filteredBooks;
  bool get isLoading => _isLoading;
  bool get isImporting => _isImporting;
  BookshelfSort get sortBy => _sortBy;
  BookshelfView get viewMode => _viewMode;
  int get gridColumnCount => _gridColumnCount;
  String? get filterGroup => _filterGroup;

  Future<void> loadBooks() async {
    _isLoading = true;
    notifyListeners();

    try {
      final dbBooks = await _bookDao.getAllBooks();
      _books = dbBooks.map((db) => _fromDbModel(db)).toList();
      _applyFilters();
      LogHelper.info('加载书架: ${_books.length} 本书');
    } catch (e) {
      LogHelper.error('加载书架失败', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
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

  void _applyFilters() {
    _filteredBooks = _books.where((book) {
      if (_filterGroup != null) {
        if (_filterGroup == 'local' && book.origin != 'local') return false;
        if (_filterGroup == 'online' && book.origin == 'local') return false;
      }
      // 关键词过滤
      if (_searchKeyword.isNotEmpty) {
        if (!book.name.toLowerCase().contains(_searchKeyword.toLowerCase())) return false;
      }
      return true;
    }).toList();

    _filteredBooks.sort((a, b) {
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

  void setSortBy(BookshelfSort sort) {
    _sortBy = sort;
    _applyFilters();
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

  void setFilterGroup(String? group) {
    _filterGroup = group;
    _applyFilters();
    notifyListeners();
  }

  void setSearchKeyword(String keyword) {
    _searchKeyword = keyword;
    _applyFilters();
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

  void updateBookProgress(String bookUrl, int chapterIndex, int chapterPos, String? chapterTitle) {
    final index = _books.indexWhere((b) => b.bookUrl == bookUrl);
    if (index >= 0) {
      _books[index] = _books[index].copyWith(
        durChapterIndex: chapterIndex,
        durChapterPos: chapterPos,
        durChapterTitle: chapterTitle,
        durChapterTime: DateTime.now().millisecondsSinceEpoch,
      );
      _applyFilters();
      notifyListeners();
    }
  }

  Future<void> deleteBook(String bookUrl) async {
    try {
      await _bookDao.deleteBook(bookUrl);
      await _chapterDao.deleteChaptersByBookUrl(bookUrl);
      _books.removeWhere((b) => b.bookUrl == bookUrl);
      _applyFilters();
      notifyListeners();
      LogHelper.info('删除书籍: $bookUrl');

      // 清理缓存文件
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
      final index = _books.indexWhere((b) => b.bookUrl == bookUrl);
      if (index >= 0) {
        _books[index] = _books[index].copyWith(group: group);
        _applyFilters();
        notifyListeners();
      }
    } catch (e) {
      LogHelper.error('更新书籍分组失败', error: e);
    }
  }

  List<String> getGroups() {
    final groups = <String>{};
    for (final book in _books) {
      if (book.origin == 'local') {
        groups.add('local');
      } else {
        groups.add('online');
      }
    }
    return groups.toList();
  }

  List<String> get supportedExtensions => ['txt'];
}
