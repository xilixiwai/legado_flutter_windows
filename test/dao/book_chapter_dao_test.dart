import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/book_chapter_dao.dart';

void main() {
  late AppDatabase db;
  late BookChapterDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = BookChapterDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  ChaptersCompanion createChapter({
    String url = 'https://source.com/book1/chapter1',
    String title = '第一章',
    String bookUrl = 'https://source.com/book1',
    String baseUrl = 'https://source.com/book1',
    int index = 0,
  }) {
    return ChaptersCompanion.insert(
      url: url,
      title: title,
      baseUrl: baseUrl,
      bookUrl: bookUrl,
      index: index,
    );
  }

  group('BookChapterDao', () {
    test('insertChapter and getChapterByUrl', () async {
      await dao.insertChapter(createChapter());

      final result = await dao.getChapterByUrl(
        'https://source.com/book1/chapter1',
        'https://source.com/book1',
      );
      expect(result, isNotNull);
      expect(result!.title, '第一章');
    });

    test('getChaptersByBookUrl returns chapters ordered by index', () async {
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch3',
        title: '第三章',
        bookUrl: 'https://a.com/book1',
        baseUrl: 'https://a.com/book1',
        index: 2,
      ));
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch1',
        title: '第一章',
        bookUrl: 'https://a.com/book1',
        baseUrl: 'https://a.com/book1',
        index: 0,
      ));
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch2',
        title: '第二章',
        bookUrl: 'https://a.com/book1',
        baseUrl: 'https://a.com/book1',
        index: 1,
      ));

      final chapters = await dao.getChaptersByBookUrl('https://a.com/book1');
      expect(chapters.length, 3);
      expect(chapters[0].title, '第一章');
      expect(chapters[1].title, '第二章');
      expect(chapters[2].title, '第三章');
    });

    test('deleteChapter removes specific chapter', () async {
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch1',
        bookUrl: 'https://a.com/book1',
        baseUrl: 'https://a.com/book1',
        index: 0,
      ));
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch2',
        bookUrl: 'https://a.com/book1',
        baseUrl: 'https://a.com/book1',
        index: 1,
      ));

      await dao.deleteChapter('https://a.com/book1/ch1', 'https://a.com/book1');

      final remaining = await dao.getChaptersByBookUrl('https://a.com/book1');
      expect(remaining.length, 1);
      expect(remaining.first.url, 'https://a.com/book1/ch2');
    });

    test('deleteChaptersByBookUrl removes all chapters for a book', () async {
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch1',
        bookUrl: 'https://a.com/book1',
        index: 0,
      ));
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch2',
        bookUrl: 'https://a.com/book1',
        index: 1,
      ));
      await dao.insertChapter(createChapter(
        url: 'https://b.com/book1/ch1',
        bookUrl: 'https://b.com/book1',
        index: 0,
      ));

      await dao.deleteChaptersByBookUrl('https://a.com/book1');

      final book1Chapters = await dao.getChaptersByBookUrl('https://a.com/book1');
      expect(book1Chapters.isEmpty, true);

      final book2Chapters = await dao.getChaptersByBookUrl('https://b.com/book1');
      expect(book2Chapters.length, 1);
    });

    test('getChaptersCount returns correct count', () async {
      expect(await dao.getChaptersCount('https://a.com/book1'), 0);

      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch1',
        bookUrl: 'https://a.com/book1',
        index: 0,
      ));
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch2',
        bookUrl: 'https://a.com/book1',
        index: 1,
      ));

      expect(await dao.getChaptersCount('https://a.com/book1'), 2);
    });

    test('getMaxChapterIndex returns highest index', () async {
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch1',
        bookUrl: 'https://a.com/book1',
        index: 0,
      ));
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch5',
        bookUrl: 'https://a.com/book1',
        index: 4,
      ));
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch3',
        bookUrl: 'https://a.com/book1',
        index: 2,
      ));

      expect(await dao.getMaxChapterIndex('https://a.com/book1'), 4);
    });

    test('importChapters batch inserts with replace', () async {
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch1',
        title: '原始标题',
        bookUrl: 'https://a.com/book1',
        baseUrl: 'https://a.com/book1',
        index: 0,
      ));

      await dao.importChapters([
        createChapter(
          url: 'https://a.com/book1/ch1',
          title: '更新标题',
          bookUrl: 'https://a.com/book1',
          baseUrl: 'https://a.com/book1',
          index: 0,
        ),
        createChapter(
          url: 'https://a.com/book1/ch2',
          title: '第二章',
          bookUrl: 'https://a.com/book1',
          baseUrl: 'https://a.com/book1',
          index: 1,
        ),
      ]);

      final chapters = await dao.getChaptersByBookUrl('https://a.com/book1');
      expect(chapters.length, 2);

      final ch1 = chapters.firstWhere((c) => c.url == 'https://a.com/book1/ch1');
      expect(ch1.title, '更新标题');
    });

    test('replaceChapterUrls updates only matching URL prefixes', () async {
      await dao.insertChapter(createChapter(
        url: 'https://source.com/book1/chapter1',
        bookUrl: 'https://source.com/book1',
        baseUrl: 'https://source.com/book1',
      ));
      await dao.insertChapter(createChapter(
        url: 'https://source.com.example/book1/chapter1',
        bookUrl: 'https://source.com.example/book1',
        baseUrl: 'https://source.com.example/book1',
        index: 1,
      ));

      await dao.replaceChapterUrls('https://source.com', 'https://new.com');

      final migrated = await dao.getChapterByUrl(
        'https://new.com/book1/chapter1',
        'https://new.com/book1',
      );
      expect(migrated, isNotNull);
      expect(migrated!.bookUrl, 'https://new.com/book1');

      final untouched = await dao.getChapterByUrl(
        'https://source.com.example/book1/chapter1',
        'https://source.com.example/book1',
      );
      expect(untouched, isNotNull);
    });
    test('replaceChapterUrls supports delimiter-terminated prefixes', () async {
      final cases = [
        ['https://source.com/books/', 'https://new.com/books/', 'book1'],
        ['https://source.com/books?', 'https://new.com/books?', 'id=1'],
        [
          'https://source.com/books?type=novel&',
          'https://new.com/books?type=novel&',
          'page=1',
        ],
        ['https://source.com/books#', 'https://new.com/books#', 'chapter-1'],
        ['https://source.com/books,', 'https://new.com/books,', 'book1'],
      ];

      for (var index = 0; index < cases.length; index++) {
        final oldPrefix = cases[index][0];
        final newPrefix = cases[index][1];
        final suffix = cases[index][2];
        final oldUrl = '$oldPrefix$suffix';
        final newUrl = '$newPrefix$suffix';

        await dao.insertChapter(createChapter(
          url: oldUrl,
          bookUrl: oldUrl,
          baseUrl: oldUrl,
          index: index,
        ));
        await dao.replaceChapterUrls(oldPrefix, newPrefix);

        expect(await dao.getChapterByUrl(newUrl, newUrl), isNotNull);
      }
    });

    test('searchChapters finds by title keyword', () async {
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch1',
        title: '初入江湖',
        bookUrl: 'https://a.com/book1',
        baseUrl: 'https://a.com/book1',
        index: 0,
      ));
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch2',
        title: '大战华山',
        bookUrl: 'https://a.com/book1',
        baseUrl: 'https://a.com/book1',
        index: 1,
      ));
      await dao.insertChapter(createChapter(
        url: 'https://a.com/book1/ch3',
        title: '江湖再见',
        bookUrl: 'https://a.com/book1',
        baseUrl: 'https://a.com/book1',
        index: 2,
      ));

      final results = await dao.searchChapters('https://a.com/book1', '江湖');
      expect(results.length, 2);
    });

    test('updateChapter modifies existing chapter', () async {
      await dao.insertChapter(createChapter(title: '原始'));

      await dao.updateChapter(ChaptersCompanion.insert(
        url: 'https://source.com/book1/chapter1',
        title: '修改后',
        baseUrl: 'https://source.com/book1',
        bookUrl: 'https://source.com/book1',
        index: 0,
      ));

      final result = await dao.getChapterByUrl(
        'https://source.com/book1/chapter1',
        'https://source.com/book1',
      );
      expect(result!.title, '修改后');
    });
  });
}
