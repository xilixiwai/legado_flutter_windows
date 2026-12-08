import 'dart:async';
import 'dart:io';
import 'package:drift/drift.dart' show TableUpdate, TableUpdateQuery;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_constants.dart';
import '../data/database/app_database.dart' hide Book, BookGroup;
import '../data/dao/book_dao.dart';
import '../data/dao/book_chapter_dao.dart';
import '../data/dao/book_group_dao.dart';
import '../data/dao/book_source_dao.dart';
import '../data/dao/cache_dao.dart';
import '../data/entities/book.dart';
import '../data/entities/book_group.dart';
import '../data/entities/book_source.dart' as source_entity;
import '../model/book_chapter_list.dart';
import '../model/book_reading_progress.dart';
import '../model/local_book/local_book_import_service.dart';
import '../model/local_book/local_book_result.dart';
import '../model/progress_write_queue.dart';
import '../model/temp_progress_manager.dart';
import '../model/web_service_reader_service.dart';
import '../utils/logger.dart';
import '../utils/path_utils.dart';
import '../utils/source_type_utils.dart';
import '../utils/source_url_utils.dart';

enum BookshelfSort { manual, lastRead, lastAdded, name }

enum BookshelfView { grid, list }

class BookshelfProvider extends ChangeNotifier {
  final AppDatabase _database;
  final TempProgressManager tempProgress;
  late final BookDao _bookDao;
  late final BookChapterDao _chapterDao;
  late final BookGroupDao _groupDao;
  late final LocalBookImportService _importService;

  List<Book> _books = [];
  List<Book> _allBooks = []; // 全量书籍缓存
  List<BookGroup> _groups = [];
  int _selectedGroupId = BookGroup.idAll;
  // 默认按最近活跃排序：已阅读书籍按最近阅读时间，新书按添加时间。
  BookshelfSort _sortBy = BookshelfSort.lastRead;
  BookshelfView _viewMode = BookshelfView.grid;
  bool _isLoading = false;
  bool _isRefreshing = false;
  bool _hasLoadedBooks = false;
  bool _isImporting = false;
  int _gridColumnCount = 4;
  String _searchKeyword = '';
  int _rebuildGeneration = 0;
  bool _needsRefresh = false; // 阅读中标记需要刷新
  int _refreshRevision = 0;
  Future<void>? _loadBooksTask;
  bool _reloadAfterCurrentLoad = false;
  bool _isBookshelfVisible = false; // 书架页面是否可见
  bool _sortWasExplicitlySet = false;
  final Map<String, ChapterProgress> _chapterProgress = {};
  StreamSubscription<List<({String bookUrl, int totalChapterNum})>>?
  _chapterTotalsSubscription;
  StreamSubscription<String>? _catalogChangesSubscription;
  StreamSubscription<Set<TableUpdate>>? _chapterSourcesSubscription;
  List<source_entity.BookSource>? _chapterSources;
  int _chapterSourcesRevision = 0;
  Future<void>? _chapterProgressTask;
  final Set<String> _dirtyBookUrls = {};
  bool _reloadAllChapterProgress = false;
  bool _disposed = false;

  BookshelfProvider(this._database, {TempProgressManager? tempProgress})
    : tempProgress = tempProgress ?? TempProgressManager() {
    _bookDao = BookDao(_database);
    _chapterDao = BookChapterDao(_database);
    _groupDao = BookGroupDao(_database);
    _importService = LocalBookImportService(_database);
    _chapterTotalsSubscription = _bookDao.watchChapterTotals().listen(
      _onChapterTotals,
      onError: (Object error) {
        LogHelper.warning('[Bookshelf] 目录总数同步失败', error: error);
      },
    );
    _catalogChangesSubscription = _bookDao.watchCatalogChanges().listen((
      bookUrl,
    ) {
      if (!_disposed && hasBook(bookUrl)) {
        unawaited(refreshCachedChapterProgress(bookUrls: [bookUrl]));
      }
    });
    _chapterSourcesSubscription = _database
        .tableUpdates(TableUpdateQuery.onTable(_database.bookSources))
        .listen((_) {
          _chapterSourcesRevision++;
          _chapterSources = null;
        });
    loadBooks();
    loadGroups();
    _loadSettings();
  }

