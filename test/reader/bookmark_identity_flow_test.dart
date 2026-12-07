// Real reader toolbar, persisted bookmarks, drawer clicks and saved reopening.
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/config/app_constants.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' as db;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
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
import 'package:legado_windows/ui/reader/book_toc_rule_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../helpers/reader_lifecycle.dart';

const _titles = ['序章', '同名章节', '中间章', '同名章节', '尾声'];
String _token(int i) => 'BODY_${i}_239𠀀😀';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late String previousRoot;
  late bool previousPrivate;
  late db.AppDatabase database;
  late LocalBookReaderService reader;
  late TempProgressManager progress;
  late Book book;
  late List<ChapterInfo> chapters;
  late List<String> bodies;
  var online = false;
  var wordCountTarget = 5;
  BookshelfProvider? activeShelf;
  var databaseClosed = false;

  setUp(() async {
    expect(ProgressWriteQueue.pendingCount, 0);
    ProgressWriteQueue.resetForTesting();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (call) async {
        if (call.method == 'getLanguages' || call.method == 'getVoices') {
          return <dynamic>[];
        }
        return 1;
      },
    );
    SharedPreferences.setMockInitialValues({
      'config_font_size': 20.0,
      'config_padding_h': 20.0,
      'config_padding_v': 20.0,
      'config_enable_indent': false,
      'config_enable_justify': false,
      'config_flip_style': 0,
    });
    previousRoot = PathUtils.projectRoot;
    previousPrivate = PathUtils.isUsingPrivateStorage;
    root = await Directory.systemTemp.createTemp('bookmark-identity-239-');
    PathUtils.init(projectRoot: root.path);
    PathUtils.usePrivateStorage(false);
    await Directory(PathUtils.logDir).create(recursive: true);
    await Directory(PathUtils.cacheDir).create(recursive: true);
    database = db.AppDatabase.forTesting(NativeDatabase.memory());
    databaseClosed = false;
    reader = LocalBookReaderService(database);
    progress = TempProgressManager.forTesting(
      p.join(root.path, 'progress.json'),
    );
    await progress.ensureLoaded();
    online = false;
    wordCountTarget = 5;
    bodies = [
      for (var i = 0; i < 5; i++)
        '${_titles[i]}\r\n${'${_token(i)}，这一行记下本章独有的阅读位置。\r\n' * 90}',
    ];
    final file = File(p.join(root.path, 'duplicate.txt'));
    await file.writeAsBytes(utf8.encode(bodies.join()), flush: true);
    book = Book(
      bookUrl: '${AppConstants.localScheme}${file.path}',
      origin: AppConstants.localOrigin,
      originName: '本地书籍',
      name: '同名章节书签回归',
      charset: 'UTF-8',
    );
    var start = 0;
    chapters = [
      for (var i = 0; i < 5; i++)
        (() {
          final end = start + utf8.encode(bodies[i]).length;
          final chapter = ChapterInfo(
            title: _titles[i],
            startByte: start,
            endByte: end,
          );
          start = end;
          return chapter;
        })(),
    ];
    await reader.saveChaptersToDb(book.bookUrl, chapters);
    await BookDao(database).insertOrUpdateEntity(book);
  });

  tearDown(() async {
    progress.resetForTesting();
    reader.releaseEpubSession();
    expect(ProgressWriteQueue.pendingCount, 0);
    activeShelf?.dispose();
    activeShelf = null;
    if (!databaseClosed) {
      await database.close().timeout(const Duration(seconds: 5));
    }
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      null,
    );
    PathUtils.init(projectRoot: previousRoot);
    PathUtils.usePrivateStorage(previousPrivate);
    expect(
      p.isWithin(
        p.canonicalize(Directory.systemTemp.path),
        p.canonicalize(root.path),
      ),
      isTrue,
    );
    for (final file in root.listSync(recursive: true).whereType<File>()) {
      await file.delete();
    }
    await root.delete(recursive: true);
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

  Future<void> driveFuture(
    WidgetTester tester,
    Future<void> operation,
    String reason,
  ) async {
    var completed = false;
    Object? failure;
    StackTrace? failureStack;
    final observed = operation.then<void>(
      (_) {
        completed = true;
      },
      onError: (Object error, StackTrace stackTrace) {
        failure = error;
        failureStack = stackTrace;
        completed = true;
      },
    );
    await drain(tester, () => completed, reason);
    await observed;
    if (failure != null) {
      Error.throwWithStackTrace(failure!, failureStack!);
    }
  }

  Future<ReaderDrawer> panel(WidgetTester tester) async {
    view(tester).onSearch!('');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    return tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
  }

  Future<void> finishClose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    // Enqueue/then continuations are created in the widget's fake-async zone.
    // Awaiting flush inside runAsync alone can block that zone's microtasks.
    // Observe completion while drain alternates real IO with frame/microtask
    // advancement, and still fail if persistence does not actually finish.
    await driveFuture(tester, ProgressWriteQueue.flush(), '退出进度写入队列应实际完成');
    expect(ProgressWriteQueue.pendingCount, 0);
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    await driveFuture(tester, progress.persistNow(), '临时进度持久化应实际完成');
    expect(progress.diagnosticState['dirty'], isFalse);
    await flushReaderTestSession(tester, database);
    // Keep the shelf alive until its deferred progress notification and SQL
    // have finished. The .value provider below deliberately does not own it.
  }

  Future<void> close(WidgetTester tester) async {
    try {
      if (!online && find.byType(ReadView).evaluate().isNotEmpty) {
        await panel(tester);
        await drain(
          tester,
          () =>
              tester
                  .widget<ReaderDrawer>(find.byType(ReaderDrawer))
                  .chapterWordCounts
                  .length ==
              wordCountTarget,
          '关闭前等待各章字数可用',
        );
      }
    } finally {
      try {
        await finishClose(tester);
      } finally {
        activeShelf?.dispose();
        activeShelf = null;
        await tester.pump(Duration.zero);
      }
    }
  }

  Future<void> prepare(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 500);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.binding.setSurfaceSize(const Size(600, 500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() async {
      if (databaseClosed) return;
      try {
        if (find.byType(ReadPage).evaluate().isNotEmpty ||
            activeShelf != null) {
          await close(tester);
        }
      } finally {
        await closeReaderTestDatabase(tester, database);
        databaseClosed = true;
      }
    });
  }

  String url(int i) =>
      online ? '${book.bookUrl}/chapter/$i' : '${book.bookUrl}#chapter=$i';

  Future<void> seedOnline(WidgetTester tester) async {
    online = true;
    book = Book(
      bookUrl: 'https://bookmark.invalid/book239',
      origin: 'https://bookmark.invalid',
      name: '在线同名书签回归',
    );
    await tester.runAsync(() async {
      await BookDao(database).insertOrUpdateEntity(book);
      final cache = CacheDao(database);
      await cache.saveCache(
        BookChapterListService.tocCacheKey(book.bookUrl),
        jsonEncode([
          for (var i = 0; i < 5; i++)
            BookChapter(
              url: url(i),
              baseUrl: book.bookUrl,
              bookUrl: book.bookUrl,
              title: _titles[i],
              index: i,
            ).toJson(),
        ]),
        0,
      );
      for (var i = 0; i < 5; i++) {
        await cache.saveCache(
          BookContentService.contentCacheKey(book.bookUrl, url(i)),
          bodies[i],
          0,
        );
      }
    });
  }

  Future<void> open(WidgetTester tester) async {
    final shelf = (await tester.runAsync(() async {
      final shelf = BookshelfProvider(database, tempProgress: progress);
      activeShelf = shelf;
      await shelf.loadBooks();
      return shelf;
    }))!;
    final config = ReadConfigProvider();
    await tester.runAsync(config.load);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<db.AppDatabase>.value(value: database),
          ChangeNotifierProvider<BookshelfProvider>.value(value: shelf),
          ChangeNotifierProvider(create: (_) => BookmarkProvider(database)),
          ChangeNotifierProvider(create: (_) => ReadingStatsProvider(database)),
          ChangeNotifierProvider(create: (_) => ReplaceRuleProvider(database)),
          ChangeNotifierProvider(create: (_) => config),
          ChangeNotifierProvider(create: (_) => TtsProvider(database)),
        ],
        child: MaterialApp(home: ReadPage(book: book, useIsolate: false)),
      ),
    );
    await drain(
      tester,
      () => find.byType(ReadView).evaluate().isNotEmpty,
      '真实阅读器应完成已存目录加载',
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> jump(WidgetTester tester, int i) async {
    (await panel(tester)).onChapterTap(i);
    await tester.pump();
    await drain(
      tester,
      () =>
          find.byType(ReadView).evaluate().isNotEmpty &&
          view(tester).page.chapterIndex == i &&
          view(tester).page.pageText.contains(_token(i)),
      '目录跳转应呈现第$i章独有正文',
    );
  }

  Future<void> toolbar(WidgetTester tester, String tooltip) async {
    if (find.byTooltip('添加书签').evaluate().isEmpty &&
        find.byTooltip('取消书签').evaluate().isEmpty) {
      view(tester).onToggleMenu!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.byTooltip(tooltip), findsOneWidget);
  }

  Future<List<db.Bookmark>> marks(WidgetTester tester) async =>
      (await tester.runAsync(
        () => (database.select(
          database.bookmarks,
        )..where((row) => row.bookUrl.equals(book.bookUrl))).get(),
      ))!;

  Future<void> toggle(WidgetTester tester, String tooltip, int count) async {
    await toolbar(tester, tooltip);
    await tester.tap(find.byTooltip(tooltip));
    await tester.pump();
    var ready = false;
    for (var i = 0; i < 100 && !ready; i++) {
      ready = (await marks(tester)).length == count;
      if (!ready) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }
    }
    expect(ready, isTrue, reason: '真实按钮应持久化$count条书签');
    final expectedTooltip = tooltip == '添加书签' ? '取消书签' : '添加书签';
    await drain(
      tester,
      () => find.byTooltip(expectedTooltip).evaluate().isNotEmpty,
      'SQL与Provider列表及真实工具栏应一起完成，不以行数代替会话更新',
    );
    await tester.pump(const Duration(milliseconds: 1100));
  }

  Future<void> clickMark(WidgetTester tester, String preview) async {
    await panel(tester);
    await tester.tap(find.widgetWithText(Tab, '书签'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final excerpt = find.descendant(
      of: find.byType(ReaderDrawer),
      matching: find.text(preview),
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
  }

  for (final useOnline in [false, true]) {
    testWidgets('${useOnline ? '在线缓存' : '本地TXT'}同名章实际添加与取消互不干扰', (
      tester,
    ) async {
      await prepare(tester);
      if (useOnline) await seedOnline(tester);
      await open(tester);
      await jump(tester, 1);
      await toggle(tester, '添加书签', 1);
      await jump(tester, 3);
      // Before the fix this button says 取消书签: clicking it deletes chapter 1.
      await toolbar(tester, '添加书签');
      await toggle(tester, '添加书签', 2);
      final saved = await marks(tester);
      expect(saved.map((m) => m.chapterUrl).toSet(), {url(1), url(3)});
      expect(saved.map((m) => m.chapterName), everyElement('同名章节'));
      await toggle(tester, '取消书签', 1);
      expect((await marks(tester)).single.chapterUrl, url(1));
      await jump(tester, 1);
      await toolbar(tester, '取消书签');
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('${useOnline ? '在线缓存' : '本地TXT'}显示标题替换后仍按身份点击书签', (
      tester,
    ) async {
      await prepare(tester);
      if (useOnline) await seedOnline(tester);
      await tester.runAsync(
        () => database
            .into(database.replaceRules)
            .insert(
              db.ReplaceRulesCompanion.insert(
                pattern: const Value('中间章'),
                replacement: const Value('显示标题239'),
                scopeTitle: const Value(true),
                scopeContent: const Value(false),
              ),
            ),
      );
      await open(tester);
      await jump(tester, 2);
      await toggle(tester, '添加书签', 1);
      final saved = (await marks(tester)).single;
      expect(saved.chapterName, '显示标题239');
      expect(saved.chapterUrl, url(2));
      await jump(tester, 0);
      await clickMark(tester, saved.content!);
      await drain(
        tester,
        () =>
            find.byType(ReadView).evaluate().isNotEmpty &&
            view(tester).page.chapterIndex == 2 &&
            view(tester).page.pageText.contains(_token(2)),
        '显示替换标题不应造成找不到对应章节',
      );
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('${useOnline ? '在线缓存' : '本地TXT'}同名章书签非首页点击及持久化重开', (
      tester,
    ) async {
      await prepare(tester);
      if (useOnline) await seedOnline(tester);
      await open(tester);
      await jump(tester, 3);
      for (var turn = 1; turn <= 4; turn++) {
        final next = view(tester).onNextPage!;
        await tester.runAsync(() async {
          await next();
        });
        await drain(
          tester,
          () =>
              find.byType(ReadView).evaluate().isNotEmpty &&
              view(tester).page.chapterIndex == 3 &&
              view(tester).page.pageIndex == turn,
          '长章应实际翻到非首页$turn',
        );
      }
      await toolbar(tester, '添加书签');
      final page = view(tester).page;
      final start = page.startOffset;
      expect(start, greaterThan(0));
      expect(bodies[3].indexOf('𠀀😀'), lessThan(start));
      await toggle(tester, '添加书签', 1);
      final saved = (await marks(tester)).single;
      expect(saved.pagePos, 'offset:$start');
      expect(saved.pageIndex, page.pageIndex);
      expect(saved.content, page.pageText.substring(0, 100));
      await jump(tester, 0);
      await clickMark(tester, saved.content!);
      await drain(
        tester,
        () =>
            find.byType(ReadView).evaluate().isNotEmpty &&
            view(tester).page.chapterIndex == 3 &&
            view(tester).pageStartOffset <= start &&
            (view(tester).nextPage == null ||
                view(tester).nextPage!.startOffset > start),
        '点击同名章书签必须回到后一个章及原UTF16位置所在页，不能去第一个同名章',
      );
      expect(view(tester).page.pageText, contains(_token(3)));
      expect(saved.chapterUrl, url(3));
      await close(tester);
      book = (await tester.runAsync(
        () => BookDao(database).getAllBookEntities(),
      ))!.singleWhere((candidate) => candidate.bookUrl == book.bookUrl);
      expect(book.durChapterIndex, 3);
      expect(book.durChapterPos, greaterThan(0));
      await open(tester);
      await drain(
        tester,
        () =>
            find.byType(ReadView).evaluate().isNotEmpty &&
            view(tester).page.chapterIndex == 3 &&
            view(tester).pageStartOffset <= start &&
            (view(tester).nextPage == null ||
                view(tester).nextPage!.startOffset > start),
        '重开应消费真实持久化的非默认章节及位置',
      );
      await jump(tester, 0);
      await clickMark(tester, saved.content!);
      await drain(
        tester,
        () =>
            find.byType(ReadView).evaluate().isNotEmpty &&
            view(tester).page.chapterIndex == 3 &&
            view(tester).pageStartOffset <= start &&
            (view(tester).nextPage == null ||
                view(tester).nextPage!.startOffset > start),
        '重开后真实书签列表仍返回后一个同名章',
      );
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }

  testWidgets('唯一旧标题书签继续可点，同名旧记录保留且拒绝猜章', (tester) async {
    await prepare(tester);
    await tester.runAsync(() async {
      await database
          .into(database.bookmarks)
          .insert(
            db.BookmarksCompanion.insert(
              bookUrl: book.bookUrl,
              chapterName: const Value('中间章'),
              chapterUrl: const Value('中间章'),
              pagePos: const Value('0.0'),
              content: const Value('唯一旧书签239'),
            ),
          );
      await database
          .into(database.bookmarks)
          .insert(
            db.BookmarksCompanion.insert(
              bookUrl: book.bookUrl,
              chapterName: const Value('同名章节'),
              chapterUrl: const Value('同名章节'),
              pagePos: const Value('offset:0'),
              content: const Value('歧义旧书签239'),
            ),
          );
    });
    await open(tester);
    final before = [for (final mark in await marks(tester)) mark.toJson()];
    await clickMark(tester, '唯一旧书签239');
    await drain(
      tester,
      () =>
          find.byType(ReadView).evaluate().isNotEmpty &&
          view(tester).page.chapterIndex == 2,
      '唯一旧标题仍应兼容百分比跳转',
    );
    await clickMark(tester, '歧义旧书签239');
    await tester.pump(const Duration(milliseconds: 400));
    expect(view(tester).page.chapterIndex, 2, reason: '歧义旧记录不能猜第一个同名章');
    expect(find.text('未找到对应章节'), findsOneWidget);
    expect(
      [for (final mark in await marks(tester)) mark.toJson()],
      before,
      reason: '兼容消费不自动改写或删除旧记录',
    );
    await close(tester);
  });

  testWidgets('末尾纯卷项不创建随后无法解析的书签', (tester) async {
    await prepare(tester);
    wordCountTarget = 4;
    final last = chapters.last;
    chapters[4] = ChapterInfo(
      title: last.title,
      startByte: last.startByte,
      endByte: last.endByte,
      isVolume: true,
    );
    await tester.runAsync(
      () => reader.saveChaptersToDb(book.bookUrl, chapters),
    );
    await open(tester);
    (await panel(tester)).onChapterTap(4);
    await tester.pump();
    await drain(
      tester,
      () =>
          find.byType(ReadView).evaluate().isNotEmpty &&
          view(tester).page.chapterIndex == 4,
      '末尾卷项实际可达',
    );
    await toolbar(tester, '添加书签');
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('添加书签'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(await marks(tester), isEmpty);
      expect(find.byTooltip('添加书签'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  for (final failScan in [false, true]) {
    testWidgets(
      failScan ? '重扫SQL失败时当前会话与重开均保留旧目录和书签' : '普通章节规则重扫后当前会话与重开均消费迁移后的双书签地址',
      (tester) async {
        await prepare(tester);
        wordCountTarget = 4;
        const prefix = '旧目录遗漏的开篇𠀀😀。\r\n\r\n';
        final formal = [
          for (var i = 0; i < 4; i++)
            '第${i + 1}章 正式内容\r\n${'${_token(i)}，正式章节正文继续展开。\r\n' * 90}',
        ];
        await tester.runAsync(() async {
          final file = File(
            book.bookUrl.replaceFirst(AppConstants.localScheme, ''),
          );
          await file.writeAsBytes(
            utf8.encode(prefix + formal.join()),
            flush: true,
          );
          var start = utf8.encode(prefix).length;
          chapters = [
            for (var i = 0; i < 4; i++)
              (() {
                final end = start + utf8.encode(formal[i]).length;
                final chapter = ChapterInfo(
                  title: '第${i + 1}章 正式内容',
                  startByte: start,
                  endByte: end,
                );
                start = end;
                return chapter;
              })(),
          ];
          await reader.saveChaptersToDb(book.bookUrl, chapters);
        });
        await open(tester);
        await jump(tester, 1);
        await toggle(tester, '添加书签', 1);
        await jump(tester, 2);
        await toggle(tester, '添加书签', 2);
        await jump(tester, 1);
        await toolbar(tester, '取消书签');
        final originals = await marks(tester);
        final saved = originals.singleWhere((m) => m.chapterUrl == url(1));
        final oldDirectory = (await tester.runAsync(
          () => database.select(database.chapters).get(),
        ))!;
        if (failScan) {
          await tester.runAsync(
            () => database.customStatement(
              "CREATE TRIGGER reject_reader_rescan BEFORE INSERT ON chapters WHEN NEW.\"index\" = 1 BEGIN SELECT RAISE(ABORT, 'reader rescan failure'); END",
            ),
          );
        }
        // Exercise the production menu -> settings route -> true result -> scan.
        final more = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.more_vert),
        );
        more.onPressed!();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        tester.widget<ListTile>(find.widgetWithText(ListTile, '章节规则')).onTap!();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await drain(
          tester,
          () =>
              find.byType(BookTocRuleSettingsPage).evaluate().isNotEmpty &&
              find
                  .descendant(
                    of: find.byType(BookTocRuleSettingsPage),
                    matching: find.byType(CircularProgressIndicator),
                  )
                  .evaluate()
                  .isEmpty,
          '真实规则设置应完成加载',
        );
        Navigator.of(
          tester.element(find.byType(BookTocRuleSettingsPage)),
        ).pop(true);
        await tester.pump();
        await drain(
          tester,
          () => find.text('正在解析章节...').evaluate().isNotEmpty,
          '重扫应实际开始',
        );
        await drain(
          tester,
          () => [
            '正在解析章节...',
            '正在更新章节列表...',
            '正在加载章节内容...',
          ].every((text) => find.text(text).evaluate().isEmpty),
          '重扫事务与发布流程应结束',
        );
        final targetIndex = failScan ? 1 : 2;
        await drain(
          tester,
          () =>
              find.byType(ReadView).evaluate().isNotEmpty &&
              view(tester).page.chapterIndex == targetIndex,
          '事务结果应决定当前会话目录索引',
        );
        wordCountTarget = failScan ? 4 : 5;
        if (failScan) {
          expect(
            [for (final mark in await marks(tester)) mark.toJson()],
            [for (final mark in originals) mark.toJson()],
          );
          expect(
            (await tester.runAsync(
              () => database.select(database.chapters).get(),
            ))!.map((c) => c.toJson()).toList(),
            oldDirectory.map((c) => c.toJson()).toList(),
          );
        }
        final currentPanel = await panel(tester);
        expect(currentPanel.chapters, hasLength(wordCountTarget));
        expect(currentPanel.bookmarks, hasLength(2));
        for (final original in originals) {
          final oldIndex = int.parse(
            original.chapterUrl.split('#chapter=').last,
          );
          final migratedMark = (await marks(
            tester,
          )).singleWhere((m) => m.id == original.id);
          expect(migratedMark.toJson(), {
            ...original.toJson(),
            'chapterUrl': url(failScan ? oldIndex : oldIndex + 1),
          });
        }
        expect(
          currentPanel.bookmarks
              .singleWhere((m) => m.id == saved.id)
              .chapterUrl,
          url(targetIndex),
          reason: '不能只迁移数据库而仍在当前会话持有旧索引URL',
        );
        final migrated = (await marks(
          tester,
        )).singleWhere((m) => m.id == saved.id);
        expect(migrated.chapterUrl, url(targetIndex));
        expect(migrated.id, saved.id);
        expect(migrated.pagePos, saved.pagePos);
        expect(migrated.content, saved.content);
        currentPanel.onChapterTap(0);
        await tester.pump();
        await drain(
          tester,
          () =>
              find.byType(ReadView).evaluate().isNotEmpty &&
              view(tester).page.chapterIndex == 0,
          '先离开书签目标章',
        );
        await clickMark(tester, saved.content!);
        await drain(
          tester,
          () =>
              find.byType(ReadView).evaluate().isNotEmpty &&
              view(tester).page.chapterIndex == targetIndex &&
              view(tester).page.pageText.contains(_token(1)),
          '当前会话书签必须消费迁移后的新索引及原正文',
        );
        await close(tester);
        book = (await tester.runAsync(
          () => BookDao(database).getAllBookEntities(),
        ))!.singleWhere((candidate) => candidate.bookUrl == book.bookUrl);
        await open(tester);
        await drain(
          tester,
          () =>
              find.byType(ReadView).evaluate().isNotEmpty &&
              view(tester).page.chapterIndex == targetIndex,
          '重开应使用真实持久化的新章节索引',
        );
        (await panel(tester)).onChapterTap(0);
        await tester.pump();
        await drain(
          tester,
          () =>
              find.byType(ReadView).evaluate().isNotEmpty &&
              view(tester).page.chapterIndex == 0,
          '重开后先离开目标章',
        );
        await clickMark(tester, saved.content!);
        await drain(
          tester,
          () =>
              find.byType(ReadView).evaluate().isNotEmpty &&
              view(tester).page.chapterIndex == targetIndex &&
              view(tester).page.pageText.contains(_token(1)),
          '重开后的迁移书签仍指向相同正文',
        );
        expect(tester.takeException(), isNull);
        await close(tester);
      },
    );
  }
}
