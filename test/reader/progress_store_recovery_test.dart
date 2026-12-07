// Restore through ReadPage after real SQLite/JSON persistence, using only
// test-owned files. A failed JSON cleanup models the persisted crash window;
// this test does not kill a process or alter a user's library.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/config/app_constants.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/dao/reading_session_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart' as source;
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/book_content.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/progress_write_queue.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/reading_stats_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../helpers/reader_lifecycle.dart';

// Hold only the shelf's completed all-books SELECT, outside SQLite execution.
// The reader's single-book SELECT and real chapter/cache queries can proceed.
class _ShelfGate extends QueryInterceptor {
  bool armed = false;
  bool rejectProgress = false;
  int rejectedWrites = 0;
  final reached = Completer<void>();
  final release = Completer<void>();

  void unblock() {
    if (!release.isCompleted) release.complete();
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final rows = await super.runSelect(executor, statement, args);
    if (armed && statement == 'SELECT * FROM "books";') {
      armed = false;
      reached.complete();
      await release.future;
    }
    return rows;
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (rejectProgress &&
        statement.startsWith('UPDATE "books"') &&
        statement.contains('"dur_chapter_index"')) {
      rejectedWrites++;
      throw StateError('injected progress write failure');
    }
    return super.runUpdate(executor, statement, args);
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late String originalRoot;
  late bool originalPrivate;
  late AppDatabase db;
  late _ShelfGate gate;
  late TempProgressManager progress;
  late File progressFile;
  BookshelfProvider? shelf;
  var databaseClosed = false;

  AppDatabase openDatabase() => AppDatabase.forTesting(
    NativeDatabase(File('${dir.path}/library.sqlite')).interceptWith(gate),
  );

  setUp(() async {
    expect(ProgressWriteQueue.pendingCount, 0);
    ProgressWriteQueue.resetForTesting();
    TempProgressManager.resetAllForTesting();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (call) async =>
          call.method == 'getLanguages' || call.method == 'getVoices'
          ? <dynamic>[]
          : 1,
    );
    SharedPreferences.setMockInitialValues({
      'config_font_size': 20.0,
      'config_padding_h': 20.0,
      'config_padding_v': 20.0,
      'config_enable_indent': false,
      'config_enable_justify': false,
      'config_preload_count': 0,
    });
    originalRoot = PathUtils.projectRoot;
    originalPrivate = PathUtils.isUsingPrivateStorage;
    dir = await Directory.systemTemp.createTemp('progress-store-248-');
    PathUtils.init(projectRoot: dir.path);
    gate = _ShelfGate();
    db = openDatabase();
    databaseClosed = false;
  });

