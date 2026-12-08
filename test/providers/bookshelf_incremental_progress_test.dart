import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/utils/source_type_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/reader_lifecycle.dart';

const _timeout = Duration(seconds: 5);

class _ReadGate {
  final String key;
  final Object? failure;
  final entered = Completer<void>();
  final released = Completer<void>();

  _ReadGate(this.key, {this.failure});

  void release() {
    if (!released.isCompleted) released.complete();
  }
}

class _CatalogProbe extends QueryInterceptor {
  final catalogReads = <String>[];
  var sourceReads = 0;
  _ReadGate? gate;

  void clear() {
    catalogReads.clear();
    sourceReads = 0;
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final normalized = statement.toLowerCase().replaceAll('"', '');
    final cacheRead = normalized.contains('from caches');
    final sourceRead = normalized.contains('from book_sources');
    if (cacheRead) {
      catalogReads.addAll(
        args.whereType<String>().where((a) => a.startsWith('toc_')),
      );
    }
    if (sourceRead) sourceReads++;
    final rows = await executor.runSelect(statement, args);
    final current = gate;
    if (current != null &&
        ((cacheRead && args.contains(current.key)) ||
            (sourceRead && current.key == 'book_sources'))) {
      gate = null;
      current.entered.complete();
      await current.released.future;
      if (current.failure case final failure?) throw failure;
    }
    return rows;
  }
}

class _ShelfFixture {
  final probe = _CatalogProbe();
  late final AppDatabase database;
  late final Directory directory;
  late final TempProgressManager temporaryProgress;
  BookshelfProvider? shelf;
  bool databaseClosed = false;

  Future<void> initialize() async {
    SharedPreferences.setMockInitialValues({});
    database = AppDatabase.forTesting(
      NativeDatabase.memory().interceptWith(probe),
    );
    directory = await Directory.systemTemp.createTemp('shelf-incremental-');
    temporaryProgress = TempProgressManager.forTesting(
      '${directory.path}/progress.json',
    );
    await temporaryProgress.ensureLoaded();
  }

  Book book(int index, {String origin = 'missing'}) => Book(
    bookUrl: 'https://incremental.invalid/book/$index',
    name: '书籍$index',
    origin: origin,
    totalChapterNum: 2,
    durChapterIndex: 1,
    durChapterPos: 7,
    durChapterTime: 1234,
  );

  List<BookChapter> catalog(Book book, {bool volumeFirst = true}) {
    final entries = [
      BookChapter(
        url: '${book.bookUrl}/volume',
        title: '第一卷',
        isVolume: true,
        baseUrl: book.bookUrl,
        bookUrl: book.bookUrl,
        index: 0,
      ),
      BookChapter(
        url: '${book.bookUrl}/one',
        title: '第一章',
        baseUrl: book.bookUrl,
        bookUrl: book.bookUrl,
        index: 1,
      ),
      BookChapter(
        url: '${book.bookUrl}/two',
        title: '第二章',
        baseUrl: book.bookUrl,
        bookUrl: book.bookUrl,
        index: 2,
      ),
    ];
    return volumeFirst
        ? entries
        : [
            entries[1].copyWith(index: 0),
            entries[2].copyWith(index: 1),
            entries[0].copyWith(index: 2),
          ];
  }

  String key(Book book) => BookChapterListService.tocCacheKey(book.bookUrl);

  Future<void> saveCatalog(Book book, {bool volumeFirst = true}) =>
      CacheDao(database).saveCache(
        key(book),
        jsonEncode(
          catalog(
            book,
            volumeFirst: volumeFirst,
          ).map((chapter) => chapter.toJson()).toList(),
        ),
        0,
        bookUrl: book.bookUrl,
        kind: 'toc',
      );

  Future<void> seed(int count) async {
    final books = List.generate(count, book);
    await BookDao(database).insertOrUpdateEntities(books);
    for (final book in books) {
      await saveCatalog(book);
    }
  }

  Future<BookshelfProvider> load() async {
    final provider = BookshelfProvider(
      database,
      tempProgress: temporaryProgress,
    );
    shelf = provider;
    await provider.loadBooks();
    await provider.loadGroups();
    await Future<void>.delayed(Duration.zero);
    await provider.refreshCachedChapterProgress(bookUrls: const []);
    probe.clear();
    return provider;
  }

