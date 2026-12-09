import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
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
    test('invalid type cannot be coerced into supported legacy text', () {
      for (final type in ['garbage', 8.5, -8, false]) {
        expect(
          () => WebServiceImportService.parseBookItem({
            'bookUrl': '/storage/book.txt',
            'type': type,
          }),
          throwsFormatException,
        );
      }
    });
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
      'reads source and shelf snapshots through an offline adapter',
      () async {
        final database = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(database.close);
        final requests = <String>[];
        final dio = Dio()..httpClientAdapter = _SnapshotAdapter(requests);
        addTearDown(dio.close);
        final snapshot = await WebServiceImportService(
          database,
          dio: dio,
        ).fetchSnapshot('https://phone.example///');

        expect(requests, containsAll(['/getBookSources', '/getBookshelf']));
        expect(snapshot.serverUrl, 'https://phone.example');
        expect(snapshot.sources.single.bookSourceUrl, 'https://example.com');
        expect(snapshot.books.single.bookUrl, '/storage/emulated/0/book.epub');
        expect(snapshot.localBookCount, 1);
        expect(snapshot.skippedSourceCount, 0);
        expect(snapshot.skippedBookCount, 0);
      },
    );

    test(
      'malformed identity/progress records do not hide a valid shelf peer',
      () async {
        final database = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(database.close);
        final dio = Dio()
          ..httpClientAdapter = _SnapshotAdapter(
            [],
            includeMalformedRecords: true,
          );
        addTearDown(dio.close);
        final snapshot = await WebServiceImportService(
          database,
          dio: dio,
        ).fetchSnapshot('https://phone.example');
        expect(snapshot.books.single.name, '本地 EPUB');
        expect(snapshot.skippedBookCount, 2);
      },
    );

    test('invalid progress strings are rejected before integer coercion', () {
      for (final key in [
        'durChapterIndex',
        'durChapterPos',
        'durChapterTime',
      ]) {
        for (final value in ['invalid', '-1', 1.5]) {
          expect(
            () => WebServiceImportService.parseBookItem({
              'bookUrl': 'https://example.com/book',
              key: value,
            }),
            throwsFormatException,
          );
        }
      }
    });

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

class _SnapshotAdapter implements HttpClientAdapter {
  _SnapshotAdapter(this.requests, {this.includeMalformedRecords = false});

  final List<String> requests;
  final bool includeMalformedRecords;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options.uri.path);
    final Object payload;
    switch (options.uri.path) {
      case '/getBookSources':
        payload = [
          {'bookSourceUrl': 'https://example.com', 'bookSourceName': '书源'},
        ];
      case '/getBookshelf':
        payload = [
          {
            'bookUrl': '/storage/emulated/0/book.epub',
            'origin': 'loc_book',
            'name': '本地 EPUB',
            'author': '作者',
            'type': '264',
          },
          if (includeMalformedRecords) ...[
            {'bookUrl': '   ', 'type': 264},
            {
              'bookUrl': 'https://example.com/invalid-progress',
              'durChapterPos': 'invalid',
              'durChapterTime': 999,
            },
          ],
        ];
      default:
        throw StateError('Unexpected offline endpoint: ${options.uri}');
    }
    return ResponseBody.fromString(
      jsonEncode({'isSuccess': true, 'data': payload}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
