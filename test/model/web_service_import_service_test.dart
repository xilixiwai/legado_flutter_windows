import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    hide Book, BookSource;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/web_service_import_service.dart';

void main() {
  group('WebServiceImportService', () {
    test('decodes Legado data wrapper', () {
      final items = WebServiceImportService.decodeItems({
        'data': [
          {'bookUrl': 'https://example.com/book/1'},
        ],
      });

      expect(items.single['bookUrl'], 'https://example.com/book/1');
    });

    test('converts Android structured source rules and read config', () {
      final source = WebServiceImportService.parseSourceItem({
        'bookSourceUrl': 'https://example.com',
        'ruleSearch': {'bookList': '.book'},
        'ruleToc': {'chapterList': '.chapter'},
      });
      final book = WebServiceImportService.parseBookItem({
        'bookUrl': 'https://example.com/book/1',
        'readConfig': {'dailyChapters': 3, 'reverseToc': false},
      });

      expect(source.ruleSearch, contains('"bookList":".book"'));
      expect(source.ruleToc, contains('"chapterList":".chapter"'));
      expect(book.readConfig, contains('"dailyChapters":3'));
    });

    test('matches book source by bookUrlPattern before host', () {
      final match = WebServiceImportService.matchBook(
        const Book(
          bookUrl: 'https://book.example.net/1',
          origin: 'https://different.example.org',
        ),
        const [
          BookSource(
            bookSourceUrl: 'https://source.example.org',
            bookSourceName: 'pattern',
            bookUrlPattern: r'book\.example\.net',
          ),
          BookSource(
            bookSourceUrl: 'https://different.example.org/rules',
            bookSourceName: 'host',
          ),
        ],
      );

      expect(match.kind, WebServiceSourceMatchKind.pattern);
      expect(match.source?.bookSourceName, 'pattern');
    });

    test('keeps ambiguous host matches unbound', () {
      final match = WebServiceImportService.matchBook(
        const Book(
          bookUrl: 'https://book.example.com/1',
          origin: 'https://example.com/old',
        ),
        const [
          BookSource(bookSourceUrl: 'https://example.com/a'),
          BookSource(bookSourceUrl: 'https://example.com/b'),
        ],
      );

      expect(match.kind, WebServiceSourceMatchKind.ambiguous);
      expect(match.source, isNull);
    });

    test('recognizes Android local books', () {
      expect(
        WebServiceImportService.isLocalBook(
          const Book(bookUrl: 'content://media/external/file/1'),
        ),
        isTrue,
      );
      expect(
        WebServiceImportService.isLocalBook(
          const Book(bookUrl: 'https://example.com/book/1'),
        ),
        isFalse,
      );
    });

    test(
      'reads an enabled Web Service endpoint',
      () async {
        final serverUrl = Platform.environment['LEGADO_WEB_SERVICE_URL'];
        final database = AppDatabase();
        try {
          final snapshot = await WebServiceImportService(
            database,
          ).fetchSnapshot(serverUrl!);

          expect(snapshot.sources, isNotEmpty);
          expect(snapshot.books, isNotEmpty);
          expect(snapshot.skippedSourceCount, 0);
          expect(snapshot.skippedBookCount, 0);
        } finally {
          await database.close();
        }
      },
      skip: Platform.environment['LEGADO_WEB_SERVICE_URL'] == null
          ? 'Set LEGADO_WEB_SERVICE_URL to enable Web Service regression.'
          : false,
      timeout: const Timeout(Duration(seconds: 45)),
    );

    test('导入的书籍按导入时间排到书架首位，不沿用手机端旧时间戳', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      const phoneTimestamp = 1600000000000; // 远早于本次导入
      const imported = Book(
        bookUrl: 'https://example.com/book/1',
        tocUrl: 'https://example.com/book/1',
        origin: 'https://example.com',
        originName: '示例书源',
        name: '导入的书',
        author: '作者',
        syncTime: phoneTimestamp,
        lastCheckTime: phoneTimestamp,
        durChapterTime: phoneTimestamp,
      );
      final before = DateTime.now().millisecondsSinceEpoch;

      final result = await WebServiceImportService(
        database,
      ).importBooks(const [imported], const []);

      expect(result.imported, 1);
      final saved = await BookDao(database).getBookByUrl(imported.bookUrl);
      expect(saved, isNotNull);
      expect(
        saved!.syncTime,
        greaterThanOrEqualTo(before),
        reason: '书架"最近阅读"排序取 syncTime 等字段的最大值，导入必须刷新它',
      );
      expect(
        saved.durChapterTime,
        phoneTimestamp,
        reason: '手机端的阅读进度时间不应被导入动作覆盖',
      );
    });
  });
}
