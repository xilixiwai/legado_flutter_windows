import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/book_content.dart';
import 'package:legado_windows/model/book_info.dart';
import 'package:legado_windows/model/web_book.dart';

void main() {
  late HttpServer server;
  late String base;
  late List<String> requests;

  setUp(() async {
    requests = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    unawaited(() async {
      await for (final request in server) {
        final path = request.uri.path;
        requests.add(path);
        request.response.headers.contentType = ContentType.html;
        if (path.startsWith('/entry/')) {
          request.response
            ..statusCode = HttpStatus.found
            ..headers.set('location', path.replaceFirst('/entry/', '/final/'));
        } else if (path == '/final/list') {
          request.response.write(
            '<article><h2>List book</h2>'
            '<a href="book">book</a><a href="./book">duplicate</a></article>',
          );
        } else if (path == '/final/toc') {
          request.response.write(
            '<li><a href="c1">Chapter One</a></li>'
            '<a class="next" href="toc2">Next</a>'
            '<a class="next" href="./toc2">Duplicate</a>',
          );
        } else if (path == '/final/toc2') {
          request.response.write(
            '<li><a href="c2">Chapter Two</a></li>'
            '<a class="next" href="toc">Cycle</a>'
            '<a class="next" href="./toc">Duplicate</a>',
          );
        } else if (path == '/final/body') {
          request.response.write(
            '<div id="content">First readable page.</div>'
            '<a class="next" href="body2">Next</a>'
            '<a class="next" href="./body2">Duplicate</a>',
          );
        } else if (path == '/final/body2') {
          request.response.write(
            '<div id="content">Second readable page.</div>'
            '<a class="next" href=" ">End</a>',
          );
        } else if (path == '/final/files') {
          request.response.write(
            '<h1>File book</h1><a href="one.txt">One</a>'
            '<a href="./one.txt">Duplicate</a><a href=" ">Blank</a>'
            '<a href="two.epub">Two</a>',
          );
        } else {
          request.response.statusCode = HttpStatus.notFound;
        }
        await request.response.close();
      }
    }());
  });

  tearDown(() async => server.close(force: true));

  const singleUrl =
      '@js:var urls=java.getStringList("a@href", true); '
      'return urls.length===1 ? urls[0] : "";';
  const nextUrl =
      '@js:var urls=java.getStringList("a.next@href", true); '
      'return urls.length===1 ? urls[0] : "";';

  test(
    'search and explore scripts consume deduplicated final-page URL lists',
    () async {
      final source = BookSource(
        bookSourceUrl: '$base/source/',
        searchUrl: '$base/entry/list',
        exploreUrl: '$base/entry/list',
        ruleSearch: jsonEncode({
          'bookList': 'article',
          'name': 'h2@text',
          'bookUrl': singleUrl,
        }),
        ruleExplore: jsonEncode({
          'bookList': 'article',
          'name': 'h2@text',
          'bookUrl': singleUrl,
        }),
      );
      final search = await WebBook.searchBook(source: source, keyword: 'book');
      final explore = await WebBook.exploreBooks(source: source);
      for (final books in [search, explore]) {
        expect(books, hasLength(1));
        expect(books.single.name, 'List book');
        expect(books.single.bookUrl, '$base/final/book');
      }
      expect(requests, [
        '/entry/list',
        '/final/list',
        '/entry/list',
        '/final/list',
      ]);
    },
  );

  test(
    'TOC URL list bridge reaches second page and stops a duplicate cycle',
    () async {
      final source = BookSource(
        bookSourceUrl: '$base/source/',
        ruleToc: jsonEncode({
          'chapterList': 'li',
          'chapterName': 'a@text',
          'chapterUrl': 'a@href',
          'nextTocUrl': nextUrl,
        }),
      );
      final chapters = await BookChapterListService.getChapterList(
        source: source,
        book: Book(bookUrl: '$base/book', tocUrl: '$base/entry/toc'),
        forceRefresh: true,
      );
      expect(chapters.map((chapter) => chapter.title), [
        'Chapter One',
        'Chapter Two',
      ]);
      expect(chapters.map((chapter) => chapter.url), [
        '$base/final/c1',
        '$base/final/c2',
      ]);
      expect(requests, ['/entry/toc', '/final/toc', '/final/toc2']);
    },
  );

  test(
    'body URL list bridge follows deduplicated next page and terminates on blank',
    () async {
      final source = BookSource(
        bookSourceUrl: '$base/source/',
        ruleContent: jsonEncode({
          'content': '#content@html',
          'nextContentUrl': nextUrl,
        }),
      );
      final content = await BookContentService.getContent(
        source: source,
        book: Book(bookUrl: '$base/book'),
        chapter: BookChapter(
          url: '$base/entry/body',
          title: 'One',
          index: 0,
          baseUrl: base,
          bookUrl: '$base/book',
        ),
        forceRefresh: true,
      );
      expect(content, 'First readable page.\n\nSecond readable page.');
      expect(requests, ['/entry/body', '/final/body', '/final/body2']);
    },
  );

  test(
    'file download list resolves redirects deduplicates and filters blanks',
    () async {
      final source = BookSource(
        bookSourceUrl: '$base/source/',
        bookSourceType: 3,
        ruleBookInfo: jsonEncode({'name': 'h1@text', 'downloadUrls': 'a@href'}),
      );
      final book = await BookInfoService.getBookInfo(
        source: source,
        bookUrl: '$base/entry/files',
      );
      expect(book, isNotNull);
      expect(book!.downloadUrls, [
        '$base/final/one.txt',
        '$base/final/two.epub',
      ]);
      expect(requests, ['/entry/files', '/final/files']);
    },
  );

  for (final downloadRule in [
    r'{{"one.txt\ntwo.epub"}}',
    '@put:{"files":"a@href"}@get:{files}',
    '@put:${jsonEncode({'files': r'{{"one.txt\ntwo.epub"}}'})}@get:{files}',
    '@put:${jsonEncode({'files': r'@js:return "one.txt\ntwo.epub";'})}@get:{files}',
    '@put:${jsonEncode({'files': r'<js>return "one.txt\ntwo.epub";</js>'})}@get:{files}',
    'a@href<js>result.map(function(url) { return url.trim(); });</js>',
  ]) {
    test('file download consumer accepts value stage: $downloadRule', () async {
      final book = await BookInfoService.getBookInfo(
        source: BookSource(
          bookSourceUrl: '$base/source/',
          bookSourceType: 3,
          ruleBookInfo: jsonEncode({
            'name': 'h1@text',
            'downloadUrls': downloadRule,
          }),
        ),
        bookUrl: '$base/entry/files',
      );
      expect(book!.downloadUrls, [
        '$base/final/one.txt',
        '$base/final/two.epub',
      ]);
      expect(requests, ['/entry/files', '/final/files']);
    });
  }

  test(
    'search and explore consume object list with callback completion',
    () async {
      final fields = jsonEncode({
        'bookList':
            '<js>[{name:"Object book", meta:{path:"book"}}]'
            '.map(function(item) { item.name += "!"; return item; });</js>',
        'name': 'name',
        'bookUrl': r'$.meta.path',
      });
      final source = BookSource(
        bookSourceUrl: '$base/source/',
        searchUrl: '$base/entry/list',
        exploreUrl: '$base/entry/list',
        ruleSearch: fields,
        ruleExplore: fields,
      );
      for (final books in [
        await WebBook.searchBook(source: source, keyword: 'book'),
        await WebBook.exploreBooks(source: source),
      ]) {
        expect(books, hasLength(1));
        expect(books.single.name, 'Object book!');
        expect(books.single.bookUrl, '$base/final/book');
      }
      expect(requests, [
        '/entry/list',
        '/final/list',
        '/entry/list',
        '/final/list',
      ]);
    },
  );

  test('search and explore fields consume nested put templates and JS', () async {
    final fields = jsonEncode({
      'bookList': 'article',
      'name':
          '@put:${jsonEncode({'title': '<js>return {name:"Nested book"}.name;</js>'})}@get:{title}',
      'bookUrl': '@put:${jsonEncode({'path': '{{"book"}}'})}@get:{path}',
    });
    final source = BookSource(
      bookSourceUrl: '$base/source/',
      searchUrl: '$base/entry/list',
      exploreUrl: '$base/entry/list',
      ruleSearch: fields,
      ruleExplore: fields,
    );
    for (final books in [
      await WebBook.searchBook(source: source, keyword: 'book'),
      await WebBook.exploreBooks(source: source),
    ]) {
      expect(books, hasLength(1));
      expect(books.single.name, 'Nested book');
      expect(books.single.bookUrl, '$base/final/book');
    }
    expect(requests, [
      '/entry/list',
      '/final/list',
      '/entry/list',
      '/final/list',
    ]);
  });
}
