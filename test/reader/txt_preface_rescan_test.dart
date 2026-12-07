// Simulates a persisted pre-fix catalog and uses the production rules route
// result to rescan. Only temporary synthetic files and an in-memory DB are used.
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/config/app_constants.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/progress_write_queue.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/reading_stats_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/book_toc_rule_page.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/reader_lifecycle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const prefix = '目录旧版本曾遗漏的未命名开篇𠀀😀。\r\n\r\n';
  const firstTitle = '第1章 正式开始';
  const secondTitle = '第2章 后续章节';

  late Directory dir;
  late String originalRoot;
  late bool originalPrivateStorage;
  late AppDatabase database;
  late TempProgressManager progress;
  late LocalBookReaderService reader;
  late ReadConfigProvider config;
  late Book book;
  late int firstTitleByte;
  late int secondTitleByte;
  var databaseClosed = false;

  setUp(() async {
    databaseClosed = false;
    SharedPreferences.setMockInitialValues({
      'config_font_size': 20.0,
      'config_padding_h': 20.0,
      'config_padding_v': 20.0,
      'config_enable_indent': false,
      'config_enable_justify': false,
    });
    originalRoot = PathUtils.projectRoot;
    originalPrivateStorage = PathUtils.isUsingPrivateStorage;
    dir = await Directory.systemTemp.createTemp('txt-preface-rescan-');
    PathUtils.init(projectRoot: dir.path);
    PathUtils.usePrivateStorage(false);
    database = AppDatabase.forTesting(NativeDatabase.memory());
    progress = TempProgressManager.forTesting('${dir.path}/progress.json');
    await progress.ensureLoaded();
    reader = LocalBookReaderService(database);
    // Keep font/pagination inputs stable before capturing page memories.
    config = ReadConfigProvider();
    await config.load();

    // Long, distinct paragraphs keep the remembered pages away from chapter
    // boundaries. Their lines cannot match the built-in short title rules.
    final firstBody = List.generate(70, (i) {
      return '水边书页的首章正文段落${i.toString().padLeft(2, '0')}：'
          '${'清晨的水光照着窗前书页，读者沿着独立段落继续阅读。' * 4}\r\n';
    }).join();
    final secondBody = List.generate(70, (i) {
      return '远处群山的次章正文段落${i.toString().padLeft(2, '0')}：'
          '${'山间的晚风吹过安静书房，后续情节沿着不同段落展开。' * 4}\r\n';
    }).join();
    final firstPart = '$firstTitle\r\n$firstBody';
    firstTitleByte = utf8.encode(prefix).length;
    secondTitleByte = utf8.encode('$prefix$firstPart').length;
    final sourceText = '$prefix$firstPart$secondTitle\r\n$secondBody';
    final bytes = utf8.encode(sourceText);
    final file = File('${dir.path}/old-catalog.txt');
    await file.writeAsBytes(bytes);
    book = Book(
      bookUrl: '${AppConstants.localScheme}${file.path}',
      origin: AppConstants.localOrigin,
      originName: '本地书籍',
      name: '旧目录主动识别回归',
      author: '测试作者',
      charset: 'UTF-8',
      durChapterTitle: firstTitle,
    );
    // These exact old ranges reproduce the pre-fix persisted catalog. Opening
    // it must reuse the old catalog until the explicit user rescan operation.
    await reader.saveChaptersToDb(book.bookUrl, [
      ChapterInfo(
        title: firstTitle,
        startByte: firstTitleByte,
        endByte: secondTitleByte,
      ),
      ChapterInfo(
        title: secondTitle,
        startByte: secondTitleByte,
        endByte: bytes.length,
      ),
    ]);
  });

  tearDown(() async {
    progress.resetForTesting();
    config.dispose();
    if (!databaseClosed) {
      await database.close().timeout(const Duration(seconds: 5));
    }
    PathUtils.init(projectRoot: originalRoot);
    PathUtils.usePrivateStorage(originalPrivateStorage);
    await dir.delete(recursive: true);
  });

  ReadView view(WidgetTester tester) =>
      tester.widget<ReadView>(find.byType(ReadView));

  Future<void> drain(
    WidgetTester tester,
    bool Function() ready, {
    required String reason,
  }) async {
    for (var i = 0; i < 400 && !ready(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(ready(), isTrue, reason: reason);
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database),
          ChangeNotifierProvider(
            create: (_) => BookshelfProvider(database, tempProgress: progress),
          ),
          ChangeNotifierProvider(create: (_) => BookmarkProvider(database)),
          ChangeNotifierProvider(create: (_) => ReadingStatsProvider(database)),
          ChangeNotifierProvider(create: (_) => ReplaceRuleProvider(database)),
          ChangeNotifierProvider.value(value: config),
          ChangeNotifierProvider(create: (_) => TtsProvider(database)),
        ],
        child: MaterialApp(home: ReadPage(book: book, useIsolate: false)),
      ),
    );
    await drain(
      tester,
      () => find.byType(ReadView).evaluate().isNotEmpty,
      reason: '旧目录TXT应正常读取第一章',
    );
  }

  Future<ReaderDrawer> drawer(WidgetTester tester) async {
    view(tester).onSearch!('');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await drain(
      tester,
      () => find.byType(ReaderDrawer).evaluate().isNotEmpty,
      reason: '生产目录面板应出现',
    );
    return tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
  }

  Future<void> goToChapter(WidgetTester tester, int index) async {
    final panel = await drawer(tester);
    final title = (panel.chapters[index] as ChapterInfo).title;
    panel.onChapterTap(index);
    await tester.pump();
    // The directory callback schedules loading after a frame; its Future starts
    // with a real event-loop yield. An index alone can still describe old text.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
    await drain(
      tester,
      () =>
          find.byType(ReadView).evaluate().isNotEmpty &&
          view(tester).page.chapterIndex == index &&
          view(
            tester,
          ).page.pageText.contains(title == firstTitle ? '清晨' : '晚风') &&
          find.byType(ReaderDrawer).evaluate().isEmpty,
      reason: '目录跳转到章节$index应完成',
    );
  }

  Future<void> turnPages(WidgetTester tester, int count) async {
    if (find.byTooltip('更多').evaluate().isNotEmpty) {
      view(tester).onToggleMenu!();
      await tester.pump();
    }
    for (var i = 0; i < count; i++) {
      final current = view(tester);
      final oldStart = current.pageStartOffset;
      final chapterIndex = current.page.chapterIndex;
      expect(current.nextPage, isNotNull, reason: '夹具必须仍有本章下一页');
      await tester.runAsync(() async => await current.onNextPage!());
      await tester.pump();
      await drain(
        tester,
        () =>
            find.byType(ReadView).evaluate().isNotEmpty &&
            view(tester).page.chapterIndex == chapterIndex &&
            view(tester).pageStartOffset > oldStart,
        reason: '真实翻页回调应前进且留在当前章',
      );
    }
  }

  Future<void> waitForWordCounts(WidgetTester tester, int finalIndex) async {
    var preloaded = false;
    for (var i = 0; i < 200 && !preloaded; i++) {
      await pumpReaderTestTask(
        tester,
        (database.select(database.caches)..where(
              (c) => c.key.equals('wordcount_${book.bookUrl}_$finalIndex'),
            ))
            .get()
            .then((rows) {
              preloaded = rows.isNotEmpty;
            }),
        'TXT字数观察必须与后台数据库事务一起完成',
      );
      if (!preloaded) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
    }
    expect(preloaded, isTrue, reason: '最后一章字数缓存应可观察，减少销毁竞态');
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    await pumpReaderTestTask(tester, ProgressWriteQueue.flush(), '退出进度队列必须排空');
    await flushReaderTestSession(tester, database);
    await pumpReaderTestTask(tester, progress.persistNow(), '临时进度必须完成落盘');
    expect(progress.diagnosticState['dirty'], isFalse);
    progress.resetForTesting();
  }

  Future<void> rescanFromRulesRoute(WidgetTester tester) async {
    // Invoke the actual menu controls. No private State API or screen-coordinate
    // interactions are used. The route result exercises ReadPage's real .then.
    if (find.byTooltip('更多').evaluate().isEmpty) {
      view(tester).onToggleMenu!();
      await tester.pump();
    }
    final more = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.more_vert),
    );
    more.onPressed!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final rules = tester.widget<ListTile>(
      find.widgetWithText(ListTile, '章节规则'),
    );
    rules.onTap!();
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
      reason: '章节规则路由应完成初始化',
    );
    Navigator.of(
      tester.element(find.byType(BookTocRuleSettingsPage)),
    ).pop(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await drain(
      tester,
      () =>
          find.byType(BookTocRuleSettingsPage).evaluate().isEmpty &&
          find.byType(ReadView).evaluate().isNotEmpty &&
          find
              .byKey(const ValueKey('reader-chapter-loading'))
              .evaluate()
              .isEmpty,
      reason: '规则返回应重新加载可观察正文',
    );
    await drawer(tester);
    await drain(tester, () {
      if (find.byType(ReaderDrawer).evaluate().isEmpty) return false;
      final panel = tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
      return !panel.isScanningChapters && panel.chapters.length == 3;
    }, reason: '主动全扫应保存包含前言的三个目录条目');
    final panel = tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
    expect((panel.chapters.first as ChapterInfo).title, '前言');
    expect(panel.currentChapterIndex, 1);
    panel.onClose();
    await tester.pump();
    if (find.byTooltip('更多').evaluate().isNotEmpty) {
      view(tester).onToggleMenu!();
      await tester.pump();
    }
  }

  void testReaderWidgets(String description, WidgetTesterCallback callback) {
    testWidgets(description, (tester) async {
      try {
        await callback(tester);
      } finally {
        try {
          await close(tester);
        } finally {
          await closeReaderTestDatabase(tester, database);
          databaseClosed = true;
        }
      }
    });
  }

  testReaderWidgets('TXT旧目录主动补入前言后保留当前页及其他章节页首记忆', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 500);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.binding.setSurfaceSize(const Size(600, 500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final oldDirectory = (await tester.runAsync(
      () => reader.getChaptersFromDb(book),
    ))!;
    expect(oldDirectory.map((c) => c.title), [firstTitle, secondTitle]);
    expect(oldDirectory.first.startByte, firstTitleByte);

    await open(tester);
    final initialPanel = await drawer(tester);
    expect(initialPanel.chapters, hasLength(2));
    expect(initialPanel.isScanningChapters, isFalse);
    initialPanel.onClose();
    await tester.pump();
    await waitForWordCounts(tester, 1);
    expect(
      MediaQuery.sizeOf(tester.element(find.byType(ReadPage))),
      const Size(600, 500),
    );
    expect(view(tester).page.pageWidth, 600);
    expect(view(tester).page.pageHeight, 500);

    // Different nonzero pages ensure an old index-1 memory cannot silently
    // satisfy the current chapter's new index-1 restoration after insertion.
    await turnPages(tester, 2);
    final firstOffset = view(tester).pageStartOffset;
    final firstText = view(tester).page.pageText;
    expect(firstOffset, greaterThan(0));
    await goToChapter(tester, 1);
    final oldPrevious = await tester.runAsync(
      () => view(tester).resolvePreviousBoundaryPage!(),
    );
    expect(oldPrevious!.chapterTitle, firstTitle);
    expect(oldPrevious.chapterIndex, 0);
    await turnPages(tester, 3);
    final secondOffset = view(tester).pageStartOffset;
    final secondText = view(tester).page.pageText;
    expect(secondOffset, greaterThan(0));
    expect(secondOffset, isNot(firstOffset));
    await goToChapter(tester, 0);
    expect(view(tester).pageStartOffset, firstOffset);
    expect(view(tester).page.pageText, firstText);

    await rescanFromRulesRoute(tester);
    expect(view(tester).page.chapterIndex, 1);
    expect(view(tester).page.chapterTitle, firstTitle);
    expect(
      view(tester).pageStartOffset,
      firstOffset,
      reason: '插入前言只应改变章节索引，当前正式章页首必须按原章节对齐',
    );
    expect(view(tester).page.pageText, firstText);
    await waitForWordCounts(tester, 2);

    final newDirectory = (await tester.runAsync(
      () => reader.getChaptersFromDb(book),
    ))!;
    expect(newDirectory.map((c) => c.title), ['前言', firstTitle, secondTitle]);
    expect(newDirectory[1].startByte, firstTitleByte);
    expect(newDirectory[2].startByte, secondTitleByte);
    await goToChapter(tester, 2);
    expect(
      view(tester).pageStartOffset,
      secondOffset,
      reason: '另一正式章节的原页首记忆也应随startByte迁移到新索引',
    );
    expect(view(tester).page.pageText, secondText);
    await goToChapter(tester, 1);
    expect(view(tester).pageStartOffset, firstOffset);
    expect(view(tester).page.pageText, firstText);
    // The same index formerly identified the first formal chapter. Boundary
    // preview pages must be rebuilt for the new prefix rather than reused.
    while (view(tester).page.pageIndex > 0) {
      await tester.runAsync(() async => await view(tester).onPreviousPage!());
      await tester.pump();
    }
    final newPrevious = await tester.runAsync(
      () => view(tester).resolvePreviousBoundaryPage!(),
    );
    expect(newPrevious!.chapterTitle, '前言');
    expect(newPrevious.chapterIndex, 0);
    expect(newPrevious.pageText, contains('目录旧版本曾遗漏的未命名开篇𠀀😀。'));
    expect(tester.takeException(), isNull);
    await close(tester);
  });
}
