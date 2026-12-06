import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_chapter_dao.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/model/web_service_reader_service.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/utils/source_type_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase database;
  late Directory directory;
  late TempProgressManager temporaryProgress;
  BookshelfProvider? provider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    database = AppDatabase.forTesting(NativeDatabase.memory());
    directory = await Directory.systemTemp.createTemp(
      'shelf-catalog-progress-',
    );
    temporaryProgress = TempProgressManager.forTesting(
      '${directory.path}/progress.json',
    );
    await temporaryProgress.ensureLoaded();
  });

  tearDown(() async {
    final shelf = provider;
    if (shelf != null) {
      await shelf.refreshCachedChapterProgress();
      await Future<void>.delayed(Duration.zero);
      await shelf.refreshCachedChapterProgress();
      shelf.dispose();
      provider = null;
    }
    await Future<void>.delayed(Duration.zero);
    temporaryProgress.resetForTesting();
    await database.close();
    await directory.delete(recursive: true);
  });

  Book book(
    String url, {
    int total = 0,
    int index = 3,
    String origin = 'missing',
    int type = 0,
  }) => Book(
    bookUrl: url,
    name: url,
    origin: origin,
    type: type,
    totalChapterNum: total,
    durChapterIndex: index,
    durChapterPos: 17,
    durChapterTime: 123456,
    durChapterTitle: '保存的章标题',
    readConfig: '{"fontSize":20}',
  );

  List<BookChapter> catalog(String url) => [
    BookChapter(
      url: '',
      title: '第一卷',
      isVolume: true,
      baseUrl: url,
      bookUrl: url,
      index: 0,
    ),
    BookChapter(
      url: '$url/ch1',
      title: '第一章',
      baseUrl: url,
      bookUrl: url,
      index: 1,
    ),
    BookChapter(
      url: '$url/volume',
      title: '第二卷',
      isVolume: true,
      baseUrl: url,
      bookUrl: url,
      index: 2,
    ),
    BookChapter(
      url: '$url/ch2',
      title: '第二章',
      baseUrl: url,
      bookUrl: url,
      index: 3,
    ),
    BookChapter(
      url: '$url/ch3',
      title: '第三章',
      baseUrl: url,
      bookUrl: url,
      index: 4,
    ),
  ];

  Future<void> saveLocal(Book target, {bool gap = false}) async {
    final chapters = catalog(target.bookUrl);
    await BookChapterDao(database).importChapters([
      for (var i = 0; i < chapters.length; i++)
        if (!gap || i != 2)
          ChaptersCompanion.insert(
            url: '${target.bookUrl}#chapter=$i',
            title: chapters[i].title,
            baseUrl: target.bookUrl,
            bookUrl: target.bookUrl,
            index: i,
            isVolume: Value(chapters[i].isVolume),
            start: Value(i * 100),
            end: Value((i + 1) * 100),
          ),
    ]);
  }

  Future<void> saveToc(Book target, {String? value, int deadline = 0}) =>
      CacheDao(database)
          .insertCache(
            CachesCompanion.insert(
              key: BookChapterListService.tocCacheKey(target.bookUrl),
              value: Value(
                value ??
                    jsonEncode(
                      catalog(target.bookUrl).map((c) => c.toJson()).toList(),
                    ),
              ),
              deadline: Value(deadline),
              bookUrl: Value(target.bookUrl),
              kind: const Value('toc'),
              lastAccessAt: const Value(98765),
            ),
          )
          .then((_) {});

  Future<BookshelfProvider> loadShelf() async {
    final shelf = BookshelfProvider(database, tempProgress: temporaryProgress);
    provider = shelf;
    await shelf.loadBooks();
    await shelf.loadGroups();
    await Future<void>.delayed(Duration.zero);
    await shelf.refreshCachedChapterProgress();
    return shelf;
  }

  Future<void> saveSource(String origin, int sourceType) => database
      .into(database.bookSources)
      .insert(
        BookSourcesCompanion.insert(
          bookSourceUrl: origin,
          bookSourceName: '目录类型测试',
          bookSourceType: Value(sourceType),
          ruleToc: const Value(
            '{"chapterList":"a","chapterName":"@text","chapterUrl":"@href"}',
          ),
        ),
      )
      .then((_) {});

  test('本地和在线存量缓存回填有效N，保留原始位置与阅读时间', () async {
    final local = book('local://unavailable.txt', total: -1);
    final online = book('https://source.invalid/book/online');
    await BookDao(database).insertOrUpdateEntities([local, online]);
    await saveLocal(local);
    await saveToc(online);

    final shelf = await loadShelf();

    for (final original in [local, online]) {
      final expected = original.copyWith(totalChapterNum: 3).toJson();
      expect(shelf.getCachedBook(original.bookUrl)!.toJson(), expected);
      expect(
        shelf.books.firstWhere((b) => b.bookUrl == original.bookUrl).toJson(),
        expected,
      );
      expect(
        (await BookDao(
          database,
        ).getBookEntityByUrl(original.bookUrl))!.toJson(),
        expected,
      );
      expect(
        shelf.effectiveChapterIndexFor(shelf.getCachedBook(original.bookUrl)!),
        1,
      );
    }
  });

  test('Web Service存量目录快照同样只读回填并保持访问时间', () async {
    final target = book('https://web-service.invalid/snapshot');
    await BookDao(database).insertOrUpdateEntity(target);
    final key = WebServiceReaderService.chapterSnapshotCacheKey(target.bookUrl);
    await CacheDao(database).insertCache(
      CachesCompanion.insert(
        key: key,
        value: Value(
          jsonEncode(catalog(target.bookUrl).map((c) => c.toJson()).toList()),
        ),
        kind: const Value('chapterSnapshot'),
        lastAccessAt: const Value(123),
      ),
    );
    final before = await CacheDao(database).getCacheByKey(key);

    final shelf = await loadShelf();

    expect(shelf.getCachedBook(target.bookUrl)!.totalChapterNum, 3);
    expect(
      shelf.effectiveChapterIndexFor(shelf.getCachedBook(target.bookUrl)!),
      1,
    );
    expect(await CacheDao(database).getCacheByKey(key), before);
    expect(
      (await BookDao(database).getBookByUrl(target.bookUrl))!.durChapterIndex,
      3,
    );
  });

  test('安全回填只读缓存字段和目录，重复加载不改value、deadline及访问时间', () async {
    final local = book('local://cached-only.epub');
    final online = book('https://source.invalid/book/cached-only');
    await BookDao(database).insertOrUpdateEntities([local, online]);
    await saveLocal(local);
    await saveToc(online);
    final beforeChapters = jsonEncode(
      (await BookChapterDao(
        database,
      ).getChaptersByBookUrl(local.bookUrl)).map((c) => c.toJson()).toList(),
    );
    final key = BookChapterListService.tocCacheKey(online.bookUrl);
    final beforeCache = (await CacheDao(database).getCacheByKey(key))!;

    final shelf = await loadShelf();
    await shelf.refreshCachedChapterProgress();
    await shelf.refreshCachedChapterProgress();
    await shelf.loadBooks();

    expect(
      jsonEncode(
        (await BookChapterDao(
          database,
        ).getChaptersByBookUrl(local.bookUrl)).map((c) => c.toJson()).toList(),
      ),
      beforeChapters,
    );
    expect(await CacheDao(database).getCacheByKey(key), beforeCache);
    expect((await CacheDao(database).getCacheByKey(key))!.lastAccessAt, 98765);
    expect(
      (await BookDao(database).getBookEntityByUrl(local.bookUrl))!.toJson(),
      local.copyWith(totalChapterNum: 3).toJson(),
    );
    expect(
      (await BookDao(database).getBookEntityByUrl(online.bookUrl))!.toJson(),
      online.copyWith(totalChapterNum: 3).toJson(),
    );
  });

  test('损坏JSON、非Map条目、过期缓存和不连续本地目录均不回填或删除缓存', () async {
    final bad = book('https://source.invalid/book/bad-json');
    final mixed = book('https://source.invalid/book/mixed-json');
    final expired = book('https://source.invalid/book/expired');
    final gap = book('local://gapped.txt');
    final originals = [bad, mixed, expired, gap];
    await BookDao(database).insertOrUpdateEntities(originals);
    await saveToc(bad, value: '{broken-json');
    await saveToc(
      mixed,
      value: jsonEncode([...catalog(mixed.bookUrl).map((c) => c.toJson()), 7]),
    );
    await saveToc(
      expired,
      deadline: DateTime.now().millisecondsSinceEpoch - 1000,
    );
    await saveLocal(gap, gap: true);
    final beforeCaches = (await CacheDao(
      database,
    ).getAllCaches()).map((c) => c.toJson()).toList();
    final beforeChapters = await BookChapterDao(
      database,
    ).getChaptersByBookUrl(gap.bookUrl);

    final shelf = await loadShelf();
    await shelf.refreshCachedChapterProgress();

    for (final original in originals) {
      expect(
        shelf.getCachedBook(original.bookUrl)!.toJson(),
        original.toJson(),
      );
      expect(
        (await BookDao(
          database,
        ).getBookEntityByUrl(original.bookUrl))!.toJson(),
        original.toJson(),
      );
    }
    expect(
      (await CacheDao(database).getAllCaches()).map((c) => c.toJson()).toList(),
      beforeCaches,
    );
    expect(
      await BookChapterDao(database).getChaptersByBookUrl(gap.bookUrl),
      beforeChapters,
    );
  });

  test('DAO目录总数更新即时同步书架，但不覆盖内存中尚未落盘的新进度', () async {
    final original = book('https://source.invalid/book/active', total: 10);
    final dao = BookDao(database);
    await dao.insertOrUpdateEntity(original);
    final shelf = await loadShelf();
    shelf.updateBookProgress(original.bookUrl, 7, 55, '正在阅读的新章节');
    final before = shelf.getCachedBook(original.bookUrl)!;
    // 两份内存对象分别生成进度时间，目录更新应保留各自的完整快照。
    final beforeVisible = shelf.books.single;
    final changed = Completer<void>();
    void listener() {
      if (shelf.getCachedBook(original.bookUrl)!.totalChapterNum == 40 &&
          !changed.isCompleted) {
        changed.complete();
      }
    }

    shelf.addListener(listener);
    try {
      await dao.updateTotalChapterNum(original.bookUrl, 40);
      await changed.future.timeout(const Duration(seconds: 3));
      await shelf.refreshCachedChapterProgress();
      expect(
        shelf.getCachedBook(original.bookUrl)!.toJson(),
        before.copyWith(totalChapterNum: 40).toJson(),
      );
      expect(
        shelf.books.single.toJson(),
        beforeVisible.copyWith(totalChapterNum: 40).toJson(),
      );
      expect(
        (await dao.getBookEntityByUrl(original.bookUrl))!.toJson(),
        original.copyWith(totalChapterNum: 40).toJson(),
      );
      await dao.updateTotalChapterNum(original.bookUrl, 0);
      await dao.updateTotalChapterNum(original.bookUrl, -1);
      expect((await dao.getBookByUrl(original.bookUrl))!.totalChapterNum, 40);
    } finally {
      shelf.removeListener(listener);
    }
  });

  test('小说音频保留原目录坐标，漫画按URL过滤后坐标，视频不重复剔卷', () async {
    const mangaOrigin = 'https://manga-source.invalid';
    const audioOrigin = 'https://audio-source.invalid';
    await saveSource(mangaOrigin, SourceTypeUtils.bookSourceTypeImage);
    await saveSource(audioOrigin, SourceTypeUtils.bookSourceTypeAudio);
    final cases = <({Book target, int effective})>[
      (target: book('https://source.invalid/novel', index: 4), effective: 2),
      (
        target: book(
          'https://source.invalid/audio',
          index: 4,
          origin: audioOrigin,
        ),
        effective: 2,
      ),
      (
        target: book(
          'https://source.invalid/manga',
          index: 3,
          origin: mangaOrigin,
        ),
        effective: 2,
      ),
      (
        target: book(
          'https://source.invalid/typed-manga',
          index: 3,
          type: SourceTypeUtils.bookTypeImage,
        ),
        effective: 2,
      ),
      (
        target: book('https://source.invalid/video/series', index: 1),
        effective: 1,
      ),
    ];
    await BookDao(database).insertOrUpdateEntities(cases.map((c) => c.target));
    for (final entry in cases) {
      await saveToc(entry.target);
    }

    final shelf = await loadShelf();

    for (final entry in cases) {
      final cached = shelf.getCachedBook(entry.target.bookUrl)!;
      expect(cached.totalChapterNum, 3, reason: entry.target.bookUrl);
      expect(
        cached.durChapterIndex,
        entry.target.durChapterIndex,
        reason: '不迁移播放器/阅读器坐标',
      );
      expect(
        shelf.effectiveChapterIndexFor(cached),
        entry.effective,
        reason: entry.target.bookUrl,
      );
    }
  });

  test('无缓存目录时保持可靠N和未知N，已配置在线书源也不主动联网', () async {
    const origin = 'https://network-forbidden.invalid';
    await saveSource(origin, SourceTypeUtils.bookSourceTypeDefault);
    final reliable = book('$origin/book/reliable', total: 87, origin: origin);
    final unknown = book('$origin/book/unknown', origin: origin);
    await BookDao(database).insertOrUpdateEntities([reliable, unknown]);
    var networkAttempts = 0;

    await HttpOverrides.runZoned(
      () async {
        final shelf = await loadShelf();
        await shelf.refreshCachedChapterProgress();
        expect(
          shelf.getCachedBook(reliable.bookUrl)!.toJson(),
          reliable.toJson(),
        );
        expect(
          shelf.getCachedBook(unknown.bookUrl)!.toJson(),
          unknown.toJson(),
        );
        expect(
          shelf.effectiveChapterIndexFor(reliable),
          reliable.durChapterIndex,
        );
        expect(await CacheDao(database).getAllCaches(), isEmpty);
      },
      createHttpClient: (_) {
        networkAttempts++;
        throw StateError('缓存回填禁止发起网络请求');
      },
    );

    expect(networkAttempts, 0);
  });

  test('在线书有遗留chapters时优先可靠toc，不用旧两章覆盖新三章目录', () async {
    final target = book('https://source.invalid/book/legacy-overlap');
    await BookDao(database).insertOrUpdateEntity(target);
    await BookChapterDao(database).importChapters([
      for (var i = 0; i < 2; i++)
        ChaptersCompanion.insert(
          url: '${target.bookUrl}#legacy=$i',
          title: '旧目录第${i + 1}章',
          baseUrl: target.bookUrl,
          bookUrl: target.bookUrl,
          index: i,
        ),
    ]);
    await saveToc(target);
    final oldChapters = await BookChapterDao(
      database,
    ).getChaptersByBookUrl(target.bookUrl);

    final shelf = await loadShelf();

    final cached = shelf.getCachedBook(target.bookUrl)!;
    expect(cached.totalChapterNum, 3);
    expect(shelf.effectiveChapterIndexFor(cached), 1);
    expect(
      (await BookDao(database).getBookByUrl(target.bookUrl))!.totalChapterNum,
      3,
    );
    expect(
      await BookChapterDao(database).getChaptersByBookUrl(target.bookUrl),
      oldChapters,
    );
  });

  test('目录有效N不变也通过真实同步信号重读卷标题映射', () async {
    final target = book(
      'https://source.invalid/book/same-total-refresh',
      total: 2,
      index: 1,
    );
    final initial = [
      catalog(target.bookUrl)[0],
      catalog(target.bookUrl)[1],
      catalog(target.bookUrl)[3].copyWith(index: 2),
    ];
    final refreshed = [
      initial[1].copyWith(index: 0),
      initial[2].copyWith(index: 1),
      initial[0].copyWith(index: 2),
    ];
    await BookDao(database).insertOrUpdateEntity(target);
    await saveToc(
      target,
      value: jsonEncode(initial.map((c) => c.toJson()).toList()),
    );
    final shelf = await loadShelf();
    expect(
      shelf.effectiveChapterIndexFor(shelf.getCachedBook(target.bookUrl)!),
      0,
    );
    final mapped = Completer<void>();
    void listener() {
      final current = shelf.getCachedBook(target.bookUrl)!;
      if (shelf.effectiveChapterIndexFor(current) == 1 && !mapped.isCompleted) {
        mapped.complete();
      }
    }

    shelf.addListener(listener);
    try {
      final key = BookChapterListService.tocCacheKey(target.bookUrl);
      await (database.update(
        database.caches,
      )..where((row) => row.key.equals(key))).write(
        CachesCompanion(
          value: Value(jsonEncode(refreshed.map((c) => c.toJson()).toList())),
        ),
      );
      await BookDao(database).updateTotalChapterNum(target.bookUrl, 2);
      // Do not refresh explicitly: this regression must prove the DAO signal
      // invalidates the map even when the stored denominator is unchanged.
      await mapped.future.timeout(const Duration(seconds: 3));

      final current = shelf.getCachedBook(target.bookUrl)!;
      expect(current.totalChapterNum, 2);
      expect(current.durChapterIndex, 1);
      expect(shelf.effectiveChapterIndexFor(current), 1);
    } finally {
      shelf.removeListener(listener);
    }
  });

  test('相同URL的目录同步信号仅作用于所属数据库', () async {
    final target = book(
      'https://source.invalid/book/shared-url-two-databases',
      total: 2,
      index: 1,
    );
    final initial = [
      catalog(target.bookUrl)[0],
      catalog(target.bookUrl)[1],
      catalog(target.bookUrl)[3].copyWith(index: 2),
    ];
    final initialJson = jsonEncode(initial.map((c) => c.toJson()).toList());
    final refreshed = [
      initial[1].copyWith(index: 0),
      initial[2].copyWith(index: 1),
      initial[0].copyWith(index: 2),
    ];
    await BookDao(database).insertOrUpdateEntity(target);
    await saveToc(target, value: initialJson);
    final shelf = await loadShelf();
    final otherDatabase = AppDatabase.forTesting(NativeDatabase.memory());
    final otherTemporaryProgress = TempProgressManager.forTesting(
      '${directory.path}/other-progress.json',
    );
    BookshelfProvider? otherShelf;
    try {
      await otherTemporaryProgress.ensureLoaded();
      await BookDao(otherDatabase).insertOrUpdateEntity(target);
      final key = BookChapterListService.tocCacheKey(target.bookUrl);
      await CacheDao(otherDatabase).insertCache(
        CachesCompanion.insert(
          key: key,
          value: Value(initialJson),
          deadline: const Value(0),
          lastAccessAt: const Value(45678),
        ),
      );
      final other = BookshelfProvider(
        otherDatabase,
        tempProgress: otherTemporaryProgress,
      );
      otherShelf = other;
      await other.loadBooks();
      await other.loadGroups();
      await Future<void>.delayed(Duration.zero);
      await other.refreshCachedChapterProgress();
      expect(
        shelf.effectiveChapterIndexFor(shelf.getCachedBook(target.bookUrl)!),
        0,
      );
      expect(
        other.effectiveChapterIndexFor(other.getCachedBook(target.bookUrl)!),
        0,
      );
      var otherNotifications = 0;
      void otherListener() => otherNotifications++;
      final mapped = Completer<void>();
      void listener() {
        if (shelf.effectiveChapterIndexFor(
                  shelf.getCachedBook(target.bookUrl)!,
                ) ==
                1 &&
            !mapped.isCompleted) {
          mapped.complete();
        }
      }

      shelf.addListener(listener);
      other.addListener(otherListener);
      try {
        await (database.update(
          database.caches,
        )..where((row) => row.key.equals(key))).write(
          CachesCompanion(
            value: Value(jsonEncode(refreshed.map((c) => c.toJson()).toList())),
          ),
        );
        await BookDao(database).updateTotalChapterNum(target.bookUrl, 2);
        await mapped.future.timeout(const Duration(seconds: 3));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(otherNotifications, 0);
        expect(
          other.effectiveChapterIndexFor(other.getCachedBook(target.bookUrl)!),
          0,
        );
        expect(
          (await CacheDao(otherDatabase).getCacheByKey(key))!.value,
          initialJson,
        );
        expect(
          (await BookDao(
            otherDatabase,
          ).getBookEntityByUrl(target.bookUrl))!.toJson(),
          target.toJson(),
        );
      } finally {
        shelf.removeListener(listener);
        other.removeListener(otherListener);
      }
    } finally {
      final other = otherShelf;
      if (other != null) {
        await other.refreshCachedChapterProgress();
        await Future<void>.delayed(Duration.zero);
        other.dispose();
      }
      otherTemporaryProgress.resetForTesting();
      await Future<void>.delayed(Duration.zero);
      await otherDatabase.close();
    }
  });
}
