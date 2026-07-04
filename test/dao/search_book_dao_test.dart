@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/search_book_dao.dart';

void main() {
  late AppDatabase db;
  late SearchBookDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = SearchBookDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  SearchBooksCompanion createSearchBook({
    String bookUrl = 'https://source.com/book1',
    String origin = 'https://source.com',
    String originName = '测试书源',
    String name = '测试书籍',
    String author = '测试作者',
  }) {
    return SearchBooksCompanion.insert(
      bookUrl: bookUrl,
      origin: origin,
      originName: originName,
      name: Value(name),
      author: Value(author),
    );
  }

  group('SearchBookDao', () {
    test('insertSearchBook and getSearchBookByUrl', () async {
      await dao.insertSearchBook(createSearchBook());

      final result = await dao.getSearchBookByUrl(
        'https://source.com/book1',
        'https://source.com',
      );
      expect(result, isNotNull);
      expect(result!.originName, '测试书源');
    });

    test('getAllSearchBooks returns all search books', () async {
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://a.com/book1',
        origin: 'https://a.com',
      ));
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://b.com/book1',
        origin: 'https://b.com',
      ));

      final books = await dao.getAllSearchBooks();
      expect(books.length, 2);
    });

    test('deleteSearchBook removes specific search book', () async {
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://a.com/book1',
        origin: 'https://a.com',
      ));
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://b.com/book1',
        origin: 'https://b.com',
      ));

      await dao.deleteSearchBook('https://a.com/book1', 'https://a.com');

      final remaining = await dao.getAllSearchBooks();
      expect(remaining.length, 1);
      expect(remaining.first.bookUrl, 'https://b.com/book1');
    });

    test('getSearchBooksByOrigin returns books from specific origin', () async {
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://a.com/book1',
        origin: 'https://a.com',
      ));
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://a.com/book2',
        origin: 'https://a.com',
      ));
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://b.com/book1',
        origin: 'https://b.com',
      ));

      final fromA = await dao.getSearchBooksByOrigin('https://a.com');
      expect(fromA.length, 2);

      final fromB = await dao.getSearchBooksByOrigin('https://b.com');
      expect(fromB.length, 1);
    });

    test('getSearchBooksCount returns correct count', () async {
      expect(await dao.getSearchBooksCount(), 0);

      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://a.com/book1',
        origin: 'https://a.com',
      ));
      expect(await dao.getSearchBooksCount(), 1);

      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://b.com/book1',
        origin: 'https://b.com',
      ));
      expect(await dao.getSearchBooksCount(), 2);
    });

    test('importSearchBooks batch inserts with replace', () async {
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://a.com/book1',
        origin: 'https://a.com',
        name: '原始名称',
      ));

      await dao.importSearchBooks([
        createSearchBook(
          bookUrl: 'https://a.com/book1',
          origin: 'https://a.com',
          name: '替换后名称',
        ),
        createSearchBook(
          bookUrl: 'https://b.com/book1',
          origin: 'https://b.com',
          name: '新增书籍',
        ),
      ]);

      final all = await dao.getAllSearchBooks();
      expect(all.length, 2);

      final a = await dao.getSearchBookByUrl('https://a.com/book1', 'https://a.com');
      expect(a!.name, '替换后名称');
    });

    test('deleteAllSearchBooks removes everything', () async {
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://a.com/book1',
        origin: 'https://a.com',
      ));
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://b.com/book1',
        origin: 'https://b.com',
      ));

      await dao.deleteAllSearchBooks();

      expect(await dao.getSearchBooksCount(), 0);
    });

    test('deleteSearchBooksByOrigin removes books from specific origin', () async {
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://a.com/book1',
        origin: 'https://a.com',
      ));
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://a.com/book2',
        origin: 'https://a.com',
      ));
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://b.com/book1',
        origin: 'https://b.com',
      ));

      await dao.deleteSearchBooksByOrigin('https://a.com');

      final remaining = await dao.getAllSearchBooks();
      expect(remaining.length, 1);
      expect(remaining.first.origin, 'https://b.com');
    });

    test('same bookUrl from different origins are stored separately', () async {
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://a.com/book1',
        origin: 'https://a.com',
        originName: '源A',
      ));
      await dao.insertSearchBook(createSearchBook(
        bookUrl: 'https://a.com/book1',
        origin: 'https://b.com',
        originName: '源B',
      ));

      final fromA = await dao.getSearchBookByUrl('https://a.com/book1', 'https://a.com');
      expect(fromA!.originName, '源A');

      final fromB = await dao.getSearchBookByUrl('https://a.com/book1', 'https://b.com');
      expect(fromB!.originName, '源B');

      expect(await dao.getSearchBooksCount(), 2);
    });
  });
}
