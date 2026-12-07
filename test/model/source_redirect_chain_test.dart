import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    hide Book, BookSource;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/book_content.dart';
import 'package:legado_windows/model/book_info.dart';
import 'package:legado_windows/model/web_book.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

void main() {
  final hasJsRuntime = _canRunJsRuntime();

  group('Source final HTTP URL production chains (URL-030/PARSE-002)', () {
    late HttpServer server;
    late String baseUrl;
    late List<_RequestProbe> requests;
    late AppDatabase database;

    setUp(() async {
      SourceCookieStore.replaceAll({});
      SourceCookieStore.clearPersistence();
      SourceLoginHeaderStore.replaceAll({});
      database = AppDatabase.forTesting(NativeDatabase.memory());
      requests = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUrl = 'http://${server.address.host}:${server.port}';
      unawaited(_serve(server, requests));
    });

    tearDown(() async {
      SourceCookieStore.replaceAll({});
      SourceCookieStore.clearPersistence();
      SourceLoginHeaderStore.replaceAll({});
      await server.close(force: true);
      await database.close();
    });

    test(
      'search and discovery resolve links against each final list URL',
      () async {
        final source = _source(baseUrl);

        final search = await WebBook.searchBook(
          source: source,
          keyword: 'book',
        );
        final explore = await WebBook.exploreBooks(source: source);

        for (final books in [search, explore]) {
          expect(books, hasLength(1));
          expect(books.single.bookUrl, '$baseUrl/final/lists/book/one.html');
          expect(books.single.origin, source.bookSourceUrl);
          expect(books.single.originName, source.bookSourceName);
        }
        expect(
          search.single.coverUrl,
          '$baseUrl/final/lists/search/covers/one.jpg',
        );
        expect(
          explore.single.coverUrl,
          '$baseUrl/final/lists/explore/covers/one.jpg',
        );
        expect(requests.map((request) => request.path), [
          '/entry/search',
          '/final/lists/search/index.json',
          '/entry/explore',
          '/final/lists/explore/index.json',
        ]);
      },
    );

    test(
      'nested requests use their page directory without replaying POST',
      () async {
        final source = _source(baseUrl).copyWith(
          searchUrl: '$baseUrl/nested/search/index.json',
          exploreUrl:
              '$baseUrl/nested/explore/index.json,${jsonEncode({
                'method': 'POST',
                'body': {'page': '{{page}}'},
              })}',
        );

        final search = await WebBook.searchBook(
          source: source,
          keyword: 'book',
        );
        final explore = await WebBook.exploreBooks(source: source, page: 2);

        for (final books in [search, explore]) {
          expect(books, hasLength(1));
          expect(books.single.bookUrl, '$baseUrl/nested/book/one.html');
          expect(books.single.origin, source.bookSourceUrl);
        }
        expect(search.single.coverUrl, '$baseUrl/nested/search/covers/one.jpg');
        expect(
          explore.single.coverUrl,
          '$baseUrl/nested/explore/covers/one.jpg',
        );
        expect(requests.map((request) => request.path), [
          '/nested/search/index.json',
          '/nested/explore/index.json',
        ]);
        expect(requests.map((request) => request.method), ['GET', 'POST']);
        expect(requests.last.body, '{"page":"2"}');
      },
    );

    test(
      'list scripts see the final list URL while detail scripts retain their entry URL',
      () async {
        // Fixed Android BookList sets both bases to res.url. BookInfo instead
        // keeps book.bookUrl as JS baseUrl and uses res.url for URL resolution.
        final source = _source(baseUrl).copyWith(
          ruleSearch: _listRules(scriptAuthor: true),
          ruleExplore: _listRules(scriptAuthor: true),
          ruleBookInfo: jsonEncode({
            'name': 'h1@text',
            'author': '@js:return baseUrl + "|" + source.bookSourceUrl;',
            'tocUrl': 'a.toc@href',
            'coverUrl': 'img.cover@src',
          }),
        );

        final search = await WebBook.searchBook(
          source: source,
          keyword: 'book',
        );
        final explore = await WebBook.exploreBooks(source: source);
        final detail = await BookInfoService.getBookInfo(
          source: source,
          bookUrl: '$baseUrl/entry/book',
        );

        expect(
          search.single.author,
          '$baseUrl/final/lists/search/index.json|${source.bookSourceUrl}',
        );
        expect(
          explore.single.author,
          '$baseUrl/final/lists/explore/index.json|${source.bookSourceUrl}',
        );
        expect(detail, isNotNull);
        expect(detail!.author, '$baseUrl/entry/book|${source.bookSourceUrl}');
        expect(detail.tocUrl, '$baseUrl/final/books/42/chapters/index.html');
      },
      skip: !hasJsRuntime ? 'Native JavaScript runtime unavailable' : false,
    );

    test(
      'detail cover and TOC follow redirects without changing book identity',
      () async {
        final source = _source(baseUrl);
        final entryUrl = '$baseUrl/entry/book';

        final book = await BookInfoService.getBookInfo(
          source: source,
          bookUrl: entryUrl,
        );

        expect(book, isNotNull);
        expect(book!.name, 'Redirect fixture');
        expect(book.bookUrl, entryUrl);
        expect(book.origin, source.bookSourceUrl);
        expect(book.coverUrl, '$baseUrl/final/books/covers/42.jpg');
        expect(book.tocUrl, '$baseUrl/final/books/42/chapters/index.html');
        expect(requests.map((request) => request.path), [
          '/entry/book',
          '/final/books/42/info.html',
        ]);
      },
    );

    test(
      'TOC chapters and pagination use each response final directory',
      () async {
        final source = _source(baseUrl);
        final book = _book(baseUrl).copyWith(tocUrl: '$baseUrl/entry/toc');

        final chapters = await BookChapterListService.getChapterList(
          source: source,
          book: book,
          forceRefresh: true,
        );

        expect(chapters, hasLength(2));
        expect(chapters.map((chapter) => chapter.url), [
          '$baseUrl/final/books/42/text/one.html',
          '$baseUrl/final/books/42/toc/two.html',
        ]);
        expect(chapters.map((chapter) => chapter.baseUrl), [
          '$baseUrl/final/books/42/toc/index.html',
          '$baseUrl/final/books/42/toc/more/index.html',
        ]);
        expect(
          chapters.every((chapter) => chapter.bookUrl == book.bookUrl),
          isTrue,
        );
        expect(requests.map((request) => request.path), [
          '/entry/toc',
          '/final/books/42/toc/index.html',
          '/final/books/42/toc/page2.html',
          '/final/books/42/toc/more/index.html',
        ]);
      },
    );

    test(
      'content pagination follows final URL and keeps original cache keys',
      () async {
        final source = _source(baseUrl);
        final book = _book(baseUrl);
        final chapter = _chapter(baseUrl);
        final cacheDao = CacheDao(database);

        final content = await BookContentService.getContent(
          source: source,
          book: book,
          chapter: chapter,
          cacheDao: cacheDao,
          forceRefresh: true,
        );

        expect(content, contains('First readable body.'));
        expect(content, contains('Last readable body.'));
        expect(requests.map((request) => request.path), [
          '/entry/chapter',
          '/final/books/42/text/one/page1.html',
          '/final/books/42/text/one/page2.html',
          '/final/books/42/text/one/parts/tail.html',
        ]);
        final originalKey = BookContentService.contentCacheKey(
          book.bookUrl,
          chapter.url,
        );
        expect(await cacheDao.getCacheValue(originalKey), content);
        expect(
          await cacheDao.getCacheValue(
            BookContentService.contentCacheKey(
              book.bookUrl,
              '$baseUrl/final/books/42/text/one/page1.html',
            ),
          ),
          isNull,
        );
      },
    );

    test(
      'chapter image extraction resolves URLs against final HTTP page',
      () async {
        final source = _source(baseUrl);
        final book = _book(baseUrl);
        final chapter = _chapter(baseUrl);
        final cacheDao = CacheDao(database);

        final images = await BookContentService.getChapterImages(
          source: source,
          book: book,
          chapter: chapter,
          cacheDao: cacheDao,
          forceRefresh: true,
        );

        expect(images, [
          '$baseUrl/final/books/42/text/images/one.jpg',
          '$baseUrl/final/books/42/text/one/images/two.png',
        ]);
        expect(requests.map((request) => request.path), [
          '/entry/chapter',
          '/final/books/42/text/one/page1.html',
        ]);
        expect(
          jsonDecode(
            (await cacheDao.getCacheValue(
              BookContentService.imageCacheKey(book.bookUrl, chapter.url),
            ))!,
          ),
          images,
        );
      },
    );

    test(
      'bodyJs uses the final URL for scripts and relative ajax without replaying POST',
      () async {
        final source = _source(baseUrl).copyWith(
          exploreUrl:
              '$baseUrl/entry/body-post,${jsonEncode({
                'method': 'POST',
                'body': {'page': '{{page}}'},
                'bodyJs': '''
var books = JSON.parse(result);
books[0].name = baseUrl;
books[0].author = source.bookSourceUrl + '|' + java.ajax('probe.txt');
JSON.stringify(books);
''',
              })}',
        );

        final books = await WebBook.exploreBooks(source: source, page: 2);

        expect(books, hasLength(1));
        expect(books.single.name, '$baseUrl/final/lists/explore/index.json');
        expect(
          books.single.author,
          '${source.bookSourceUrl}|ajax from final directory',
        );
        expect(books.single.origin, source.bookSourceUrl);
        expect(books.single.bookUrl, '$baseUrl/final/lists/book/one.html');
        expect(requests.map((request) => request.path), [
          '/entry/body-post',
          '/final/lists/explore/index.json',
          '/final/lists/explore/probe.txt',
        ]);
        expect(requests.map((request) => request.method), [
          'POST',
          'GET',
          'GET',
        ]);
        final posts = requests.where((request) => request.method == 'POST');
        expect(posts, hasLength(1));
        expect(posts.single.body, '{"page":"2"}');
      },
      skip: !hasJsRuntime ? 'Native JavaScript runtime unavailable' : false,
    );

    test(
      'HTTP login checks receive final result and location URLs in all book entrypoints',
      () async {
        final finalUrls = [
          '$baseUrl/final/lists/search/index.json',
          '$baseUrl/final/lists/explore/index.json',
          '$baseUrl/final/books/42/info.html',
          '$baseUrl/final/books/42/toc/index.html',
          '$baseUrl/final/books/42/toc/more/index.html',
          '$baseUrl/final/books/42/text/one/page1.html',
          '$baseUrl/final/books/42/text/one/parts/tail.html',
        ];
        final source = _source(baseUrl).copyWith(
          loginCheckJs:
              'return ${jsonEncode(finalUrls)}.indexOf(result.url) >= 0 && '
              'location.href === result.url && '
              'source.bookSourceUrl === ${jsonEncode('$baseUrl/source-identity/')};',
        );
        final book = _book(baseUrl);
        final chapter = _chapter(baseUrl);

        expect(
          await WebBook.searchBook(source: source, keyword: 'book'),
          hasLength(1),
          reason: 'search login check must accept the final list URL',
        );
        expect(
          await WebBook.exploreBooks(source: source),
          hasLength(1),
          reason: 'discovery login check must accept the final list URL',
        );
        expect(
          await BookInfoService.getBookInfo(
            source: source,
            bookUrl: book.bookUrl,
          ),
          isNotNull,
          reason: 'detail login check must accept the final detail URL',
        );
        expect(
          await BookChapterListService.getChapterList(
            source: source,
            book: book.copyWith(tocUrl: '$baseUrl/entry/toc'),
            forceRefresh: true,
          ),
          hasLength(2),
          reason: 'each TOC page must pass its own final response URL',
        );
        expect(
          await BookContentService.getContent(
            source: source,
            book: book,
            chapter: chapter,
            forceRefresh: true,
          ),
          contains('Last readable body.'),
          reason: 'each text page must pass its own final response URL',
        );
        expect(
          await BookContentService.getChapterImages(
            source: source,
            book: book,
            chapter: chapter,
            forceRefresh: true,
          ),
          hasLength(2),
          reason: 'image-page login check must accept the final chapter URL',
        );
        expect(requests, hasLength(16));
      },
      skip: !hasJsRuntime ? 'Native JavaScript runtime unavailable' : false,
    );

    test(
      'array content pages preserve each request base and resolve bridge URLs after redirects',
      () async {
        final source = _source(baseUrl).copyWith(
          ruleContent: jsonEncode({
            'content':
                '@js:return baseUrl + "|" + java.getString("img@src", true);',
            'nextContentUrl': 'a.part@href',
          }),
        );
        final chapter = _chapter(baseUrl).copyWith(url: '$baseUrl/entry/array');

        final content = await BookContentService.getContent(
          source: source,
          book: _book(baseUrl),
          chapter: chapter,
          forceRefresh: true,
        );

        expect(
          content,
          [
            '$baseUrl/entry/array|$baseUrl/final/arrays/start/hero.jpg',
            '$baseUrl/final/arrays/start/part-a.html|$baseUrl/final/arrays/a/a.jpg',
            '$baseUrl/final/arrays/start/part-b.html|$baseUrl/final/arrays/b/cover.jpg',
          ].join('\n\n'),
        );
        expect(requests.map((request) => request.path), [
          '/entry/array',
          '/final/arrays/start/index.html',
          '/final/arrays/start/part-a.html',
          '/final/arrays/a/deep/index.html',
          '/final/arrays/start/part-b.html',
          '/final/arrays/b/index.html',
        ]);
      },
      skip: !hasJsRuntime ? 'Native JavaScript runtime unavailable' : false,
    );

    test(
      'pagination aliases that redirect to an already parsed page do not duplicate content',
      () async {
        final source = _source(baseUrl);
        final book = _book(baseUrl).copyWith(tocUrl: '$baseUrl/alias/toc-one');

        final chapters = await BookChapterListService.getChapterList(
          source: source,
          book: book,
          forceRefresh: true,
        );

        expect(chapters, hasLength(1));
        expect(chapters.single.title, 'Only chapter');
        expect(chapters.single.url, '$baseUrl/final/alias/chapter.html');
        expect(requests.map((request) => request.path), [
          '/alias/toc-one',
          '/final/alias/toc.html',
          '/alias/toc-two',
          '/final/alias/toc.html',
        ]);

        requests.clear();
        final content = await BookContentService.getContent(
          source: source,
          book: book,
          chapter: _chapter(baseUrl).copyWith(url: '$baseUrl/alias/body-one'),
          forceRefresh: true,
        );

        expect(content, 'Only readable body once.');
        expect(requests.map((request) => request.path), [
          '/alias/body-one',
          '/final/alias/body.html',
          '/alias/body-two',
          '/final/alias/body.html',
        ]);
      },
    );

    for (final alias in [false, true]) {
      test(
        '${alias ? 'redirect alias' : 'URL cycle'} saves a complete TOC and total without moving progress',
        () async {
          final book = _book(baseUrl).copyWith(
            bookUrl: '$baseUrl/book/${alias ? 'alias' : 'cycle'}',
            tocUrl: '$baseUrl/${alias ? 'alias/toc-one' : 'cycle/toc-a'}',
            totalChapterNum: 3,
            durChapterIndex: 2,
            durChapterPos: 7,
            durChapterTitle: 'Previous chapter',
            durChapterTime: 123456,
          );
          final bookDao = BookDao(database);
          final cacheDao = CacheDao(database);
          await bookDao.insertOrUpdateEntity(book);
          final before = (await bookDao.getBookByUrl(book.bookUrl))!;
          final cacheKey = BookChapterListService.tocCacheKey(book.bookUrl);
          await cacheDao.saveCache(
            cacheKey,
            jsonEncode([
              for (var index = 0; index < 3; index++)
                BookChapter(
                  url: '$baseUrl/old/$index',
                  title: 'Old chapter $index',
                  baseUrl: baseUrl,
                  bookUrl: book.bookUrl,
                  index: index,
                ).toJson(),
            ]),
            0,
            bookUrl: book.bookUrl,
            kind: 'toc',
          );

          final chapters = await BookChapterListService.getChapterList(
            source: _source(baseUrl),
            book: book,
            cacheDao: cacheDao,
            forceRefresh: true,
          );

          expect(chapters.map((chapter) => chapter.title), [
            if (alias) 'Only chapter' else ...['Cycle one', 'Cycle two'],
          ]);
          expect(chapters.map((chapter) => chapter.index), [
            for (var index = 0; index < (alias ? 1 : 2); index++) index,
          ]);
          expect((await bookDao.getBookByUrl(book.bookUrl))!.toJson(), {
            ...before.toJson(),
            'totalChapterNum': alias ? 1 : 2,
          });
          final stored = BookChapterListService.cachedChapterListFromJson(
            (await cacheDao.getCacheByKey(cacheKey))!.value!,
            bookUrl: book.bookUrl,
          );
          expect(
            stored.map((chapter) => chapter.toJson()),
            chapters.map((chapter) => chapter.toJson()),
            reason: '正常环与重定向别名结束后保存新目录，不回退旧目录',
          );
          expect(requests.map((request) => request.path), [
            if (alias) ...[
              '/alias/toc-one',
              '/final/alias/toc.html',
              '/alias/toc-two',
              '/final/alias/toc.html',
            ] else ...[
              '/cycle/toc-a',
              '/cycle/toc-b',
            ],
          ]);
        },
      );
    }

    test(
      'login response at a previously parsed alias preserves the old complete TOC and total',
      () async {
        final book = _book(baseUrl).copyWith(
          tocUrl: '$baseUrl/login-alias/toc-one',
          totalChapterNum: 3,
          durChapterIndex: 2,
          durChapterPos: 7,
          durChapterTitle: 'Previous chapter',
          durChapterTime: 123456,
        );
        final bookDao = BookDao(database);
        final cacheDao = CacheDao(database);
        await bookDao.insertOrUpdateEntity(book);
        final before = (await bookDao.getBookByUrl(book.bookUrl))!.toJson();
        final cacheKey = BookChapterListService.tocCacheKey(book.bookUrl);
        final oldChapters = [
          for (var index = 0; index < 3; index++)
            BookChapter(
              url: '$baseUrl/old/$index',
              title: 'Old chapter $index',
              baseUrl: baseUrl,
              bookUrl: book.bookUrl,
              index: index,
            ),
        ];
        final oldCache = jsonEncode(
          oldChapters.map((chapter) => chapter.toJson()).toList(),
        );
        await cacheDao.saveCache(
          cacheKey,
          oldCache,
          0,
          bookUrl: book.bookUrl,
          kind: 'toc',
        );

        final chapters = await BookChapterListService.getChapterList(
          source: _source(baseUrl).copyWith(
            loginCheckJs: 'return result.body.indexOf("LOGIN_REQUIRED") < 0;',
          ),
          book: book,
          cacheDao: cacheDao,
          forceRefresh: true,
        );

        expect(
          chapters.map((chapter) => chapter.toJson()),
          oldChapters.map((chapter) => chapter.toJson()),
        );
        expect((await bookDao.getBookByUrl(book.bookUrl))!.toJson(), before);
        expect((await cacheDao.getCacheByKey(cacheKey))!.value, oldCache);
        expect(requests.map((request) => request.path), [
          '/login-alias/toc-one',
          '/final/login-alias/toc.html',
          '/login-alias/toc-two',
          '/final/login-alias/toc.html',
        ]);
      },
      skip: !hasJsRuntime ? 'Native JavaScript runtime unavailable' : false,
    );
  });
}

