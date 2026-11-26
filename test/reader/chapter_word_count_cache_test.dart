import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/ui/reader/chapter_word_count_controller.dart';

class _DelayedCacheDao extends CacheDao {
  _DelayedCacheDao(super.db);

  final started = Completer<void>();
  final release = Completer<void>();

  @override
  Future<List<Cache>> getAllCaches() async {
    final snapshot = await super.getAllCaches();
    started.complete();
    await release.future;
    return snapshot;
  }
}

void main() {
  late AppDatabase db;
  late CacheDao dao;
  late ChapterWordCountController controller;
  const key = 'wordcount_book-1_0';
  const chapters = [ChapterInfo(title: '正文', startByte: 0, endByte: 100)];

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = CacheDao(db);
    controller = ChapterWordCountController(onUpdated: () {});
  });

  tearDown(() async {
    controller.cancelPreload();
    await db.close();
  });

  Future<void> load({
    List<ChapterInfo> directory = chapters,
    CacheDao? cacheDao,
    Future<String?> Function(ChapterInfo)? readContent,
    String scope = '',
  }) => controller.preload(
    bookUrl: 'book-1',
    chapters: directory,
    cacheDao: cacheDao ?? dao,
    readContent: readContent ?? (_) async => '正文AB',
    cacheScope: scope,
  );

  test('默认TXT计数保持非空白UTF16码元合同', () {
    expect(ChapterWordCountController.countWords('甲😀 A1'), 5);
  });

  test('旧数字忽略并重算，其他书和其他缓存保持', () async {
    await dao.saveCaches({
      key: '999',
      'wordcount_book-2_0': '777',
      'other_key': 'keep',
    });
    var reads = 0;
    await load(
      readContent: (_) async {
        reads++;
        return '正文AB';
      },
    );

    expect(reads, 1);
    expect(controller.counts, {0: 4});
    expect(
      (await dao.getCacheByKey(key))?.value,
      ChapterWordCountController.encodeCachedCount(4),
    );
    expect((await dao.getCacheByKey('wordcount_book-2_0'))?.value, '777');
    expect((await dao.getCacheByKey('other_key'))?.value, 'keep');
  });

  test('重新创建Controller复用新口径持久值，不重读正文', () async {
    await load();
    expect(
      (await dao.getCacheByKey(key))?.value,
      ChapterWordCountController.encodeCachedCount(4),
    );
    controller = ChapterWordCountController(onUpdated: () {});
    var reads = 0;
    await load(
      readContent: (_) async {
        reads++;
        return '不应读取的另一份正文';
      },
    );

    expect(reads, 0);
    expect(controller.counts, {0: 4});
  });

  for (final cachedValue in [
    '30',
    ChapterWordCountController.encodeCachedCount(30),
  ]) {
    test('卷和越界缓存不进入当前字数表：$cachedValue', () async {
      await dao.saveCaches({
        key: '999',
        'wordcount_book-1_1': cachedValue,
        'wordcount_book-1_2': cachedValue,
        'wordcount_book-1_-1': cachedValue,
      });
      final reads = <int>[];
      await load(
        directory: [
          ...chapters,
          const ChapterInfo(
            title: '卷',
            startByte: 100,
            endByte: 200,
            isVolume: true,
          ),
        ],
        readContent: (chapter) async {
          reads.add(chapter.startByte);
          return '正文AB';
        },
      );

      expect(reads, [0]);
      expect(controller.counts, {0: 4});
    });
  }

  test('已record的当前章也能在预载后得到持久值', () async {
    controller.record(0, 4);
    await load();

    expect(controller.counts, {0: 4});
    expect(
      (await dao.getCacheByKey(key))?.value,
      ChapterWordCountController.encodeCachedCount(4),
    );
  });

  for (final cachedValue in [
    '2',
    ChapterWordCountController.encodeCachedCount(2),
  ]) {
    test('缓存快照读取期间record不被覆盖：$cachedValue', () async {
      await dao.saveCache(key, cachedValue, 0);
      final delayedDao = _DelayedCacheDao(db);
      final pending = load(cacheDao: delayedDao);
      try {
        await delayedDao.started.future.timeout(const Duration(seconds: 5));
        controller.record(0, 4);
      } finally {
        delayedDao.release.complete();
        await pending;
      }

      expect(controller.counts, {0: 4});
    });
  }

  test('旧scope的缓存快照晚归不能污染已开始的新一轮', () async {
    await dao.saveCache(
      key,
      ChapterWordCountController.encodeCachedCount(999, scope: 'old'),
      0,
    );
    final delayed = _DelayedCacheDao(db);
    final old = load(cacheDao: delayed, scope: 'old');
    await delayed.started.future;
    try {
      controller.cancelPreload();
      await load(scope: 'new', readContent: (_) async => null);
      expect(controller.counts, isEmpty);
    } finally {
      delayed.release.complete();
      await old;
    }
    expect(controller.counts, isEmpty, reason: '新轮重置取消状态后，旧轮仍须保持失效');
  });
}
