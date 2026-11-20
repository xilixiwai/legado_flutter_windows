import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/source_js_library.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
import 'package:legado_windows/data/dao/book_source_dao.dart';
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
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/utils/source_args_store.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_info_map_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';
import 'package:legado_windows/utils/source_login_script_runner.dart';
import 'package:legado_windows/utils/source_variable_store.dart';

void main() {
  final hasJsRuntime = _canRunJsRuntime();

  group('Source jsLib production request chains', () {
    late HttpServer server;
    late String baseUrl;
    late List<_RequestProbe> requests;
    late AppDatabase database;

    setUp(() async {
      SourceJsLibraryLoader.shared.resetForTesting();
      SourceCookieStore.replaceAll({});
      SourceCookieStore.clearPersistence();
      SourceLoginHeaderStore.replaceAll({});
      SourceArgsStore.replaceAll({});
      SourceInfoMapStore.replaceAll({});
      SourceVariableStore.replaceAll({});
      database = AppDatabase.forTesting(NativeDatabase.memory());
      final cacheDao = CacheDao(database);
      SourceArgsStore.attachCacheDao(cacheDao);
      SourceInfoMapStore.attachCacheDao(cacheDao);
      SourceVariableStore.attachDao(BookSourceDao(database));
      // Rule-state writeback is asynchronous. Every test must own a live DAO,
      // including tests that do not instantiate BookSourceProvider themselves.
      await database.select(database.caches).get();
      requests = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUrl = 'http://${server.address.host}:${server.port}';
      unawaited(_serve(server, baseUrl, requests));
    });

    tearDown(() async {
      SourceCookieStore.clearPersistence();
      SourceCookieStore.replaceAll({});
      SourceLoginHeaderStore.replaceAll({});
      SourceArgsStore.replaceAll({});
      SourceInfoMapStore.replaceAll({});
      SourceVariableStore.replaceAll({});
      SourceJsLibraryLoader.shared.resetForTesting();
      await server.close(force: true);
      await database.close();
    });

    test(
      'imports ordered URL libraries and carries helpers through discovery, details, TOC and content',
      () async {
        final provider = BookSourceProvider(database);
        addTearDown(provider.dispose);
        await provider.loadSources();

        final count = await provider.importFromJson(
          jsonEncode(_rawSource(baseUrl)),
        );
        expect(count, 1);
        final source = provider.allSources.single;
        expect(jsonDecode(source.jsLib!), {
          'first': '$baseUrl/library-a.js',
          'second': '$baseUrl/library-b.js',
        });
        expect(requests, isEmpty, reason: 'Import must not eagerly load jsLib');

        final discoveries = await WebBook.exploreBooks(source: source, page: 2);
        expect(discoveries, hasLength(1));
        expect(discoveries.single.name, 'LIB:Fixture Book');
        expect(discoveries.single.author, 'Fixture Author');
        expect(discoveries.single.bookUrl, '$baseUrl/book');
        expect(
          requests
              .singleWhere((item) => item.uri.path == '/discover')
              .uri
              .queryParameters['page'],
          '2',
        );

        final search = await WebBook.searchBook(
          source: source,
          keyword: 'novel',
        );
        expect(search, hasLength(1));
        expect(search.single.name, 'LIB:Fixture Book');
        expect(
          requests
              .singleWhere((item) => item.uri.path == '/search')
              .uri
              .queryParameters['key'],
          'novel',
        );

        final book = await BookInfoService.getBookInfoFromSearchBook(
          source: source,
          searchBook: discoveries.single,
        );
        expect(book, isNotNull);
        expect(book!.name, 'LIB:Fixture Book');
        expect(book.tocUrl, startsWith('@js:'));

        final cacheDao = CacheDao(database);
        final chapters = await BookChapterListService.getChapterList(
          source: source,
          book: book,
          cacheDao: cacheDao,
        );
        expect(chapters, hasLength(2));
        expect(chapters.first.title, 'LIB:Chapter 1:Imported fixture');
        expect(chapters.last.title, 'LIB:Chapter 2:Imported fixture');
        expect(chapters.first.url, startsWith('@js:'));
        final tocRequests = requests
            .where((item) => item.uri.path == '/toc')
            .toList();
        expect(tocRequests.map((item) => item.uri.queryParameters['page']), [
          '1',
          '2',
        ]);
        expect(tocRequests.first.uri.queryParameters['book'], book.name);

        final content = await BookContentService.getContent(
          source: source,
          book: book,
          chapter: chapters.first,
          cacheDao: cacheDao,
        );
        expect(content, 'LIB:Body 1');
        final chapterRequest = requests.singleWhere(
          (item) => item.uri.path == '/chapter/1',
        );
        expect(chapterRequest.uri.queryParameters['book'], book.name);
        expect(
          chapterRequest.uri.queryParameters['chapter'],
          chapters.first.title,
        );

        final reparsed = await BookContentService.reparseFromRawHtml(
          source: source,
          book: book,
          chapter: chapters.first,
          cacheDao: cacheDao,
        );
        expect(reparsed, 'LIB:Body 1 REMOVE');
        final payAction = await BookContentService.evaluatePayAction(
          source: source,
          book: book,
          chapter: chapters.first,
        );
        expect(payAction.isUrl, isTrue);
        expect(payAction.value, '$baseUrl/pay');

        final imageSource = source.copyWith(
          ruleContent: jsonEncode({
            'content':
                '@js:return \'<img src="\' + libraryUrl("/image/1.jpg",source.bookSourceName) + \'">\';',
          }),
        );
        final images = await BookContentService.getChapterImages(
          source: imageSource,
          book: book,
          chapter: chapters.first,
        );
        expect(images, ['$baseUrl/image/1.jpg']);

        final libraryRequests = requests
            .where((item) => item.uri.path.startsWith('/library-'))
            .toList();
        expect(libraryRequests.map((item) => item.uri.path), [
          '/library-a.js',
          '/library-b.js',
        ]);
        for (final request in requests.where(
          (item) => !item.uri.path.startsWith('/library-'),
        )) {
          expect(
            request.libraryHeader,
            'ready-1',
            reason: request.uri.toString(),
          );
          expect(
            request.sourceHeader,
            'Imported fixture',
            reason: request.uri.toString(),
          );
        }
      },
      skip: !hasJsRuntime ? 'Native JavaScript runtime unavailable' : false,
    );

    test(
      'keeps one library initialization across login HTTP replay',
      () async {
        final source = BookSource(
          bookSourceUrl: '$baseUrl/login-source',
          bookSourceName: 'Login fixture',
          jsLib: '''
var initializations = (typeof initializations === 'undefined' ? 0 : initializations) + 1;
function loginValue(value) {
  if (initializations !== 1) throw new Error('library replayed');
  return 'LIB:' + value;
}
''',
        );
        final savedHeaders = <String, String>{};
        final result = await SourceLoginScriptRunner.runForTest(
          source: source,
          loginInfo: const {'account': 'reader'},
          saveLoginHeader: (headers) async => savedHeaders.addAll(headers),
          script:
              '''
var token = java.ajax('$baseUrl/login-token');
source.putLoginHeader({'X-Login':loginValue(token)});
loginValue(source.bookSourceName + ':' + result.account);
''',
        );
        expect(result.requestCount, 1);
        expect(result.value, 'LIB:Login fixture:reader');
        expect(savedHeaders['X-Login'], 'LIB:token-1');
        expect(requests.map((item) => item.uri.path), ['/login-token']);
      },
      skip: !hasJsRuntime ? 'Native JavaScript runtime unavailable' : false,
    );

    test(
      'fails production requests instead of silently ignoring a broken library',
      () async {
        final plainRules = jsonEncode({
          'bookList': '.book',
          'name': 'a@text',
          'bookUrl': 'a@href',
        });
        BookSource sourceFor(
          String name, {
          String? exploreUrl,
          String? header,
          String? loginCheckJs,
          String? jsLib = 'throw new Error("broken library fixture");',
        }) => BookSource(
          bookSourceUrl: '$baseUrl/failure-$name',
          bookSourceName: name,
          jsLib: jsLib,
          exploreUrl: exploreUrl ?? '$baseUrl/discover',
          header: header,
          loginCheckJs: loginCheckJs,
          ruleExplore: plainRules,
          ruleBookInfo: jsonEncode({'name': 'h1@text'}),
        );

        final cases = <(BookSource, int)>[
          (
            sourceFor(
              'url',
              exploreUrl:
                  '$baseUrl/discover,${jsonEncode({'js': 'return result;'})}',
            ),
            0,
          ),
          (sourceFor('header', header: '@js:return "{}";'), 0),
          (sourceFor('login-check', loginCheckJs: 'true;'), 1),
          (
            sourceFor(
              'body-js',
              exploreUrl:
                  '$baseUrl/discover,${jsonEncode({'bodyJs': 'result;'})}',
            ),
            1,
          ),
        ];
        for (final (source, requestCount) in cases) {
          final previousRequests = requests.length;
          expect(
            await WebBook.exploreBooks(source: source),
            isEmpty,
            reason: '${source.bookSourceName} must not fall back without jsLib',
          );
          expect(
            requests.length - previousRequests,
            requestCount,
            reason: source.bookSourceName,
          );
        }

        final previousRequests = requests.length;
        expect(
          await BookInfoService.getBookInfo(
            source: sourceFor('analyze-url-body-js'),
            bookUrl: '$baseUrl/book,${jsonEncode({'bodyJs': 'result;'})}',
          ),
          isNull,
          reason: 'AnalyzeUrl must not turn a library failure into valid HTML',
        );
        expect(requests.length - previousRequests, 1);
        expect(requests.last.uri.path, '/book');

        // Existing ordinary-rule errors retain their established fallbacks.
        const ordinaryError = 'throw new TypeError("ordinary rule fixture");';
        final ordinary = sourceFor(
          'ordinary-errors',
          jsLib: null,
          exploreUrl:
              '$baseUrl/discover,${jsonEncode({'js': ordinaryError, 'bodyJs': ordinaryError})}',
          header: '@js:$ordinaryError',
          loginCheckJs: ordinaryError,
        );
        expect(await WebBook.exploreBooks(source: ordinary), hasLength(1));
      },
      skip: !hasJsRuntime ? 'Native JavaScript runtime unavailable' : false,
    );

    test(
      'late first JS failures never return or cache partial TOCs',
      () async {
        final cacheDao = CacheDao(database);
        final cases = <(String, Map<String, String>, int)>[
          ('pre-update', {'preUpdateJs': 'true;'}, 0),
          ('chapter-field', {'chapterUrl': 'a@data-id@js:return result;'}, 1),
          ('format', {'formatJs': 'return title;'}, 1),
          ('next-toc', {'nextTocUrl': '@js:return "";'}, 1),
        ];
        for (final (name, rules, expectedRequests) in cases) {
          final source = BookSource(
            bookSourceUrl: '$baseUrl/late-toc-$name',
            bookSourceName: name,
            jsLib: 'throw new Error("late TOC library failure");',
            ruleToc: jsonEncode({
              'chapterList': '#chapters li',
              'chapterName': 'a@text',
              'chapterUrl': 'a@data-id',
              ...rules,
            }),
          );
          final book = Book(
            bookUrl: '$baseUrl/toc-book-$name',
            tocUrl: '$baseUrl/toc?page=1',
            origin: source.bookSourceUrl,
          );
          final previousRequests = requests.length;
          expect(
            await BookChapterListService.getChapterList(
              source: source,
              book: book,
              cacheDao: cacheDao,
              forceRefresh: true,
            ),
            isEmpty,
            reason: name,
          );
          expect(
            requests.length - previousRequests,
            expectedRequests,
            reason: name,
          );
          expect(
            BookChapterListService.getCachedChapters(
              book.bookUrl,
              cacheDao: cacheDao,
            ),
            isNull,
            reason: '$name must not publish partial memory cache',
          );
          expect(
            await cacheDao.getCacheByKey(
              BookChapterListService.tocCacheKey(book.bookUrl),
            ),
            isNull,
            reason: '$name must not persist partial TOC cache',
          );

          // Identical HTML and rules remain valid without the broken library.
          expect(
            await BookChapterListService.getChapterList(
              source: source.copyWith(jsLib: null),
              book: book,
              cacheDao: cacheDao,
              forceRefresh: true,
            ),
            hasLength(1),
            reason: name,
          );
        }
      },
      skip: !hasJsRuntime ? 'Native JavaScript runtime unavailable' : false,
    );

    test(
      'late title and next-content library failures never cache partial content',
      () async {
        final cacheDao = CacheDao(database);
        for (final field in ['title', 'nextContentUrl']) {
          final source = BookSource(
            bookSourceUrl: '$baseUrl/late-content-$field',
            bookSourceName: field,
            jsLib: 'throw new Error("late content library failure");',
            ruleContent: jsonEncode({
              'content': '#content@text',
              field: '@js:return "";',
            }),
          );
          final book = Book(
            bookUrl: '$baseUrl/content-book-$field',
            origin: source.bookSourceUrl,
          );
          final chapter = BookChapter(
            url: '$baseUrl/chapter/1',
            baseUrl: baseUrl,
            bookUrl: book.bookUrl,
            index: 0,
          );
          final previousRequests = requests.length;
          expect(
            await BookContentService.getContent(
              source: source,
              book: book,
              chapter: chapter,
              cacheDao: cacheDao,
              forceRefresh: true,
            ),
            isNull,
            reason: field,
          );
          expect(requests.length - previousRequests, 1, reason: field);
          for (final key in [
            BookContentService.contentCacheKey(book.bookUrl, chapter.url),
            BookContentService.rawHtmlCacheKey(book.bookUrl, chapter.url),
          ]) {
            expect(
              await cacheDao.getCacheByKey(key),
              isNull,
              reason: '$field must not persist partial content/raw cache',
            );
          }
          expect(
            await BookContentService.getContent(
              source: source.copyWith(jsLib: null),
              book: book,
              chapter: chapter,
              cacheDao: cacheDao,
              forceRefresh: true,
            ),
            'Body 1 REMOVE',
            reason: field,
          );
        }
      },
      skip: !hasJsRuntime ? 'Native JavaScript runtime unavailable' : false,
    );

    test(
      'does not leak an outer library into an ordinary source request',
      () async {
        final source = BookSource(
          bookSourceUrl: '$baseUrl/plain-source',
          bookSourceName: 'Plain fixture',
          exploreUrl: '$baseUrl/discover',
          header: '{"X-Source":"plain"}',
          ruleExplore: jsonEncode({
            'bookList': '.book',
            'name':
                'a@text@js:return typeof libraryOnly === "undefined" ? result : "leaked";',
            'bookUrl': 'a@href',
          }),
        );
        final books = await SourceJsLibrary.run(
          sourceKey: '$baseUrl/outer-source',
          jsLib: 'function libraryOnly() { return "private"; }',
          action: () async {
            final runtime = JsRuntime.acquire();
            try {
              expect(runtime.evaluateWithContext('libraryOnly()'), 'private');
            } finally {
              JsRuntime.release(runtime);
            }
            return WebBook.exploreBooks(source: source);
          },
        );
        expect(books, hasLength(1));
        expect(books.single.name, 'Fixture Book');
        expect(requests.single.sourceHeader, 'plain');
        expect(requests.single.libraryHeader, isNull);
      },
      skip: !hasJsRuntime ? 'Native JavaScript runtime unavailable' : false,
    );
  });
}