BookSource _source(String baseUrl) => BookSource(
  // Deliberately different from every request and response page directory.
  bookSourceUrl: '$baseUrl/source-identity/',
  bookSourceName: 'Redirect source identity',
  searchUrl: '$baseUrl/entry/search',
  exploreUrl: '$baseUrl/entry/explore',
  ruleSearch: _listRules(),
  ruleExplore: _listRules(),
  ruleBookInfo: jsonEncode({
    'name': 'h1@text',
    'author': '.author@text',
    'tocUrl': 'a.toc@href',
    'coverUrl': 'img.cover@src',
  }),
  ruleToc: jsonEncode({
    'chapterList': 'li.chapter',
    'chapterName': 'a@text',
    'chapterUrl': 'a@href',
    'nextTocUrl': 'a.next@href',
  }),
  ruleContent: jsonEncode({
    'content': '#content@html',
    'nextContentUrl': 'a.next@href',
  }),
);

String _listRules({bool scriptAuthor = false}) => jsonEncode({
  'bookList': r'$[*]',
  'name': r'$.name',
  'bookUrl': r'$.url',
  'coverUrl': r'$.cover',
  'author': scriptAuthor
      ? '@js:return baseUrl + "|" + source.bookSourceUrl;'
      : r'$.author',
});

Book _book(String baseUrl) => Book(
  bookUrl: '$baseUrl/entry/book',
  origin: '$baseUrl/source-identity/',
  name: 'Redirect fixture',
);

