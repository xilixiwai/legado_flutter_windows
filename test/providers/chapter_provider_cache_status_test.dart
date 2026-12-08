import 'dart:async';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    show AppDatabase, Cache, CachesCompanion;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/book_content.dart';
import 'package:legado_windows/model/memory_store.dart';
import 'package:legado_windows/providers/chapter_provider.dart';

import '../helpers/cache_sql_probe.dart';
import '../helpers/reader_lifecycle.dart';

const _book = Book(bookUrl: 'https://status.example/book');
const _source = BookSource(bookSourceUrl: 'https://status.example');

List<BookChapter> _chapters(int count) => List.generate(
  count,
  (index) => BookChapter(
    url: '${_book.bookUrl}/$index',
    title: 'Chapter $index',
    baseUrl: _book.bookUrl,
    bookUrl: _book.bookUrl,
    index: index,
  ),
);

String _key(BookChapter chapter) =>
    BookContentService.contentCacheKey(_book.bookUrl, chapter.url);

Future<void> _ready(
  AppDatabase database,
  ChapterProvider provider,
  List<BookChapter> chapters,
) async {
  MemoryStore.set(database, _book.bookUrl, chapters);
  await provider.loadChapters(book: _book, source: _source);
}

class _NoBodyDao extends CacheDao {
  _NoBodyDao(super.db);

  @override
  Future<String?> getCacheValue(String key) =>
      throw StateError('status scans must not read chapter bodies');
}

void main() {
  group('ChapterProvider cache status', () {
    late AppDatabase database;
    late CacheSqlProbe probe;
    late ChapterProvider provider;
    late CacheDao dao;

    setUp(() async {
      probe = CacheSqlProbe();
      database = AppDatabase.forTesting(
        NativeDatabase.memory().interceptWith(probe),
      );
      dao = _NoBodyDao(database);
      provider = ChapterProvider(database);
      await database.customSelect('SELECT 1').get();
    });

    tearDown(() async {
      provider.dispose();
      MemoryStore.clearAll(database);
      await database.close().timeout(const Duration(seconds: 5));
    });

    test(
      'first ready-directory scan preserves flags, volumes and sort order',
      () async {
        final chapters = _chapters(8);
        chapters[7] = chapters[7].copyWith(isVolume: true);
        for (final entry in <int, String?>{
          1: '正文',
          2: '过期',
          3: '',
          4: ' \t\n',
          5: null,
          6: '\u0000',
          7: '卷标题正文',
        }.entries) {
          await dao.insertCache(
            CachesCompanion.insert(
              key: _key(chapters[entry.key]),
              value: Value(entry.value),
              deadline: Value(entry.key == 2 ? 1 : 0),
            ),
          );
        }
        await _ready(database, provider, chapters);
        provider.toggleOrder();
        var notifications = 0;
        provider.addListener(() => notifications++);
        probe.reset();
        // This is the actual first-ready callback used by ChapterListPage.
        await provider.checkCacheStatus();
        expect(
          [
            for (final chapter in chapters)
              provider.isChapterCached(chapter.url),
          ],
          [false, true, false, false, true, false, true, true],
        );
        expect(provider.chapters, chapters.reversed.toList());
        expect(notifications, 1);
        expect(probe.selects, 1);
        expect(probe.updates, 1);
        expect(probe.deletes, 1);
        expect(probe.returnedColumns, isNot(contains('value')));
      },
    );

    test(
      '1201 chapter explicit scan has three metadata reads and touches',
      () async {
        final chapters = _chapters(1201);
        await dao.saveCaches({
          for (final chapter in chapters) _key(chapter): '正文',
        });
        await _ready(database, provider, chapters);
        probe.reset();
        await provider.checkCacheStatusWithDao(
          cacheDao: dao,
          bookUrl: _book.bookUrl,
        );
        expect(
          chapters.every((chapter) => provider.isChapterCached(chapter.url)),
          isTrue,
        );
        expect(probe.selects, 3);
        expect(probe.updates, 3);
        expect(probe.transactions, 3);
        expect(probe.maxVariables, lessThanOrEqualTo(503));
        expect(probe.returnedColumns, isNot(contains('value')));
      },
    );

    test(
      'clearBook cancels a paused scan before its next block or notification',
      () async {
        final chapters = _chapters(1201);
        await dao.saveCaches({
          for (final chapter in chapters) _key(chapter): '正文',
        });
        await _ready(database, provider, chapters);
        final started = Completer<void>();
        final release = Completer<void>();
        probe.reset();
        probe.beforeCacheSelect = (_, _) async {
          if (!started.isCompleted) {
            started.complete();
            await release.future;
          }
        };
        var notifications = 0;
        provider.addListener(() => notifications++);
        final task = provider.checkCacheStatusWithDao(
          cacheDao: dao,
          bookUrl: _book.bookUrl,
        );
        try {
          await started.future.timeout(const Duration(seconds: 5));
          provider.clearBook(_book.bookUrl);
        } finally {
          release.complete();
          await task;
        }
        expect(probe.selects, 1);
        expect(probe.updates, 1);
        expect(notifications, 0);
        expect(provider.isChapterCached(chapters.first.url), isFalse);
      },
    );
  });

  testWidgets('dispose during a scan drains its transaction and Drift timers', (
    tester,
  ) async {
    final probe = CacheSqlProbe();
    final database = AppDatabase.forTesting(
      NativeDatabase.memory().interceptWith(probe),
    );
    final provider = ChapterProvider(database);
    final dao = CacheDao(database);
    final chapters = _chapters(1201);
    final started = Completer<void>();
    final release = Completer<void>();
    Future<void>? scan;
    StreamSubscription<List<Cache>>? subscription;
    var disposed = false;
    try {
      await pumpReaderTestTask(tester, () async {
        await dao.saveCaches({
          for (final chapter in chapters) _key(chapter): '正文',
        });
        await _ready(database, provider, chapters);
      }(), 'prepare isolated directory and cache');
      await tester.pumpWidget(
        ListenableBuilder(
          listenable: provider,
          builder: (_, _) => const SizedBox.shrink(),
        ),
      );
      final firstEmission = Completer<void>();
      subscription = dao.watchAllCaches().listen((_) {
        if (!firstEmission.isCompleted) firstEmission.complete();
      });
      await pumpReaderTestTask(
        tester,
        firstEmission.future,
        'start Drift stream',
      );
      probe.reset();
      probe.beforeCacheSelect = (_, _) async {
        if (!started.isCompleted) {
          started.complete();
          await release.future;
        }
      };
      scan = provider.checkCacheStatus();
      await pumpReaderTestTask(
        tester,
        started.future,
        'pause first metadata read',
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpReaderTestTask(
        tester,
        subscription.cancel(),
        'cancel Drift stream',
      );
      subscription = null;
      provider.dispose();
      disposed = true;
      release.complete();
      await pumpReaderTestTask(
        tester,
        scan,
        'drain current bounded transaction',
      );
      expect(probe.selects, 1);
      expect(probe.updates, 1);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      if (!release.isCompleted) release.complete();
      if (scan != null) {
        await pumpReaderTestTask(tester, scan, 'drain scan on failure too');
      }
      if (subscription != null) {
        await pumpReaderTestTask(
          tester,
          subscription.cancel(),
          'cancel on failure',
        );
      }
      if (!disposed) provider.dispose();
      MemoryStore.clearAll(database);
      await tester.pump(Duration.zero);
      await closeReaderTestDatabase(tester, database);
    }
  });
}
