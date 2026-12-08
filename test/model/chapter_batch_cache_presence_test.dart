import 'dart:async';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    show AppDatabase, CachesCompanion;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/book_content.dart';
import 'package:legado_windows/model/chapter_preloader.dart';

import '../helpers/cache_sql_probe.dart';

const _book = Book(bookUrl: 'https://batch.example/book');
const _source = BookSource(bookSourceUrl: 'https://batch.example');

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

class _MetadataDao extends CacheDao {
  _MetadataDao(super.db);
  int calls = 0;
  Future<void> Function(Map<String, int>)? afterFirstRead;

  @override
  Future<String?> getCacheValue(String key) =>
      throw StateError('skip checks must not read bodies');

  @override
  Future<Map<String, int>> getValidCacheMetadata(
    Iterable<String> keys, {
    bool Function()? isCancelled,
  }) async {
    final result = await super.getValidCacheMetadata(
      keys,
      isCancelled: isCancelled,
    );
    if (++calls == 1) await afterFirstRead?.call(result);
    return result;
  }
}

void main() {
  late AppDatabase database;
  late CacheSqlProbe probe;
  late _MetadataDao dao;
  late ChapterPreloader preloader;

  setUp(() async {
    probe = CacheSqlProbe();
    database = AppDatabase.forTesting(
      NativeDatabase.memory().interceptWith(probe),
    );
    dao = _MetadataDao(database);
    preloader = ChapterPreloader();
    await database.customSelect('SELECT 1').get();
  });

  tearDown(() async {
    preloader.cancelBatchCache();
    preloader.clearCache();
    await database.close().timeout(const Duration(seconds: 5));
  });

  Future<BatchCacheResult> run(List<BookChapter> chapters) =>
      preloader.batchCache(
        chapters: chapters,
        start: 0,
        end: chapters.length - 1,
        cacheDao: dao,
      );

  test(
    'partial hits keep blank/NUL semantics, volume skips and loader order',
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
      }.entries) {
        await dao.insertCache(
          CachesCompanion.insert(
            key: _key(chapters[entry.key]),
            value: Value(entry.value),
            deadline: Value(entry.key == 2 ? 1 : 0),
          ),
        );
      }
      final loads = <int>[];
      final nextUrls = <String?>[];
      preloader.configure(
        source: _source,
        book: _book,
        contentLoader: (_, _, chapter, _, nextUrl) async {
          loads.add(chapter.index);
          nextUrls.add(nextUrl);
          return 'downloaded';
        },
      );
      probe.reset();
      final result = await run(chapters);
      expect(loads, [0, 2, 3, 5]);
      expect(nextUrls, [
        chapters[1].url,
        chapters[3].url,
        chapters[4].url,
        chapters[6].url,
      ]);
      expect(result.processed, 8);
      expect(result.skipped, 4);
      expect(result.downloaded, 4);
      expect(result.failed, 0);
      expect(result.cancelled, isFalse);
      expect(probe.selects, 1);
      expect(probe.updates, 1);
      expect(probe.deletes, 1);
      expect(probe.returnedColumns, isNot(contains('value')));
    },
  );

  for (final scenario in [
    (count: 1201, duplicate: false),
    (count: 2500, duplicate: false),
    (count: 2500, duplicate: true),
  ]) {
    final duplicate = scenario.duplicate;
    test(
      '${scenario.count} cached chapters, duplicate=$duplicate: bounded SQL',
      () async {
        final chapters = _chapters(scenario.count);
        if (duplicate) {
          for (var index = 1; index < chapters.length; index++) {
            chapters[index] = chapters[index].copyWith(url: chapters.first.url);
          }
        }
        await dao.saveCaches({
          for (final chapter in chapters) _key(chapter): '正文',
        });
        preloader.configure(
          source: _source,
          book: _book,
          contentLoader: (_, _, _, _, _) => throw StateError('all must skip'),
        );
        probe.reset();
        final result = await run(chapters);
        expect(result.skipped, chapters.length);
        expect(result.processed, chapters.length);
        expect(result.downloaded + result.failed, 0);
        final blocks = (chapters.length / CacheDao.presenceBatchSize).ceil();
        expect(probe.selects, blocks);
        expect(probe.updates, blocks);
        expect(probe.maxVariables, lessThanOrEqualTo(503));
        expect(probe.returnedColumns, isNot(contains('value')));
      },
    );
  }

  test(
    'a repeated miss is rechecked after the first download persists it',
    () async {
      final chapters = _chapters(2);
      chapters[1] = chapters[1].copyWith(url: chapters.first.url);
      var loads = 0;
      preloader.configure(
        source: _source,
        book: _book,
        contentLoader: (_, _, chapter, _, _) async {
          loads++;
          await dao.saveCache(_key(chapter), 'downloaded', 0);
          return 'downloaded';
        },
      );
      probe.reset();
      final result = await run(chapters);
      expect(loads, 1);
      expect(result.downloaded, 1);
      expect(result.skipped, 1);
      expect(probe.selects, 2);
    },
  );

  test(
    'deadline passing while the first metadata result waits is rechecked',
    () async {
      final chapters = _chapters(1);
      final key = _key(chapters.first);
      await dao.saveCache(key, 'old body', 0);
      dao.afterFirstRead = (metadata) async {
        final deadline = DateTime.now().millisecondsSinceEpoch + 30;
        await database.customStatement(
          'UPDATE caches SET deadline = ? WHERE key = ?',
          [deadline, key],
        );
        metadata[key] = deadline;
        await Future<void>.delayed(const Duration(milliseconds: 60));
      };
      var loads = 0;
      preloader.configure(
        source: _source,
        book: _book,
        contentLoader: (_, _, _, _, _) async {
          loads++;
          return 'fresh';
        },
      );
      probe.reset();
      final result = await run(chapters);
      expect(loads, 1);
      expect(result.skipped, 0);
      expect(result.downloaded, 1);
      expect(probe.selects, 2);
      expect(probe.deletes, 1);
    },
  );

  test(
    'a superseding batch cancels a paused metadata result without progress',
    () async {
      final chapters = _chapters(1201);
      await dao.saveCaches({
        for (final chapter in chapters) _key(chapter): '正文',
      });
      final started = Completer<void>();
      final release = Completer<void>();
      dao.afterFirstRead = (_) async {
        started.complete();
        await release.future;
      };
      preloader.configure(source: _source, book: _book);
      final progress = <int>[];
      probe.reset();
      final oldTask = preloader.batchCache(
        chapters: chapters,
        start: 0,
        end: chapters.length - 1,
        cacheDao: dao,
        onProgress: (current, _, _, _, _) => progress.add(current),
      );
      BatchCacheResult? latest;
      try {
        await started.future.timeout(const Duration(seconds: 5));
        latest = await preloader.batchCache(
          chapters: chapters,
          start: 1200,
          end: 1200,
          cacheDao: dao,
        );
      } finally {
        release.complete();
      }
      final old = await oldTask;
      expect(old.cancelled, isTrue);
      expect(old.processed, 0);
      expect(progress, isEmpty);
      expect(latest.cancelled, isFalse);
      expect(latest.skipped, 1);
      expect(probe.selects, 2);
      expect(probe.updates, 2);
    },
  );

  test('all-volume ranges do not query body cache metadata', () async {
    final chapters = _chapters(
      3,
    ).map((c) => c.copyWith(isVolume: true)).toList();
    preloader.configure(source: _source, book: _book);
    probe.reset();
    expect((await run(chapters)).skipped, 3);
    expect(probe.selects + probe.updates, 0);
  });
}
