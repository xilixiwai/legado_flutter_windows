import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/ui/reader/chapter_word_count_controller.dart';

/// ⑦-7 抽出 ChapterWordCountController 时钉住的行为。
/// 现状测试：锁住抽取前 read_page.dart 里的表现，不是主张这些行为都最优。
void main() {
  late AppDatabase db;
  late CacheDao cacheDao;
  late int updateCount;
  late ChapterWordCountController controller;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    cacheDao = CacheDao(db);
    updateCount = 0;
    controller = ChapterWordCountController(onUpdated: () => updateCount++);
  });

  tearDown(() async {
    controller.cancelPreload();
    await db.close();
  });

  List<ChapterInfo> chaptersOf(int count, {Set<int> volumes = const {}}) {
    return List.generate(
      count,
      (i) => ChapterInfo(
        title: '第${i + 1}章',
        startByte: i * 100,
        endByte: (i + 1) * 100,
        isVolume: volumes.contains(i),
      ),
    );
  }

  Future<void> preload({
    required List<ChapterInfo> chapters,
    required Future<String?> Function(ChapterInfo) readContent,
    String bookUrl = 'book-1',
    CacheDao? dao,
  }) {
    return controller.preload(
      bookUrl: bookUrl,
      chapters: chapters,
      cacheDao: dao ?? cacheDao,
      readContent: readContent,
    );
  }

  group('countWords', () {
    test('去掉 HTML 标签和全部空白后计数', () {
      expect(ChapterWordCountController.countWords('abc'), 3);
      expect(ChapterWordCountController.countWords('<p>abc</p>'), 3);
      expect(ChapterWordCountController.countWords('a b\tc\nd'), 4);
      expect(ChapterWordCountController.countWords('<div>汉 字</div>'), 2);
      expect(ChapterWordCountController.countWords(''), 0);
      expect(ChapterWordCountController.countWords('   \n\t '), 0);
    });

    test('和会话字数不是一个口径：拉丁字母和数字都算', () {
      // 目录显示章节长度用的是「非空白字符数」，不是「中文字符数」。
      expect(ChapterWordCountController.countWords('abc123'), 6);
    });
  });

  group('record', () {
    test('记下的字数出现在只读视图里', () {
      controller.record(3, 1200);
      expect(controller.counts[3], 1200);
    });

    test('counts 是只读视图，外部改不动', () {
      controller.record(0, 100);
      expect(() => controller.counts[1] = 200, throwsUnsupportedError);
      expect(controller.counts, hasLength(1));
    });

    test('record 不单独写库，等待完整正文预加载', () async {
      controller.record(0, 999);
      final caches = await cacheDao.getAllCaches();
      expect(caches, isEmpty);
    });
  });

  group('preload', () {
    test('算出字数、落库、并通知宿主刷新', () async {
      await preload(
        chapters: chaptersOf(2),
        readContent: (c) async => '正文内容${c.startByte}',
      );

      expect(controller.counts, hasLength(2));
      expect(
        controller.counts[0],
        ChapterWordCountController.countWords('正文内容0'),
      );
      expect(updateCount, greaterThan(0));

      final cached = await cacheDao.getCacheByKey('wordcount_book-1_0');
      expect(
        cached?.value,
        ChapterWordCountController.encodeCachedCount(controller.counts[0]!),
      );
    });

    test('第二次预加载直接吃缓存，不再读正文', () async {
      await preload(chapters: chaptersOf(3), readContent: (c) async => '一二三四五');
      expect(controller.counts, hasLength(3));

      final fresh = ChapterWordCountController(onUpdated: () {});
      var reads = 0;
      await fresh.preload(
        bookUrl: 'book-1',
        chapters: chaptersOf(3),
        cacheDao: cacheDao,
        readContent: (c) async {
          reads++;
          return '一二三四五';
        },
      );

      expect(reads, 0);
      expect(fresh.counts, hasLength(3));
    });

    test('跳过卷标题', () async {
      final read = <int>[];
      await preload(
        chapters: chaptersOf(3, volumes: {1}),
        readContent: (c) async {
          read.add(c.startByte);
          return '正文';
        },
      );

      expect(read, [0, 200]);
      expect(controller.counts.containsKey(1), isFalse);
    });

    test('字数为 0 不落库，留给下次重试', () async {
      await preload(chapters: chaptersOf(1), readContent: (c) async => '   ');

      expect(controller.counts, isEmpty);
      expect(await cacheDao.getAllCaches(), isEmpty);
    });

    test('读不到正文（返回 null）时整轮停下，不写坏数据', () async {
      await preload(chapters: chaptersOf(3), readContent: (c) async => null);

      expect(controller.counts, isEmpty);
      expect(await cacheDao.getAllCaches(), isEmpty);
    });

    test('cacheDao 为空时直接返回，不做任何事', () async {
      await controller.preload(
        bookUrl: 'book-1',
        chapters: chaptersOf(2),
        cacheDao: null,
        readContent: (c) async => '正文',
      );

      expect(controller.counts, isEmpty);
      expect(updateCount, 0);
    });

    test('章节列表为空时直接返回', () async {
      await preload(chapters: const [], readContent: (c) async => '正文');
      expect(controller.counts, isEmpty);
      expect(updateCount, 0);
    });

    test('cancelPreload 能中断进行中的预加载', () async {
      final gate = Completer<String?>();
      final started = Completer<void>();
      var reads = 0;

      final running = preload(
        chapters: chaptersOf(5),
        readContent: (c) async {
          reads++;
          if (reads == 1) {
            started.complete();
            return gate.future;
          }
          return '正文';
        },
      );

      // 等第一章卡在 gate 上，再取消。
      await started.future;
      controller.cancelPreload();
      await running;

      // 取消信号让 Future.any 先完成并返回 null，整轮就此停下。
      expect(reads, 1);
      expect(controller.counts, isEmpty);
      await controller.preload(
        bookUrl: 'book-1',
        chapters: chaptersOf(1),
        cacheDao: cacheDao,
        cacheScope: 'new',
        readContent: (_) async => '新轮正文',
      );
      final updates = updateCount;
      gate.complete('旧轮正文不应覆盖新轮');
      await gate.future;
      await Future<void>.delayed(Duration.zero);
      expect(controller.counts, {0: 4});
      expect(updateCount, updates);
      expect(
        (await cacheDao.getCacheByKey('wordcount_book-1_0'))?.value,
        ChapterWordCountController.encodeCachedCount(4, scope: 'new'),
      );
    });

    test('取消后可以重新预加载（cancelPreload 两次也不炸）', () async {
      controller.cancelPreload();
      controller.cancelPreload();

      await preload(chapters: chaptersOf(2), readContent: (c) async => '正文内容');
      expect(controller.counts, hasLength(2));
    });

    test('预加载提前返回后再取消，不会二次 complete', () async {
      // 空章节列表 → preload 直接 return，Completer 保持上一轮的状态。
      // 抽出来之前这里靠调用点补一个新 Completer 兜着，漏了就抛 StateError。
      await preload(chapters: chaptersOf(1), readContent: (c) async => '正文');
      controller.cancelPreload();
      await preload(chapters: const [], readContent: (c) async => '正文');
      expect(controller.cancelPreload, returnsNormally);
    });
  });

  group('clear', () {
    test('清掉内存和这本书的库缓存', () async {
      await preload(chapters: chaptersOf(2), readContent: (c) async => '正文内容');
      expect(controller.counts, hasLength(2));
      expect(await cacheDao.getAllCaches(), isNotEmpty);

      await controller.clear(bookUrl: 'book-1', cacheDao: cacheDao);

      expect(controller.counts, isEmpty);
      expect(await cacheDao.getAllCaches(), isEmpty);
    });

    test('只清这本书，别的书和别的缓存键不受影响', () async {
      await preload(chapters: chaptersOf(1), readContent: (c) async => '正文内容');
      await cacheDao.saveCache('wordcount_book-2_0', '555', 0);
      await cacheDao.saveCache('other_key', 'keep', 0);

      await controller.clear(bookUrl: 'book-1', cacheDao: cacheDao);

      final keys = (await cacheDao.getAllCaches()).map((c) => c.key).toList();
      expect(keys, containsAll(['wordcount_book-2_0', 'other_key']));
      expect(keys.any((k) => k.startsWith('wordcount_book-1_')), isFalse);
    });

    test('cacheDao 为空时仍清内存', () async {
      controller.record(0, 100);
      await controller.clear(bookUrl: 'book-1', cacheDao: null);
      expect(controller.counts, isEmpty);
    });
  });
}
