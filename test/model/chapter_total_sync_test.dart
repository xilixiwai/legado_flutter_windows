import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    show AppDatabase, BooksCompanion;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/memory_store.dart';
import 'package:legado_windows/model/web_service_reader_service.dart';
import 'package:legado_windows/providers/chapter_provider.dart';

List<BookChapter> _toc(Book book) => [
  BookChapter(
    url: '${book.bookUrl}/volume',
    title: '第一卷',
    baseUrl: book.bookUrl,
    bookUrl: book.bookUrl,
    index: 0,
    isVolume: true,
  ),
  for (var index = 1; index <= 2; index++)
    BookChapter(
      url: '${book.bookUrl}/chapter/$index',
      title: '第$index章',
      baseUrl: book.bookUrl,
      bookUrl: book.bookUrl,
      index: index,
    ),
];

Future<void> _saveToc(CacheDao dao, Book book, List<BookChapter> chapters) =>
    dao.saveCache(
      BookChapterListService.tocCacheKey(book.bookUrl),
      jsonEncode(chapters.map((chapter) => chapter.toJson()).toList()),
      0,
      bookUrl: book.bookUrl,
      kind: 'toc',
    );

void main() {
  late AppDatabase database;
  late BookDao books;
  late CacheDao caches;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    database = AppDatabase.forTesting(NativeDatabase.memory());
    books = BookDao(database);
    caches = CacheDao(database);
  });

  tearDown(() async {
    await database.close();
  });

  for (final type in [0, 64, 32]) {
    test(
      'type=$type stored TOC synchronizes effective total without body cache',
      () async {
        final book = Book(
          bookUrl: 'https://total.example/book/$type',
          name: '目录总数$type',
          type: type,
          durChapterIndex: 2,
          durChapterPos: 7,
        );
        await books.insertOrUpdateEntity(book);
        await _saveToc(caches, book, _toc(book));

        final loaded = await BookChapterListService.getStoredChapterList(
          book: book,
          cacheDao: caches,
        );

        expect(loaded.length, 3);
        expect(loaded.first.isVolume, isTrue);
        expect(loaded[2].index, 2, reason: '原目录坐标保持不变');
        final persisted = (await books.getBookByUrl(book.bookUrl))!;
        expect(persisted.totalChapterNum, 2);
        expect(persisted.durChapterIndex, 2);
        expect(persisted.durChapterPos, 7);
        expect(await caches.getCachesCount(), 1, reason: '只有目录，无正文缓存');

        await (database.update(database.books)
              ..where((row) => row.bookUrl.equals(book.bookUrl)))
            .write(const BooksCompanion(totalChapterNum: Value(0)));
        await BookChapterListService.getStoredChapterList(
          book: book,
          cacheDao: caches,
        );
        expect(
          (await books.getBookByUrl(book.bookUrl))!.totalChapterNum,
          2,
          reason: 'LRU命中也补回总数',
        );
      },
    );
  }

  test(
    'ChapterProvider MemoryStore hit synchronizes total to its own database',
    () async {
      const book = Book(bookUrl: 'https://total.example/memory');
      await books.insertOrUpdateEntity(book);
      MemoryStore.set(database, book.bookUrl, _toc(book));
      final other = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(other.close);
      await BookDao(other).insertOrUpdateEntity(book);
      final provider = ChapterProvider(database);
      addTearDown(provider.dispose);

      await provider.loadChapters(
        book: book,
        source: const BookSource(bookSourceUrl: 'https://total.example'),
      );

      expect(provider.rawChapters.length, 3);
      expect((await books.getBookByUrl(book.bookUrl))!.totalChapterNum, 2);
      expect(
        (await BookDao(other).getBookByUrl(book.bookUrl))!.totalChapterNum,
        0,
      );
    },
  );

  test('damaged cached entry cannot publish a partial denominator', () async {
    const book = Book(
      bookUrl: 'https://total.example/damaged',
      totalChapterNum: 18,
    );
    await books.insertOrUpdateEntity(book);
    final encoded = jsonEncode([_toc(book).last.toJson(), 'damaged entry']);
    await caches.saveCache(
      BookChapterListService.tocCacheKey(book.bookUrl),
      encoded,
      0,
    );

    final readable = await BookChapterListService.getStoredChapterList(
      book: book,
      cacheDao: caches,
    );
    expect(readable.single.title, '第2章', reason: '保持旧版离线可读部分');
    expect((await books.getBookByUrl(book.bookUrl))!.totalChapterNum, 18);

    await (database.update(database.books)
          ..where((row) => row.bookUrl.equals(book.bookUrl)))
        .write(const BooksCompanion(totalChapterNum: Value(0)));
    MemoryStore.set(database, book.bookUrl, readable);
    final provider = ChapterProvider(database);
    addTearDown(provider.dispose);
    await provider.loadChapters(
      book: book,
      source: const BookSource(bookSourceUrl: 'https://total.example'),
    );
    expect(provider.rawChapters.single.title, '第2章');
    expect(
      (await books.getBookByUrl(book.bookUrl))!.totalChapterNum,
      0,
      reason: 'MemoryStore不能把可读部分升级为可靠分母',
    );
    expect(
      (await caches.getCacheByKey(
        BookChapterListService.tocCacheKey(book.bookUrl),
      ))!.value,
      encoded,
      reason: '不修写旧缓存内容',
    );
  });

  test(
    'volume-only cached TOC cannot clear an existing reliable total',
    () async {
      const book = Book(
        bookUrl: 'https://total.example/volumes',
        totalChapterNum: 18,
      );
      await books.insertOrUpdateEntity(book);
      await _saveToc(caches, book, [_toc(book).first]);

      await BookChapterListService.getStoredChapterList(
        book: book,
        cacheDao: caches,
      );

      expect((await books.getBookByUrl(book.bookUrl))!.totalChapterNum, 18);
    },
  );

  test(
    'single-page fetch and provider retry save only readable chapter count',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final base = 'http://${server.address.host}:${server.port}';
      unawaited(() async {
        await for (final request in server) {
          request.response.headers.contentType = ContentType.html;
          request.response.write('''
          <a class="chapter" href="/volume" data-volume="1">第一卷</a>
          <a class="chapter" href="/one">第一章</a>
          <a class="chapter" href="/two">第二章</a>
        ''');
          await request.response.close();
        }
      }());
      final book = Book(bookUrl: '$base/book', tocUrl: '$base/toc');
      final source = BookSource(
        bookSourceUrl: base,
        ruleToc: jsonEncode({
          'chapterList': 'a.chapter',
          'chapterName': '@text',
          'chapterUrl': '@href',
          'isVolume': '@data-volume',
        }),
      );
      await books.insertOrUpdateEntity(book);
      final loaded = await BookChapterListService.getChapterList(
        source: source,
        book: book,
        cacheDao: caches,
      );
      expect(loaded.length, 3);
      expect(loaded.first.isVolume, isTrue);
      expect((await books.getBookByUrl(book.bookUrl))!.totalChapterNum, 2);
      expect(
        await caches.getCacheByKey(
          BookChapterListService.tocCacheKey(book.bookUrl),
        ),
        isNotNull,
      );

      await (database.update(database.books)
            ..where((row) => row.bookUrl.equals(book.bookUrl)))
          .write(const BooksCompanion(totalChapterNum: Value(0)));
      final provider = ChapterProvider(database);
      addTearDown(provider.dispose);
      await provider.retryChapters(book: book, source: source);
      expect(provider.rawChapters.length, 3);
      expect((await books.getBookByUrl(book.bookUrl))!.totalChapterNum, 2);
    },
  );

  test('failed second page retains old complete TOC and total', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final base = 'http://${server.address.host}:${server.port}';
    final requests = <String>[];
    unawaited(() async {
      await for (final request in server) {
        requests.add(request.uri.path);
        request.response.headers.contentType = ContentType.html;
        if (request.uri.path == '/broken') {
          request.response.statusCode = HttpStatus.internalServerError;
        } else {
          request.response.write('''
            <a class="chapter" href="/new-one">局部新章</a>
            <a class="next" href="/broken">下一页</a>
          ''');
        }
        await request.response.close();
      }
    }());
    final book = Book(
      bookUrl: '$base/book',
      tocUrl: '$base/toc',
      totalChapterNum: 2,
    );
    await books.insertOrUpdateEntity(book);
    await _saveToc(caches, book, _toc(book));
    final before = (await caches.getCacheByKey(
      BookChapterListService.tocCacheKey(book.bookUrl),
    ))!.value;

    final result = await BookChapterListService.getChapterList(
      source: BookSource(
        bookSourceUrl: base,
        ruleToc: jsonEncode({
          'chapterList': 'a.chapter',
          'chapterName': '@text',
          'chapterUrl': '@href',
          'nextTocUrl': 'a.next@href',
        }),
      ),
      book: book,
      cacheDao: caches,
      forceRefresh: true,
    );

    expect(requests, ['/toc', '/broken']);
    expect(result.map((chapter) => chapter.title), ['第一卷', '第1章', '第2章']);
    expect((await books.getBookByUrl(book.bookUrl))!.totalChapterNum, 2);
    expect(
      (await caches.getCacheByKey(
        BookChapterListService.tocCacheKey(book.bookUrl),
      ))!.value,
      before,
      reason: '半份新目录不能覆盖可靠旧缓存',
    );
  });

  test(
    'Web Service snapshot save and load synchronize total without moving progress',
    () async {
      const book = Book(
        bookUrl: 'https://total.example/web-service',
        durChapterIndex: 2,
        durChapterPos: 7,
        durChapterTitle: '第2章',
        durChapterTime: 45678,
      );
      await books.insertOrUpdateEntity(book);
      await WebServiceReaderService.saveCachedChapters(
        caches,
        bookUrl: book.bookUrl,
        chapters: _toc(book),
      );
      expect((await books.getBookByUrl(book.bookUrl))!.totalChapterNum, 2);
      final snapshot = await caches.getCacheByKey(
        WebServiceReaderService.chapterSnapshotCacheKey(book.bookUrl),
      );
      expect(snapshot, isNotNull);
      expect(snapshot!.kind, 'chapterSnapshot');

      await (database.update(database.books)
            ..where((row) => row.bookUrl.equals(book.bookUrl)))
          .write(const BooksCompanion(totalChapterNum: Value(0)));
      final loaded = await WebServiceReaderService.getCachedChapters(
        caches,
        bookUrl: book.bookUrl,
      );

      expect(loaded.length, 3);
      expect(loaded.first.isVolume, isTrue);
      expect(loaded.last.index, 2);
      final persisted = (await books.getBookByUrl(book.bookUrl))!;
      expect(persisted.totalChapterNum, 2);
      expect(persisted.durChapterIndex, 2);
      expect(persisted.durChapterPos, 7);
      expect(persisted.durChapterTitle, '第2章');
      expect(persisted.durChapterTime, 45678);
    },
  );
}
