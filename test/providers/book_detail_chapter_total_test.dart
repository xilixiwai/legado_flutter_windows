import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    show AppDatabase;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/providers/book_detail_provider.dart';

void main() {
  late AppDatabase database;
  late BookDetailProvider provider;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    provider = BookDetailProvider(database);
  });

  tearDown(() async {
    provider.dispose();
    await database.close();
  });

  test(
    'setBook metadata merge preserves reliable total and reading coordinates',
    () {
      const original = Book(
        bookUrl: 'https://detail-total.example/book',
        name: '旧名称',
        totalChapterNum: 300,
        durChapterIndex: 42,
        durChapterPos: 3,
        durChapterTitle: '当前章节',
        durChapterTime: 12345,
      );
      provider.setBook(original);
      provider.setBook(
        const Book(bookUrl: 'https://detail-total.example/book', name: '新名称'),
      );

      expect(provider.book!.name, '新名称');
      expect(provider.book!.totalChapterNum, 300);
      expect(provider.book!.durChapterIndex, 42);
      expect(provider.book!.durChapterPos, 3);
      expect(provider.book!.durChapterTitle, '当前章节');
      expect(provider.book!.durChapterTime, 12345);

      provider.setBook(
        const Book(bookUrl: 'https://detail-total.example/other'),
      );
      expect(provider.book!.totalChapterNum, 0, reason: '不把前一本书的总数带到新书');
    },
  );

  for (final useSearch in [false, true]) {
    test(
      'detail ${useSearch ? 'search' : 'URL'} load and refresh keep cached total',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        final base = 'http://${server.address.host}:${server.port}';
        unawaited(() async {
          await for (final request in server) {
            request.response.headers.contentType = ContentType.html;
            request.response.write('''
            <h1>网络详情名称</h1><p class="author">作者</p>
            <p class="intro">更新简介</p>
          ''');
            await request.response.close();
          }
        }());
        final source = BookSource(
          bookSourceUrl: base,
          ruleBookInfo: jsonEncode({
            'name': 'h1@text',
            'author': '.author@text',
            'intro': '.intro@text',
            'canReName': 'true',
          }),
        );
        final original = Book(
          bookUrl: '$base/book',
          name: '本机名称',
          totalChapterNum: 300,
          durChapterIndex: 42,
          durChapterPos: 3,
          durChapterTitle: '当前章节',
          durChapterTime: 12345,
        );
        await BookDao(database).insertOrUpdateEntity(original);
        provider.setBook(original);
        if (useSearch) {
          await provider.loadBookInfo(
            searchBook: SearchBook(
              bookUrl: original.bookUrl,
              origin: base,
              name: original.name,
            ),
            source: source,
          );
        } else {
          await provider.loadBookInfoFromUrl(
            bookUrl: original.bookUrl,
            source: source,
          );
        }
        expect(provider.errorMessage, isNull);
        expect(provider.isInBookshelf, isTrue);
        expect(provider.book!.totalChapterNum, 300);

        await BookDao(database).updateTotalChapterNum(original.bookUrl, 450);
        await provider.refreshBookInfo();

        expect(provider.errorMessage, isNull);
        expect(provider.book!.name, '网络详情名称');
        expect(provider.book!.totalChapterNum, 450);
        final persisted = (await BookDao(
          database,
        ).getBookByUrl(original.bookUrl))!;
        expect(persisted.totalChapterNum, 450);
        expect(persisted.durChapterIndex, 42);
        expect(persisted.durChapterPos, 3);
        expect(persisted.durChapterTitle, '当前章节');
        expect(persisted.durChapterTime, 12345);
      },
    );
  }

  test(
    'new detail provider recovers reliable total from bookshelf row',
    () async {
      const book = Book(
        bookUrl: 'https://detail-total.example/existing',
        totalChapterNum: 900,
      );
      await BookDao(database).insertOrUpdateEntity(book);
      provider.setBook(Book(bookUrl: book.bookUrl, name: '元数据不带目录'));

      expect(await provider.addToBookshelf(), isTrue);

      expect(
        (await BookDao(database).getBookByUrl(book.bookUrl))!.totalChapterNum,
        900,
      );
    },
  );
}