Map<String, Object?> _rawSource(String baseUrl) => {
  'bookSourceUrl': '$baseUrl/source',
  'bookSourceName': 'Imported fixture',
  'jsLib': {
    'first': '$baseUrl/library-a.js',
    'second': '$baseUrl/library-b.js',
  },
  'header':
      '@js:return JSON.stringify({"X-Library":libraryStatus(),"X-Source":source.bookSourceName});',
  'loginCheckJs':
      'libraryStatus() === "ready-1" && source.bookSourceName === "Imported fixture"',
  'searchUrl':
      '@js:return libraryUrl("/search?key="+key,source.bookSourceName);',
  'exploreUrl':
      '@js:return libraryUrl("/discover?page="+page,source.bookSourceName);',
  'ruleExplore': {
    'bookList':
        '@js:return checkedItems(java.getElements(".book"),source.bookSourceName);',
    'name': 'a@text@js:return decorated(result);',
    'author': '.author@text',
    'bookUrl': 'a@href@js:return libraryUrl(result,source.bookSourceName);',
  },
  'ruleSearch': {
    'bookList': '.book',
    'name': 'a@text@js:return decorated(result);',
    'author': '.author@text',
    'bookUrl': 'a@href@js:return libraryUrl(result,source.bookSourceName);',
  },
  'ruleBookInfo': {
    'name': 'h1@text@js:return decorated(result);',
    'author': '.author@text',
    'tocUrl': '@js:return tocRuleUrl(source.bookSourceName);',
  },
  'ruleToc': {
    'chapterList':
        '@js:return checkedItems(java.getElements("#chapters li"),source.bookSourceName);',
    'chapterName':
        'a@text@js:return decorated(result)+":"+source.bookSourceName;',
    'chapterUrl':
        'a@data-id@js:return chapterRuleUrl(result,source.bookSourceName);',
    'preUpdateJs': 'libraryStatus();',
    'formatJs': 'return checkedTitle(title,source.bookSourceName);',
    'nextTocUrl':
        '@js:return nextToc(content,source.bookSourceName,book.name);',
  },
  'ruleContent': {
    'content': '#content@text@js:return decorated(result);',
    'replaceRegex':
        '@js:return cleanText(result,source.bookSourceName,book.name,chapter.title);',
    'payAction': 'return libraryUrl("/pay",source.bookSourceName);',
  },
};

