// Covers production TXT quick-init/full-scan, persisted chapters, reader search,
// directory callbacks and a second reader session without a prebuilt directory.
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const keyword = '开篇唯一标记𠀀😀';
  // No line begins with a built-in chapter or volume title.
  const prefix = '未命名开篇唯一标记𠀀😀。\r\n这一行也是书前正文。\r\n\r\n';
  const firstTitle = '第1章 正式开始';
  const secondTitle = '第2章 后续章节';
  const firstBodyMarker = '这里是正式首章独有正文落点。';

  late Directory dir;
  late String originalRoot;
  late bool originalPrivateStorage;
  late AppDatabase database;
  late TempProgressManager progress;
  late LocalBookReaderService reader;
  late Book book;
  late String sourceText;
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
    dir = await Directory.systemTemp.createTemp('txt-preface-flow-');
    PathUtils.init(projectRoot: dir.path);
    PathUtils.usePrivateStorage(false);
    database = AppDatabase.forTesting(NativeDatabase.memory());
    progress = TempProgressManager.forTesting('${dir.path}/progress.json');
    await progress.ensureLoaded();
    reader = LocalBookReaderService(database);

    // More than 300 bytes between formal headings: this fixture does not ask
    // the existing nearby-title merge rules to decide chapter identity.
    final firstBody =
        '$firstBodyMarker\r\n'
        '${'水边的书页记录正式章节内容，阅读顺序应当保持。' * 40}\r\n';
    final secondBody =
        '这里是后续章节独有正文落点。\r\n'
        '${'远处的群山映着清晨水光，后续章节继续展开。' * 40}\r\n';
    final firstPart = '$firstTitle\r\n$firstBody';
    firstTitleByte = utf8.encode(prefix).length;
    secondTitleByte = utf8.encode('$prefix$firstPart').length;
    sourceText = '$prefix$firstPart$secondTitle\r\n$secondBody';
    final file = File('${dir.path}/untitled-opening.txt');
    await file.writeAsBytes(utf8.encode(sourceText));
    book = Book(
      bookUrl: '${AppConstants.localScheme}${file.path}',
      origin: AppConstants.localOrigin,
      originName: '本地书籍',
      name: '未命名开篇回归',
      author: '测试作者',
      charset: 'UTF-8',
    );
    // Intentionally do not parse or save chapters here. ReadPage must produce
    // both the initial page and the persisted complete directory itself.
  });

  tearDown(() async {
    progress.resetForTesting();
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
          ChangeNotifierProvider(create: (_) => ReadConfigProvider()..load()),
          ChangeNotifierProvider(create: (_) => TtsProvider(database)),
        ],
        child: MaterialApp(home: ReadPage(book: book, useIsolate: false)),
      ),
    );
    await drain(
      tester,
      () => find.byType(ReadView).evaluate().isNotEmpty,
      reason: '本地TXT应完成首次可观察正文加载',
    );
  }

  Future<ReaderDrawer> drawer(WidgetTester tester) async {
    view(tester).onSearch!('');
    await tester.pump();
    // ReaderDrawer schedules its current-chapter scroll after layout.
    await tester.pump(const Duration(milliseconds: 200));
    await drain(
      tester,
      () => find.byType(ReaderDrawer).evaluate().isNotEmpty,
      reason: '阅读器真实导航面板应出现',
    );
    return tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
  }

  Future<ReaderDrawer> completeDrawer(WidgetTester tester) async {
    await drawer(tester);
    await drain(tester, () {
      if (find.byType(ReaderDrawer).evaluate().isEmpty) return false;
      final panel = tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
      return !panel.isScanningChapters && panel.chapters.length == 3;
    }, reason: '后台全扫应完成，目录保留一个可读开篇及两个正式章节');
    return tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
  }

  Future<void> waitForWordCounts(WidgetTester tester) async {
    // Observe the last chapter's cache and reduce disposal races after cold
    // scanning. On reopen this cache already exists; it is not a strict
    // completion barrier for background tasks in the second reader session.
    var preloaded = false;
    for (var i = 0; i < 100 && !preloaded; i++) {
      await pumpReaderTestTask(
        tester,
        (database.select(database.caches)
              ..where((c) => c.key.equals('wordcount_${book.bookUrl}_2')))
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
    expect(preloaded, isTrue, reason: '小型TXT夹具的最后一章字数缓存应可观察');
  }

  Future<void> close(
    WidgetTester tester, {
    String? expectedChapterTitle,
  }) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    await pumpReaderTestTask(tester, ProgressWriteQueue.flush(), '退出进度队列必须排空');
    await flushReaderTestSession(tester, database);
    await pumpReaderTestTask(tester, progress.persistNow(), '临时进度必须完成落盘');
    expect(progress.diagnosticState['dirty'], isFalse);
    if (expectedChapterTitle != null) {
      final persisted = progress.getProgress(book.bookUrl);
      expect(persisted, isNotNull);
      expect(persisted!['chapterIndex'], 0);
      expect(persisted['chapterTitle'], expectedChapterTitle);
    }
    progress.resetForTesting();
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

  testReaderWidgets('TXT未命名开篇在首开、全扫、搜索、目录跳转和重开后完整保留', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    expect(
      (await tester.runAsync(() => reader.getChaptersFromDb(book)))!,
      isEmpty,
    );
    expect(secondTitleByte - firstTitleByte, greaterThan(300));

    await open(tester);
    // This is the first observable ReadView; it does not force a particular
    // scheduling gap between quick init and the asynchronous full scan.
    expect(view(tester).page.pageText, contains(keyword));

    final panel = await completeDrawer(tester);
    final inUi = panel.chapters.cast<ChapterInfo>();
    expect(inUi.first.isVolume, isFalse);
    expect(inUi.first.isFallback, isFalse);
    expect(inUi.first.startByte, 0);
    expect(inUi.first.endByte, firstTitleByte);
    expect(inUi.first.level, 1);
    expect(inUi.first.parentId, isNull);
    expect(inUi[1].title, firstTitle);
    expect(inUi[1].startByte, firstTitleByte);
    expect(inUi[2].title, secondTitle);
    expect(inUi[2].startByte, secondTitleByte);

    final stored = (await tester.runAsync(
      () => reader.getChaptersFromDb(book),
    ))!;
    expect(stored, hasLength(3));
    expect(stored.first.isVolume, isFalse);
    expect(stored.first.isFallback, isFalse);
    expect(stored.first.startByte, 0);
    expect(stored.first.endByte, firstTitleByte);
    final chunks = <String>[];
    for (final chapter in stored) {
      chunks.add(
        (await tester.runAsync(
          () => reader.readChapterContent(book, chapter),
        ))!,
      );
    }
    expect(chunks.first, prefix);
    expect(chunks.join(), sourceText);
    expect(
      RegExp(RegExp.escape(keyword)).allMatches(chunks.join()),
      hasLength(1),
    );
    await waitForWordCounts(tester);

    final hits = <SearchHit>[];
    var completed = 0;
    await tester.runAsync(
      () => panel.onSearchIncremental!(
        keyword,
        hits.addAll,
        () => completed++,
        () => false,
      ),
    );
    expect(completed, 1);
    expect(hits, hasLength(1));
    expect(hits.single.chapterIndex, 0);
    expect(hits.single.matchedText, keyword);
    expect(hits.single.startOffset, prefix.indexOf(keyword));
    expect(hits.single.endOffset, prefix.indexOf(keyword) + keyword.length);

    // Move through the real directory callback, then return to the prefix via
    // the real search-hit callback. Neither operation depends on screen pixels.
    panel.onChapterTap(1);
    // Match the real ListTile tap: closing the drawer schedules the frame
    // needed by ReadPage's post-frame chapter navigation callback.
    panel.onClose();
    await tester.pump();
    await drain(
      tester,
      () =>
          find.byType(ReadView).evaluate().isNotEmpty &&
          view(tester).page.chapterIndex == 1 &&
          view(tester).page.pageText.contains(firstBodyMarker),
      reason: '正式第一章目录跳转应落在原章节正文',
    );
    expect(view(tester).page.pageText, isNot(contains(keyword)));
    final searchPanel = await drawer(tester);
    searchPanel.onSearchResultsChanged!(hits, true, keyword);
    searchPanel.onSearchHitTap!(hits.single, keyword);
    await drain(
      tester,
      () =>
          find.byType(ReadView).evaluate().isNotEmpty &&
          view(tester).page.chapterIndex == 0 &&
          view(tester).page.pageText.contains(keyword) &&
          view(tester).searchHitStartOffset == hits.single.startOffset,
      reason: '点击开篇搜索命中应返回保留Unicode的正文及UTF16位置',
    );
    expect(view(tester).searchHitEndOffset, hits.single.endOffset);
    await close(tester, expectedChapterTitle: stored.first.title);

    // Keep the database, reload temporary progress from its isolated file and
    // construct a new ReadPage: this session must consume the saved catalog.
    // Reopening chapter zero proves persisted prefix readability; it does not
    // assert recovery of a nondefault chapter or migration of old progress.
    await tester.runAsync(progress.ensureLoaded);
    final reloadedProgress = progress.getProgress(book.bookUrl);
    expect(reloadedProgress, isNotNull);
    expect(reloadedProgress!['chapterIndex'], 0);
    expect(reloadedProgress['chapterTitle'], stored.first.title);
    final beforeReopen = (await tester.runAsync(
      () => reader.getChaptersFromDb(book),
    ))!;
    expect(beforeReopen.first.startByte, 0);
    expect(beforeReopen.first.endByte, firstTitleByte);
    await open(tester);
    await drain(
      tester,
      () =>
          find.byType(ReadView).evaluate().isNotEmpty &&
          view(tester).page.pageText.contains(keyword),
      reason: '关闭重开后，从已保存目录读取仍应包含未命名开篇',
    );
    expect(view(tester).page.chapterIndex, 0);
    final reopenedPanel = await drawer(tester);
    expect(reopenedPanel.isScanningChapters, isFalse);
    expect(reopenedPanel.chapters, hasLength(3));
    final reopenedChapters = reopenedPanel.chapters.cast<ChapterInfo>();
    expect(reopenedChapters.first.isVolume, isFalse);
    expect(reopenedChapters.first.startByte, 0);
    expect(reopenedChapters.first.endByte, firstTitleByte);
    expect(reopenedChapters[1].startByte, firstTitleByte);
    expect(reopenedChapters[2].startByte, secondTitleByte);
    await waitForWordCounts(tester);
    expect(tester.takeException(), isNull);
    await close(tester, expectedChapterTitle: stored.first.title);
  });
}