BookChapter _chapter(String baseUrl) => BookChapter(
  url: '$baseUrl/entry/chapter',
  title: 'Chapter one',
  baseUrl: '$baseUrl/entry/book',
  bookUrl: '$baseUrl/entry/book',
  index: 0,
);

bool _canRunJsRuntime() {
  JsRuntime? runtime;
  try {
    runtime = JsRuntime.acquire();
    return runtime.evaluate('1 + 1').toString() == '2';
  } catch (_) {
    return false;
  } finally {
    if (runtime != null) JsRuntime.release(runtime);
  }
}

Future<void> _serve(HttpServer server, List<_RequestProbe> requests) async {
  var loginAliasResponses = 0;
  await for (final request in server) {
    requests.add(
      _RequestProbe(
        path: request.uri.path,
        method: request.method,
        body: await utf8.decoder.bind(request).join(),
      ),
    );
    request.response.persistentConnection = false;
    request.response.headers.contentType = ContentType.html;
    switch (request.uri.path) {
      case '/entry/search':
        _redirect(request.response, '/final/lists/search/index.json');
        break;
      case '/entry/explore':
        _redirect(request.response, '/final/lists/explore/index.json');
        break;
      case '/entry/body-post':
        // 303 turns the one original POST into GET; collecting final metadata
        // must not cause another POST or another request for the list body.
        request.response.statusCode = HttpStatus.seeOther;
        request.response.headers.set(
          HttpHeaders.locationHeader,
          '/final/lists/explore/index.json',
        );
        break;
      case '/final/lists/explore/probe.txt':
        request.response.write('ajax from final directory');
        break;
      case '/final/lists/search/index.json':
      case '/final/lists/explore/index.json':
      case '/nested/search/index.json':
      case '/nested/explore/index.json':
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          jsonEncode([
            {
              'name': 'Redirect fixture',
              'author': 'Fixture author',
              'url': '../book/one.html',
              'cover': 'covers/one.jpg',
            },
          ]),
        );
        break;
      case '/entry/book':
        _redirect(request.response, '/final/books/42/info.html');
        break;
      case '/final/books/42/info.html':
        request.response.write('''
<h1>Redirect fixture</h1><span class="author">Fixture author</span>
<a class="toc" href="chapters/index.html">Contents</a>
<img class="cover" src="../covers/42.jpg">
''');
        break;
      case '/entry/toc':
        _redirect(request.response, '/final/books/42/toc/index.html');
        break;
      case '/final/books/42/toc/index.html':
        request.response.write('''
<ul><li class="chapter"><a href="../text/one.html">Chapter one</a></li></ul>
<a class="next" href="page2.html">Next contents page</a>
''');
        break;
      case '/final/books/42/toc/page2.html':
        _redirect(request.response, '/final/books/42/toc/more/index.html');
        break;
      case '/final/books/42/toc/more/index.html':
        request.response.write('''
<ul><li class="chapter"><a href="../two.html">Chapter two</a></li></ul>
''');
        break;
      case '/entry/chapter':
        _redirect(request.response, '/final/books/42/text/one/page1.html');
        break;
      case '/final/books/42/text/one/page1.html':
        request.response.write('''
<div id="content"><p>First readable body.</p>
<img src="../images/one.jpg"><img data-src="images/two.png"></div>
<a class="next" href="page2.html">Next body page</a>
''');
        break;
      case '/final/books/42/text/one/page2.html':
        _redirect(request.response, '/final/books/42/text/one/parts/tail.html');
        break;
      case '/final/books/42/text/one/parts/tail.html':
        request.response.write('<div id="content">Last readable body.</div>');
        break;
      case '/entry/array':
        _redirect(request.response, '/final/arrays/start/index.html');
        break;
      case '/final/arrays/start/index.html':
        request.response.write('''
<img src="hero.jpg">
<a class="part" href="part-a.html">More one</a>
<a class="part" href="part-b.html">More two</a>
''');
        break;
      case '/final/arrays/start/part-a.html':
        _redirect(request.response, '/final/arrays/a/deep/index.html');
        break;
      case '/final/arrays/a/deep/index.html':
        request.response.write('<img src="../a.jpg">');
        break;
      case '/final/arrays/start/part-b.html':
        _redirect(request.response, '/final/arrays/b/index.html');
        break;
      case '/final/arrays/b/index.html':
        request.response.write('<img src="cover.jpg">');
        break;
      case '/alias/toc-one':
      case '/alias/toc-two':
        _redirect(request.response, '/final/alias/toc.html');
        break;
      case '/final/alias/toc.html':
        request.response.write('''
<ul><li class="chapter"><a href="chapter.html">Only chapter</a></li></ul>
<a class="next" href="/alias/toc-two">Next contents page</a>
''');
        break;
      case '/cycle/toc-a':
        request.response.write('''
<ul><li class="chapter"><a href="one.html">Cycle one</a></li></ul>
<a class="next" href="toc-b">Next contents page</a>
''');
        break;
      case '/cycle/toc-b':
        request.response.write('''
<ul><li class="chapter"><a href="two.html">Cycle two</a></li></ul>
<a class="next" href="toc-a">Cycle back to first page</a>
''');
        break;
      case '/login-alias/toc-one':
      case '/login-alias/toc-two':
        _redirect(request.response, '/final/login-alias/toc.html');
        break;
      case '/final/login-alias/toc.html':
        if (loginAliasResponses++ == 0) {
          request.response.write('''
<ul><li class="chapter"><a href="one.html">Partial new chapter</a></li></ul>
<a class="next" href="/login-alias/toc-two">Next contents page</a>
''');
        } else {
          request.response.write('<div>LOGIN_REQUIRED</div>');
        }
        break;
      case '/alias/body-one':
      case '/alias/body-two':
        _redirect(request.response, '/final/alias/body.html');
        break;
      case '/final/alias/body.html':
        request.response.write('''
<div id="content">Only readable body once.</div>
<a class="next" href="/alias/body-two">Next body page</a>
''');
        break;
      default:
        request.response.statusCode = HttpStatus.notFound;
        request.response.write('Unexpected fixture request');
    }
    await request.response.close();
  }
}

void _redirect(HttpResponse response, String path) {
  response.statusCode = HttpStatus.found;
  response.headers.set(HttpHeaders.locationHeader, path);
}

class _RequestProbe {
  final String path;
  final String method;
  final String body;

  const _RequestProbe({
    required this.path,
    required this.method,
    required this.body,
  });
}
