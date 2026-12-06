import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import '../data/database/app_database.dart' hide Book, BookSource;
import '../data/dao/book_dao.dart';
import '../data/dao/book_source_dao.dart';
import '../data/entities/book.dart';
import '../data/entities/book_source.dart';
import '../data/entities/search_book.dart';
import '../model/book_info.dart';
import '../utils/logger.dart';
import '../utils/source_variable_utils.dart';
import '../utils/source_type_utils.dart';

class BookDetailProvider extends ChangeNotifier {
  final AppDatabase _database;
  late final BookDao _bookDao;
  late final BookSourceDao _bookSourceDao;

  Book? _book;
  BookSource? _source;
  bool _isLoading = false;
  bool _isInBookshelf = false;
  String? _errorMessage;

  BookDetailProvider(this._database) {
    _bookDao = BookDao(_database);
    _bookSourceDao = BookSourceDao(_database);
  }

  Book? get book => _book;
  BookSource? get source => _source;
  bool get isLoading => _isLoading;
  bool get isInBookshelf => _isInBookshelf;
  String? get errorMessage => _errorMessage;

  /// 设置书籍数据（用于从数据库读取的书籍，包含阅读进度）
  /// 如果已有书籍数据且 bookUrl 相同，保留阅读进度
  void setBook(Book book) {
    _book = _preserveLocalState(book);
    notifyListeners();
  }

  Book _preserveLocalState(Book book) {
    final previous = _book;
    if (previous != null && previous.bookUrl == book.bookUrl) {
      return book.copyWith(
        totalChapterNum: book.totalChapterNum > 0
            ? book.totalChapterNum
            : previous.totalChapterNum,
        durChapterIndex: previous.durChapterIndex,
        durChapterPos: previous.durChapterPos,
        durChapterTitle: previous.durChapterTitle,
        durChapterTime: previous.durChapterTime,
      );
    }
    return book;
  }

