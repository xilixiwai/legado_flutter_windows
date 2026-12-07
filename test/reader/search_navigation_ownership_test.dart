// Actual search input/results with delayed real cache reads. During loading,
// input is blocked; component callbacks model already-dispatched actions.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart' as source;
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/book_content.dart';
import 'package:legado_windows/model/progress_write_queue.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/model/text_search_service.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/reading_stats_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/reader_lifecycle.dart';

// Pause only one completed SELECT's return, outside SQLite execution. Search
// and later loads keep using the real cache DAO, parser and pagination path.
class _ReadGate extends QueryInterceptor {
  String? key;
  Completer<void>? reached;
  Completer<void>? release;
  Completer<void>? returned;

  void arm(String value) {
    key = value;
    reached = Completer<void>();
    release = Completer<void>();
    returned = Completer<void>();
  }

  void unblock() {
    if (release != null && !release!.isCompleted) release!.complete();
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final rows = await super.runSelect(executor, statement, args);
    if (key != null && statement.contains('"caches"') && args.contains(key)) {
      key = null;
      reached!.complete();
      await release!.future;
      returned!.complete();
    }
    return rows;
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const loadingKey = ValueKey('reader-chapter-loading');
  const blockerKey = ValueKey('reader-chapter-loading-input-blocker');
  const book = Book(
    bookUrl: 'https://ownership.invalid/book247',
    origin: 'https://ownership.invalid',
    name: '搜索跳转归属',
  );
  late Directory dir;
  late String originalRoot;
  late bool originalPrivate;
  late AppDatabase db;
  late _ReadGate gate;
  late TempProgressManager progress;
  BookshelfProvider? shelf;
  var databaseClosed = false;

  setUp(() async {
    databaseClosed = false;
    expect(ProgressWriteQueue.pendingCount, 0);
    ProgressWriteQueue.resetForTesting();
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
    dir = await Directory.systemTemp.createTemp('search-ownership-247-');
    PathUtils.init(projectRoot: dir.path);
    PathUtils.usePrivateStorage(false);
    gate = _ReadGate();
    db = AppDatabase.forTesting(NativeDatabase.memory().interceptWith(gate));
    progress = TempProgressManager.forTesting('${dir.path}/progress.json');
    await progress.ensureLoaded();
  });

  tearDown(() async {
    gate.unblock();
    progress.resetForTesting();
    expect(ProgressWriteQueue.pendingCount, 0);
    shelf?.dispose();
    shelf = null;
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

  bool blocksInput(WidgetTester tester) =>
      tester.widget<AbsorbPointer>(find.byKey(blockerKey)).absorbing;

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
    Object? failure;
    StackTrace? trace;
    final observed = task.then<void>(
      (_) => done = true,
      onError: (Object error, StackTrace stack) {
        failure = error;
        trace = stack;
        done = true;
      },
    );
    await drain(tester, () => done, '异步进度保存应完成');
    await observed;
    if (failure != null) Error.throwWithStackTrace(failure!, trace!);
  }

  Future<void> close(WidgetTester tester) async {
    gate.unblock();
    try {
      if (gate.reached?.isCompleted == true) {
        await drain(tester, () => gate.returned!.isCompleted, '门控读取必须释放');
      }
    } finally {
      try {
        await tester.pumpWidget(const SizedBox.shrink());
        // A reopened drawer schedules one 100ms initial scroll even if disposed.
        await tester.pump(const Duration(milliseconds: 200));
        await finish(tester, ProgressWriteQueue.flush());
        for (var i = 0; i < 10; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        await finish(tester, progress.persistNow());
        expect(progress.diagnosticState['dirty'], isFalse);
        await flushReaderTestSession(tester, db);
      } finally {
        shelf?.dispose();
        shelf = null;
        await tester.pump(Duration.zero);
      }
    }
  }

  Future<void> open(WidgetTester tester, {bool sameTarget = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 500);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.binding.setSurfaceSize(const Size(600, 500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() async {
      try {
        if (find.byType(ReadPage).evaluate().isNotEmpty || shelf != null) {
          await close(tester);
        }
      } finally {
        if (!databaseClosed) {
          await closeReaderTestDatabase(tester, db);
          databaseClosed = true;
        }
      }
    });
    final bodies = [
      'Opening chapter without a search match.\n',
      sameTarget
          ? 'start\nNEEDLE\n${'alpha\n' * 300}NEEDLE\n'
          : 'a\n${'alpha\n' * 300}NEEDLE\n',
      'start\n${sameTarget ? 'normal' : 'NEEDLE'}\nOTHER\n${'alpha\n' * 600}',
    ];
    final cache = CacheDao(db);
    await tester.runAsync(() async {
      await BookDao(db).insertOrUpdateEntity(book);
      await db
          .into(db.bookSources)
          .insert(
            BookSourcesCompanion.insert(
              bookSourceUrl: book.origin,
              bookSourceName: '仅消费合成缓存',
            ),
          );
      await cache.saveCache(
        BookChapterListService.tocCacheKey(book.bookUrl),
        jsonEncode([
          for (var i = 0; i < bodies.length; i++)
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
      for (var i = 0; i < bodies.length; i++) {
        await cache.saveCache(
          BookContentService.contentCacheKey(
            book.bookUrl,
            '${book.bookUrl}/$i',
          ),
          bodies[i],
          0,
        );
      }
    });
    final activeShelf = (await tester.runAsync(() async {
      final value = BookshelfProvider(db, tempProgress: progress);
      shelf = value;
      await value.loadBooks();
      return value;
    }))!;
    final config = ReadConfigProvider();
    await tester.runAsync(config.load);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: db),
          ChangeNotifierProvider<BookshelfProvider>.value(value: activeShelf),
          ChangeNotifierProvider(create: (_) => BookmarkProvider(db)),
          ChangeNotifierProvider(create: (_) => ReadingStatsProvider(db)),
          ChangeNotifierProvider(create: (_) => ReplaceRuleProvider(db)),
          ChangeNotifierProvider(create: (_) => config),
          ChangeNotifierProvider(create: (_) => TtsProvider(db)),
        ],
        child: const MaterialApp(
          home: ReadPage(
            book: book,
            useIsolate: false,
            source: source.BookSource(
              bookSourceUrl: 'https://ownership.invalid',
              bookSourceName: '仅消费合成缓存',
            ),
          ),
        ),
      ),
    );
    await drain(
      tester,
      () => find.byType(ReadView).evaluate().isNotEmpty,
      '初始真实阅读页应加载',
    );
    await tester.pump(const Duration(milliseconds: 500));
    view(tester).onSearch!('');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }

  Future<void> search(WidgetTester tester, String keyword, int count) async {
    final input = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.hintText == '输入关键词搜索...',
    );
    await tester.enterText(input, keyword);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    await drain(
      tester,
      () => find.text('共 $count 个结果').evaluate().isNotEmpty,
      '实际新查询应完成',
    );
  }

  Future<void> releaseOld(WidgetTester tester) async {
    gate.unblock();
    await drain(tester, () => gate.returned!.isCompleted, '旧缓存读取应返回');
    // Allow the real DAO touch and the reader's Future continuation to drain.
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  }

  Future<void> waitChapter(WidgetTester tester, int chapter) async {
    await drain(
      tester,
      () =>
          find.byType(ReadView).evaluate().isNotEmpty &&
          view(tester).page.chapterIndex == chapter &&
          find.byKey(loadingKey).evaluate().isEmpty &&
          !blocksInput(tester),
      '目标章正文应完成加载、清除快照并恢复交互',
    );
    await tester.pump();
  }

  for (final action in [
    'nextChapter',
    'sameChapter',
    'exit',
    'catalog',
    'newQuery',
    'unchanged',
    'dispose',
  ]) {
    testWidgets('真实搜索延迟跳章归属：$action', (tester) async {
      final sameTarget = action == 'sameChapter';
      await open(tester, sameTarget: sameTarget);
      await search(tester, 'NEEDLE', 2);
      final before = view(tester);
      final drawer = tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
      gate.arm(
        BookContentService.contentCacheKey(book.bookUrl, '${book.bookUrl}/1'),
      );
      final firstOffset = sameTarget ? 6 : 1802; // 2 + 300 * 6 UTF-16 units.
      final tile = find.descendant(
        of: find.byType(ReaderDrawer),
        matching: find.byKey(ValueKey('1_$firstOffset')),
      );
      expect(tile, findsOneWidget);
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pump();
      await drain(tester, () => gate.reached!.isCompleted, '跳章真实缓存读取应暂停');
      // 278 keeps the last committed canvas until the current load publishes.
      expect(find.byType(ReadView), findsOneWidget);
      expect(find.byKey(loadingKey), findsOneWidget);
      expect(blocksInput(tester), isTrue);
      expect(view(tester).page, same(before.page));
      expect(view(tester).key, before.key);
      expect(view(tester).config, same(before.config));
      expect(view(tester).page.chapterIndex, 0);
      expect(view(tester).page.pageText, isNot(contains('NEEDLE')));

      // Real pointer input must not change search ownership or open a menu.
      // Invoke component callbacks to model already-dispatched competing actions,
      // independently of the pointer gate, as in the chapter-transition tests.
      await tester.tap(
        find.byIcon(Icons.keyboard_arrow_down),
        warnIfMissed: false,
      );
      await tester.tap(find.text('退出'), warnIfMissed: false);
      await tester.tapAt(const Offset(550, 100));
      await tester.pump();
      expect(find.text('"NEEDLE"  1/2'), findsOneWidget);
      expect(find.byType(ReaderDrawer), findsNothing);
      expect(view(tester).page, same(before.page));
      expect(find.byKey(loadingKey), findsOneWidget);
      expect(blocksInput(tester), isTrue);

      VoidCallback queuedTap(Finder child) => tester
          .widget<GestureDetector>(
            find
                .ancestor(of: child, matching: find.byType(GestureDetector))
                .first,
          )
          .onTap!;

      if (action == 'dispose') {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await releaseOld(tester);
        expect(find.byType(ReadPage), findsNothing);
        expect(find.byType(ReadView), findsNothing);
        expect(find.byKey(loadingKey), findsNothing);
        expect(find.byKey(blockerKey), findsNothing);
        expect(tester.takeException(), isNull);
      } else if (action == 'nextChapter' || sameTarget) {
        queuedTap(find.byIcon(Icons.keyboard_arrow_down))();
        await tester.pump();
        final target = sameTarget ? 1 : 2;
        final offset = sameTarget ? 1813 : 6; // 6 + NEEDLE\n (7) + 300 * 6.
        if (!sameTarget) {
          await waitChapter(tester, target);
          expect(view(tester).page.pageText, contains('NEEDLE'));
          expect(view(tester).searchHitStartOffset, offset);
        }
        await releaseOld(tester);
        await waitChapter(tester, target);
        final current = view(tester);
        expect(current.searchKeyword, 'NEEDLE');
        expect(current.searchHitStartOffset, offset);
        expect(current.searchHitEndOffset, offset + 6);
        expect(
          current.page.pageText,
          contains('NEEDLE'),
          reason: '旧跳转不能夺走新命中所在页',
        );
        final line = current.page.lines.singleWhere(
          (line) => line.lineText.contains('NEEDLE'),
        );
        expect(line.startOffset + line.lineText.indexOf('NEEDLE'), offset);
        expect(current.page.pageIndex, sameTarget ? greaterThan(0) : 0);
      } else {
        if (action == 'exit') {
          queuedTap(find.text('退出'))();
          await tester.pump();
          expect(find.text('退出'), findsNothing);
        } else if (action == 'catalog') {
          drawer.onChapterTap(2);
          await tester.pump();
          await waitChapter(tester, 2);
        } else if (action == 'newQuery') {
          final results = <SearchHit>[];
          var done = false;
          final query = drawer.onSearchIncremental!(
            'OTHER',
            results.addAll,
            () {
              done = true;
              drawer.onSearchResultsChanged!(results, true, 'OTHER');
            },
            () => false,
          );
          await drain(tester, () => done, '排队的新查询应通过真实缓存和解析完成');
          await query;
          expect(results, hasLength(1));
          expect(results.single.chapterIndex, 2);
          await tester.pump();
        }
        if (action != 'catalog') {
          // Cancelling search positioning keeps the in-flight body load valid.
          expect(find.byKey(loadingKey), findsOneWidget);
          expect(blocksInput(tester), isTrue);
          expect(view(tester).page, same(before.page));
        }
        await releaseOld(tester);
        await waitChapter(tester, action == 'catalog' ? 2 : 1);
        expect(
          view(tester).page.pageIndex,
          action == 'unchanged' ? greaterThan(0) : 0,
          reason: '失去归属的旧搜索不得再用旧offset调页',
        );
        if (action == 'exit') expect(view(tester).searchKeyword, isNull);
        if (action == 'newQuery') {
          expect(view(tester).searchHitStartOffset, isNull);
        }
        if (action == 'unchanged') {
          expect(view(tester).page.pageText, contains('NEEDLE'));
          expect(view(tester).searchHitStartOffset, 1802);
        }
      }
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }

  testWidgets('同帧连续实际点击两个搜索结果保留最新跳转', (tester) async {
    await open(tester);
    await search(tester, 'NEEDLE', 2);
    Finder result(String key) => find.descendant(
      of: find.byType(ReaderDrawer),
      matching: find.byKey(ValueKey(key)),
    );
    expect(result('1_1802'), findsOneWidget);
    expect(result('2_6'), findsOneWidget);
    await tester.tap(result('1_1802'));
    // Deliberately do not pump the first load's Duration.zero here.
    await tester.tap(result('2_6'));
    await tester.pump();
    await waitChapter(tester, 2);
    expect(view(tester).searchHitStartOffset, 6);
    expect(view(tester).searchHitEndOffset, 12);
    expect(view(tester).page.pageIndex, 0);
    expect(view(tester).page.pageText, contains('NEEDLE'));
    await close(tester);
  });
}
