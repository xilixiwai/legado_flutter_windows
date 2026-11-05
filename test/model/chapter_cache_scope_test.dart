import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    show AppDatabase;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/book_url_migration_service.dart';
import 'package:legado_windows/model/chapter_service.dart';
import 'package:legado_windows/model/memory_store.dart';
import 'package:legado_windows/providers/chapter_provider.dart';
import 'package:legado_windows/utils/path_utils.dart';

const _book = Book(
  bookUrl: 'https://scope.example/book/1',
  tocUrl: 'https://scope.example/book/1',
  name: '隔离目录',
);
const _source = BookSource(
  bookSourceUrl: 'https://scope.example',
  bookSourceName: '合成书源',
);

List<BookChapter> _chapters(Book book, String marker) => [
  BookChapter(
    url: '${book.bookUrl}/chapter/1',
    title: marker,
    baseUrl: book.bookUrl,
    bookUrl: book.bookUrl,
    index: 0,
  ),
];

Future<void> _save(
  CacheDao dao,
  Book book,
  String marker, {
  int deadline = 0,
}) => dao.saveCache(
  BookChapterListService.tocCacheKey(book.bookUrl),
  jsonEncode(
    _chapters(book, marker).map((chapter) => chapter.toJson()).toList(),
  ),
  deadline,
  bookUrl: book.bookUrl,
  kind: 'toc',
);

Future<List<BookChapter>> _stored(CacheDao dao, [Book book = _book]) =>
    BookChapterListService.getStoredChapterList(book: book, cacheDao: dao);

List<BookChapter>? _cached(CacheDao dao, [Book book = _book]) =>
    BookChapterListService.getCachedChapters(book.bookUrl, cacheDao: dao);

// 暂停真实 DAO 读出的结果，验证 DB 读取跨 await 后的 LRU 回填归属。
class _DelayedCacheDao extends CacheDao {
  _DelayedCacheDao(super.db);
  final started = Completer<void>();
  final release = Completer<void>();

  @override
  Future<String?> getCacheValue(String key) async {
    final value = await super.getCacheValue(key);
    started.complete();
    await release.future;
    return value;
  }
}