  List<Book> get books => _books;
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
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

  /// 加载所有书籍；已有内容时保留列表，仅显示轻量刷新状态。
  Future<void> loadBooks() {
    final currentTask = _loadBooksTask;
    if (currentTask != null) return currentTask;

    late final Future<void> task;
    task = _loadBooks().whenComplete(() {
      if (!identical(_loadBooksTask, task)) return;

      _loadBooksTask = null;
      final shouldReload = _reloadAfterCurrentLoad;
      _reloadAfterCurrentLoad = false;
      if (shouldReload && _needsRefresh && _isBookshelfVisible) {
        Future<void>.microtask(loadBooks);
      }
    });
    _loadBooksTask = task;
    return task;
  }

  Future<void> _loadBooks() async {
    final refreshRevision = _refreshRevision;
    final isInitialLoad = !_hasLoadedBooks;
    if (isInitialLoad) {
      _isLoading = true;
    } else {
      _isRefreshing = true;
    }
    notifyListeners();

    try {
      final dbBooks = await _bookDao.getAllBooks();
      if (_disposed) return;
      _allBooks = dbBooks.map((db) => _fromDbModel(db)).toList();
      final existingUrls = _allBooks.map((book) => book.bookUrl).toSet();
      _chapterProgress.removeWhere((url, _) => !existingUrls.contains(url));
      await _applyGroupFilter();
      if (_disposed) return;
      _hasLoadedBooks = true;
      // Publish the shelf before reading cached catalogs. No network or source
      // parser is involved in this compatibility pass.
      _isLoading = false;
      _isRefreshing = false;
      notifyListeners();
      await refreshCachedChapterProgress();
      if (_disposed) return;
      if (refreshRevision == _refreshRevision) {
        _needsRefresh = false;
      }
    } catch (e) {
      LogHelper.error('[Bookshelf] 加载书架失败', error: e);
    } finally {
      _isLoading = false;
      _isRefreshing = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// 加载分组列表
  Future<void> loadGroups() async {
    try {
      _groups = await _groupDao.getAllGroupsSorted();
      notifyListeners();
    } catch (e) {
      LogHelper.error('[Bookshelf] 加载分组失败', error: e);
    }
  }

  /// 切换选中分组
  Future<void> selectGroup(int groupId) async {
    _rebuildGeneration++;
    final gen = _rebuildGeneration;
    LogHelper.info(
      '[Bookshelf] 切换分组(#$gen): $_selectedGroupId -> $groupId, 当前搜索: "$_searchKeyword"',
    );
    _selectedGroupId = groupId;
    await _applyGroupFilter(gen);
    if (gen == _rebuildGeneration) {
      notifyListeners();
    } else {
      LogHelper.info(
        '[Bookshelf] 切换分组(#$gen) notifyListeners 跳过: 已被 #$_rebuildGeneration 取代',
      );
    }
  }

  /// 刷新书籍列表（分组变更后调用）
  Future<void> refreshBooks() async {
    await loadBooks();
    await loadGroups();
  }

  /// 将书籍添加到内存列表并刷新 UI（供外部插入数据库后调用）
  void addBookToList(Book book) {
    if (!_allBooks.any((b) => b.bookUrl == book.bookUrl)) {
      _allBooks.add(book);
    }
    _rebuildBooksList();
    // 同步刷新分组计数
    loadGroups();
    unawaited(refreshCachedChapterProgress(bookUrls: [book.bookUrl]));
  }

  /// The reader keeps its original directory coordinate. Only the card uses
  /// this mapped position, including the existing filtered media coordinates.
  int effectiveChapterIndexFor(Book book) =>
      _chapterProgress[book.bookUrl]?.effectiveIndexFor(book.durChapterIndex) ??
      book.durChapterIndex;

  void _onChapterTotals(
    List<({String bookUrl, int totalChapterNum})> totals, {
    bool refreshProgress = true,
  }) {
    if (_disposed) return;
    final byUrl = {
      for (final total in totals) total.bookUrl: total.totalChapterNum,
    };
    final changedUrls = <String>{};
    Book merge(Book book) {
      final total = byUrl[book.bookUrl];
      if (total == null || total <= 0 || total == book.totalChapterNum) {
        return book;
      }
      changedUrls.add(book.bookUrl);
      return book.copyWith(totalChapterNum: total);
    }

    _allBooks = _allBooks.map(merge).toList();
    _books = _books.map(merge).toList();
    if (changedUrls.isNotEmpty) {
      notifyListeners();
      if (refreshProgress) {
        unawaited(refreshCachedChapterProgress(bookUrls: changedUrls));
      }
    }
  }

  /// Read only this database's saved catalogs; do not touch cache access times,
  /// expired rows, book files, or the network. Omitting [bookUrls] requests a
  /// full pass; an empty collection only waits for an already running pass.
  /// Concurrent requests coalesce without losing full passes or new dirty URLs.
  Future<void> refreshCachedChapterProgress({Iterable<String>? bookUrls}) {
    if (_disposed) return Future<void>.value();
    if (bookUrls == null) {
      _reloadAllChapterProgress = true;
    } else {
      _dirtyBookUrls.addAll(bookUrls);
    }
    if (!_reloadAllChapterProgress && _dirtyBookUrls.isEmpty) {
      return _chapterProgressTask ?? Future<void>.value();
    }
    // Assign the task before the drain can finish, even for an empty shelf.
    return _chapterProgressTask ??= Future<void>.microtask(
      _refreshCachedChapterProgress,
    );
  }

  Future<void> _refreshCachedChapterProgress() async {
    try {
      do {
        try {
          // Take pending work before the first await. Events received during this
          // snapshot belong to the next round, including the same URL again.
          final reloadAll = _reloadAllChapterProgress;
          final dirtyUrls = Set<String>.of(_dirtyBookUrls);
          _reloadAllChapterProgress = false;
          _dirtyBookUrls.clear();
          final books = [
            for (final book in _allBooks)
              if (reloadAll || dirtyUrls.contains(book.bookUrl)) book,
          ];
          if (books.isEmpty) continue;
          final sourceRevision = _chapterSourcesRevision;
          final cachedSources = _chapterSources;
          final List<source_entity.BookSource> sources;
          if (cachedSources != null) {
            sources = cachedSources;
          } else {
            sources = [
              for (final source in await BookSourceDao(
                _database,
              ).getAllBookSources())
                source_entity.BookSource.fromJson(source.toJson()),
            ];
            if (!_disposed && sourceRevision == _chapterSourcesRevision) {
              _chapterSources = sources;
            }
          }
          if (sourceRevision != _chapterSourcesRevision) {
            _dirtyBookUrls.addAll(books.map((book) => book.bookUrl));
            continue;
          }
          for (final book in books) {
            if (_disposed) return;
            try {
              // Keep the cached directory and its count in one SQL snapshot so a
              // concurrent catalog refresh cannot be overwritten by an old count.
              final progress = await _database.transaction(() async {
                final progress = await _readCachedChapterProgress(
                  book,
                  sources,
                );
                if (progress != null && progress.total > 0) {
                  final latest = await _bookDao.getBookByUrl(book.bookUrl);
                  if (latest != null &&
                      latest.totalChapterNum != progress.total) {
                    await _bookDao.updateTotalChapterNum(
                      book.bookUrl,
                      progress.total,
                    );
                  }
                }
                return progress;
              });
              if (_disposed) return;
              if (sourceRevision != _chapterSourcesRevision) {
                _dirtyBookUrls.addAll(books.map((book) => book.bookUrl));
                break;
              }
              if (!hasBook(book.bookUrl)) continue;
              if (progress != null && progress.total > 0) {
                _chapterProgress[book.bookUrl] = progress;
                _onChapterTotals([
                  (bookUrl: book.bookUrl, totalChapterNum: progress.total),
                ], refreshProgress: false);
              } else {
                _chapterProgress.remove(book.bookUrl);
              }
            } catch (error) {
              LogHelper.warning(
                '[Bookshelf] 缓存目录回填失败: ${book.bookUrl}',
                error: error,
              );
            }
          }
          if (!_disposed) notifyListeners();
        } catch (error) {
          // A failed round must not swallow work queued during its awaits.
          LogHelper.warning('[Bookshelf] 缓存目录读取失败', error: error);
        }
      } while ((_reloadAllChapterProgress || _dirtyBookUrls.isNotEmpty) &&
          !_disposed);
    } finally {
      // Clear while still in the drain so a request cannot attach to a
      // completed task between the last pending-work check and completion.
      _chapterProgressTask = null;
    }
  }

  Future<ChapterProgress?> _readCachedChapterProgress(
    Book book,
    List<source_entity.BookSource> sources,
  ) async {
    final local = book.bookUrl.startsWith(AppConstants.localScheme);
    // Online readers consume the TOC cache. A legacy chapters table must not
    // replace a newer online snapshot or repeatedly shrink its synchronized N.
    List<({String url, bool isVolume})>? entries;
    var foundOnlineCache = false;
    if (!local) {
      for (final key in [
        BookChapterListService.tocCacheKey(book.bookUrl),
        WebServiceReaderService.chapterSnapshotCacheKey(book.bookUrl),
      ]) {
        final cached = await CacheDao(_database).getCacheByKey(key);
        if (cached == null) continue;
        foundOnlineCache = true;
        if (cached.value == null ||
            (cached.deadline > 0 &&
                cached.deadline < DateTime.now().millisecondsSinceEpoch)) {
          continue;
        }
        final chapters = BookChapterListService.cachedChapterListFromJson(
          cached.value!,
          bookUrl: book.bookUrl,
        );
        if (chapters.isEmpty) continue;
        entries = [
          for (final chapter in chapters)
            (url: chapter.url, isVolume: chapter.isVolume),
        ];
        break;
      }
    }
    if (entries == null) {
      if (foundOnlineCache) return null;
      final stored = await _chapterDao.getChaptersByBookUrl(book.bookUrl);
      if (stored.isEmpty) return null;
      // A gap or duplicate is a partial/ambiguous directory, not a denominator.
      for (var i = 0; i < stored.length; i++) {
        if (stored[i].index != i) return null;
      }
      entries = [
        for (final chapter in stored)
          (url: chapter.url, isVolume: chapter.isVolume),
      ];
    }

    final source = SourceUrlUtils.findByOrigin(
      sources,
      book.origin,
      (source) => source.bookSourceUrl,
    );
    if (SourceTypeUtils.isMangaBook(book, source)) {
      // MangaReaderPage saves positions in ChapterService's URL-filtered list.
      entries = entries
          .where(
            (entry) => entry.url.isNotEmpty && !entry.url.contains('/null'),
          )
          .toList();
    } else if (SourceTypeUtils.isVideoBook(book: book, source: source)) {
      // VideoPlayerPage already saves a readable episode index, without volumes.
      entries = entries
          .where((entry) => !entry.isVolume && entry.url.isNotEmpty)
          .toList();
    }
    return ChapterProgress.fromEntries([
      for (final (index, chapter) in entries.indexed)
        (index: index, isVolume: chapter.isVolume),
    ]);
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_chapterTotalsSubscription?.cancel());
    unawaited(_catalogChangesSubscription?.cancel());
    unawaited(_chapterSourcesSubscription?.cancel());
    _chapterSources = null;
    _dirtyBookUrls.clear();
    super.dispose();
  }

  /// 检查书籍是否在书架中
  bool hasBook(String bookUrl) {
    return _allBooks.any((b) => b.bookUrl == bookUrl);
  }

  /// 获取内存中的最新书籍数据，避免数据库异步写入期间读到旧进度。
  Book? getCachedBook(String bookUrl) {
    for (final book in _allBooks) {
      if (book.bookUrl == bookUrl) return book;
    }
    return null;
  }

  Book _bookWithProgress(
    Book book,
    int chapterIndex,
    int chapterPos,
    String? chapterTitle,
  ) {
    return book.copyWith(
      durChapterIndex: chapterIndex,
      durChapterPos: chapterPos,
      durChapterTitle: chapterTitle,
      durChapterTime: DateTime.now().millisecondsSinceEpoch,
    );
  }

  bool _replaceBookProgressInMemory(
    String bookUrl,
    int chapterIndex,
    int chapterPos,
    String? chapterTitle,
  ) {
    var changed = false;
    final allIndex = _allBooks.indexWhere((b) => b.bookUrl == bookUrl);
    if (allIndex >= 0) {
      _allBooks[allIndex] = _bookWithProgress(
        _allBooks[allIndex],
        chapterIndex,
        chapterPos,
        chapterTitle,
      );
      changed = true;
    }

    final visibleIndex = _books.indexWhere((b) => b.bookUrl == bookUrl);
    if (visibleIndex >= 0) {
      _books[visibleIndex] = _bookWithProgress(
        _books[visibleIndex],
        chapterIndex,
        chapterPos,
        chapterTitle,
      );
      _applySorting();
      changed = true;
    }

    return changed;
  }

  /// 阅读中更新进度（同步更新内存和当前可见列表）。
  void updateBookProgress(
    String bookUrl,
    int chapterIndex,
    int chapterPos,
    String? chapterTitle,
  ) {
    if (_replaceBookProgressInMemory(
      bookUrl,
      chapterIndex,
      chapterPos,
      chapterTitle,
    )) {
      _markNeedsRefresh();
      notifyListeners();
    } else {
      // 不在书架中，保存到临时进度
      unawaited(
        tempProgress
            .saveProgress(bookUrl, chapterIndex, chapterPos, chapterTitle)
            .catchError((Object error) {
              LogHelper.warning('[Bookshelf] 临时进度更新失败', error: error);
            }),
      );
    }
  }

  /// 退出阅读器：保存进度到数据库，标记需要刷新
  Future<void> exitReader(
    String bookUrl,
    int chapterIndex,
    int chapterPos,
    String? chapterTitle,
  ) async {
    try {
      await _bookDao.updateBookProgress(
        bookUrl,
        chapterIndex,
        chapterPos,
        chapterTitle,
      );
      // 同步更新内存
      final changed = _replaceBookProgressInMemory(
        bookUrl,
        chapterIndex,
        chapterPos,
        chapterTitle,
      );
      _markNeedsRefresh();
      // 如果书架可见，立即刷新
      if (_isBookshelfVisible) {
        await loadBooks();
      } else if (changed) {
        notifyListeners();
      }
    } catch (e) {
      LogHelper.error('[Bookshelf] exitReader 失败', error: e);
    }
  }

  /// 同步更新书籍进度（用于 dispose 中，确保保存完成）
  void updateBookProgressSync(
    String bookUrl,
    int chapterIndex,
    int chapterPos,
    String? chapterTitle,
  ) {
    try {
      if (_replaceBookProgressInMemory(
        bookUrl,
        chapterIndex,
        chapterPos,
        chapterTitle,
      )) {
        _notifyProgressListenersDeferred();
        // 在书架中，经串行队列写入数据库——窗口关闭流程通过
        // ProgressWriteQueue.flush() 等待这里的写入完成。
        ProgressWriteQueue.enqueue(() async {
          try {
            await _bookDao.updateBookProgress(
              bookUrl,
              chapterIndex,
              chapterPos,
              chapterTitle,
            );
            LogHelper.info('[Bookshelf] 同步保存进度成功: $bookUrl, 章节=$chapterIndex');
          } catch (e) {
            LogHelper.error('[Bookshelf] 同步保存进度失败', error: e);
          }
        });

        // 同步更新内存（立即生效）
      } else {
        // 不在书架中，保存到临时进度
        unawaited(
          tempProgress
              .saveProgress(bookUrl, chapterIndex, chapterPos, chapterTitle)
              .catchError((Object error) {
                LogHelper.warning('[Bookshelf] 临时进度更新失败', error: error);
              }),
        );
        LogHelper.info('[Bookshelf] 临时保存进度: $bookUrl, 章节=$chapterIndex');
      }
      _markNeedsRefresh();
    } catch (e) {
      LogHelper.error('[Bookshelf] updateBookProgressSync 失败', error: e);
    }
  }

  void _notifyProgressListenersDeferred() {
    Future<void>.delayed(Duration.zero, () {
      try {
        notifyListeners();
      } catch (e) {
        LogHelper.warning('[Bookshelf] 延迟刷新进度失败', error: e);
      }
    });
  }

  void _markNeedsRefresh() {
    _needsRefresh = true;
    _refreshRevision++;
    if (_loadBooksTask != null) {
      _reloadAfterCurrentLoad = true;
    }
  }

  /// 标记书架需要从数据库刷新
  void markNeedsRefresh({bool refreshIfVisible = true}) {
    _markNeedsRefresh();
    if (refreshIfVisible && _isBookshelfVisible) {
      loadBooks();
    }
  }

  /// 书架标签页变为活跃时调用
  void onBookshelfVisible() {
    if (_isBookshelfVisible) return;

    _isBookshelfVisible = true;
    if (_needsRefresh) {
      loadBooks();
    }
  }

  /// 书架标签页变为非活跃时调用
  void onBookshelfHidden() {
    if (!_isBookshelfVisible) return;
    _isBookshelfVisible = false;
  }

  /// 根据选中分组筛选书籍
  Future<void> _applyGroupFilter([int? gen]) async {
    if (_selectedGroupId == BookGroup.idAll) {
      _books = List.from(_allBooks);
    } else {
      final bookUrls = await _groupDao.getBookUrlsInGroup(_selectedGroupId);

      // 检查是否已过时
      if (gen != null && gen != _rebuildGeneration) {
        LogHelper.info('[Bookshelf] 分组筛选取消(#$gen): 已被 #$_rebuildGeneration 取代');
        return;
      }

      final urlSet = bookUrls.toSet();
      _books = _allBooks.where((b) => urlSet.contains(b.bookUrl)).toList();
    }
    _applySearchFilter();
    _applySorting();
  }

  void _applySorting() {
    _books.sort((a, b) {
      switch (_sortBy) {
        case BookshelfSort.manual:
          return a.order.compareTo(b.order);
        case BookshelfSort.lastRead:
          final bAdded = b.lastCheckTime > b.syncTime
              ? b.lastCheckTime
              : b.syncTime;
          final aAdded = a.lastCheckTime > a.syncTime
              ? a.lastCheckTime
              : a.syncTime;
          final bActive = b.durChapterTime > bAdded ? b.durChapterTime : bAdded;
          final aActive = a.durChapterTime > aAdded ? a.durChapterTime : aAdded;
          final activeResult = bActive.compareTo(aActive);
          if (activeResult != 0) return activeResult;
          final readResult = b.durChapterTime.compareTo(a.durChapterTime);
          if (readResult != 0) return readResult;
          return b.bookUrl.compareTo(a.bookUrl);
        case BookshelfSort.lastAdded:
          final bAdded = b.lastCheckTime > 0 ? b.lastCheckTime : b.syncTime;
          final aAdded = a.lastCheckTime > 0 ? a.lastCheckTime : a.syncTime;
          final result = bAdded.compareTo(aAdded);
          return result != 0 ? result : b.bookUrl.compareTo(a.bookUrl);
        case BookshelfSort.name:
          return a.name.compareTo(b.name);
      }
    });
  }

  /// 搜索过滤
  void setSearchKeyword(String keyword) {
    _searchKeyword = keyword;
    _rebuildBooksList();
  }

  /// 清除搜索
  void clearSearch() {
    _searchKeyword = '';
    _rebuildBooksList();
  }

  /// 重新构建书籍列表（先分组筛选，再搜索过滤，最后排序）
  void _rebuildBooksList() {
    _rebuildGeneration++;
    final gen = _rebuildGeneration;
    // 从全量列表重新分组筛选
    if (_selectedGroupId == BookGroup.idAll) {
      _books = List.from(_allBooks);
      _applySearchFilter();
      _applySorting();
      notifyListeners();
    } else {
      // 分组筛选需要异步查询，使用 generation 防止过时回调
      _rebuildBooksListAsync(gen);
    }
  }

  Future<void> _rebuildBooksListAsync(int gen) async {
    final bookUrls = await _groupDao.getBookUrlsInGroup(_selectedGroupId);
    final urlSet = bookUrls.toSet();

    // 检查是否已过时（期间有新的重建请求）
    if (gen != _rebuildGeneration) {
      LogHelper.info('[Bookshelf] 异步重建取消(#$gen): 已被 #$_rebuildGeneration 取代');
      return;
    }

    _books = _allBooks.where((b) => urlSet.contains(b.bookUrl)).toList();
    _applySearchFilter();
    _applySorting();
    notifyListeners();
  }

  void _applySearchFilter() {
    if (_searchKeyword.isNotEmpty) {
      final query = _searchKeyword.toLowerCase();
      _books = _books
          .where(
            (book) =>
                book.name.toLowerCase().contains(query) ||
                book.author.toLowerCase().contains(query),
          )
          .toList();
    }
  }

  static const _keyViewMode = 'bookshelf_view_mode';
  static const _keyGridColumnCount = 'bookshelf_grid_columns';
  static const _keySortMode = 'bookshelf_sort_mode';

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final viewModeIndex = prefs.getInt(_keyViewMode) ?? 0;
      if (viewModeIndex >= 0 && viewModeIndex < BookshelfView.values.length) {
        _viewMode = BookshelfView.values[viewModeIndex];
      }
      _gridColumnCount = (prefs.getInt(_keyGridColumnCount) ?? 4).clamp(3, 10);
      final sortIndex =
          prefs.getInt(_keySortMode) ?? BookshelfSort.lastRead.index;
      if (!_sortWasExplicitlySet &&
          sortIndex >= 0 &&
          sortIndex < BookshelfSort.values.length) {
        _sortBy = BookshelfSort.values[sortIndex];
        _applySorting();
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _saveSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keyViewMode, _viewMode.index);
      await prefs.setInt(_keyGridColumnCount, _gridColumnCount);
      await prefs.setInt(_keySortMode, _sortBy.index);
    } catch (_) {}
  }

  Book _fromDbModel(dynamic dbBook) {
    return Book(
      bookUrl: dbBook.bookUrl ?? '',
      tocUrl: dbBook.tocUrl ?? '',
      origin: dbBook.origin ?? AppConstants.localBookOrigin,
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

  Future<void> setSortBy(BookshelfSort sort) async {
    _sortWasExplicitlySet = true;
    _sortBy = sort;
    _applySorting();
    notifyListeners();
    await _saveSettings();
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
      LogHelper.error('[Bookshelf] 导入本地书籍失败', error: e);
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
      LogHelper.error('[Bookshelf] 导入文件失败', error: e);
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
          LogHelper.error('[Bookshelf] 导入文件失败: ${file.path}', error: e);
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

  Future<void> deleteBook(String bookUrl) async {
    try {
      // 事务内完成所有数据库清理
      await _database.transaction(() async {
        await _bookDao.deleteBook(bookUrl);
        await _chapterDao.deleteChaptersByBookUrl(bookUrl);
        await _database.customStatement(
          'DELETE FROM book_group_relations WHERE book_url = ?',
          [bookUrl],
        );
        await _database.customStatement(
          'DELETE FROM bookmarks WHERE book_url = ?',
          [bookUrl],
        );
        await _database.customStatement(
          'DELETE FROM read_records WHERE book_url = ?',
          [bookUrl],
        );
      });
      _allBooks.removeWhere((b) => b.bookUrl == bookUrl);
      _chapterProgress.remove(bookUrl);
      _books.removeWhere((b) => b.bookUrl == bookUrl);
      notifyListeners();
      await loadGroups(); // 刷新分组计数
      _deleteCacheFile(bookUrl);
    } catch (e) {
      LogHelper.error('[Bookshelf] 删除书籍失败', error: e);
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
      final epubCacheMeta = File(PathUtils.getEpubCacheMetaPath(bookUrl));
      if (epubCacheMeta.existsSync()) {
        epubCacheMeta.deleteSync();
      }
      final epubAssets = Directory(PathUtils.getEpubAssetDir(bookUrl));
      if (epubAssets.existsSync()) {
        epubAssets.deleteSync(recursive: true);
      }
    } catch (e) {
      LogHelper.warning('[Bookshelf] 清理缓存文件失败', error: e);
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
      LogHelper.error('[Bookshelf] 更新书籍分组失败', error: e);
    }
  }

  List<String> get supportedExtensions => ['txt'];
}