  Future<void> drain() async {
    await Future<void>.delayed(Duration.zero);
    await shelf!
        .refreshCachedChapterProgress(bookUrls: const [])
        .timeout(_timeout);
  }

  Future<void> close() async {
    probe.gate?.release();
    final provider = shelf;
    try {
      if (provider != null) await drain();
    } finally {
      provider?.dispose();
      shelf = null;
      await Future<void>.delayed(Duration.zero);
      try {
        if (!databaseClosed) {
          await database.close().timeout(_timeout);
          databaseClosed = true;
        }
      } finally {
        temporaryProgress.resetForTesting();
        if (directory.parent.absolute.path !=
            Directory.systemTemp.absolute.path) {
          throw StateError('临时目录必须位于本轮创建的 systemTemp 下');
        }
        await directory.delete(recursive: true);
      }
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _ShelfFixture fixture;

  setUp(() async {
    fixture = _ShelfFixture();
    await fixture.initialize();
  });
  tearDown(() => fixture.close());

  for (final size in [1, 32, 128]) {
    test('$size本书架的单书同N目录事件仅读取目标目录，不重读书源', () async {
      await fixture.seed(size);
      final shelf = await fixture.load();
      final target = fixture.book(size - 1);
      final notified = Completer<void>();
      void listener() {
        if (!notified.isCompleted) notified.complete();
      }

      shelf.addListener(listener);
      try {
        await BookDao(
          fixture.database,
        ).updateTotalChapterNum(target.bookUrl, 2);
        await notified.future.timeout(_timeout);
        await fixture.drain();
        expect(fixture.probe.catalogReads, [fixture.key(target)]);
        expect(fixture.probe.sourceReads, 0);
      } finally {
        shelf.removeListener(listener);
      }
    });
  }

  test('增量执行中追加不同脏书及同书再次变脏，后轮均补刷', () async {
    await fixture.seed(3);
    final shelf = await fixture.load();
    final a = fixture.book(0), b = fixture.book(1);
    final gate = _ReadGate(fixture.key(a));
    fixture.probe.gate = gate;
    final first = shelf.refreshCachedChapterProgress(bookUrls: [a.bookUrl]);
    try {
      await gate.entered.future.timeout(_timeout);
      final pending = shelf.refreshCachedChapterProgress(
        bookUrls: [b.bookUrl, b.bookUrl, a.bookUrl],
      );
      gate.release();
      await Future.wait([first, pending]).timeout(_timeout);
      expect(
        fixture.probe.catalogReads.where((key) => key == fixture.key(a)),
        hasLength(2),
      );
      expect(
        fixture.probe.catalogReads.where((key) => key == fixture.key(b)),
        hasLength(1),
      );
      expect(fixture.probe.catalogReads.toSet(), {
        fixture.key(a),
        fixture.key(b),
      });
    } finally {
      gate.release();
    }
  });

  test('增量执行中请求全量，随后增量不能吞掉全量待办', () async {
    await fixture.seed(3);
    final shelf = await fixture.load();
    final a = fixture.book(0), b = fixture.book(1);
    final gate = _ReadGate(fixture.key(a));
    fixture.probe.gate = gate;
    final first = shelf.refreshCachedChapterProgress(bookUrls: [a.bookUrl]);
    try {
      await gate.entered.future.timeout(_timeout);
      final full = shelf.refreshCachedChapterProgress();
      final incremental = shelf.refreshCachedChapterProgress(
        bookUrls: [b.bookUrl],
      );
      gate.release();
      await Future.wait([first, full, incremental]).timeout(_timeout);
      expect(fixture.probe.catalogReads.toSet(), {
        for (var i = 0; i < 3; i++) fixture.key(fixture.book(i)),
      });
      expect(fixture.probe.catalogReads, hasLength(4));
    } finally {
      gate.release();
    }
  });

  test('全量执行期间目标再次变脏，不能被当前全量快照清除', () async {
    await fixture.seed(3);
    final shelf = await fixture.load();
    final target = shelf.books.first;
    final gate = _ReadGate(fixture.key(target));
    fixture.probe.gate = gate;
    final full = shelf.refreshCachedChapterProgress();
    try {
      await gate.entered.future.timeout(_timeout);
      final incremental = shelf.refreshCachedChapterProgress(
        bookUrls: [target.bookUrl],
      );
      gate.release();
      await Future.wait([full, incremental]).timeout(_timeout);
      expect(fixture.probe.catalogReads, hasLength(4));
      expect(
        fixture.probe.catalogReads.where((key) => key == fixture.key(target)),
        hasLength(2),
      );
    } finally {
      gate.release();
    }
  });

  test('书源读取失败也排空其间新排队的脏书与全量请求', () async {
    await fixture.seed(3);
    final shelf = await fixture.load();
    await fixture.database
        .into(fixture.database.bookSources)
        .insert(
          BookSourcesCompanion.insert(
            bookSourceUrl: 'https://incremental.invalid/new-source',
            bookSourceName: '触发来源快照失效',
          ),
        );
    await Future<void>.delayed(Duration.zero);
    final gate = _ReadGate(
      'book_sources',
      failure: StateError('injected source read failure'),
    );
    fixture.probe.gate = gate;
    final first = shelf.refreshCachedChapterProgress(
      bookUrls: [fixture.book(0).bookUrl],
    );
    try {
      await gate.entered.future.timeout(_timeout);
      final incremental = shelf.refreshCachedChapterProgress(
        bookUrls: [fixture.book(1).bookUrl],
      );
      final full = shelf.refreshCachedChapterProgress();
      gate.release();
      await Future.wait([first, incremental, full]).timeout(_timeout);
      expect(fixture.probe.sourceReads, 2);
      expect(fixture.probe.catalogReads, hasLength(3));
      expect(fixture.probe.catalogReads.toSet(), {
        for (var i = 0; i < 3; i++) fixture.key(fixture.book(i)),
      });
    } finally {
      gate.release();
    }
  });

  test('同N卷标题移动及未落盘新阅读位置均保留，其他书映射不重建', () async {
    await fixture.seed(2);
    final shelf = await fixture.load();
    final target = fixture.book(0), other = fixture.book(1);
    expect(shelf.effectiveChapterIndexFor(target), 0);
    await fixture.saveCatalog(target, volumeFirst: false);
    shelf.updateBookProgress(target.bookUrl, 1, 99, '尚未落盘的新进度');
    final before = shelf.getCachedBook(target.bookUrl)!;
    fixture.probe.clear();
    final changed = Completer<void>();
    void listener() {
      if (shelf.effectiveChapterIndexFor(before) == 1 && !changed.isCompleted) {
        changed.complete();
      }
    }

    shelf.addListener(listener);
    try {
      await BookDao(fixture.database).updateTotalChapterNum(target.bookUrl, 2);
      await changed.future.timeout(_timeout);
      await fixture.drain();
      expect(shelf.getCachedBook(target.bookUrl)!.toJson(), before.toJson());
      expect(shelf.effectiveChapterIndexFor(other), 0);
      expect(fixture.probe.catalogReads, [fixture.key(target)]);
      expect(
        (await BookDao(
          fixture.database,
        ).getBookByUrl(target.bookUrl))!.durChapterPos,
        7,
      );
    } finally {
      shelf.removeListener(listener);
    }
  });

  test('书源表变更使复用快照失效，下一次增量采用新来源类型', () async {
    const origin = 'https://incremental.invalid/source';
    final target = fixture.book(0, origin: origin);
    await BookDao(fixture.database).insertOrUpdateEntity(target);
    await fixture.saveCatalog(target);
    await fixture.database
        .into(fixture.database.bookSources)
        .insert(
          BookSourcesCompanion.insert(
            bookSourceUrl: origin,
            bookSourceName: '源类型/video/',
            bookSourceType: const Value(0),
          ),
        );
    final shelf = await fixture.load();
    expect(shelf.effectiveChapterIndexFor(target), 1);
    final initialReads = fixture.probe.sourceReads;
    await (fixture.database.update(
      fixture.database.bookSources,
    )..where((row) => row.bookSourceUrl.equals(origin))).write(
      const BookSourcesCompanion(
        bookSourceType: Value(SourceTypeUtils.bookSourceTypeImage),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    await shelf.refreshCachedChapterProgress(bookUrls: [target.bookUrl]);
    expect(fixture.probe.sourceReads, greaterThan(initialReads));
    expect(fixture.probe.catalogReads, [fixture.key(target)]);
    expect(shelf.effectiveChapterIndexFor(target), 0);
  });

  test('书源查询进行中再次变更，不发布旧来源映射且后轮采用最新快照', () async {
    const origin = 'https://incremental.invalid/source-race';
    final target = fixture.book(0, origin: origin);
    await BookDao(fixture.database).insertOrUpdateEntity(target);
    await fixture.saveCatalog(target);
    await fixture.database
        .into(fixture.database.bookSources)
        .insert(
          BookSourcesCompanion.insert(
            bookSourceUrl: origin,
            bookSourceName: '源类型/video/',
            bookSourceType: const Value(0),
          ),
        );
    final shelf = await fixture.load();
    expect(shelf.effectiveChapterIndexFor(target), 1);
    Future<void> setType(int type) async {
      await (fixture.database.update(fixture.database.bookSources)
            ..where((row) => row.bookSourceUrl.equals(origin)))
          .write(BookSourcesCompanion(bookSourceType: Value(type)));
      await Future<void>.delayed(Duration.zero);
    }

    await setType(SourceTypeUtils.bookSourceTypeAudio);
    final gate = _ReadGate('book_sources');
    fixture.probe.gate = gate;
    final published = <int>[];
    void listener() => published.add(shelf.effectiveChapterIndexFor(target));
    shelf.addListener(listener);
    final task = shelf.refreshCachedChapterProgress(bookUrls: [target.bookUrl]);
    try {
      await gate.entered.future.timeout(_timeout);
      // A source SELECT is outside the per-book transaction, so this write
      // can commit while the interceptor withholds its older result.
      await setType(SourceTypeUtils.bookSourceTypeDefault);
      gate.release();
      await task.timeout(_timeout);
      expect(shelf.effectiveChapterIndexFor(target), 1);
      expect(published, isNotEmpty);
      expect(published.every((index) => index == 1), isTrue);
      expect(fixture.probe.sourceReads, greaterThanOrEqualTo(2));
      fixture.probe.clear();
      await shelf.refreshCachedChapterProgress(bookUrls: [target.bookUrl]);
      expect(shelf.effectiveChapterIndexFor(target), 1);
      expect(fixture.probe.sourceReads, 0, reason: '不能留下旧来源缓存');
    } finally {
      gate.release();
      shelf.removeListener(listener);
    }
  });

  test('dispose期间已有目录读取可排空，后续事件不查询且不迟到通知', () async {
    await fixture.seed(2);
    final shelf = await fixture.load();
    final target = fixture.book(0);
    final gate = _ReadGate(fixture.key(target));
    fixture.probe.gate = gate;
    var notifications = 0;
    shelf.addListener(() => notifications++);
    final task = shelf.refreshCachedChapterProgress(bookUrls: [target.bookUrl]);
    try {
      await gate.entered.future.timeout(_timeout);
      shelf.dispose();
      fixture.shelf = null;
      gate.release();
      await task.timeout(_timeout);
      await BookDao(
        fixture.database,
      ).updateTotalChapterNum(fixture.book(1).bookUrl, 2);
      await Future<void>.delayed(Duration.zero);
      await shelf.refreshCachedChapterProgress();
      expect(notifications, 0);
      expect(fixture.probe.catalogReads, [fixture.key(target)]);
    } finally {
      gate.release();
    }
  });

  testWidgets('FakeAsync卸载后排空增量、取消订阅并推进零时钟，数据库有界关闭', (tester) async {
    await tester.runAsync(() => fixture.seed(2));
    final shelf = BookshelfProvider(
      fixture.database,
      tempProgress: fixture.temporaryProgress,
    );
    fixture.shelf = shelf;
    try {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpReaderTestTask(tester, shelf.loadBooks(), '首次书架加载须完成');
      await pumpReaderTestTask(tester, shelf.loadGroups(), '分组加载须完成');
      await pumpReaderTestTask(
        tester,
        shelf.refreshCachedChapterProgress(bookUrls: [fixture.book(1).bookUrl]),
        '增量目录刷新须完成',
      );
      expect(shelf.effectiveChapterIndexFor(fixture.book(1)), 0);
    } finally {
      try {
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpReaderTestTask(
          tester,
          shelf.refreshCachedChapterProgress(bookUrls: const []),
          '关闭前排空目录刷新',
        );
      } finally {
        shelf.dispose();
        fixture.shelf = null;
        await tester.pump(Duration.zero);
        await closeReaderTestDatabase(tester, fixture.database);
        fixture.databaseClosed = true;
      }
    }
    expect(tester.takeException(), isNull);
  });
}
