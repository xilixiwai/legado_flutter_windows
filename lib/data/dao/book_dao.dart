import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/books_table.dart';

part 'book_dao.g.dart';

@DriftAccessor(tables: [Books])
class BookDao extends DatabaseAccessor<AppDatabase> with _$BookDaoMixin {
  BookDao(AppDatabase db) : super(db);

  Future<List<Book>> getAllBooks() => select(books).get();

  Stream<List<Book>> watchAllBooks() => select(books).watch();

  Future<Book?> getBookByUrl(String bookUrl) =>
      (select(books)..where((t) => t.bookUrl.equals(bookUrl))).getSingleOrNull();

  Future<int> insertBook(BooksCompanion book) => into(books).insert(book);

  /// 插入或更新书籍（根据 bookUrl 判断）
  /// 如果 bookUrl 已存在，则更新书籍信息
  /// 如果 bookUrl 不存在，则插入新记录
  Future<void> insertOrUpdateBook(BooksCompanion book) async {
    await into(books).insertOnConflictUpdate(book);
  }

  Future<bool> updateBook(BooksCompanion book) => update(books).replace(book);

  Future<int> deleteBook(String bookUrl) =>
      (delete(books)..where((t) => t.bookUrl.equals(bookUrl))).go();

  Future<List<Book>> getBooksByGroup(int groupId) =>
      (select(books)..where((t) => t.group.equals(groupId))).get();

  Stream<List<Book>> watchBooksByGroup(int groupId) =>
      (select(books)..where((t) => t.group.equals(groupId))).watch();

  Future<List<Book>> getBooksByOrigin(String origin) =>
      (select(books)..where((t) => t.origin.equals(origin))).get();

  Future<int> getBooksCount() async {
    final count = books.bookUrl.count();
    final query = selectOnly(books)..addColumns([count]);
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<int> getBooksCountByGroup(int groupId) async {
    final count = books.bookUrl.count();
    final query = selectOnly(books)
      ..addColumns([count])
      ..where(books.group.equals(groupId));
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<void> updateBookGroup(String bookUrl, int groupId) async {
    await (update(books)..where((t) => t.bookUrl.equals(bookUrl)))
        .write(BooksCompanion(group: Value(groupId)));
  }

  Future<void> updateBookProgress(String bookUrl, int chapterIndex, int chapterPos, String? chapterTitle) async {
    await (update(books)..where((t) => t.bookUrl.equals(bookUrl)))
        .write(BooksCompanion(
      durChapterIndex: Value(chapterIndex),
      durChapterPos: Value(chapterPos),
      durChapterTitle: Value(chapterTitle),
      durChapterTime: Value(DateTime.now().millisecondsSinceEpoch),
    ));
  }

  Future<void> updateBookCheck(String bookUrl, int lastCheckTime, int lastCheckCount, String? latestChapterTitle) async {
    await (update(books)..where((t) => t.bookUrl.equals(bookUrl)))
        .write(BooksCompanion(
      lastCheckTime: Value(lastCheckTime),
      lastCheckCount: Value(lastCheckCount),
      latestChapterTitle: Value(latestChapterTitle),
      latestChapterTime: Value(DateTime.now().millisecondsSinceEpoch),
    ));
  }

  Future<void> updateBookCharset(String bookUrl, String? charset) async {
    await (update(books)..where((t) => t.bookUrl.equals(bookUrl)))
        .write(BooksCompanion(charset: Value(charset)));
  }

  Future<List<Book>> searchBooks(String keyword) =>
      (select(books)..where((t) => t.name.like('%$keyword%') | t.author.like('%$keyword%'))).get();

  Future<void> clearAllBooks() => delete(books).go();

  /// 根据 URL 列表批量获取书籍
  Future<List<Book>> getBooksByUrls(List<String> bookUrls) async {
    if (bookUrls.isEmpty) return [];
    return (select(books)..where((t) => t.bookUrl.isIn(bookUrls))).get();
  }
}