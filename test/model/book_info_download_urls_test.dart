import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart' hide BookSource;
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/book_info.dart';
import 'package:legado_windows/providers/book_detail_provider.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/utils/source_type_utils.dart';

void main() {
  late AppDatabase database;
  late BookSourceProvider sourceProvider;
  late HttpServer server;
  late String baseUrl;
  final requests = <String>[];

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    sourceProvider = BookSourceProvider(database);
    await sourceProvider.loadSources();
    requests.clear();

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://${server.address.host}:${server.port}';
    unawaited(() async {
      await for (final request in server) {
        requests.add(request.uri.path);
        if (request.uri.path == '/entry') {
          request.response
            ..statusCode = HttpStatus.found
            ..headers.set('location', '/moved/detail');
          await request.response.close();
          continue;
        }
        request.response
          ..headers.contentType = ContentType.html
          ..write('''
            <html><body>
              <h1>文件型书籍</h1>
              <div class="author">本地作者</div>
              <a class="file" href="/files/book.txt">TXT</a>
              <a class="file" href="/files/book.epub">EPUB</a>
              <a class="relative" href="book.txt">relative file</a>
            </body></html>
          ''');
        await request.response.close();
      }
    }());
  });

  tearDown(() async {
    await server.close(force: true);
    sourceProvider.dispose();
    await database.close();
  });

  test(
    'file source detail resolves downloadUrls as files, not an extra variable',
    () async {
      final sourceUrl = '$baseUrl/source/';
      expect(
        await sourceProvider.importFromJson(
          jsonEncode({
            'bookSourceUrl': sourceUrl,
            'bookSourceName': '文件型测试源',
            'bookSourceType': 3,
            'ruleBookInfo': {
              'name': 'h1@text',
              'author': '.author@text',
              'downloadUrls': 'a.file@href',
            },
          }),
        ),
        1,
      );

      final source = sourceProvider.allSources.single;
      expect(
        source.bookInfoRule?.toJson()['downloadUrls'],
        'a.file@href',
        reason: 'BookInfoRule JSON/DAO round-trip must preserve this rule',
      );

      final book = await BookInfoService.getBookInfoFromSearchBook(
        source: source,
        searchBook: SearchBook(
          bookUrl: '$baseUrl/detail',
          origin: sourceUrl,
          originName: source.bookSourceName,
          name: '文件型书籍',
          author: '本地作者',
        ),
      );

      expect(book, isNotNull);
      expect(
        book!.type,
        SourceTypeUtils.bookTypeText | SourceTypeUtils.bookTypeWebFile,
      );
      expect(book.tocUrl, isEmpty);
      expect(book.variable, isNull);
      expect(book.downloadUrls, [
        '$baseUrl/files/book.txt',
        '$baseUrl/files/book.epub',
      ]);
      expect(requests, ['/detail']);
    },
  );

  test(
    'missing or blank file rule fails without a normal-book fallback',
    () async {
      for (final value in <String?>[null, '', '   ', '.missing@href']) {
        final source = BookSource(
          bookSourceUrl: '$baseUrl/source',
          bookSourceType: 3,
          ruleBookInfo: jsonEncode({'name': 'h1@text', 'downloadUrls': ?value}),
        );
        final detail = BookDetailProvider(database);
        await detail.loadBookInfo(
          source: source,
          searchBook: SearchBook(
            bookUrl: '$baseUrl/detail',
            origin: source.bookSourceUrl,
          ),
        );
        expect(detail.book, isNull);
        expect(detail.errorMessage, contains('下载链接'));
        expect(detail.isInBookshelf, isFalse);
        detail.dispose();
      }
    },
  );

  test(
    'ordinary source ignores downloadUrls and retains its catalog',
    () async {
      final source = BookSource(
        bookSourceUrl: '$baseUrl/source',
        ruleBookInfo: jsonEncode({
          'name': 'h1@text',
          'tocUrl': 'a.file@href',
          'downloadUrls': 'a.file@href',
        }),
      );
      final book = await BookInfoService.getBookInfo(
        source: source,
        bookUrl: '$baseUrl/detail',
      );
      expect(book, isNotNull);
      expect(book!.tocUrl, contains('$baseUrl/files/book.txt'));
      expect(book.downloadUrls, isNull);
      expect(book.variable, isNull);
    },
  );

  test('file links are transient and survive detail copyWith', () async {
    final source = BookSource(
      bookSourceUrl: '$baseUrl/source',
      bookSourceType: 3,
      ruleBookInfo: jsonEncode({
        'name': 'h1@text',
        'downloadUrls': 'a.file@href',
      }),
    );
    final book = await BookInfoService.getBookInfo(
      source: source,
      bookUrl: '$baseUrl/detail',
    );
    expect(book!.copyWith(durChapterPos: 7).downloadUrls, book.downloadUrls);
    expect(book.toJson(), isNot(contains('downloadUrls')));
  });

  test('download links use the effective redirected detail address', () async {
    final source = BookSource(
      bookSourceUrl: '$baseUrl/source',
      bookSourceType: 3,
      ruleBookInfo: jsonEncode({
        'name': 'h1@text',
        'downloadUrls': 'a.relative@href',
      }),
    );
    final book = await BookInfoService.getBookInfo(
      source: source,
      bookUrl: '$baseUrl/entry',
    );
    expect(book!.bookUrl, '$baseUrl/entry');
    expect(book.downloadUrls, ['$baseUrl/moved/book.txt']);
    expect(requests, ['/entry', '/moved/detail']);
  });
}
