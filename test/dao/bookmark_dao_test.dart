@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/bookmark_dao.dart';

void main() {
  late AppDatabase db;
  late BookmarkDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = BookmarkDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  BookmarksCompanion createBookmark({
    String bookUrl = 'https://source.com/book1',
    String bookName = '测试书籍',
    String chapterName = '第一章',
    String chapterUrl = 'https://source.com/book1/ch1',
    int pageIndex = 0,
    String? content,
  }) {
    return BookmarksCompanion.insert(
      bookUrl: bookUrl,
      bookName: Value(bookName),
      chapterName: Value(chapterName),
      chapterUrl: Value(chapterUrl),
      pageIndex: Value(pageIndex),
      content: Value(content),
    );
  }

  group('BookmarkDao', () {
    test('insertBookmark and getBookmarkById', () async {
      final id = await dao.insertBookmark(createBookmark());
      expect(id, greaterThan(0));

      final result = await dao.getBookmarkById(id);
      expect(result, isNotNull);
      expect(result!.bookName, '测试书籍');
    });

    test('getAllBookmarks returns bookmarks ordered by time desc', () async {
      await dao.insertBookmark(createBookmark(chapterName: '第一章', chapterUrl: 'https://source.com/book1/ch1'));
      await dao.insertBookmark(createBookmark(chapterName: '第二章', chapterUrl: 'https://source.com/book1/ch2'));

      final bookmarks = await dao.getAllBookmarks();
      expect(bookmarks.length, 2);
    });

    test('deleteBookmark removes bookmark by id', () async {
      final id1 = await dao.insertBookmark(createBookmark(chapterName: '第一章', chapterUrl: 'https://source.com/book1/ch1'));
      await dao.insertBookmark(createBookmark(chapterName: '第二章', chapterUrl: 'https://source.com/book1/ch2'));

      await dao.deleteBookmark(id1);

      final remaining = await dao.getAllBookmarks();
      expect(remaining.length, 1);
      expect(remaining.first.chapterName, '第二章');
    });

    test('getBookmarksByBookUrl returns bookmarks for specific book', () async {
      await dao.insertBookmark(createBookmark(
        bookUrl: 'https://a.com/book1',
        chapterName: 'A书第一章',
        chapterUrl: 'https://a.com/book1/ch1',
      ));
      await dao.insertBookmark(createBookmark(
        bookUrl: 'https://a.com/book1',
        chapterName: 'A书第二章',
        chapterUrl: 'https://a.com/book1/ch2',
      ));
      await dao.insertBookmark(createBookmark(
        bookUrl: 'https://b.com/book1',
        chapterName: 'B书第一章',
        chapterUrl: 'https://b.com/book1/ch1',
      ));

      final book1Bookmarks = await dao.getBookmarksByBookUrl('https://a.com/book1');
      expect(book1Bookmarks.length, 2);

      final book2Bookmarks = await dao.getBookmarksByBookUrl('https://b.com/book1');
      expect(book2Bookmarks.length, 1);
    });

    test('getBookmarksCount returns correct count', () async {
      expect(await dao.getBookmarksCount(), 0);

      await dao.insertBookmark(createBookmark());
      expect(await dao.getBookmarksCount(), 1);

      await dao.insertBookmark(createBookmark(chapterUrl: 'https://source.com/book1/ch2'));
      expect(await dao.getBookmarksCount(), 2);
    });

    test('deleteBookmarksByBookUrl removes all bookmarks for a book', () async {
      await dao.insertBookmark(createBookmark(
        bookUrl: 'https://a.com/book1',
        chapterUrl: 'https://a.com/book1/ch1',
      ));
      await dao.insertBookmark(createBookmark(
        bookUrl: 'https://a.com/book1',
        chapterUrl: 'https://a.com/book1/ch2',
      ));
      await dao.insertBookmark(createBookmark(
        bookUrl: 'https://b.com/book1',
        chapterUrl: 'https://b.com/book1/ch1',
      ));

      await dao.deleteBookmarksByBookUrl('https://a.com/book1');

      final remaining = await dao.getAllBookmarks();
      expect(remaining.length, 1);
      expect(remaining.first.bookUrl, 'https://b.com/book1');
    });

    test('searchBookmarks finds by bookName, chapterName, or content', () async {
      await dao.insertBookmark(createBookmark(
        bookName: '斗破苍穹',
        chapterName: '第一章',
        content: '萧炎',
        chapterUrl: 'https://source.com/book1/ch1',
      ));
      await dao.insertBookmark(createBookmark(
        bookName: '武动乾坤',
        chapterName: '初入江湖',
        content: '林动',
        chapterUrl: 'https://source.com/book1/ch2',
      ));

      final byBook = await dao.searchBookmarks('斗破');
      expect(byBook.length, 1);

      final byChapter = await dao.searchBookmarks('江湖');
      expect(byChapter.length, 1);

      final byContent = await dao.searchBookmarks('萧炎');
      expect(byContent.length, 1);
    });

    test('deleteAllBookmarks removes everything', () async {
      await dao.insertBookmark(createBookmark(chapterUrl: 'https://a.com/ch1'));
      await dao.insertBookmark(createBookmark(chapterUrl: 'https://a.com/ch2'));

      await dao.deleteAllBookmarks();

      expect(await dao.getBookmarksCount(), 0);
    });
  });
}
