// Real encoding selector: failure retains the old catalog, charset and session.
import 'dart:io';
import 'dart:convert';
import 'dart:async';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/config/app_constants.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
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

// Delay the return from the real outer COMMIT, after SQLite has committed.
// This reproduces disposal before the service Future resumes in ReadPage.
class _CommitGate extends QueryInterceptor {
  Completer<void>? reached;
  Completer<void>? release;
  QueryExecutor? target;

  void arm() {
    reached = Completer<void>();
    release = Completer<void>();
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (reached != null && statement.contains('"charset"')) target = executor;
    return super.runUpdate(executor, statement, args);
  }

  @override
  Future<void> commitTransaction(TransactionExecutor inner) async {
    await super.commitTransaction(inner);
    if (identical(target, inner) && reached != null && !reached!.isCompleted) {
      reached!.complete();
      await release!.future;
    }
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late String originalRoot;
  late bool originalPrivate;
  late AppDatabase db;
  late _CommitGate gate;
  late TempProgressManager progress;
  BookshelfProvider? shelf;
  var databaseClosed = false;

  setUp(() async {
    expect(ProgressWriteQueue.pendingCount, 0);
    // Each widget test owns a different fake-async zone. Do not retain the
    // completed queue tail from the previous test's now-closed zone.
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
    });
    originalRoot = PathUtils.projectRoot;
    originalPrivate = PathUtils.isUsingPrivateStorage;
    dir = await Directory.systemTemp.createTemp('persisted-charset-flow-');
    PathUtils.init(projectRoot: dir.path);
    PathUtils.usePrivateStorage(false);
    gate = _CommitGate();
    db = AppDatabase.forTesting(NativeDatabase.memory().interceptWith(gate));
    databaseClosed = false;
    progress = TempProgressManager.forTesting('${dir.path}/progress.json');
    await progress.ensureLoaded();
  });

  tearDown(() async {
    progress.resetForTesting();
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

  Future<void> driveFuture(WidgetTester tester, Future<void> operation) async {
    var done = false;
    Object? failure;
    StackTrace? trace;
    final observed = operation.then<void>(
      (_) => done = true,
      onError: (Object error, StackTrace stack) {
        failure = error;
        trace = stack;
        done = true;
      },
    );
    await drain(tester, () => done, '退出时异步进度持久化应完成');
    await observed;
    if (failure != null) Error.throwWithStackTrace(failure!, trace!);
  }

  Future<ReaderDrawer> panel(WidgetTester tester) async {
    view(tester).onSearch!('');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    return tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
  }

  Future<void> close(WidgetTester tester) async {
    try {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await driveFuture(tester, ProgressWriteQueue.flush());
      expect(ProgressWriteQueue.pendingCount, 0);
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await driveFuture(tester, progress.persistNow());
      expect(progress.diagnosticState['dirty'], isFalse);
      await flushReaderTestSession(tester, db);
    } finally {
      shelf?.dispose();
      shelf = null;
      await tester.pump(Duration.zero);
    }
  }

  Future<void> checkSwitch(WidgetTester tester, String scenario) async {
    final safe = scenario.startsWith('safe:');
    final succeeds = safe || scenario == 'success' || scenario == 'commit-exit';
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.binding.setSurfaceSize(const Size(600, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() async {
      if (databaseClosed) return;
      if (gate.release != null && !gate.release!.isCompleted) {
        gate.release!.complete();
      }
      try {
        if (find.byType(ReadPage).evaluate().isNotEmpty || shelf != null) {
          await close(tester);
        }
      } finally {
        await closeReaderTestDatabase(tester, db);
        databaseClosed = true;
      }
    });
    final preface = '这是前言。\n';
    final firstTitle = safe ? 'Chapter 1 Same' : '第一章 起点';
    final first = safe
        ? '$firstTitle\r\n\t  FIRST ${'same words and spaces.\r\n  ' * 800}\n'
        : '$firstTitle\nFIRST ${'正文甲' * 1400}\n';
    final secondBody = 'SECOND 独有𠀀终点${'正文乙' * 600}\n';
    final second = '第二章 终点\n$secondBody';
    final prefaceSize = utf8.encode(preface).length;
    final firstEnd = prefaceSize + utf8.encode(first).length;
    final file = (await tester.runAsync(
      () => File(
        '${dir.path}/switch.txt',
      ).writeAsBytes(utf8.encode(preface + first + second)),
    ))!;
    final book = Book(
      bookUrl: '${AppConstants.localScheme}${file.path}',
      origin: AppConstants.localOrigin,
      name: '编码切换事务回归',
      charset: 'Latin1',
      durChapterIndex: 0,
      durChapterPos: 2,
    );
    final storage = LocalBookReaderService(db);
    await tester.runAsync(() async {
      await BookDao(db).insertOrUpdateEntity(book);
      await storage.saveChaptersToDb(book.bookUrl, [
        ChapterInfo(
          title: firstTitle,
          startByte: prefaceSize,
          endByte: firstEnd,
        ),
        ChapterInfo(
          title: '第二章 终点',
          startByte: firstEnd,
          endByte: utf8.encode(preface + first + second).length,
        ),
      ]);
      if (safe) {
        await db
            .into(db.replaceRules)
            .insert(
              ReplaceRulesCompanion.insert(
                name: const Value('补充平面与清洗坐标'),
                pattern: const Value('same'),
                replacement: const Value('𠀀😀xy'),
              ),
            );
      }
      if (scenario.startsWith('bookmark:')) {
        await db
            .into(db.bookmarks)
            .insert(
              BookmarksCompanion.insert(
                bookUrl: book.bookUrl,
                chapterUrl: Value(
                  scenario == 'bookmark:legacy'
                      ? '第一章 起点'
                      : '${book.bookUrl}#chapter=0',
                ),
                chapterName: Value(firstTitle),
                pageIndex: const Value(2),
                pagePos: Value(
                  scenario == 'bookmark:percentage' ? '0.5' : 'offset:40',
                ),
                content: const Value('摘录𠀀'),
                time: const Value(1234),
                variable: const Value('保留变量'),
              ),
            );
      }
    });
    final activeShelf = (await tester.runAsync(() async {
      final value = BookshelfProvider(db, tempProgress: progress);
      shelf = value;
      await value.loadBooks();
      return value;
    }))!;
    var config = ReadConfigProvider();
    await tester.runAsync(config.load);
    Future<void> mount() => tester.pumpWidget(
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
        child: MaterialApp(
          home: ReadPage(book: activeShelf.books.single, useIsolate: false),
        ),
      ),
    );
    await mount();
    await drain(
      tester,
      () => find.byType(ReadView).evaluate().isNotEmpty,
      '旧编码已有目录应可读',
    );
    expect(view(tester).page.pageIndex, 2);
    final originalPage = view(tester).page;
    if (safe) {
      expect(originalPage.startOffset, greaterThan(0));
      expect(originalPage.pageText, contains('𠀀😀'));
      view(tester).onToggleMenu!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byTooltip('添加书签'));
      await drain(
        tester,
        () => find.byTooltip('取消书签').evaluate().isNotEmpty,
        '实际按钮添加非首页offset书签',
      );
      view(tester).onToggleMenu!();
      await tester.pump();
    }
    await panel(tester);
    await drain(
      tester,
      () =>
          tester
              .widget<ReaderDrawer>(find.byType(ReaderDrawer))
              .chapterWordCounts
              .length ==
          2,
      '初始字数任务完成',
    );
    if (scenario == 'success' || scenario == 'commit-exit') {
      await tester.runAsync(() => progress.saveProgress(book.bookUrl, 1, 5));
    }
    final beforePage = view(tester).page.pageText;
    final beforeChapters = (await tester.runAsync(
      () => db.select(db.chapters).get(),
    ))!;
    final beforeMarks = (await tester.runAsync(
      () => db.select(db.bookmarks).get(),
    ))!;
    final beforeCaches = (await tester.runAsync(
      () => db.select(db.caches).get(),
    ))!;
    await tester.runAsync(() async {
      switch (scenario) {
        case 'scan':
          await file.delete();
        case 'empty':
          await file.writeAsBytes([]);
        case 'chapter':
          await db.customStatement('''CREATE TRIGGER reject_switch
          BEFORE INSERT ON chapters WHEN NEW."index" = 1
          BEGIN SELECT RAISE(ABORT, 'injected chapter failure'); END''');
        case 'charset':
          await db.customStatement('''CREATE TRIGGER reject_switch
          BEFORE UPDATE OF charset ON books
          BEGIN SELECT RAISE(ABORT, 'injected charset failure'); END''');
        case 'cache':
          await db.customStatement('''CREATE TRIGGER reject_switch
          BEFORE DELETE ON caches
          BEGIN SELECT RAISE(ABORT, 'injected cache failure'); END''');
      }
    });
    view(tester).onToggleMenu!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    tester
        .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.more_vert))
        .onPressed!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    tester.widget<ListTile>(find.widgetWithText(ListTile, '编码选择')).onTap!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final action = tester
        .widget<ListTile>(find.widgetWithText(ListTile, 'UTF-8'))
        .onTap!;
    if (scenario == 'commit-exit') gate.arm();
    Object? failure;
    final operation = Future<void>.sync(() async {
      try {
        await Function.apply(action, const []);
      } catch (e) {
        failure = e;
      }
    });
    if (scenario == 'exit') {
      await tester.pumpWidget(const SizedBox.shrink());
    }
    if (scenario == 'commit-exit') {
      await drain(
        tester,
        () => gate.reached!.isCompleted,
        '真实SQL已COMMIT，暂停Service返回',
      );
      await tester.pumpWidget(const SizedBox.shrink());
      gate.release!.complete();
    }
    await driveFuture(tester, operation);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(failure, isNull, reason: '选择器应处理错误并恢复旧会话');
    if (scenario == 'exit' || scenario == 'commit-exit') {
      // ReadPage.dispose starts session.end without awaiting its DB writes.
      // Drain them before runAsync queries can wait on a fake-zone transaction.
      await flushReaderTestSession(tester, db);
    }
    final saved = (await tester.runAsync(
      () => BookDao(db).getBookByUrl(book.bookUrl),
    ))!;
    if (!succeeds) {
      expect(saved.charset, 'Latin1', reason: '失败不可提前提交charset');
      expect(
        (await tester.runAsync(
          () => db.select(db.chapters).get(),
        ))!.map((c) => c.toJson()),
        beforeChapters.map((c) => c.toJson()),
      );
      expect(
        (await tester.runAsync(
          () => db.select(db.bookmarks).get(),
        ))!.map((m) => m.toJson()),
        beforeMarks.map((m) => m.toJson()),
      );
      expect(
        (await tester.runAsync(
          () => db.select(db.caches).get(),
        ))!.map((c) => c.toJson()),
        beforeCaches.map((c) => c.toJson()),
      );
      if (scenario == 'exit') {
        expect(find.byType(ReadPage), findsNothing);
        await close(tester);
        return;
      }
      expect(find.byType(ReadView), findsOneWidget, reason: '失败后busy必须退出');
      expect(view(tester).page.pageIndex, 2);
      expect(view(tester).page.pageText, beforePage);
      expect(find.textContaining('编码切换失败'), findsOneWidget);
    } else {
      expect(saved.charset, 'UTF-8');
      expect(progress.hasProgress(book.bookUrl), isFalse, reason: '旧临时进度已失效');
      expect(saved.durChapterIndex, 1, reason: '新目录和重定位进度同笔提交');
      expect(saved.durChapterPos, 0, reason: '跨编码不复用旧章内坐标');
      if (scenario == 'commit-exit') {
        await driveFuture(tester, ProgressWriteQueue.flush());
        final afterClose = (await tester.runAsync(
          () => BookDao(db).getBookByUrl(book.bookUrl),
        ))!;
        expect(
          (afterClose.durChapterIndex, afterClose.durChapterPos),
          (1, 0),
          reason: 'COMMIT尾部退出不能回写旧0章第2页',
        );
        // Catalog notifications may have started a cached refresh in FakeAsync.
        // Keep that zone moving while the reopened shelf reads the real DB.
        await driveFuture(tester, activeShelf.refreshBooks());
        config = ReadConfigProvider();
        await tester.runAsync(config.load);
        await mount();
        await drain(
          tester,
          () => find.byType(ReadView).evaluate().isNotEmpty,
          'COMMIT尾部退出后重新消费持久化目录和页0',
        );
        expect(view(tester).page.chapterIndex, 1);
        expect(view(tester).page.pageIndex, 0);
        expect(view(tester).page.pageText, contains('FIRST'));
        await close(tester);
        return;
      }
      await drain(
        tester,
        () => find.byType(ReadView).evaluate().isNotEmpty,
        '成功后新正文应可用',
      );
      expect(view(tester).page.chapterIndex, 1);
      expect(view(tester).page.pageIndex, 0);
      expect(view(tester).page.pageText, contains('FIRST'));
      final drawer = await panel(tester);
      expect(drawer.chapters, hasLength(3));
      if (safe) {
        final marks = (await tester.runAsync(
          () => db.select(db.bookmarks).get(),
        ))!;
        expect(marks.single.toJson(), {
          ...beforeMarks.single.toJson(),
          'chapterUrl': '${book.bookUrl}#chapter=1',
        });
        final mark = drawer.bookmarks.single;
        expect(mark.pagePos, 'offset:${originalPage.startOffset}');
        Future<void> clickMark() async {
          await panel(tester);
          await tester.tap(find.widgetWithText(Tab, '书签'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          final excerpt = find.descendant(
            of: find.byType(ReaderDrawer),
            matching: find.text(mark.content!),
          );
          expect(excerpt, findsOneWidget);
          final tile = find
              .ancestor(
                of: excerpt,
                matching: find.byWidgetPredicate(
                  (widget) => widget is InkWell && widget.onTap != null,
                ),
              )
              .first;
          expect(tile, findsOneWidget);
          await tester.ensureVisible(tile);
          await tester.tap(tile);
          await tester.pump();
          await drain(
            tester,
            () =>
                find.byType(ReadView).evaluate().isNotEmpty &&
                view(tester).page.chapterIndex == 1 &&
                view(tester).page.startOffset == originalPage.startOffset,
            '迁移书签实际点击应落回相同UTF16页首',
          );
          expect(view(tester).page.pageText, originalPage.pageText);
        }

        await clickMark();
        await close(tester);
        // close disposed the old shelf; a fresh shelf and config own reopening.
        final reopened = (await tester.runAsync(() async {
          final value = BookshelfProvider(db, tempProgress: progress);
          shelf = value;
          await value.loadBooks();
          return value;
        }))!;
        config = ReadConfigProvider();
        await tester.runAsync(config.load);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<AppDatabase>.value(value: db),
              ChangeNotifierProvider<BookshelfProvider>.value(value: reopened),
              ChangeNotifierProvider(create: (_) => BookmarkProvider(db)),
              ChangeNotifierProvider(create: (_) => ReadingStatsProvider(db)),
              ChangeNotifierProvider(create: (_) => ReplaceRuleProvider(db)),
              ChangeNotifierProvider(create: (_) => config),
              ChangeNotifierProvider(create: (_) => TtsProvider(db)),
            ],
            child: MaterialApp(
              home: ReadPage(book: reopened.books.single, useIsolate: false),
            ),
          ),
        );
        await drain(
          tester,
          () => find.byType(ReadView).evaluate().isNotEmpty,
          '迁移保存后新会话重开',
        );
        (await panel(tester)).onChapterTap(0);
        await drain(
          tester,
          () =>
              find.byType(ReadView).evaluate().isNotEmpty &&
              view(tester).page.chapterIndex == 0,
          '重开后先离开书签章，避免点击无效仍误判通过',
        );
        await clickMark();
        expect(tester.takeException(), isNull);
        await close(tester);
        return;
      }
      final hits = <SearchHit>[];
      var done = 0;
      await tester.runAsync(
        () => drawer.onSearchIncremental!(
          '𠀀',
          hits.addAll,
          () => done++,
          () => false,
        ),
      );
      expect(done, 1);
      expect(hits.single.chapterIndex, 2);
      await drain(
        tester,
        () =>
            tester
                .widget<ReaderDrawer>(find.byType(ReaderDrawer))
                .chapterWordCounts
                .length ==
            3,
        '新目录后台字数完成',
      );
      expect(
        tester
            .widget<ReaderDrawer>(find.byType(ReaderDrawer))
            .chapterWordCounts[2],
        secondBody.replaceAll(RegExp(r'\s+'), '').length,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await driveFuture(tester, ProgressWriteQueue.flush());
      await driveFuture(tester, activeShelf.refreshBooks());
      config = ReadConfigProvider();
      await tester.runAsync(config.load);
      await mount();
      await drain(
        tester,
        () => find.byType(ReadView).evaluate().isNotEmpty,
        '切换提交后全新会话可重开',
      );
      expect(view(tester).page.chapterIndex, 1);
      expect(view(tester).page.pageIndex, 0);
      expect(view(tester).page.pageText, contains('FIRST'));
    }
    expect(tester.takeException(), isNull);
    await close(tester);
  }

  for (final scenario in [
    'success',
    'scan',
    'empty',
    'chapter',
    'charset',
    'cache',
    'exit',
    'commit-exit',
    'bookmark:offset',
    'bookmark:percentage',
    'bookmark:legacy',
    'safe:offset',
  ]) {
    testWidgets('真实编码选择器：$scenario', (tester) => checkSwitch(tester, scenario));
  }
}
