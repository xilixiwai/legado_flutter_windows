import '../../utils/close_diagnostics.dart';
import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/bookmarks_table.dart';

part 'bookmark_dao.g.dart';

@DriftAccessor(tables: [Bookmarks])
class BookmarkDao extends DatabaseAccessor<AppDatabase>
    with _$BookmarkDaoMixin {
  BookmarkDao(super.db);

  Future<List<Bookmark>> getAllBookmarks() =>
      (select(bookmarks)..orderBy([(t) => OrderingTerm.desc(t.time)])).get();

  Stream<List<Bookmark>> watchAllBookmarks() =>
      (select(bookmarks)..orderBy([(t) => OrderingTerm.desc(t.time)])).watch();

  Future<Bookmark?> getBookmarkById(int id) =>
      (select(bookmarks)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<int> insertBookmark(BookmarksCompanion bookmark) =>
      CloseDiagnostics.observe(
        'bookmark_insert',
        into(bookmarks).insert(bookmark),
      );

  Future<bool> updateBookmark(BookmarksCompanion bookmark) =>
      CloseDiagnostics.observe(
        'bookmark_update',
        update(bookmarks).replace(bookmark),
      );

  Future<int> deleteBookmark(int id) => CloseDiagnostics.observe(
    'bookmark_delete',
    (delete(bookmarks)..where((t) => t.id.equals(id))).go(),
  );

  Future<List<Bookmark>> getBookmarksByBookUrl(String bookUrl) =>
      (select(bookmarks)
            ..where((t) => t.bookUrl.equals(bookUrl))
            ..orderBy([(t) => OrderingTerm.desc(t.time)]))
          .get();

  Stream<List<Bookmark>> watchBookmarksByBookUrl(String bookUrl) =>
      (select(bookmarks)
            ..where((t) => t.bookUrl.equals(bookUrl))
            ..orderBy([(t) => OrderingTerm.desc(t.time)]))
          .watch();

  Future<int> getBookmarksCount() async {
    final count = bookmarks.id.count();
    final query = selectOnly(bookmarks)..addColumns([count]);
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<int> getBookmarksCountByBookUrl(String bookUrl) async {
    final count = bookmarks.id.count();
    final query = selectOnly(bookmarks)
      ..addColumns([count])
      ..where(bookmarks.bookUrl.equals(bookUrl));
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<void> deleteBookmarksByBookUrl(String bookUrl) =>
      (delete(bookmarks)..where((t) => t.bookUrl.equals(bookUrl))).go();

  Future<void> deleteAllBookmarks() => delete(bookmarks).go();

  Future<List<Bookmark>> searchBookmarks(String keyword) =>
      (select(bookmarks)..where(
            (t) =>
                t.bookName.like('%$keyword%') |
                t.chapterName.like('%$keyword%') |
                t.content.like('%$keyword%'),
          ))
          .get();
}
