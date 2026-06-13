import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/search_books_table.dart';

part 'search_book_dao.g.dart';

@DriftAccessor(tables: [SearchBooks])
class SearchBookDao extends DatabaseAccessor<AppDatabase> with _$SearchBookDaoMixin {
  SearchBookDao(AppDatabase db) : super(db);

  Future<List<SearchBookData>> getAllSearchBooks() => select(searchBooks).get();

  Stream<List<SearchBookData>> watchAllSearchBooks() => select(searchBooks).watch();

  Future<SearchBookData?> getSearchBookByUrl(String bookUrl, String origin) =>
      (select(searchBooks)..where((t) => t.bookUrl.equals(bookUrl) & t.origin.equals(origin)))
          .getSingleOrNull();

  Future<int> insertSearchBook(SearchBooksCompanion searchBook) => into(searchBooks).insert(searchBook);

  Future<bool> updateSearchBook(SearchBooksCompanion searchBook) => update(searchBooks).replace(searchBook);

  Future<int> deleteSearchBook(String bookUrl, String origin) =>
      (delete(searchBooks)..where((t) => t.bookUrl.equals(bookUrl) & t.origin.equals(origin))).go();

  Future<List<SearchBookData>> getSearchBooksByOrigin(String origin) =>
      (select(searchBooks)..where((t) => t.origin.equals(origin))).get();

  Future<int> getSearchBooksCount() async {
    final count = searchBooks.bookUrl.count();
    final query = selectOnly(searchBooks)..addColumns([count]);
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<void> importSearchBooks(List<SearchBooksCompanion> searchBooksList) async {
    await batch((batch) {
      batch.insertAll(searchBooks, searchBooksList, mode: InsertMode.insertOrReplace);
    });
  }

  Future<void> deleteAllSearchBooks() => delete(searchBooks).go();

  Future<void> deleteSearchBooksByOrigin(String origin) =>
      (delete(searchBooks)..where((t) => t.origin.equals(origin))).go();
}
