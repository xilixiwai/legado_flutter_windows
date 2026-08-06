import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppDatabase database;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() => database.close());

  BooksCompanion createBook({
    required String url,
    required String name,
    required int addedAt,
    int readAt = 0,
  }) {
    return BooksCompanion.insert(
      bookUrl: Value(url),
      name: Value(name),
      lastCheckTime: Value(addedAt),
      syncTime: Value(addedAt),
      durChapterTime: Value(readAt),
    );
  }

  test('默认最近活跃排序同时保证新书和最近阅读书籍置顶', () async {
    final dao = BookDao(database);
    await dao.insertBook(
      createBook(url: 'local://old', name: '旧书', addedAt: 100, readAt: 300),
    );
    await dao.insertBook(
      createBook(url: 'local://new', name: '新书', addedAt: 500),
    );
    await dao.insertBook(
      createBook(
        url: 'local://recent',
        name: '最近阅读',
        addedAt: 200,
        readAt: 600,
      ),
    );

    final provider = BookshelfProvider(database);
    await provider.loadBooks();
    expect(provider.sortBy, BookshelfSort.lastRead);
    expect(provider.books.map((book) => book.name), ['最近阅读', '新书', '旧书']);

    provider.updateBookProgress('local://old', 1, 1, '第二章');
    expect(provider.books.first.name, '旧书');
  });

  test('排序方式会持久化，重新创建 Provider 后不丢失', () async {
    final provider = BookshelfProvider(database);
    await provider.loadBooks();
    await provider.setSortBy(BookshelfSort.name);

    final recreated = BookshelfProvider(database);
    await recreated.loadBooks();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(recreated.sortBy, BookshelfSort.name);
  });
}