  Future<void> loadBookInfo({
    required SearchBook searchBook,
    BookSource? source,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _source = source;
    notifyListeners();

    try {
      final book = await BookInfoService.getBookInfoFromSearchBook(
        source: source,
        searchBook: searchBook,
        onSourceVariablesStored: _persistSourceVariables,
      );

      if (book != null) {
        _book = _preserveLocalState(book);
        await _checkIsInBookshelf(
          preferStoredChapterTotal: book.totalChapterNum <= 0,
        );
      } else if (source?.bookSourceType == SourceTypeUtils.bookSourceTypeFile) {
        _book = null;
        _isInBookshelf = false;
        _errorMessage = '文件型书源没有返回下载链接，请检查详情规则';
      }
    } catch (e) {
      _errorMessage = '加载书籍信息失败: $e';
      LogHelper.error('加载书籍信息失败', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadBookInfoFromUrl({
    required String bookUrl,
    required BookSource source,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _source = source;
    notifyListeners();

    try {
      final book = await BookInfoService.getBookInfo(
        source: _source ?? source,
        bookUrl: bookUrl,
        onSourceVariablesStored: _persistSourceVariables,
      );

      _book = book == null ? null : _preserveLocalState(book);
      if (book == null &&
          source.bookSourceType == SourceTypeUtils.bookSourceTypeFile) {
        _errorMessage = '文件型书源没有返回下载链接，请检查详情规则';
      }
      await _checkIsInBookshelf(
        preferStoredChapterTotal: book == null || book.totalChapterNum <= 0,
      );
    } catch (e) {
      _errorMessage = '加载书籍信息失败: $e';
      LogHelper.error('从URL加载书籍信息失败', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _checkIsInBookshelf({
    bool preferStoredChapterTotal = false,
  }) async {
    if (_book == null) return;

    try {
      final existing = await _bookDao.getBookByUrl(_book!.bookUrl);
      _isInBookshelf = existing != null;
      if ((preferStoredChapterTotal || _book!.totalChapterNum <= 0) &&
          existing != null &&
          existing.totalChapterNum > 0) {
        _book = _book!.copyWith(totalChapterNum: existing.totalChapterNum);
      }
    } catch (e) {
      _isInBookshelf = false;
    }
  }

  Future<void> _persistSourceVariables(Map<String, String> variables) async {
    if (variables.isEmpty) return;
    final source = _source;
    if (source == null) return;
    try {
      final latest = await _bookSourceDao.getBookSourceByUrl(
        source.bookSourceUrl,
      );
      final merged = SourceVariableUtils.merge(
        latest?.variable ?? source.variable,
        variables,
      );
      await _bookSourceDao.updateBookSourceVariable(
        source.bookSourceUrl,
        merged,
      );
      _source = source.copyWith(variable: merged);
      LogHelper.debug(
        '[BookInfo] 已持久化书源变量: ${source.bookSourceName}, keys=${variables.keys.toList()}',
      );
    } catch (e) {
      LogHelper.warning(
        '[BookInfo] 持久化书源变量失败: ${source.bookSourceUrl}',
        error: e,
      );
    }
  }

  Future<bool> addToBookshelf() async {
    if (_book == null) return false;
    if (SourceTypeUtils.isWebFileBook(_book!)) return false;

    try {
      // 使用 insertOnConflictUpdate 处理重复的 bookUrl
      // 如果 bookUrl 已存在，则更新书籍信息
      final now = DateTime.now().millisecondsSinceEpoch;
      final existingBooks = await _bookDao.getAllBooks();
      final firstOrder = existingBooks.isEmpty
          ? 0
          : existingBooks
                    .map((book) => book.order)
                    .reduce((a, b) => a < b ? a : b) -
                1;
      _book = _book!.copyWith(
        lastCheckTime: now,
        durChapterTime: now,
        order: firstOrder,
      );
      await _bookDao.insertOrUpdateBook(_bookToCompanion(_book!));
      _isInBookshelf = true;
      notifyListeners();
      return true;
    } catch (e) {
      LogHelper.error('加入书架失败', error: e);
      return false;
    }
  }

  Future<bool> removeFromBookshelf() async {
    if (_book == null) return false;

    try {
      await _bookDao.deleteBook(_book!.bookUrl);
      _isInBookshelf = false;
      notifyListeners();
      return true;
    } catch (e) {
      LogHelper.error('移出书架失败', error: e);
      return false;
    }
  }

  /// 刷新书籍信息（从源重新获取，保留阅读进度，更新 DB）
  Future<Map<String, String>> refreshBookInfo() async {
    final changes = <String, String>{};
    if (_book == null || _source == null) return changes;

    final oldBook = _book!;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      LogHelper.info(
        '[BookInfo] forceRefresh=true, 从网络重新获取: ${oldBook.bookUrl}',
      );
      final newBook = await BookInfoService.getBookInfo(
        source: _source!,
        bookUrl: oldBook.bookUrl,
        seedBook: _toSearchBook(oldBook),
        onSourceVariablesStored: _persistSourceVariables,
      );

      if (newBook != null) {
        _book = _preserveLocalState(newBook);
        await _checkIsInBookshelf(
          preferStoredChapterTotal: newBook.totalChapterNum <= 0,
        );

        // 记录变更
        if (oldBook.wordCount != _book!.wordCount) {
          changes['字数'] =
              '${oldBook.wordCount ?? "无"} → ${_book!.wordCount ?? "无"}';
        }
        if (oldBook.latestChapterTitle != _book!.latestChapterTitle) {
          changes['最新章节'] =
              '${oldBook.latestChapterTitle ?? "无"} → ${_book!.latestChapterTitle ?? "无"}';
        }
        if (oldBook.intro != _book!.intro) {
          changes['简介'] = '已更新';
        }
        if (oldBook.coverUrl != _book!.coverUrl) {
          changes['封面'] = '已更新';
        }

        // 更新数据库（如果已在书架）
        if (_isInBookshelf) {
          await _bookDao.insertOrUpdateBook(
            _bookToCompanion(
              _book!,
              includeChapterTotal: newBook.totalChapterNum > 0,
            ),
          );
          LogHelper.info('[BookInfo] 数据库已更新');
        }

        LogHelper.info(
          '[BookInfo] 刷新完成, 变更: ${changes.isEmpty ? "无" : changes.entries.map((e) => "${e.key}: ${e.value}").join(", ")}',
        );
      }
    } catch (e) {
      _errorMessage = '刷新书籍信息失败: $e';
      LogHelper.error('[BookInfo] 刷新失败', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }

    return changes;
  }

  Future<List<BookSource>> findAlternativeSources() async {
    if (_book == null) return [];

    try {
      final allSources = await _bookSourceDao.getAllBookSources();
      final sources = allSources
          .map(
            (db) => BookSource(
              bookSourceUrl: db.bookSourceUrl,
              bookSourceName: db.bookSourceName,
              enabled: db.enabled,
              searchUrl: db.searchUrl,
              header: db.header,
            ),
          )
          .toList();

      return await BookInfoService.findAlternativeSources(
        bookName: _book!.name,
        author: _book!.author,
        allSources: sources,
      );
    } catch (e) {
      LogHelper.error('查找替代源失败', error: e);
      return [];
    }
  }

  BooksCompanion _bookToCompanion(
    Book book, {
    bool includeChapterTotal = true,
  }) {
    return BooksCompanion.insert(
      bookUrl: Value(book.bookUrl),
      tocUrl: Value(book.tocUrl),
      origin: Value(book.origin),
      originName: Value(book.originName),
      name: Value(book.name),
      author: Value(book.author),
      kind: Value(book.kind),
      customTag: Value(book.customTag),
      coverUrl: Value(book.coverUrl),
      customCoverUrl: Value(book.customCoverUrl),
      intro: Value(book.intro),
      customIntro: Value(book.customIntro),
      charset: Value(book.charset),
      type: Value(book.type),
      group: Value(book.group),
      latestChapterTitle: Value(book.latestChapterTitle),
      latestChapterTime: Value(book.latestChapterTime),
      lastCheckTime: Value(book.lastCheckTime),
      lastCheckCount: Value(book.lastCheckCount),
      // Detail rules often omit TOC size. Absence preserves a reliable total
      // already written by the directory pipeline during an upsert.
      totalChapterNum: includeChapterTotal && book.totalChapterNum > 0
          ? Value(book.totalChapterNum)
          : const Value.absent(),
      durChapterTitle: Value(book.durChapterTitle),
      durChapterIndex: Value(book.durChapterIndex),
      durChapterPos: Value(book.durChapterPos),
      durChapterTime: Value(book.durChapterTime),
      wordCount: Value(book.wordCount),
      canUpdate: Value(book.canUpdate),
      order: Value(book.order),
      originOrder: Value(book.originOrder),
      variable: Value(book.variable),
      readConfig: Value(book.readConfig),
      syncTime: Value(book.syncTime),
    );
  }

  SearchBook _toSearchBook(Book book) {
    return SearchBook(
      bookUrl: book.bookUrl,
      origin: book.origin,
      originName: book.originName,
      name: book.name,
      author: book.author,
      kind: book.kind,
      coverUrl: book.coverUrl,
      intro: book.intro,
      type: book.type,
      latestChapterTitle: book.latestChapterTitle,
      wordCount: book.wordCount,
      originOrder: book.originOrder,
      variable: book.variable,
    );
  }
}
