import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/progress_write_queue.dart';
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
    addTearDown(provider.dispose);
    await provider.loadBooks();
    expect(provider.sortBy, BookshelfSort.lastRead);
    expect(provider.books.map((book) => book.name), ['最近阅读', '新书', '旧书']);

    provider.updateBookProgress('local://old', 1, 1, '第二章');
    expect(provider.books.first.name, '旧书');
  });

  test('排序方式会持久化，重新创建 Provider 后不丢失', () async {
    final provider = BookshelfProvider(database);
    addTearDown(provider.dispose);
    await provider.loadBooks();
    await provider.setSortBy(BookshelfSort.name);

    final recreated = BookshelfProvider(database);
    addTearDown(recreated.dispose);
    await recreated.loadBooks();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(recreated.sortBy, BookshelfSort.name);
  });

  test('连续快速更新进度：flush 后数据库落在最后一次有效位置', () async {
    final dao = BookDao(database);
    await dao.insertBook(
      createBook(url: 'local://fast', name: '快速翻页', addedAt: 100),
    );

    final provider = BookshelfProvider(database);
    addTearDown(() async {
      try {
        await ProgressWriteQueue.flush().timeout(const Duration(seconds: 5));
      } finally {
        // SQL can finish in microtasks before the deferred progress notification.
        await Future<void>.delayed(Duration.zero);
        provider.dispose();
      }
    });
    await provider.loadBooks();

    // 模拟连续快速翻页：10 次不等待的进度更新
    for (var i = 1; i <= 10; i++) {
      provider.updateBookProgressSync('local://fast', i, i * 10, '第$i章');
    }

    // 模拟窗口关闭前的持久化等待
    await ProgressWriteQueue.flush();

    final book = await dao.getBookByUrl('local://fast');
    expect(book, isNotNull);
    expect(book!.durChapterIndex, 10);
    expect(book.durChapterPos, 100);
    expect(book.durChapterTitle, '第10章');
  });

  test('两本书交替更新：各自进度不串写', () async {
    final dao = BookDao(database);
    await dao.insertBook(
      createBook(url: 'local://a', name: '书A', addedAt: 100),
    );
    await dao.insertBook(
      createBook(url: 'local://b', name: '书B', addedAt: 200),
    );

    final provider = BookshelfProvider(database);
    addTearDown(() async {
      try {
        await ProgressWriteQueue.flush().timeout(const Duration(seconds: 5));
      } finally {
        // Keep the provider alive until its queued zero-delay notifications run.
        await Future<void>.delayed(Duration.zero);
        provider.dispose();
      }
    });
    await provider.loadBooks();

    for (var i = 1; i <= 5; i++) {
      provider.updateBookProgressSync('local://a', i, i, 'A第$i章');
      provider.updateBookProgressSync('local://b', 100 - i, i, 'B第$i章');
    }

    await ProgressWriteQueue.flush();

    final a = await dao.getBookByUrl('local://a');
    final b = await dao.getBookByUrl('local://b');
    expect(a!.durChapterIndex, 5);
    expect(a.durChapterTitle, 'A第5章');
    expect(b!.durChapterIndex, 95);
    expect(b.durChapterTitle, 'B第5章');
  });
}
