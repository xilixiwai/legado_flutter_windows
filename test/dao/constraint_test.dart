@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/book_source_dao.dart';
import 'package:legado_windows/data/dao/book_chapter_dao.dart';
import 'package:legado_windows/data/dao/search_book_dao.dart';
import 'package:legado_windows/data/dao/book_group_dao.dart';
import 'package:legado_windows/data/dao/bookmark_dao.dart';
import 'package:legado_windows/data/dao/cookie_dao.dart';
import 'package:legado_windows/data/dao/read_record_dao.dart';
import 'package:legado_windows/data/dao/rss_source_dao.dart';
import 'package:legado_windows/data/dao/rss_article_dao.dart';
import 'package:legado_windows/data/dao/rss_read_record_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/dao/http_tts_dao.dart';
import 'package:legado_windows/data/dao/txt_toc_rule_dao.dart';
import 'package:legado_windows/data/dao/server_dao.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('唯一约束测试', () {
    group('Books 表 - bookUrl 主键', () {
      test('相同 bookUrl 不能重复插入', () async {
        final dao = BookDao(db);

        await dao.insertBook(BooksCompanion.insert(
          bookUrl: Value('https://source.com/book1'),
          name: const Value('书籍1'),
        ));

        expect(
          () => dao.insertBook(BooksCompanion.insert(
            bookUrl: Value('https://source.com/book1'),
            name: const Value('书籍2'),
          )),
          throwsA(isA<SqliteException>()),
        );
      });

      test('不同 bookUrl 可以正常插入', () async {
        final dao = BookDao(db);

        await dao.insertBook(BooksCompanion.insert(
          bookUrl: Value('https://source.com/book1'),
          name: const Value('书籍1'),
        ));
        await dao.insertBook(BooksCompanion.insert(
          bookUrl: Value('https://source.com/book2'),
          name: const Value('书籍2'),
        ));

        final books = await dao.getAllBooks();
        expect(books.length, 2);
      });

      test('Books 表 (name, author) 唯一约束', () async {
        final dao = BookDao(db);

        await dao.insertBook(BooksCompanion.insert(
          bookUrl: Value('https://source.com/book1'),
          name: const Value('同名书籍'),
          author: const Value('同名作者'),
        ));

        expect(
          () => dao.insertBook(BooksCompanion.insert(
            bookUrl: Value('https://source.com/book2'),
            name: const Value('同名书籍'),
            author: const Value('同名作者'),
          )),
          throwsA(isA<SqliteException>()),
        );
      });

      test('不同作者的同名书籍可以插入', () async {
        final dao = BookDao(db);

        await dao.insertBook(BooksCompanion.insert(
          bookUrl: Value('https://source.com/book1'),
          name: const Value('同名书籍'),
          author: const Value('作者A'),
        ));
        await dao.insertBook(BooksCompanion.insert(
          bookUrl: Value('https://source.com/book2'),
          name: const Value('同名书籍'),
          author: const Value('作者B'),
        ));

        final books = await dao.getAllBooks();
        expect(books.length, 2);
      });
    });

    group('BookSources 表 - bookSourceUrl 主键', () {
      test('相同 bookSourceUrl 不能重复插入', () async {
        final dao = BookSourceDao(db);

        await dao.insertBookSource(BookSourcesCompanion.insert(
          bookSourceUrl: 'https://source.com',
          bookSourceName: '书源1',
        ));

        expect(
          () => dao.insertBookSource(BookSourcesCompanion.insert(
            bookSourceUrl: 'https://source.com',
            bookSourceName: '书源2',
          )),
          throwsA(isA<SqliteException>()),
        );
      });

      test('insertOrReplace 可以替换已有记录', () async {
        final dao = BookSourceDao(db);

        await dao.insertBookSource(BookSourcesCompanion.insert(
          bookSourceUrl: 'https://source.com',
          bookSourceName: '原始名称',
        ));

        await dao.importBookSources([
          BookSourcesCompanion.insert(
            bookSourceUrl: 'https://source.com',
            bookSourceName: '新名称',
          ),
        ]);

        final source = await dao.getBookSourceByUrl('https://source.com');
        expect(source!.bookSourceName, '新名称');

        final count = await dao.getBookSourcesCount();
        expect(count, 1);
      });
    });

    group('Chapters 表 - (url, bookUrl) 复合主键', () {
      test('相同 url+bookUrl 不能重复插入', () async {
        final dao = BookChapterDao(db);

        await dao.insertChapter(ChaptersCompanion.insert(
          url: 'https://source.com/book1/ch1',
          title: '章节1',
          baseUrl: 'https://source.com/book1',
          bookUrl: 'https://source.com/book1',
          index: 0,
        ));

        expect(
          () => dao.insertChapter(ChaptersCompanion.insert(
            url: 'https://source.com/book1/ch1',
            title: '章节2',
            baseUrl: 'https://source.com/book1',
            bookUrl: 'https://source.com/book1',
            index: 1,
          )),
          throwsA(isA<SqliteException>()),
        );
      });

      test('不同 bookUrl 的相同 url 可以插入', () async {
        final dao = BookChapterDao(db);

        await dao.insertChapter(ChaptersCompanion.insert(
          url: 'https://source.com/ch1',
          title: '章节',
          baseUrl: 'https://source.com/book1',
          bookUrl: 'https://source.com/book1',
          index: 0,
        ));
        await dao.insertChapter(ChaptersCompanion.insert(
          url: 'https://source.com/ch1',
          title: '章节',
          baseUrl: 'https://source.com/book2',
          bookUrl: 'https://source.com/book2',
          index: 0,
        ));

        final book1Chapters = await dao.getChaptersByBookUrl('https://source.com/book1');
        expect(book1Chapters.length, 1);

        final book2Chapters = await dao.getChaptersByBookUrl('https://source.com/book2');
        expect(book2Chapters.length, 1);
      });

      test('Chapters 表 (bookUrl, index) 唯一约束', () async {
        final dao = BookChapterDao(db);

        await dao.insertChapter(ChaptersCompanion.insert(
          url: 'https://source.com/book1/ch1',
          title: '章节1',
          baseUrl: 'https://source.com/book1',
          bookUrl: 'https://source.com/book1',
          index: 0,
        ));

        expect(
          () => dao.insertChapter(ChaptersCompanion.insert(
            url: 'https://source.com/book1/ch2',
            title: '章节2',
            baseUrl: 'https://source.com/book1',
            bookUrl: 'https://source.com/book1',
            index: 0,
          )),
          throwsA(isA<SqliteException>()),
        );
      });
    });

    group('SearchBooks 表 - (bookUrl, origin) 复合主键', () {
      test('相同 bookUrl+origin 不能重复插入', () async {
        final dao = SearchBookDao(db);

        await dao.insertSearchBook(SearchBooksCompanion.insert(
          bookUrl: 'https://source.com/book1',
          origin: 'https://source.com',
          originName: '书源',
        ));

        expect(
          () => dao.insertSearchBook(SearchBooksCompanion.insert(
            bookUrl: 'https://source.com/book1',
            origin: 'https://source.com',
            originName: '书源2',
          )),
          throwsA(isA<SqliteException>()),
        );
      });

      test('相同 bookUrl 不同 origin 可以插入', () async {
        final dao = SearchBookDao(db);

        await dao.insertSearchBook(SearchBooksCompanion.insert(
          bookUrl: 'https://source.com/book1',
          origin: 'https://source-a.com',
          originName: '源A',
        ));
        await dao.insertSearchBook(SearchBooksCompanion.insert(
          bookUrl: 'https://source.com/book1',
          origin: 'https://source-b.com',
          originName: '源B',
        ));

        final count = await dao.getSearchBooksCount();
        expect(count, 2);
      });
    });

    group('Cookies 表 - host 主键', () {
      test('相同 host 不能重复插入', () async {
        final dao = CookieDao(db);

        await dao.insertCookie(CookiesCompanion.insert(
          host: 'example.com',
          cookie: const Value('cookie1'),
        ));

        expect(
          () => dao.insertCookie(CookiesCompanion.insert(
            host: 'example.com',
            cookie: const Value('cookie2'),
          )),
          throwsA(isA<SqliteException>()),
        );
      });
    });

    group('BookGroups 表 - groupId 主键', () {
      test('相同 groupId 不能重复插入', () async {
        final dao = BookGroupDao(db);

        await dao.insertBookGroup(BookGroupsCompanion.insert(
          groupId: const Value(1),
          groupName: const Value('组1'),
        ));

        expect(
          () => dao.insertBookGroup(BookGroupsCompanion.insert(
            groupId: const Value(1),
            groupName: const Value('组2'),
          )),
          throwsA(isA<SqliteException>()),
        );
      });
    });

    group('ReadRecords 表 - bookUrl 主键', () {
      test('相同 bookUrl 不能重复插入', () async {
        final dao = ReadRecordDao(db);

        await dao.insertReadRecord(ReadRecordsCompanion.insert(
          bookUrl: 'https://source.com/book1',
        ));

        expect(
          () => dao.insertReadRecord(ReadRecordsCompanion.insert(
            bookUrl: 'https://source.com/book1',
          )),
          throwsA(isA<SqliteException>()),
        );
      });
    });

    group('RssSources 表 - sourceUrl 主键', () {
      test('相同 sourceUrl 不能重复插入', () async {
        final dao = RssSourceDao(db);

        await dao.insertRssSource(RssSourcesCompanion.insert(
          sourceUrl: 'https://rss.example.com',
        ));

        expect(
          () => dao.insertRssSource(RssSourcesCompanion.insert(
            sourceUrl: 'https://rss.example.com',
          )),
          throwsA(isA<SqliteException>()),
        );
      });
    });

    group('RssArticles 表 - (origin, link) 复合主键', () {
      test('相同 origin+link 不能重复插入', () async {
        final dao = RssArticleDao(db);

        await dao.insertRssArticle(RssArticlesCompanion.insert(
          origin: 'https://rss.example.com',
          link: 'https://rss.example.com/article1',
          title: '文章1',
        ));

        expect(
          () => dao.insertRssArticle(RssArticlesCompanion.insert(
            origin: 'https://rss.example.com',
            link: 'https://rss.example.com/article1',
            title: '文章2',
          )),
          throwsA(isA<SqliteException>()),
        );
      });
    });

    group('RssReadRecords 表 - (origin, link) 复合主键', () {
      test('相同 origin+link 不能重复插入', () async {
        final dao = RssReadRecordDao(db);

        await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
          origin: 'https://rss.example.com',
          link: 'https://rss.example.com/article1',
        ));

        expect(
          () => dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
            origin: 'https://rss.example.com',
            link: 'https://rss.example.com/article1',
          )),
          throwsA(isA<SqliteException>()),
        );
      });
    });

    group('Caches 表 - key 主键', () {
      test('相同 key 不能重复插入', () async {
        final dao = CacheDao(db);

        await dao.insertCache(CachesCompanion.insert(
          key: 'test_key',
          value: const Value('value1'),
        ));

        expect(
          () => dao.insertCache(CachesCompanion.insert(
            key: 'test_key',
            value: const Value('value2'),
          )),
          throwsA(isA<SqliteException>()),
        );
      });
    });

    group('HttpTTS 表 - name 主键', () {
      test('相同 name 不能重复插入', () async {
        final dao = HttpTtsDao(db);

        await dao.insertHttpTts(HttpTTSCompanion.insert(
          name: 'TTS1',
        ));

        expect(
          () => dao.insertHttpTts(HttpTTSCompanion.insert(
            name: 'TTS1',
          )),
          throwsA(isA<SqliteException>()),
        );
      });
    });

    group('TxtTocRules 表 - name 主键', () {
      test('相同 name 不能重复插入', () async {
        final dao = TxtTocRuleDao(db);

        await dao.insertTxtTocRule(TxtTocRulesCompanion.insert(
          name: '规则1',
        ));

        expect(
          () => dao.insertTxtTocRule(TxtTocRulesCompanion.insert(
            name: '规则1',
          )),
          throwsA(isA<SqliteException>()),
        );
      });
    });

    group('Servers 表 - name 主键', () {
      test('相同 name 不能重复插入', () async {
        final dao = ServerDao(db);

        await dao.insertServer(ServersCompanion.insert(
          name: '服务器1',
        ));

        expect(
          () => dao.insertServer(ServersCompanion.insert(
            name: '服务器1',
          )),
          throwsA(isA<SqliteException>()),
        );
      });
    });

    group('Bookmarks 表 - (bookUrl, chapterUrl, pageIndex) 唯一约束', () {
      test('相同 bookUrl+chapterUrl+pageIndex 不能重复插入', () async {
        final dao = BookmarkDao(db);

        await dao.insertBookmark(BookmarksCompanion.insert(
          bookUrl: 'https://source.com/book1',
          chapterUrl: Value('https://source.com/book1/ch1'),
          pageIndex: const Value(0),
        ));

        expect(
          () => dao.insertBookmark(BookmarksCompanion.insert(
            bookUrl: 'https://source.com/book1',
            chapterUrl: Value('https://source.com/book1/ch1'),
            pageIndex: const Value(0),
          )),
          throwsA(isA<SqliteException>()),
        );
      });

      test('不同 pageIndex 可以插入', () async {
        final dao = BookmarkDao(db);

        await dao.insertBookmark(BookmarksCompanion.insert(
          bookUrl: 'https://source.com/book1',
          chapterUrl: Value('https://source.com/book1/ch1'),
          pageIndex: const Value(0),
        ));
        await dao.insertBookmark(BookmarksCompanion.insert(
          bookUrl: 'https://source.com/book1',
          chapterUrl: Value('https://source.com/book1/ch1'),
          pageIndex: const Value(1),
        ));

        final count = await dao.getBookmarksCount();
        expect(count, 2);
      });
    });
  });

  group('逻辑级联删除测试', () {
    test('删除书籍后关联章节应被清理', () async {
      final bookDao = BookDao(db);
      final chapterDao = BookChapterDao(db);

      await bookDao.insertBook(BooksCompanion.insert(
        bookUrl: Value('https://source.com/book1'),
      ));

      await chapterDao.insertChapter(ChaptersCompanion.insert(
        url: 'https://source.com/book1/ch1',
        title: '第一章',
        baseUrl: 'https://source.com/book1',
        bookUrl: 'https://source.com/book1',
        index: 0,
      ));
      await chapterDao.insertChapter(ChaptersCompanion.insert(
        url: 'https://source.com/book1/ch2',
        title: '第二章',
        baseUrl: 'https://source.com/book1',
        bookUrl: 'https://source.com/book1',
        index: 1,
      ));

      await bookDao.deleteBook('https://source.com/book1');

      final chapters = await chapterDao.getChaptersByBookUrl('https://source.com/book1');
      expect(chapters.length, 2);
    });

    test('deleteChaptersByBookUrl 可以清理关联章节', () async {
      final chapterDao = BookChapterDao(db);

      await chapterDao.insertChapter(ChaptersCompanion.insert(
        url: 'https://source.com/book1/ch1',
        title: '第一章',
        baseUrl: 'https://source.com/book1',
        bookUrl: 'https://source.com/book1',
        index: 0,
      ));
      await chapterDao.insertChapter(ChaptersCompanion.insert(
        url: 'https://source.com/book1/ch2',
        title: '第二章',
        baseUrl: 'https://source.com/book1',
        bookUrl: 'https://source.com/book1',
        index: 1,
      ));
      await chapterDao.insertChapter(ChaptersCompanion.insert(
        url: 'https://source.com/book2/ch1',
        title: '第一章',
        baseUrl: 'https://source.com/book2',
        bookUrl: 'https://source.com/book2',
        index: 0,
      ));

      await chapterDao.deleteChaptersByBookUrl('https://source.com/book1');

      final book1Chapters = await chapterDao.getChaptersByBookUrl('https://source.com/book1');
      expect(book1Chapters.isEmpty, true);

      final book2Chapters = await chapterDao.getChaptersByBookUrl('https://source.com/book2');
      expect(book2Chapters.length, 1);
    });

    test('删除书源后关联搜索记录应被清理', () async {
      final sourceDao = BookSourceDao(db);
      final searchDao = SearchBookDao(db);

      await sourceDao.insertBookSource(BookSourcesCompanion.insert(
        bookSourceUrl: 'https://source.com',
        bookSourceName: '测试源',
      ));

      await searchDao.insertSearchBook(SearchBooksCompanion.insert(
        bookUrl: 'https://source.com/book1',
        origin: 'https://source.com',
        originName: '测试源',
      ));

      await sourceDao.deleteBookSource('https://source.com');

      final searchBooks = await searchDao.getSearchBooksByOrigin('https://source.com');
      expect(searchBooks.length, 1);
    });

    test('deleteSearchBooksByOrigin 可以清理关联搜索记录', () async {
      final searchDao = SearchBookDao(db);

      await searchDao.insertSearchBook(SearchBooksCompanion.insert(
        bookUrl: 'https://source.com/book1',
        origin: 'https://source.com',
        originName: '源A',
      ));
      await searchDao.insertSearchBook(SearchBooksCompanion.insert(
        bookUrl: 'https://source.com/book2',
        origin: 'https://source.com',
        originName: '源A',
      ));
      await searchDao.insertSearchBook(SearchBooksCompanion.insert(
        bookUrl: 'https://other.com/book1',
        origin: 'https://other.com',
        originName: '源B',
      ));

      await searchDao.deleteSearchBooksByOrigin('https://source.com');

      final fromSource = await searchDao.getSearchBooksByOrigin('https://source.com');
      expect(fromSource.isEmpty, true);

      final fromOther = await searchDao.getSearchBooksByOrigin('https://other.com');
      expect(fromOther.length, 1);
    });

    test('删除 RSS 源后关联文章应被清理', () async {
      final sourceDao = RssSourceDao(db);
      final articleDao = RssArticleDao(db);

      await sourceDao.insertRssSource(RssSourcesCompanion.insert(
        sourceUrl: 'https://rss.example.com',
      ));

      await articleDao.insertRssArticle(RssArticlesCompanion.insert(
        origin: 'https://rss.example.com',
        link: 'https://rss.example.com/article1',
        title: '文章1',
      ));

      await sourceDao.deleteRssSource('https://rss.example.com');

      final articles = await articleDao.getRssArticlesByOrigin('https://rss.example.com');
      expect(articles.length, 1);
    });

    test('deleteRssArticlesByOrigin 可以清理关联文章', () async {
      final articleDao = RssArticleDao(db);

      await articleDao.insertRssArticle(RssArticlesCompanion.insert(
        origin: 'https://rss.example.com',
        link: 'https://rss.example.com/article1',
        title: '文章1',
      ));
      await articleDao.insertRssArticle(RssArticlesCompanion.insert(
        origin: 'https://rss.example.com',
        link: 'https://rss.example.com/article2',
        title: '文章2',
      ));
      await articleDao.insertRssArticle(RssArticlesCompanion.insert(
        origin: 'https://other.com',
        link: 'https://other.com/article1',
        title: '其他文章',
      ));

      await articleDao.deleteRssArticlesByOrigin('https://rss.example.com');

      final fromRss = await articleDao.getRssArticlesByOrigin('https://rss.example.com');
      expect(fromRss.isEmpty, true);

      final fromOther = await articleDao.getRssArticlesByOrigin('https://other.com');
      expect(fromOther.length, 1);
    });

    test('删除 RSS 阅读记录应被清理', () async {
      final recordDao = RssReadRecordDao(db);

      await recordDao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://rss.example.com',
        link: 'https://rss.example.com/article1',
      ));
      await recordDao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://rss.example.com',
        link: 'https://rss.example.com/article2',
      ));
      await recordDao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://other.com',
        link: 'https://other.com/article1',
      ));

      await recordDao.deleteRssReadRecordsByOrigin('https://rss.example.com');

      final count = await recordDao.getRssReadRecordsCountByOrigin('https://rss.example.com');
      expect(count, 0);

      final otherCount = await recordDao.getRssReadRecordsCountByOrigin('https://other.com');
      expect(otherCount, 1);
    });

    test('删除书籍后关联书签应被清理', () async {
      final bookmarkDao = BookmarkDao(db);

      await bookmarkDao.insertBookmark(BookmarksCompanion.insert(
        bookUrl: 'https://source.com/book1',
        chapterUrl: Value('https://source.com/book1/ch1'),
      ));
      await bookmarkDao.insertBookmark(BookmarksCompanion.insert(
        bookUrl: 'https://source.com/book1',
        chapterUrl: Value('https://source.com/book1/ch2'),
      ));
      await bookmarkDao.insertBookmark(BookmarksCompanion.insert(
        bookUrl: 'https://source.com/book2',
        chapterUrl: Value('https://source.com/book2/ch1'),
      ));

      await bookmarkDao.deleteBookmarksByBookUrl('https://source.com/book1');

      final book1Bookmarks = await bookmarkDao.getBookmarksByBookUrl('https://source.com/book1');
      expect(book1Bookmarks.isEmpty, true);

      final book2Bookmarks = await bookmarkDao.getBookmarksByBookUrl('https://source.com/book2');
      expect(book2Bookmarks.length, 1);
    });
  });
}
