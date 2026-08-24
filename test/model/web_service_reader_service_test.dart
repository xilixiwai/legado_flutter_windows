import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/model/web_service_reader_service.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('fetches and normalizes cached chapters', () async {
    final dio = Dio()
      ..httpClientAdapter = _JsonAdapter({
        '/getChapterList': {
          'data': [
            {'url': '/chapter/1', 'title': '第一章', 'index': '2'},
            {'url': '', 'title': '无效'},
          ],
        },
      });
    final book = const Book(bookUrl: 'https://book.example/1');

    final chapters = await WebServiceReaderService(
      dio: dio,
    ).fetchChapters(serverUrl: 'https://service.example///', book: book);

    expect(chapters, hasLength(1));
    expect(chapters.single.bookUrl, book.bookUrl);
    expect(chapters.single.baseUrl, book.bookUrl);
    expect(chapters.single.index, 2);
  });

  test('reads string and map content payloads', () async {
    final dio = Dio()
      ..httpClientAdapter = _JsonAdapter({
        '/getBookContent': {'result': '正文内容'},
      });
    final book = const Book(bookUrl: 'https://book.example/1');
    final content = await WebServiceReaderService(
      dio: dio,
    ).fetchContent(serverUrl: 'https://service.example', book: book, index: 3);

    expect(content, '正文内容');
  });

  test('persists and reads a book server binding', () async {
    final cacheDao = CacheDao(database);
    const bookUrl = 'https://book.example/1';

    await WebServiceReaderService.bindBook(
      cacheDao,
      bookUrl: bookUrl,
      serverUrl: 'https://service.example///',
    );
    expect(
      await WebServiceReaderService.getBoundServer(cacheDao, bookUrl),
      'https://service.example',
    );

    await WebServiceReaderService.unbindBook(cacheDao, bookUrl);
    expect(
      await WebServiceReaderService.getBoundServer(cacheDao, bookUrl),
      isNull,
    );
  });

  test('persists Web Service chapters for offline cache matching', () async {
    final cacheDao = CacheDao(database);
    const bookUrl = 'https://book.example/1';
    final chapters = [
      const BookChapter(
        title: '第一章',
        url: 'https://chapter.example/1',
        baseUrl: bookUrl,
        bookUrl: bookUrl,
        index: 0,
      ),
      const BookChapter(
        title: '第二章',
        url: 'https://chapter.example/2',
        baseUrl: bookUrl,
        bookUrl: bookUrl,
        index: 1,
      ),
    ];

    await WebServiceReaderService.saveCachedChapters(
      cacheDao,
      bookUrl: bookUrl,
      chapters: chapters,
    );

    final cached = await WebServiceReaderService.getCachedChapters(
      cacheDao,
      bookUrl: bookUrl,
    );
    expect(cached, hasLength(2));
    expect(cached.map((chapter) => chapter.url), [
      'https://chapter.example/1',
      'https://chapter.example/2',
    ]);
    expect(cached.map((chapter) => chapter.bookUrl), everyElement(bookUrl));
  });
}

class _JsonAdapter implements HttpClientAdapter {
  _JsonAdapter(this.payloads);

  final Map<String, dynamic> payloads;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = Uri.parse(options.uri.toString()).path;
    final payload = payloads[path] ?? <String, dynamic>{};
    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
