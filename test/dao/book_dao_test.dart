@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/book_dao.dart';

void main() {
  late AppDatabase db;
  late BookDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = BookDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  BooksCompanion createBook({
    String url = 'https://source.com/book1',
    String name = '测试书籍',
    String author = '测试作者',
    int group = 0,
  }) {
    return BooksCompanion.insert(
      bookUrl: Value(url),
      name: Value(name),
      author: Value(author),
      group: Value(group),
    );
  }

  group('BookDao', () {
    test('insertBook and getBookByUrl', () async {
      final book = createBook();
      await dao.insertBook(book);

      final result = await dao.getBookByUrl('https://source.com/book1');
      expect(result, isNotNull);
      expect(result!.name, '测试书籍');
      expect(result.author, '测试作者');
    });

    test('getAllBooks returns all inserted books', () async {
      await dao.insertBook(createBook(url: 'https://a.com/1', name: '书籍A', author: '作者A'));
      await dao.insertBook(createBook(url: 'https://a.com/2', name: '书籍B', author: '作者B'));
      await dao.insertBook(createBook(url: 'https://a.com/3', name: '书籍C', author: '作者C'));

      final books = await dao.getAllBooks();
      expect(books.length, 3);
    });

    test('deleteBook removes book by url', () async {
      await dao.insertBook(createBook(url: 'https://a.com/1', name: '书籍1', author: '作者1'));
      await dao.insertBook(createBook(url: 'https://a.com/2', name: '书籍2', author: '作者2'));

      await dao.deleteBook('https://a.com/1');

      final remaining = await dao.getAllBooks();
      expect(remaining.length, 1);
      expect(remaining.first.bookUrl, 'https://a.com/2');
    });

    test('updateBook modifies existing book', () async {
      await dao.insertBook(createBook(name: '原始名称'));

      await dao.updateBook(BooksCompanion.insert(
        bookUrl: const Value('https://source.com/book1'),
        name: const Value('更新后名称'),
        author: const Value('测试作者'),
      ));

      final result = await dao.getBookByUrl('https://source.com/book1');
      expect(result!.name, '更新后名称');
    });

    test('getBooksByGroup returns books in specific group', () async {
      await dao.insertBook(createBook(url: 'https://a.com/1', name: '书籍1', author: '作者1', group: 1));
      await dao.insertBook(createBook(url: 'https://a.com/2', name: '书籍2', author: '作者2', group: 2));
      await dao.insertBook(createBook(url: 'https://a.com/3', name: '书籍3', author: '作者3', group: 1));

      final group1Books = await dao.getBooksByGroup(1);
      expect(group1Books.length, 2);

      final group2Books = await dao.getBooksByGroup(2);
      expect(group2Books.length, 1);
    });

    test('getBooksCount returns correct count', () async {
      expect(await dao.getBooksCount(), 0);

      await dao.insertBook(createBook(url: 'https://a.com/1', name: '书籍1', author: '作者1'));
      expect(await dao.getBooksCount(), 1);

      await dao.insertBook(createBook(url: 'https://a.com/2', name: '书籍2', author: '作者2'));
      expect(await dao.getBooksCount(), 2);
    });

    test('getBooksCountByGroup returns correct count for group', () async {
      await dao.insertBook(createBook(url: 'https://a.com/1', name: '书籍1', author: '作者1', group: 1));
      await dao.insertBook(createBook(url: 'https://a.com/2', name: '书籍2', author: '作者2', group: 2));
      await dao.insertBook(createBook(url: 'https://a.com/3', name: '书籍3', author: '作者3', group: 1));

      expect(await dao.getBooksCountByGroup(1), 2);
      expect(await dao.getBooksCountByGroup(2), 1);
      expect(await dao.getBooksCountByGroup(3), 0);
    });

    test('updateBookGroup changes book group', () async {
      await dao.insertBook(createBook(group: 0));

      await dao.updateBookGroup('https://source.com/book1', 5);

      final result = await dao.getBookByUrl('https://source.com/book1');
      expect(result!.group, 5);
    });

    test('updateBookProgress updates reading progress', () async {
      await dao.insertBook(createBook());

      await dao.updateBookProgress('https://source.com/book1', 10, 500, '第十章');

      final result = await dao.getBookByUrl('https://source.com/book1');
      expect(result!.durChapterIndex, 10);
      expect(result.durChapterPos, 500);
      expect(result.durChapterTitle, '第十章');
      expect(result.durChapterTime, greaterThan(0));
    });

    test('updateBookCheck updates check info', () async {
      await dao.insertBook(createBook());

      final now = DateTime.now().millisecondsSinceEpoch;
      await dao.updateBookCheck('https://source.com/book1', now, 5, '最新章节');

      final result = await dao.getBookByUrl('https://source.com/book1');
      expect(result!.lastCheckTime, now);
      expect(result.lastCheckCount, 5);
      expect(result.latestChapterTitle, '最新章节');
    });

    test('searchBooks finds by name or author', () async {
      await dao.insertBook(createBook(url: 'https://a.com/1', name: '斗破苍穹', author: '天蚕土豆'));
      await dao.insertBook(createBook(url: 'https://a.com/2', name: '武动乾坤', author: '天蚕土豆'));
      await dao.insertBook(createBook(url: 'https://a.com/3', name: '完美世界', author: '辰东'));

      final byName = await dao.searchBooks('斗破');
      expect(byName.length, 1);
      expect(byName.first.name, '斗破苍穹');

      final byAuthor = await dao.searchBooks('天蚕土豆');
      expect(byAuthor.length, 2);

      final noResult = await dao.searchBooks('不存在');
      expect(noResult.isEmpty, true);
    });

    test('clearAllBooks removes all books', () async {
      await dao.insertBook(createBook(url: 'https://a.com/1', name: '书籍1', author: '作者1'));
      await dao.insertBook(createBook(url: 'https://a.com/2', name: '书籍2', author: '作者2'));

      await dao.clearAllBooks();

      expect(await dao.getBooksCount(), 0);
    });

    test('getBooksByOrigin returns books from specific origin', () async {
      await dao.insertBook(createBook(url: 'https://a.com/1'));
      await dao.insertBook(BooksCompanion.insert(
        bookUrl: const Value('https://b.com/1'),
        origin: const Value('other_source'),
      ));

      final defaultOrigin = await dao.getBooksByOrigin('loc_book');
      expect(defaultOrigin.length, 1);

      final otherOrigin = await dao.getBooksByOrigin('other_source');
      expect(otherOrigin.length, 1);
    });
  });
}
