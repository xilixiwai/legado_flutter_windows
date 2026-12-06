import 'dart:async';

import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/books_table.dart';
import '../entities/book.dart' as entity;
import '../../utils/close_diagnostics.dart';

part 'book_dao.g.dart';

@DriftAccessor(tables: [Books])
class BookDao extends DatabaseAccessor<AppDatabase> with _$BookDaoMixin {
  BookDao(super.db);

  // A catalog can move volume headings while keeping the same readable total.
  // This scoped invalidation carries no metadata; consumers re-read this DB.
  static final _catalogChanges = Expando<StreamController<String>>();

  Stream<String> watchCatalogChanges() =>
      (_catalogChanges[attachedDatabase] ??=
              StreamController<String>.broadcast())
          .stream;

  Future<List<Book>> getAllBooks() => select(books).get();

  Stream<List<Book>> watchAllBooks() => select(books).watch();

  Future<Book?> getBookByUrl(String bookUrl) => (select(
    books,
  )..where((t) => t.bookUrl.equals(bookUrl))).getSingleOrNull();

  Future<entity.Book?> getBookEntityByUrl(String bookUrl) async {
    final book = await getBookByUrl(bookUrl);
    return book == null ? null : _fromDbModel(book);
  }

  /// Only the catalog total changes; a stale Book must not replace reading progress.
  Future<void> updateTotalChapterNum(
    String bookUrl,
    int totalChapterNum,
  ) async {
    if (totalChapterNum <= 0) return;
    await (update(books)..where(
          (t) =>
              t.bookUrl.equals(bookUrl) &
              t.totalChapterNum.equals(totalChapterNum).not(),
        ))
        .write(BooksCompanion(totalChapterNum: Value(totalChapterNum)));
    _catalogChanges[attachedDatabase]?.add(bookUrl);
  }

  Stream<List<({String bookUrl, int totalChapterNum})>> watchChapterTotals() {
    final query = selectOnly(books)
      ..addColumns([books.bookUrl, books.totalChapterNum]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          (
            bookUrl: row.read(books.bookUrl)!,
            totalChapterNum: row.read(books.totalChapterNum)!,
          ),
      ],
    );
  }

  Future<int> insertBook(BooksCompanion book) => into(books).insert(book);

  /// 插入或更新书籍（根据 bookUrl 判断）
  /// 如果 bookUrl 已存在，则更新书籍信息
  /// 如果 bookUrl 不存在，则插入新记录
  Future<void> insertOrUpdateBook(BooksCompanion book) async {
    await into(books).insertOnConflictUpdate(book);
  }

  Future<void> insertOrUpdateEntity(entity.Book book) =>
      insertOrUpdateBook(_toCompanion(book));

  /// Batch upsert books to avoid one database round-trip per item during imports.
  Future<void> insertOrUpdateEntities(Iterable<entity.Book> entities) async {
    final companions = entities.map(_toCompanion).toList();
    if (companions.isEmpty) return;
    await batch((batch) {
      batch.insertAll(books, companions, mode: InsertMode.insertOrReplace);
    });
  }

  Future<List<entity.Book>> getAllBookEntities() async =>
      (await getAllBooks()).map(_fromDbModel).toList();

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
    await (update(books)..where((t) => t.bookUrl.equals(bookUrl))).write(
      BooksCompanion(group: Value(groupId)),
    );
  }

  Future<void> updateBookProgress(
    String bookUrl,
    int chapterIndex,
    int chapterPos,
    String? chapterTitle,
  ) async {
    await CloseDiagnostics.observe(
      'progress_sql',
      (update(books)..where((t) => t.bookUrl.equals(bookUrl))).write(
        BooksCompanion(
          durChapterIndex: Value(chapterIndex),
          durChapterPos: Value(chapterPos),
          durChapterTitle: Value(chapterTitle),
          durChapterTime: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      ),
    );
  }

  Future<void> updateBookCheck(
    String bookUrl,
    int lastCheckTime,
    int lastCheckCount,
    String? latestChapterTitle,
  ) async {
    await (update(books)..where((t) => t.bookUrl.equals(bookUrl))).write(
      BooksCompanion(
        lastCheckTime: Value(lastCheckTime),
        lastCheckCount: Value(lastCheckCount),
        latestChapterTitle: Value(latestChapterTitle),
        latestChapterTime: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> updateBookCharset(String bookUrl, String? charset) async {
    await (update(books)..where((t) => t.bookUrl.equals(bookUrl))).write(
      BooksCompanion(charset: Value(charset)),
    );
  }

  Future<List<Book>> searchBooks(String keyword) =>
      (select(books)..where(
            (t) => t.name.like('%$keyword%') | t.author.like('%$keyword%'),
          ))
          .get();

  Future<void> clearAllBooks() => delete(books).go();

  /// 根据 URL 列表批量获取书籍
  Future<List<Book>> getBooksByUrls(List<String> bookUrls) async {
    if (bookUrls.isEmpty) return [];
    return (select(books)..where((t) => t.bookUrl.isIn(bookUrls))).get();
  }

  entity.Book _fromDbModel(Book book) => entity.Book(
    bookUrl: book.bookUrl,
    tocUrl: book.tocUrl,
    origin: book.origin,
    originName: book.originName,
    name: book.name,
    author: book.author,
    kind: book.kind,
    customTag: book.customTag,
    coverUrl: book.coverUrl,
    customCoverUrl: book.customCoverUrl,
    intro: book.intro,
    customIntro: book.customIntro,
    charset: book.charset,
    type: book.type,
    group: book.group,
    latestChapterTitle: book.latestChapterTitle,
    latestChapterTime: book.latestChapterTime,
    lastCheckTime: book.lastCheckTime,
    lastCheckCount: book.lastCheckCount,
    totalChapterNum: book.totalChapterNum,
    durChapterTitle: book.durChapterTitle,
    durChapterIndex: book.durChapterIndex,
    durChapterPos: book.durChapterPos,
    durChapterTime: book.durChapterTime,
    wordCount: book.wordCount,
    canUpdate: book.canUpdate,
    order: book.order,
    originOrder: book.originOrder,
    variable: book.variable,
    readConfig: book.readConfig,
    syncTime: book.syncTime,
  );

  BooksCompanion _toCompanion(entity.Book book) => BooksCompanion.insert(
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
    totalChapterNum: Value(book.totalChapterNum),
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
