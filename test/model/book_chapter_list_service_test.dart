import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    hide Book, BookSource;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/rule/toc_rule.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/model/book_chapter_list.dart';

bool canRunJsRuntime() {
  JsRuntime? runtime;
  try {
    runtime = JsRuntime.acquire();
    runtime.evaluate('1 + 1');
    return true;
  } catch (_) {
    return false;
  } finally {
    if (runtime != null) {
      JsRuntime.release(runtime);
    }
  }
}

void main() {
  final jsRuntimeAvailable = canRunJsRuntime();

  group('BookChapterListService', () {
    test('whole JS toc keeps logical operators and chapter URLs', () {
      const source = BookSource(bookSourceUrl: 'https://example.com');
      const book = Book(bookUrl: 'https://example.com/book/1', name: 'Demo');
      final chapters = BookChapterListService.parseChapterListForTest(
        content: '{"chapters":[{"title":"First","url":"/c1"}]}',
        source: source,
        book: book,
        tocRule: const TocRule(
          chapterList: '@js:true && (JSON.parse(result).chapters || [])',
          chapterName: r'$.title',
          chapterUrl: r'$.url',
        ),
        pageUrl: 'https://example.com/book/1/toc',
      );
      expect(chapters.single.title, 'First');
      expect(chapters.single.url, 'https://example.com/c1');
    });

    test('toc interleave keeps first nonempty branch bound and captures', () {
      const source = BookSource(bookSourceUrl: 'https://example.com');
      const book = Book(bookUrl: 'https://example.com/book/1', name: 'Demo');
      final chapters = BookChapterListService.parseChapterListForTest(
        content: 'A|First|/c1 B|Second|/c2 B|Extra|/c3',
        source: source,
        book: book,
        tocRule: const TocRule(
          chapterList: r':missing%%:(A)\|(\w+)\|(/\w+)%%:(B)\|(\w+)\|(/\w+)',
          chapterName: r'$2',
          chapterUrl: r'$3',
          tag: r'$1',
        ),
        pageUrl: 'https://example.com/book/1/toc',
      );
      expect(chapters.map((chapter) => chapter.title), ['First', 'Second']);
      expect(chapters.map((chapter) => chapter.url), [
        'https://example.com/c1',
        'https://example.com/c2',
      ]);
      expect(chapters.map((chapter) => chapter.tag), ['A', 'B']);
    });

    test('builds toc AnalyzeUrl with Legado request options', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'Test Source',
        header: '{"X-Source":"source"}',
      );
      const book = Book(
        bookUrl: 'https://example.com/book/1',
        tocUrl: 'https://example.com/api/toc',
        name: 'Demo',
      );

      final analyzeUrl = BookChapterListService.buildTocAnalyzeUrlForTest(
        source: source,
        book: book,
        url:
            '/api/toc,{"method":"POST","headers":{"X-Toc":"toc"},"body":{"id":"1"},"charset":"gbk","retry":2,"webView":true,"webViewDelayTime":1800}',
      );

      expect(analyzeUrl.url, 'https://example.com/api/toc');
      expect(analyzeUrl.isPost(), isTrue);
      expect(analyzeUrl.body, '{"id":"1"}');
      expect(analyzeUrl.charset, 'gbk');
      expect(analyzeUrl.retry, 2);
      expect(analyzeUrl.useWebView, isTrue);
      expect(analyzeUrl.webViewDelayTime, 1800);
      expect(analyzeUrl.headers['X-Source'], 'source');
      expect(analyzeUrl.headers['X-Toc'], 'toc');
      expect(analyzeUrl.headers['Referer'], 'https://example.com/book/1');
    });

    test('restores persistent chapters without requiring a source', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      const book = Book(
        bookUrl: 'https://example.com/book/offline',
        name: '离线书籍',
      );
      final chapter = BookChapter(
        url: 'https://example.com/chapter/1',
        title: '第一章',
        baseUrl: book.bookUrl,
        bookUrl: book.bookUrl,
        index: 0,
      );
      final hash = md5
          .convert(utf8.encode(book.bookUrl))
          .toString()
          .substring(0, 12);
      await CacheDao(
        database,
      ).saveCache('toc_$hash', jsonEncode([chapter.toJson()]), 0);

      final chapters = await BookChapterListService.getStoredChapterList(
        book: book,
        cacheDao: CacheDao(database),
      );

      expect(chapters, [chapter]);
    });

    test('parses TocRule source-project extra fields', () {
      final rule = TocRule.fromJsonString(
        '{"chapterList":"li","chapterName":"a@text","chapterUrl":"a@href","preUpdateJs":"java.put(\\"x\\",\\"1\\")","formatJs":"title + index","isVolume":".volume@text"}',
      );

      expect(rule.preUpdateJs, 'java.put("x","1")');
      expect(rule.formatJs, 'title + index');
      expect(rule.isVolume, '.volume@text');
    });

    test('marks volume rows and keeps no-url volume items', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'Test Source',
      );
      const book = Book(
        bookUrl: 'https://example.com/book/1',
        tocUrl: 'https://example.com/book/1',
        name: 'Demo',
      );

      final chapters = BookChapterListService.parseChapterListForTest(
        content: '''
          <ul>
            <li><span class="name">第一卷</span><span class="volume">true</span></li>
            <li><a href="/c1.html">第一章</a></li>
          </ul>
        ''',
        source: source,
        book: book,
        tocRule: const TocRule(
          chapterList: 'li',
          chapterName: '.name@text||a@text',
          chapterUrl: 'a@href',
          isVolume: '.volume@text',
        ),
        pageUrl: 'https://example.com/book/1',
      );

      expect(chapters, hasLength(2));
      expect(chapters.first.title, '第一卷');
      expect(chapters.first.isVolume, isTrue);
      expect(chapters.first.level, 0);
      expect(chapters.first.url, '第一卷0');
      expect(chapters.last.title, '第一章');
      expect(chapters.last.isVolume, isFalse);
      expect(chapters.last.url, 'https://example.com/c1.html');
    });

    test('uses each regex capture row for all toc fields', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'Regex source',
      );
      const book = Book(
        bookUrl: 'https://example.com/book/1',
        tocUrl: 'https://example.com/book/1/toc',
        name: 'Demo',
      );

      final chapters = BookChapterListService.parseChapterListForTest(
        content: 'Chapter 1|First|/c1|1200|1\nChapter 2|Second|/c2|2400|0',
        source: source,
        book: book,
        tocRule: const TocRule(
          chapterList: r':Chapter (\d+)\|([^|]+)\|([^|]+)\|(\d+)\|([01])',
          chapterName: r'$2',
          chapterUrl: r'$3',
          tag: r'$1',
          wordCount: r'$4',
          isVip: r'$5',
        ),
        pageUrl: 'https://example.com/book/1/toc',
      );

      expect(chapters, hasLength(2));
      expect(chapters.map((chapter) => chapter.title), ['First', 'Second']);
      expect(chapters.map((chapter) => chapter.url), [
        'https://example.com/c1',
        'https://example.com/c2',
      ]);
      expect(chapters.map((chapter) => chapter.tag), ['1', '2']);
      expect(chapters.map((chapter) => chapter.wordCount), ['1200', '2400']);
      expect(chapters.map((chapter) => chapter.isVip), [true, false]);
    });

    test('applies toc formatJs to chapter titles', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'Test Source',
      );
      const book = Book(
        bookUrl: 'https://example.com/book/1',
        tocUrl: 'https://example.com/book/1',
        name: 'Demo',
      );
      final formatted = BookChapterListService.applyFormatJsForTest(
        chapters: const [
          BookChapter(
            url: 'https://example.com/1.html',
            title: '正文',
            baseUrl: 'https://example.com/book/1',
            bookUrl: 'https://example.com/book/1',
            index: 0,
          ),
        ],
        tocRule: const TocRule(formatJs: '"第" + index + "章 " + title'),
        source: source,
        book: book,
      );

      expect(formatted.single.title, '第1章 正文');
    }, skip: !jsRuntimeAvailable);

    test('runs preUpdateJs and exposes stored variables', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'Test Source',
      );
      const book = Book(
        bookUrl: 'https://example.com/book/1',
        tocUrl: 'https://example.com/book/1',
        name: 'Demo',
      );

      final variables = BookChapterListService.runPreUpdateJsForTest(
        source: source,
        book: book,
        tocRule: const TocRule(
          preUpdateJs: 'book.putVariable("tocToken", "ready")',
        ),
      );

      expect(variables['tocToken'], 'ready');
    }, skip: !jsRuntimeAvailable);

    test(
      'runs preUpdateJs and exposes source-scoped variables',
      () {
        const source = BookSource(
          bookSourceUrl: 'https://example.com',
          bookSourceName: 'Test Source',
          variable: '{"token":"old"}',
        );
        const book = Book(
          bookUrl: 'https://example.com/book/1',
          tocUrl: 'https://example.com/book/1',
          name: 'Demo',
        );

        final sourceVariables =
            BookChapterListService.runPreUpdateSourceVariablesForTest(
              source: source,
              book: book,
              tocRule: const TocRule(
                preUpdateJs:
                    'source.putVariable("token", "new"); source.putVariable("sid", "abc")',
              ),
            );

        expect(sourceVariables, {'token': 'new', 'sid': 'abc'});
      },
      skip: !jsRuntimeAvailable,
    );
  });

  group('目录反序时机', () {
    const source = BookSource(
      bookSourceUrl: 'https://example.com',
      bookSourceName: 'Test Source',
    );
    const book = Book(
      bookUrl: 'https://example.com/book/1',
      tocUrl: 'https://example.com/book/1',
      name: 'Demo',
    );

    test('识别 chapterList 的 - 前缀', () {
      expect(
        BookChapterListService.shouldReverseToc(
          const TocRule(chapterList: '-li'),
        ),
        isTrue,
      );
      expect(
        BookChapterListService.shouldReverseToc(
          const TocRule(chapterList: 'li'),
        ),
        isFalse,
      );
      expect(BookChapterListService.shouldReverseToc(const TocRule()), isFalse);
    });

    test('单页解析不再逐页反序，保持文档顺序', () {
      // 逐页反序会把多页倒序站点拼错，反序改到全部页抓完后整体做一次。
      final chapters = BookChapterListService.parseChapterListForTest(
        content: '''
          <ul>
            <li><a href="/c3.html">第三章</a></li>
            <li><a href="/c2.html">第二章</a></li>
            <li><a href="/c1.html">第一章</a></li>
          </ul>
        ''',
        source: source,
        book: book,
        tocRule: const TocRule(
          chapterList: '-li',
          chapterName: 'a@text',
          chapterUrl: 'a@href',
        ),
        pageUrl: 'https://example.com/book/1',
      );

      expect(chapters.map((c) => c.title).toList(), ['第三章', '第二章', '第一章']);
    });

    test('倒序站点多页：整体反序才能拼对顺序', () {
      // 站点第 1 页放最新章节，这是 - 前缀最常见的用途。
      const page1 = '''
        <ul>
          <li><a href="/c6.html">第六章</a></li>
          <li><a href="/c5.html">第五章</a></li>
          <li><a href="/c4.html">第四章</a></li>
        </ul>
      ''';
      const page2 = '''
        <ul>
          <li><a href="/c3.html">第三章</a></li>
          <li><a href="/c2.html">第二章</a></li>
          <li><a href="/c1.html">第一章</a></li>
        </ul>
      ''';
      const tocRule = TocRule(
        chapterList: '-li',
        chapterName: 'a@text',
        chapterUrl: 'a@href',
      );

      List<BookChapter> parse(String content) =>
          BookChapterListService.parseChapterListForTest(
            content: content,
            source: source,
            book: book,
            tocRule: tocRule,
            pageUrl: 'https://example.com/book/1',
          );

      // 复现抓取流程：逐页解析 -> 拼接 -> 去重 -> 整体反序
      final merged = [...parse(page1), ...parse(page2)];
      final deduped = BookChapterListService.dedupeChaptersForTest(merged);
      final result = BookChapterListService.shouldReverseToc(tocRule)
          ? deduped.reversed.toList()
          : deduped;

      expect(result.map((c) => c.title).toList(), [
        '第一章',
        '第二章',
        '第三章',
        '第四章',
        '第五章',
        '第六章',
      ]);
    });
  });

  group('目录去重', () {
    BookChapter ch(String url, String title, {bool isVolume = false}) {
      return BookChapter(
        url: url,
        title: title,
        isVolume: isVolume,
        baseUrl: 'https://example.com/book/1/',
        bookUrl: 'https://example.com/book/1/',
        index: 0,
      );
    }

    test('同一地址重复出现时只保留一条', () {
      final chapters = [
        ch('/58/58260/10142.html', '沉羽（1）'),
        ch('/58/58260/10143.html', '沉羽（2）'),
        // 站点分页别名地址返回了同一页，整份目录被追加了两遍
        ch('/58/58260/10142.html', '沉羽（1）'),
        ch('/58/58260/10143.html', '沉羽（2）'),
      ];

      final result = BookChapterListService.dedupeChaptersForTest(chapters);

      expect(result.length, 2);
      expect(result[0].url, '/58/58260/10142.html');
      expect(result[1].url, '/58/58260/10143.html');
    });

    test('保留首次出现的顺序', () {
      final chapters = [
        ch('/c/3.html', '第三章'),
        ch('/c/1.html', '第一章'),
        ch('/c/3.html', '第三章'),
        ch('/c/2.html', '第二章'),
      ];

      final result = BookChapterListService.dedupeChaptersForTest(chapters);

      expect(result.map((c) => c.url).toList(), [
        '/c/3.html',
        '/c/1.html',
        '/c/2.html',
      ]);
    });

    test('无地址的卷标题按标题区分，不同名的都保留', () {
      final chapters = [
        ch('', '第一卷', isVolume: true),
        ch('/c/1.html', '第一章'),
        ch('', '第二卷', isVolume: true),
        ch('', '第一卷', isVolume: true),
      ];

      final result = BookChapterListService.dedupeChaptersForTest(chapters);

      expect(result.length, 3);
      expect(result.map((c) => c.title).toList(), ['第一卷', '第一章', '第二卷']);
    });

    test('没有重复时原样返回', () {
      final chapters = [ch('/c/1.html', '第一章'), ch('/c/2.html', '第二章')];

      final result = BookChapterListService.dedupeChaptersForTest(chapters);

      expect(result.length, 2);
    });
  });
}
