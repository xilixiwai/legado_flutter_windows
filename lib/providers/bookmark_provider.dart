import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import '../data/database/app_database.dart' hide Bookmark;
import '../data/dao/bookmark_dao.dart';
import '../data/entities/bookmark.dart';
import '../utils/logger.dart';

class BookmarkProvider extends ChangeNotifier {
  final AppDatabase _database;
  late final BookmarkDao _dao;

  List<Bookmark> _bookmarks = [];
  String? _currentBookUrl;
  bool _isLoading = false;

  BookmarkProvider(this._database) {
    _dao = BookmarkDao(_database);
  }

  List<Bookmark> get bookmarks => _bookmarks;
  bool get isLoading => _isLoading;
  String? get currentBookUrl => _currentBookUrl;

  Future<void> loadBookmarks() async {
    _isLoading = true;
    _currentBookUrl = null;
    notifyListeners();

    try {
      final dbBookmarks = await _dao.getAllBookmarks();
      _bookmarks = dbBookmarks.map((db) => _fromDbModel(db)).toList();
      LogHelper.info('加载全部书签: ${_bookmarks.length} 个');
    } catch (e) {
      LogHelper.error('加载书签失败', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadBookmarksByBookUrl(String bookUrl) async {
    _isLoading = true;
    _currentBookUrl = bookUrl;
    notifyListeners();

    try {
      final dbBookmarks = await _dao.getBookmarksByBookUrl(bookUrl);
      _bookmarks = dbBookmarks.map((db) => _fromDbModel(db)).toList();
      LogHelper.info('加载书籍书签: ${_bookmarks.length} 个, bookUrl=$bookUrl');
    } catch (e) {
      LogHelper.error('加载书签失败', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Bookmark _fromDbModel(dynamic dbBookmark) {
    return Bookmark(
      id: dbBookmark.id ?? 0,
      bookUrl: dbBookmark.bookUrl ?? '',
      bookName: dbBookmark.bookName ?? '',
      chapterUrl: dbBookmark.chapterUrl ?? '',
      chapterName: dbBookmark.chapterName ?? '',
      bookAuthor: dbBookmark.bookAuthor ?? '',
      pageIndex: dbBookmark.pageIndex ?? 0,
      pagePos: dbBookmark.pagePos,
      content: dbBookmark.content,
      time: dbBookmark.time ?? 0,
      variable: dbBookmark.variable,
    );
  }

  Future<void> addBookmark(Bookmark bookmark) async {
    try {
      final bookmarkWithTime = bookmark.time == 0
          ? bookmark.copyWith(time: DateTime.now().millisecondsSinceEpoch)
          : bookmark;

      await _dao.insertBookmark(_toCompanion(bookmarkWithTime));

      if (_currentBookUrl == null || _currentBookUrl == bookmark.bookUrl) {
        await _reloadCurrentView();
      }

      LogHelper.info('添加书签: ${bookmark.chapterName}');
    } catch (e) {
      LogHelper.error('添加书签失败', error: e);
      rethrow;
    }
  }

  Future<void> deleteBookmark(int id) async {
    try {
      await _dao.deleteBookmark(id);
      await _reloadCurrentView();
      LogHelper.info('删除书签: $id');
    } catch (e) {
      LogHelper.error('删除书签失败', error: e);
      rethrow;
    }
  }

  Future<void> deleteBookmarksByBookUrl(String bookUrl) async {
    try {
      await _dao.deleteBookmarksByBookUrl(bookUrl);
      await _reloadCurrentView();
      LogHelper.info('删除书籍全部书签: bookUrl=$bookUrl');
    } catch (e) {
      LogHelper.error('删除书签失败', error: e);
      rethrow;
    }
  }

  Future<void> _reloadCurrentView() async {
    if (_currentBookUrl != null) {
      await loadBookmarksByBookUrl(_currentBookUrl!);
    } else {
      await loadBookmarks();
    }
  }

  Future<bool> isBookmarked({
    required String bookUrl,
    required String chapterUrl,
    required int pageIndex,
  }) async {
    if (_currentBookUrl == bookUrl) {
      return _bookmarks.any((b) =>
          b.chapterUrl == chapterUrl && b.pageIndex == pageIndex);
    }

    try {
      final dbBookmarks = await _dao.getBookmarksByBookUrl(bookUrl);
      return dbBookmarks.any((b) =>
          b.chapterUrl == chapterUrl && b.pageIndex == pageIndex);
    } catch (e) {
      LogHelper.error('检查书签失败', error: e);
      return false;
    }
  }

  BookmarksCompanion _toCompanion(Bookmark bookmark) {
    return BookmarksCompanion(
      bookUrl: Value(bookmark.bookUrl),
      bookName: Value(bookmark.bookName),
      chapterUrl: Value(bookmark.chapterUrl),
      chapterName: Value(bookmark.chapterName),
      bookAuthor: Value(bookmark.bookAuthor),
      pageIndex: Value(bookmark.pageIndex),
      pagePos: Value(bookmark.pagePos),
      content: Value(bookmark.content),
      time: Value(bookmark.time),
      variable: Value(bookmark.variable),
    );
  }
}