  tearDown(() async {
    gate.unblock();
    TempProgressManager.resetAllForTesting();
    expect(ProgressWriteQueue.pendingCount, 0);
    if (!databaseClosed) {
      await db.close().timeout(const Duration(seconds: 5));
    }
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      null,
    );
    PathUtils.init(projectRoot: originalRoot);
    PathUtils.usePrivateStorage(originalPrivate);
    await dir.delete(recursive: true);
  });

  ReadView view(WidgetTester tester) =>
      tester.widget<ReadView>(find.byType(ReadView));

  Future<void> drain(
    WidgetTester tester,
    bool Function() ready,
    String reason,
  ) async {
    for (var i = 0; i < 400 && !ready(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(ready(), isTrue, reason: reason);
  }

  Future<void> finish(WidgetTester tester, Future<void> task) async {
    var done = false;
    Object? error;
    StackTrace? trace;
    final observed = task.then<void>(
      (_) => done = true,
      onError: (Object failure, StackTrace stack) {
        error = failure;
        trace = stack;
        done = true;
      },
    );
    await drain(tester, () => done, '自有存储操作应在有界等待内完成');
    await observed;
    if (error != null) Error.throwWithStackTrace(error!, trace!);
  }

  Future<void> unmount(
    WidgetTester tester, {
    bool persist = false,
    bool disposeShelf = true,
  }) async {
    gate.unblock();
    try {
      try {
        if (shelf != null) await finish(tester, shelf!.loadBooks());
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 200));
      }
      await finish(tester, ProgressWriteQueue.flush());
      await finish(tester, ReadingSessionDao.waitForPendingWrites(db));
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      if (persist) await finish(tester, progress.persistNow());
    } finally {
      if (disposeShelf) {
        shelf?.dispose();
        shelf = null;
        await tester.pump(Duration.zero);
      }
    }
  }

  Future<void> initialize(WidgetTester tester, bool private) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.binding.setSurfaceSize(const Size(600, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() async {
      if (databaseClosed) return;
      try {
        if (shelf != null) await unmount(tester);
      } finally {
        await closeReaderTestDatabase(tester, db);
        databaseClosed = true;
      }
    });
    PathUtils.usePrivateStorage(private);
    progress = TempProgressManager(isPrivate: private);
    progressFile = File(
      '${PathUtils.dataDir}/temp_progress${private ? '_private' : ''}.json',
    );
    await tester.runAsync(progress.ensureLoaded);
  }

  Future<void> mount(
    WidgetTester tester,
    Book book, {
    bool waitForShelf = true,
    int initialChapterIndex = 0,
    source.BookSource? onlineSource,
    BookshelfProvider? existingShelf,
  }) async {
    final active =
        existingShelf ?? BookshelfProvider(db, tempProgress: progress);
    shelf = active;
    if (waitForShelf) await finish(tester, active.loadBooks());
    final config = ReadConfigProvider();
    await tester.runAsync(config.load);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: db),
          ChangeNotifierProvider<BookshelfProvider>.value(value: active),
          ChangeNotifierProvider(create: (_) => BookmarkProvider(db)),
          ChangeNotifierProvider(create: (_) => ReadingStatsProvider(db)),
          ChangeNotifierProvider(create: (_) => ReplaceRuleProvider(db)),
          ChangeNotifierProvider(create: (_) => config),
          ChangeNotifierProvider(create: (_) => TtsProvider(db)),
        ],
        child: MaterialApp(
          home: ReadPage(
            book: book,
            source: onlineSource,
            useIsolate: false,
            initialChapterIndex: initialChapterIndex,
          ),
        ),
      ),
    );
    await drain(
      tester,
      () => find.byType(ReadView).evaluate().isNotEmpty,
      '实际阅读页应显示自有样本正文',
    );
  }

  Future<Book> localBook(WidgetTester tester) async {
    const preface = '这是前言。\n';
    final first = '第一章 起点\nFIRST ${'正文甲' * 2200}\n';
    final second = '第二章 终点\nSECOND ${'正文乙' * 1600}\n';
    final file = File('${dir.path}/switch.txt');
    final firstStart = utf8.encode(preface).length;
    final secondStart = utf8.encode(preface + first).length;
    final end = utf8.encode(preface + first + second).length;
    final book = Book(
      bookUrl: '${AppConstants.localScheme}${file.path}',
      origin: AppConstants.localOrigin,
      name: '持久化恢复样本',
      charset: 'Latin1',
      durChapterIndex: 0,
      durChapterPos: 2,
    );
    await tester.runAsync(() async {
      await file.writeAsBytes(utf8.encode(preface + first + second));
      await BookDao(db).insertOrUpdateEntity(book);
      await LocalBookReaderService(db).saveChaptersToDb(book.bookUrl, [
        ChapterInfo(
          title: '第一章 起点',
          startByte: firstStart,
          endByte: secondStart,
        ),
        ChapterInfo(title: '第二章 终点', startByte: secondStart, endByte: end),
      ]);
    });
    return book;
  }

  Future<Book> onlineBook(WidgetTester tester, {bool saved = false}) async {
    final book = Book(
      bookUrl: 'https://recovery.invalid/book',
      origin: 'https://recovery.invalid',
      name: '试读与书架恢复',
      durChapterIndex: saved ? 1 : 0,
      durChapterPos: saved ? 2 : 0,
    );
    await tester.runAsync(() async {
      if (saved) await BookDao(db).insertOrUpdateEntity(book);
      final cache = CacheDao(db);
      await cache.saveCache(
        BookChapterListService.tocCacheKey(book.bookUrl),
        jsonEncode([
          for (var i = 0; i < 3; i++)
            BookChapter(
              url: '${book.bookUrl}/$i',
              baseUrl: book.bookUrl,
              bookUrl: book.bookUrl,
              title: 'Chapter $i',
              index: i,
            ).toJson(),
        ]),
        0,
      );
      for (var i = 0; i < 3; i++) {
        await cache.saveCache(
          BookContentService.contentCacheKey(
            book.bookUrl,
            '${book.bookUrl}/$i',
          ),
          'CHAPTER$i\n${'line $i with enough text for several pages.\n' * 600}',
          0,
        );
      }
    });
    return book;
  }

  const onlineSource = source.BookSource(
    bookSourceUrl: 'https://recovery.invalid',
    bookSourceName: '仅消费自有缓存',
  );

  for (final private in [false, true]) {
    final label = private ? '私密' : '公共';
    testWidgets('$label：编码SQL提交而JSON清理失败后从磁盘重开', (tester) async {
      await initialize(tester, private);
      final book = await localBook(tester);
      await mount(tester, book);
      expect(view(tester).page.pageIndex, 2);
      final other = TempProgressManager(isPrivate: !private);
      final otherFile = File(
        '${PathUtils.dataDir}/temp_progress${private ? '' : '_private'}.json',
      );
      await tester.runAsync(() async {
        await progress.saveProgress(book.bookUrl, 1, 5, '旧临时坐标');
        await progress.saveProgress('another-trial', 3, 4, '另一书');
        await progress.persistNow();
        await other.saveProgress(book.bookUrl, 2, 8, '另一作用域');
        await other.persistNow();
      });
      final oldJson = (await tester.runAsync(progressFile.readAsString))!;
      final otherJson = (await tester.runAsync(otherFile.readAsString))!;
      var injected = 0;
      progress.beforePersistForTesting = () async {
        injected++;
        throw const FileSystemException('injected JSON cleanup failure');
      };

      view(tester).onToggleMenu!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.widgetWithIcon(IconButton, Icons.more_vert));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.widgetWithText(ListTile, '编码选择'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.widgetWithText(ListTile, 'UTF-8'));
      await drain(
        tester,
        () => find.textContaining('编码已保存，刷新失败').evaluate().isNotEmpty,
        '真实选择器应报告已提交后的JSON清理失败',
      );
      expect(injected, 1);
      final committed = (await tester.runAsync(
        () => BookDao(db).getBookByUrl(book.bookUrl),
      ))!;
      expect(committed.charset, 'UTF-8');
      expect((committed.durChapterIndex, committed.durChapterPos), (1, 0));
      final chapters = (await tester.runAsync(
        () => db.select(db.chapters).get(),
      ))!;
      expect(chapters.map((chapter) => chapter.title), [
        '前言',
        '第一章 起点',
        '第二章 终点',
      ]);
      expect(await tester.runAsync(progressFile.readAsString), oldJson);
      expect(jsonDecode(oldJson)[book.bookUrl]['chapterPos'], 5);
      expect(progress.hasProgress(book.bookUrl), isFalse);
      expect(progress.diagnosticState['dirty'], isTrue);

      // Do not retry persistNow while unloading: the old disk JSON is the
      // essential fault state. Drop all manager memory and reopen SQLite too.
      await unmount(tester);
      await closeReaderTestDatabase(tester, db);
      databaseClosed = true;
      TempProgressManager.resetAllForTesting();
      gate = _ShelfGate();
      db = openDatabase();
      databaseClosed = false;
      progress = TempProgressManager(isPrivate: private);
      await tester.runAsync(progress.ensureLoaded);
      expect(progress.getChapterPos(book.bookUrl), 5);
      final reopened = (await tester.runAsync(
        () => BookDao(db).getAllBookEntities(),
      ))!.single;
      expect((reopened.durChapterIndex, reopened.durChapterPos), (1, 0));
      await mount(tester, reopened);
      expect(view(tester).page.chapterIndex, 1);
      expect(view(tester).page.pageIndex, 0, reason: '残留JSON旧页5不能覆盖已提交SQL页0');
      expect(view(tester).page.pageText, contains('FIRST'));
      expect(view(tester).page.startOffset, 0);

      // Subsequent ordinary progress still persists and survives another open.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(view(tester).page.pageIndex, 1);
      final newPageText = view(tester).page.pageText;
      await unmount(tester, persist: true);
      final next = (await tester.runAsync(
        () => BookDao(db).getAllBookEntities(),
      ))!.single;
      expect((next.durChapterIndex, next.durChapterPos), (1, 1));
      await mount(tester, next);
      expect(view(tester).page.pageIndex, 1);
      expect(view(tester).page.pageText, newPageText);
      expect(await tester.runAsync(progressFile.readAsString), oldJson);
      expect(await tester.runAsync(otherFile.readAsString), otherJson);
      expect(progress.getProgress('another-trial')!['chapterPos'], 4);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('$label：书架尚未加载时SQL章节和页码一起优先', (tester) async {
      await initialize(tester, private);
      final book = await onlineBook(tester, saved: true);
      await tester.runAsync(() async {
        await progress.saveProgress(book.bookUrl, 2, 5);
        await progress.persistNow();
      });
      gate.armed = true;
      await mount(
        tester,
        book.copyWith(durChapterIndex: 0, durChapterPos: 0),
        waitForShelf: false,
        onlineSource: onlineSource,
      );
      expect(gate.reached.isCompleted, isTrue);
      expect(shelf!.hasBook(book.bookUrl), isFalse);
      expect(view(tester).page.chapterIndex, 1, reason: 'SQL行存在性不依赖书架列表加载');
      expect(view(tester).page.pageIndex, 2);
      await unmount(tester);
    });

    testWidgets('$label：无SQL书籍的试读仍恢复磁盘JSON并保存新页', (tester) async {
      await initialize(tester, private);
      final book = await onlineBook(tester);
      await tester.runAsync(() async {
        await progress.saveProgress(book.bookUrl, 2, 3);
        await progress.persistNow();
      });
      TempProgressManager.resetAllForTesting();
      progress = TempProgressManager(isPrivate: private);
      await tester.runAsync(progress.ensureLoaded);
      expect(
        await tester.runAsync(() => BookDao(db).getBookByUrl(book.bookUrl)),
        isNull,
      );
      await mount(tester, book, onlineSource: onlineSource);
      expect(view(tester).page.chapterIndex, 2);
      expect(view(tester).page.pageIndex, 3);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(view(tester).page.pageIndex, 4);
      await unmount(tester, persist: true);
      TempProgressManager.resetAllForTesting();
      progress = TempProgressManager(isPrivate: private);
      await tester.runAsync(progress.ensureLoaded);
      await mount(tester, book, onlineSource: onlineSource);
      expect(view(tester).page.chapterIndex, 2);
      expect(view(tester).page.pageIndex, 4);
      expect(
        await tester.runAsync(() => BookDao(db).getBookByUrl(book.bookUrl)),
        isNull,
      );
      await unmount(tester, persist: true);
    });
  }

  testWidgets('写库失败后保留书架较新的内存进度回退', (tester) async {
    await initialize(tester, false);
    final book = await onlineBook(tester, saved: true);
    await mount(tester, book, onlineSource: onlineSource);
    expect(
      (view(tester).page.chapterIndex, view(tester).page.pageIndex),
      (1, 2),
    );
    gate.rejectProgress = true;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(view(tester).page.pageIndex, 3);
    final expectedText = view(tester).page.pageText;
    await unmount(tester, disposeShelf: false);
    expect(gate.rejectedWrites, greaterThanOrEqualTo(2));
    final stored = (await tester.runAsync(
      () => BookDao(db).getBookByUrl(book.bookUrl),
    ))!;
    final cached = shelf!.getCachedBook(book.bookUrl)!;
    expect((stored.durChapterIndex, stored.durChapterPos), (1, 2));
    expect((cached.durChapterIndex, cached.durChapterPos), (1, 3));
    expect(cached.durChapterTime, greaterThan(stored.durChapterTime));
    gate.rejectProgress = false;
    // The shelf entry passes this newer cached Book when its SQL save failed.
    // Reuse that same live provider instead of reloading it from the old row.
    await mount(
      tester,
      cached,
      waitForShelf: false,
      onlineSource: onlineSource,
      existingShelf: shelf,
    );
    expect(view(tester).page.chapterIndex, 1);
    expect(view(tester).page.pageIndex, 3, reason: '已有较新内存进度的回退不能被旧SQL撤销');
    expect(view(tester).page.pageText, expectedText);
    await unmount(tester);
  });

  testWidgets('显式目录跳转仍优先于两份存储的恢复章节', (tester) async {
    await initialize(tester, false);
    final book = await onlineBook(tester, saved: true);
    await tester.runAsync(() => progress.saveProgress(book.bookUrl, 0, 5));
    await mount(
      tester,
      book,
      initialChapterIndex: 2,
      onlineSource: onlineSource,
    );
    expect(view(tester).page.chapterIndex, 2);
    expect(view(tester).page.pageIndex, 0);
    await unmount(tester);
  });
}