void main() {
  late AppDatabase publicDb;
  late AppDatabase privateDb;
  late CacheDao publicDao;
  late CacheDao privateDao;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    publicDb = AppDatabase.forTesting(NativeDatabase.memory());
    privateDb = AppDatabase.forTesting(NativeDatabase.memory());
    publicDao = CacheDao(publicDb);
    privateDao = CacheDao(privateDb);
  });

  tearDown(() async {
    PathUtils.usePrivateStorage(false);
    await publicDb.close();
    await privateDb.close();
  });

  for (final fromPrivate in [true, false]) {
    final direction = fromPrivate ? '私密→公共' : '公共→私密';

    test('$direction MemoryStore 不泄露到空库，Provider 同 URL 读取各自目录', () async {
      final oldDb = fromPrivate ? privateDb : publicDb;
      final newDb = fromPrivate ? publicDb : privateDb;
      final oldDao = CacheDao(oldDb);
      final newDao = CacheDao(newDb);
      await _save(oldDao, _book, 'old-scope');
      await ChapterService.fetch(
        source: _source,
        book: _book,
        cacheDao: oldDao,
      );
      expect(MemoryStore.isReady(oldDb, _book.bookUrl), isTrue);
      expect(MemoryStore.get(newDb, _book.bookUrl), isNull);
      expect(MemoryStore.isReady(newDb, _book.bookUrl), isFalse);
      expect(
        await newDao.getCacheByKey(
          BookChapterListService.tocCacheKey(_book.bookUrl),
        ),
        isNull,
      );
      await _save(newDao, _book, 'new-scope');
      final provider = ChapterProvider(newDb);
      addTearDown(provider.dispose);
      await provider.loadChapters(book: _book, source: _source);
      expect(provider.rawChapters.single.title, 'new-scope');
      expect(MemoryStore.get(oldDb, _book.bookUrl)!.single.title, 'old-scope');
      expect(MemoryStore.get(newDb, _book.bookUrl)!.single.title, 'new-scope');
      final recreated = ChapterProvider(oldDb);
      addTearDown(recreated.dispose);
      await recreated.loadChapters(book: _book, source: _source);
      expect(recreated.rawChapters.single.title, 'old-scope');
      recreated.toggleOrder();
      expect(recreated.chapters, recreated.rawChapters.reversed.toList());
    });

    test('$direction clearBook 和 clearAll 只清除调用方数据库的 MemoryStore', () {
      final oldDb = fromPrivate ? privateDb : publicDb;
      final newDb = fromPrivate ? publicDb : privateDb;
      final provider = ChapterProvider(newDb);
      addTearDown(provider.dispose);
      final otherBook = _book.copyWith(bookUrl: '${_book.bookUrl}/other');
      for (final book in [_book, otherBook]) {
        MemoryStore.set(oldDb, book.bookUrl, _chapters(book, 'old-scope'));
        MemoryStore.set(newDb, book.bookUrl, _chapters(book, 'new-scope'));
      }
      provider.clearBook(_book.bookUrl);
      expect(MemoryStore.get(newDb, _book.bookUrl), isNull);
      expect(MemoryStore.isReady(newDb, otherBook.bookUrl), isTrue);
      provider.clearAll();
      expect(MemoryStore.get(newDb, otherBook.bookUrl), isNull);
      for (final book in [_book, otherBook]) {
        expect(MemoryStore.get(oldDb, book.bookUrl)!.single.title, 'old-scope');
      }
    });

    test('$direction LRU 不命中空库，无书源时同 URL 只读取本库持久化目录', () async {
      final oldDao = fromPrivate ? privateDao : publicDao;
      final newDao = fromPrivate ? publicDao : privateDao;
      await _save(oldDao, _book, 'old-scope');
      expect((await _stored(oldDao)).single.title, 'old-scope');
      expect(_cached(newDao), isNull);
      expect(await _stored(newDao), isEmpty);
      await _save(newDao, _book, 'new-scope');
      expect((await _stored(newDao)).single.title, 'new-scope');
      for (var i = 0; i < 4; i++) {
        expect((await _stored(oldDao)).single.title, 'old-scope');
        expect((await _stored(newDao)).single.title, 'new-scope');
      }
    });

    test('$direction 20 本 LRU 淘汰保留访问顺序且不淘汰另一作用域', () async {
      final activeDao = fromPrivate ? privateDao : publicDao;
      final otherDao = fromPrivate ? publicDao : privateDao;
      await _save(otherDao, _book, 'other-scope');
      await _stored(otherDao);
      final books = List.generate(
        21,
        (i) => _book.copyWith(bookUrl: '${_book.bookUrl}/$i'),
      );
      for (var i = 0; i < 20; i++) {
        await _save(activeDao, books[i], 'active-$i');
        await _stored(activeDao, books[i]);
      }
      expect(_cached(activeDao, books.first)!.single.title, 'active-0');
      await _save(activeDao, books.last, 'active-20');
      await _stored(activeDao, books.last);
      expect(_cached(activeDao, books[1]), isNull);
      expect(_cached(activeDao, books.first), isNotNull);
      expect(_cached(otherDao)!.single.title, 'other-scope');
      // 淘汰只影响内存；离线仍能从原库恢复。
      expect((await _stored(activeDao, books[1])).single.title, 'active-1');
    });

    test('$direction 旧持久化读取迟到回填仍属于原数据库', () async {
      final oldDb = fromPrivate ? privateDb : publicDb;
      final newDao = fromPrivate ? publicDao : privateDao;
      await _save(CacheDao(oldDb), _book, 'old-scope');
      await _save(newDao, _book, 'new-scope');
      final delayed = _DelayedCacheDao(oldDb);
      final pending = _stored(delayed);
      await delayed.started.future;
      PathUtils.usePrivateStorage(!fromPrivate);
      expect((await _stored(newDao)).single.title, 'new-scope');
      delayed.release.complete();
      expect((await pending).single.title, 'old-scope');
      expect(_cached(CacheDao(oldDb))!.single.title, 'old-scope');
      expect(_cached(newDao)!.single.title, 'new-scope');
    });

    test('$direction 网络旧请求晚于新请求返回，两套缓存及 DB 均不串写', () async {
      final oldDb = fromPrivate ? privateDb : publicDb;
      final newDb = fromPrivate ? publicDb : privateDb;
      final oldDao = CacheDao(oldDb);
      final newDao = CacheDao(newDb);
      final server = await _TocServer.start();
      addTearDown(server.close);
      final oldRequest = ChapterService.fetch(
        source: server.source,
        book: server.book,
        cacheDao: oldDao,
      );
      final first = await server.requests.next;
      PathUtils.usePrivateStorage(!fromPrivate);
      expect(MemoryStore.get(newDb, server.book.bookUrl), isNull);
      expect(await _stored(newDao, server.book), isEmpty);
      final newRequest = ChapterService.fetch(
        source: server.source,
        book: server.book,
        cacheDao: newDao,
      );
      final second = await server.requests.next;
      await _respond(second, 'new-scope');
      expect((await newRequest).single.title, 'new-scope');
      await _respond(first, 'old-scope');
      expect((await oldRequest).single.title, 'old-scope');
      for (final (db, dao, marker) in [
        (oldDb, oldDao, 'old-scope'),
        (newDb, newDao, 'new-scope'),
      ]) {
        expect(MemoryStore.get(db, server.book.bookUrl)!.single.title, marker);
        expect(_cached(dao, server.book)!.single.title, marker);
        final encoded = await dao.getCacheValue(
          BookChapterListService.tocCacheKey(server.book.bookUrl),
        );
        expect((jsonDecode(encoded!) as List).single['title'], marker);
      }
    });

    test('$direction 强制刷新跳过本库两级缓存，不清除另一库同 URL', () async {
      final activeDb = fromPrivate ? privateDb : publicDb;
      final otherDb = fromPrivate ? publicDb : privateDb;
      final activeDao = CacheDao(activeDb);
      final otherDao = CacheDao(otherDb);
      final server = await _TocServer.start();
      addTearDown(server.close);
      await _save(activeDao, server.book, 'stale');
      await _save(otherDao, server.book, 'other-scope');
      await ChapterService.fetch(
        source: server.source,
        book: server.book,
        cacheDao: activeDao,
      );
      await ChapterService.fetch(
        source: server.source,
        book: server.book,
        cacheDao: otherDao,
      );
      final provider = ChapterProvider(activeDb);
      addTearDown(provider.dispose);
      final pending = provider.refreshChapters(
        book: server.book,
        source: server.source,
      );
      final request = await server.requests.next;
      expect(_cached(activeDao, server.book), isNull);
      expect(_cached(otherDao, server.book)!.single.title, 'other-scope');
      await _respond(request, 'fresh');
      await pending;
      expect(provider.rawChapters.single.title, 'fresh');
      expect(
        MemoryStore.get(activeDb, server.book.bookUrl)!.single.title,
        'fresh',
      );
      expect(
        MemoryStore.get(otherDb, server.book.bookUrl)!.single.title,
        'other-scope',
      );
      expect(_cached(activeDao, server.book)!.single.title, 'fresh');
      final row = await activeDao.getCacheByKey(
        BookChapterListService.tocCacheKey(server.book.bookUrl),
      );
      expect(row!.deadline, 0);
      expect(row.kind, 'toc');
      expect(row.bookUrl, server.book.bookUrl);
    });
  }

  test('同数据库不同 DAO 共享 LRU；显式清除只作用于指定库', () async {
    await _save(publicDao, _book, 'public');
    await _save(privateDao, _book, 'private');
    await _stored(publicDao);
    await _stored(privateDao);
    final anotherDao = CacheDao(publicDb);
    expect(_cached(anotherDao)!.single.title, 'public');
    BookChapterListService.clearCache(_book.bookUrl, cacheDao: anotherDao);
    expect(_cached(publicDao), isNull);
    expect(_cached(privateDao)!.single.title, 'private');
    expect((await _stored(publicDao)).single.title, 'public');
  });

  test('无 DAO 离线读取或清除均不能访问已有数据库作用域', () async {
    await _save(privateDao, _book, 'private');
    await _stored(privateDao);
    expect(
      await BookChapterListService.getStoredChapterList(book: _book),
      isEmpty,
    );
    expect(
      BookChapterListService.getCachedChapters(_book.bookUrl, cacheDao: null),
      isNull,
    );
    BookChapterListService.clearCache(_book.bookUrl, cacheDao: null);
    expect(_cached(privateDao)!.single.title, 'private');
  });

  test('无 DAO 网络调用不共享静态缓存，也不会被后续数据库读取', () async {
    final server = await _TocServer.start();
    addTearDown(server.close);
    for (var i = 0; i < 2; i++) {
      final pending = ChapterService.fetch(
        source: server.source,
        book: server.book,
      );
      final request = await server.requests.next;
      await _respond(request, 'unscoped-$i');
      expect((await pending).single.title, 'unscoped-$i');
      expect(MemoryStore.get(publicDb, server.book.bookUrl), isNull);
      expect(await _stored(publicDao, server.book), isEmpty);
    }
  });

  test('过期目录仍按原 deadline 失效，另一库合法缓存不受影响', () async {
    await _save(privateDao, _book, 'private');
    await _stored(privateDao);
    await _save(
      publicDao,
      _book,
      'expired',
      deadline: DateTime.now().millisecondsSinceEpoch - 1000,
    );
    expect(await _stored(publicDao), isEmpty);
    expect(
      await publicDao.getCacheByKey(
        BookChapterListService.tocCacheKey(_book.bookUrl),
      ),
      isNull,
    );
    expect(_cached(privateDao)!.single.title, 'private');
  });

  test('换域名迁移只复制本库目录和章节 URL，不采用其他库同 URL 的 LRU', () async {
    const target = BookSource(
      bookSourceUrl: 'https://new.example',
      bookSourceName: '新源',
    );
    await BookDao(publicDb).insertOrUpdateEntity(_book);
    await _save(privateDao, _book, 'private');
    await _stored(privateDao);
    await _save(publicDao, _book, 'public');
    await BookUrlMigrationService.migrateDomain(
      database: publicDb,
      book: _book,
      targetSource: target,
    );
    final migratedBook = _book.copyWith(bookUrl: 'https://new.example/book/1');
    final migrated = (await _stored(publicDao, migratedBook)).single;
    expect(migrated.title, 'public');
    expect(migrated.url, 'https://new.example/book/1/chapter/1');
    expect(migrated.bookUrl, migratedBook.bookUrl);
    expect(_cached(privateDao)!.single.title, 'private');
    expect(await _stored(privateDao, migratedBook), isEmpty);
  });

  test('关闭并重开独立文件库后，目录分别从原格式持久化缓存恢复', () async {
    final directory = await Directory.systemTemp.createTemp('a2-cache-reopen-');
    addTearDown(() => directory.delete(recursive: true));
    for (final marker in ['public', 'private']) {
      final file = File('${directory.path}/$marker.db');
      final first = AppDatabase.forTesting(NativeDatabase(file));
      await _save(CacheDao(first), _book, marker);
      await _stored(CacheDao(first));
      await first.close();
      final reopened = AppDatabase.forTesting(NativeDatabase(file));
      try {
        expect(_cached(CacheDao(reopened)), isNull);
        expect((await _stored(CacheDao(reopened))).single.title, marker);
      } finally {
        await reopened.close();
      }
    }
  });
}

class _TocServer {
  _TocServer(this.server) : requests = _Requests(server);
  final HttpServer server;
  final _Requests requests;
  static Future<_TocServer> start() async =>
      _TocServer(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
  String get origin => 'http://${server.address.host}:${server.port}';
  Book get book =>
      Book(bookUrl: '$origin/book', tocUrl: '$origin/toc', name: '合成目录');
  BookSource get source => BookSource(
    bookSourceUrl: origin,
    bookSourceName: '本地测试书源',
    ruleToc: '{"chapterList":"a","chapterName":"@text","chapterUrl":"@href"}',
  );
  Future<void> close() async {
    await server.close(force: true);
    await requests.iterator.cancel();
  }
}

class _Requests {
  _Requests(Stream<HttpRequest> stream) : iterator = StreamIterator(stream);
  final StreamIterator<HttpRequest> iterator;
  Future<HttpRequest> get next async {
    if (!await iterator.moveNext()) throw StateError('测试 HTTP 服务提前结束');
    return iterator.current;
  }
}

Future<void> _respond(HttpRequest request, String marker) async {
  request.response.headers.contentType = ContentType.html;
  request.response.write('<a href="/chapter/1">$marker</a>');
  await request.response.close();
}
