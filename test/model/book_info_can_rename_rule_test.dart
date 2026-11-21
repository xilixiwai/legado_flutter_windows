import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart' hide BookSource;
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/model/book_info.dart';
import 'package:legado_windows/providers/book_detail_provider.dart';
import 'package:legado_windows/providers/book_source_provider.dart';

void main() {
  late AppDatabase database;
  late BookSourceProvider sourceProvider;
  late HttpServer server;
  late String baseUrl;
  late List<String> requests;
  var detailName = '详情书名一';
  var detailAuthor = '详情作者一';

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    sourceProvider = BookSourceProvider(database);
    await sourceProvider.loadSources();
    requests = [];
    detailName = '详情书名一';
    detailAuthor = '详情作者一';

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://${server.address.host}:${server.port}';
    unawaited(() async {
      await for (final request in server) {
        requests.add(request.uri.path);
        request.response
          ..headers.contentType = ContentType.html
          ..write('''
            <html><body>
              <h1>$detailName</h1>
              <div class="author">$detailAuthor</div>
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

  Future<BookSource> sourceFor(String id, {String? canReName}) async {
    final sourceUrl = '$baseUrl/$id/';
    final rule = <String, dynamic>{
      'name': 'h1@text',
      'author': '.author@text',
      if (canReName != null) 'canReName': canReName,
    };
    expect(
      await sourceProvider.importFromJson(
        jsonEncode({
          'bookSourceUrl': sourceUrl,
          'bookSourceName': 'canReName 回归源 $id',
          'ruleBookInfo': rule,
        }),
      ),
      1,
    );
    final source = sourceProvider.allSources.singleWhere(
      (item) => item.bookSourceUrl == sourceUrl,
    );
    expect(source.bookInfoRule?.canReName, canReName);
    return source;
  }

  SearchBook searchBook(
    BookSource source, {
    String name = '搜索书名',
    String author = '搜索作者',
  }) {
    return SearchBook(
      bookUrl:
          '$baseUrl/detail/${Uri.parse(source.bookSourceUrl).pathSegments[0]}',
      origin: source.bookSourceUrl,
      originName: source.bookSourceName,
      name: name,
      author: author,
    );
  }

  test(
    'missing, blank, and whitespace canReName preserve imported identity',
    () async {
      for (final (index, value) in <(int, String?)>[
        (0, null),
        (1, ''),
        (2, '   '),
      ]) {
        final source = await sourceFor('preserve-$index', canReName: value);
        final book = await BookInfoService.getBookInfoFromSearchBook(
          source: source,
          searchBook: searchBook(source),
        );

        expect(book, isNotNull);
        expect(book!.name, '搜索书名');
        expect(book.author, '搜索作者');
        expect(book.origin, source.bookSourceUrl);
        expect(book.bookUrl, contains('/detail/'));
        expect(book.variable, isNull);
      }
      expect(requests, hasLength(3));
    },
  );

  test(
    'any nonblank canReName value allows detail identity to replace search result',
    () async {
      final source = await sourceFor('allow', canReName: 'false');
      final book = await BookInfoService.getBookInfoFromSearchBook(
        source: source,
        searchBook: searchBook(source),
      );

      expect(book, isNotNull);
      expect(book!.name, '详情书名一');
      expect(book.author, '详情作者一');
      expect(
        book.variable,
        isNull,
        reason: 'canReName is a gate, not a rule variable',
      );
      expect(requests, hasLength(1));
    },
  );

  test(
    'blank canReName still fills missing identity from detail rules',
    () async {
      final source = await sourceFor('empty-identity');
      final book = await BookInfoService.getBookInfoFromSearchBook(
        source: source,
        searchBook: searchBook(source, name: '', author: ''),
      );

      expect(book, isNotNull);
      expect(book!.name, '详情书名一');
      expect(book.author, '详情作者一');
      expect(requests, hasLength(1));
    },
  );

  test(
    'caller can disable identity replacement even when the source enables it',
    () async {
      final source = await sourceFor('caller-blocks', canReName: 'enabled');
      final book = await BookInfoService.getBookInfoFromSearchBook(
        source: source,
        searchBook: searchBook(source),
        canReName: false,
      );

      expect(book, isNotNull);
      expect(book!.name, '搜索书名');
      expect(book.author, '搜索作者');
      expect(requests, hasLength(1));
    },
  );

  test(
    'enabled gate keeps existing identity when extracted fields are invalid',
    () async {
      final source = await sourceFor('invalid-detail', canReName: 'enabled');
      final detailProvider = BookDetailProvider(database);
      addTearDown(detailProvider.dispose);
      await detailProvider.loadBookInfo(
        source: source,
        searchBook: searchBook(source),
      );
      expect(detailProvider.book!.name, '详情书名一');
      expect(detailProvider.book!.author, '详情作者一');

      detailName = 'x';
      detailAuthor = '首页';
      await detailProvider.refreshBookInfo();

      expect(detailProvider.book!.name, '详情书名一');
      expect(detailProvider.book!.author, '详情作者一');
      expect(requests, hasLength(2));
    },
  );

  test(
    'detail refresh preserves identity unless the imported gate is enabled',
    () async {
      for (final (index, canReName) in <(int, String?)>[
        (0, null),
        (1, ''),
        (2, '   '),
        (3, 'enabled'),
      ]) {
        final source = await sourceFor('refresh-$index', canReName: canReName);
        detailName = '详情书名一';
        detailAuthor = '详情作者一';
        final detailProvider = BookDetailProvider(database);
        addTearDown(detailProvider.dispose);
        await detailProvider.loadBookInfo(
          source: source,
          searchBook: searchBook(source),
        );
        expect(detailProvider.book, isNotNull);
        final nameAfterFirstLoad = canReName?.trim().isNotEmpty == true
            ? '详情书名一'
            : '搜索书名';
        final authorAfterFirstLoad = canReName?.trim().isNotEmpty == true
            ? '详情作者一'
            : '搜索作者';
        expect(detailProvider.book!.name, nameAfterFirstLoad);
        expect(detailProvider.book!.author, authorAfterFirstLoad);

        detailName = '详情书名二';
        detailAuthor = '详情作者二';
        await detailProvider.refreshBookInfo();

        final canRenameExistingIdentity = canReName?.trim().isNotEmpty == true;
        expect(
          detailProvider.book!.name,
          canRenameExistingIdentity ? '详情书名二' : '搜索书名',
        );
        expect(
          detailProvider.book!.author,
          canRenameExistingIdentity ? '详情作者二' : '搜索作者',
        );
      }
      expect(requests, hasLength(8));
    },
  );
}