Future<void> _serve(
  HttpServer server,
  String baseUrl,
  List<_RequestProbe> requests,
) async {
  await for (final request in server) {
    requests.add(
      _RequestProbe(
        request.uri,
        request.headers.value('X-Library'),
        request.headers.value('X-Source'),
      ),
    );
    final response = request.response;
    response.headers.contentType = ContentType.html;
    switch (request.uri.path) {
      case '/library-a.js':
        response.headers.contentType = ContentType('application', 'javascript');
        response.write('''
var initializations = (typeof initializations === 'undefined' ? 0 : initializations) + 1;
function libraryStatus() {
  if (initializations !== 1) throw new Error('library reinitialized');
  return 'ready-' + initializations;
}
function decorated(value) { libraryStatus(); return 'LIB:' + value; }
function assertSource(name) {
  libraryStatus();
  if (name !== 'Imported fixture') throw new Error('source context missing');
}
function libraryUrl(path, name) { assertSource(name); return '$baseUrl' + path; }
''');
        break;
      case '/library-b.js':
        response.headers.contentType = ContentType('application', 'javascript');
        response.write('''
var dependency = decorated('dependency');
if (dependency !== 'LIB:dependency') throw new Error('library order');
function checkedItems(items, name) { assertSource(name); return items; }
function checkedTitle(title, name) { assertSource(name); return title; }
function tocRuleUrl(name) {
  assertSource(name);
  return '@js:return libraryUrl("/toc?page=1",source.bookSourceName)+"&book="+encodeURIComponent(book.name);';
}
function chapterRuleUrl(id, name) {
  assertSource(name);
  return '@js:return libraryUrl("/chapter/' + id + '",source.bookSourceName)+"?book="+encodeURIComponent(book.name)+"&chapter="+encodeURIComponent(chapter.title);';
}
function nextToc(html, name, bookName) {
  assertSource(name);
  if (bookName !== 'LIB:Fixture Book') throw new Error('book context missing');
  return html.indexOf('data-page="1"') >= 0 ? libraryUrl('/toc?page=2',name) : '';
}
function cleanText(text, name, bookName, title) {
  assertSource(name);
  if (bookName !== 'LIB:Fixture Book' || title !== 'LIB:Chapter 1:Imported fixture') throw new Error('reading context missing');
  return String(text).replace(' REMOVE','');
}
''');
        break;
      case '/discover':
      case '/search':
        response.write(
          '<article class="book"><a href="/book">Fixture Book</a><span class="author">Fixture Author</span></article>',
        );
        break;
      case '/book':
        response.write(
          '<h1>Fixture Book</h1><span class="author">Fixture Author</span>',
        );
        break;
      case '/toc':
        final page = request.uri.queryParameters['page'] ?? '1';
        response.write(
          '<div data-page="$page"><ul id="chapters"><li><a data-id="$page">Chapter $page</a></li></ul></div>',
        );
        break;
      case '/chapter/1':
        response.write('<div id="content">Body 1 REMOVE</div>');
        break;
      case '/login-token':
        response.write('token-1');
        break;
      default:
        response.statusCode = HttpStatus.notFound;
        break;
    }
    await response.close();
  }
}

bool _canRunJsRuntime() {
  JsRuntime? runtime;
  try {
    runtime = JsRuntime.acquire();
    return runtime.evaluate('1 + 1')?.toString() == '2';
  } catch (_) {
    return false;
  } finally {
    if (runtime != null) JsRuntime.release(runtime);
  }
}

class _RequestProbe {
  final Uri uri;
  final String? libraryHeader;
  final String? sourceHeader;

  const _RequestProbe(this.uri, this.libraryHeader, this.sourceHeader);
}
