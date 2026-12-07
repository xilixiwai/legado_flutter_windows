// Persisted catalog: current charset must win over per-chapter autodetection.
import 'dart:io';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/config/app_constants.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';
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

import '../fixtures/gb18030_fixture.dart';
import '../helpers/reader_lifecycle.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late String originalRoot;
  late bool originalPrivate;
  late AppDatabase db;
  late TempProgressManager progress;
  BookshelfProvider? shelf;
  var databaseClosed = false;

  setUp(() async {
    databaseClosed = false;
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
    db = AppDatabase.forTesting(NativeDatabase.memory());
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
      if (find.byType(ReadView).evaluate().isNotEmpty) {
        await panel(tester);
        await drain(
          tester,
          () =>
              find.byType(ReaderDrawer).evaluate().isNotEmpty &&
              tester
                      .widget<ReaderDrawer>(find.byType(ReaderDrawer))
                      .chapterWordCounts
                      .length ==
                  tester
                      .widget<ReaderDrawer>(find.byType(ReaderDrawer))
                      .chapters
                      .length,
          '关闭前等待当前目录各章字数可用',
        );
      }
    } finally {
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
  }

  List<int> utf16(String text, bool littleEndian) => [
    for (final unit in text.codeUnits)
      ...(littleEndian ? [unit & 255, unit >> 8] : [unit >> 8, unit & 255]),
  ];

  Future<void> checkStoredCharset(
    WidgetTester tester, {
    required String? charset,
    required List<int> Function(String) encode,
    required String firstBody,
    required String secondBody,
    required String keyword,
    TextEncodingType? automatic,
    bool countOnly = false,
  }) async {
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

    const titles = ['Chapter One', 'Chapter Two'];
    final parts = ['${titles[0]}\r\t$firstBody', '${titles[1]}\r\t$secondBody'];
    final encoded = parts.map(encode).toList();
    // The unopened chapter is intentionally large enough to be detected alone.
    expect(encoded[1].length, greaterThan(64));
    if (automatic != null) {
      expect(TxtParser.detectEncoding(encoded[1]), automatic);
    }
    final file = (await tester.runAsync(
      () => File(
        '${dir.path}/persisted.txt',
      ).writeAsBytes(encoded.expand((b) => b).toList()),
    ))!;
    final book = Book(
      bookUrl: '${AppConstants.localScheme}${file.path}',
      origin: AppConstants.localOrigin,
      name: '保存编码消费回归',
      charset: charset,
    );
    await tester.runAsync(() => BookDao(db).insertOrUpdateEntity(book));
    final storage = LocalBookReaderService(db);
    final chapters = [
      ChapterInfo(title: titles[0], startByte: 0, endByte: encoded[0].length),
      ChapterInfo(
        title: titles[1],
        startByte: encoded[0].length,
        endByte: encoded[0].length + encoded[1].length,
      ),
    ];
    await tester.runAsync(
      () => storage.saveChaptersToDb(book.bookUrl, chapters),
    );
    expect(storage.detectedEncoding, isNull);
    final activeShelf = (await tester.runAsync(() async {
      final value = BookshelfProvider(db, tempProgress: progress);
      shelf = value;
      await value.loadBooks();
      return value;
    }))!;
    final reopenedBook = activeShelf.books.single;
    expect(reopenedBook.charset, charset);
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
        child: MaterialApp(
          home: ReadPage(book: reopenedBook, useIsolate: false),
        ),
      ),
    );
    await drain(
      tester,
      () => find.byType(ReadView).evaluate().isNotEmpty,
      '已有目录直接重开应加载正文',
    );
    expect(view(tester).page.chapterIndex, 0);
    expect(view(tester).page.pageText, contains(firstBody.substring(0, 12)));
    await panel(tester);
    await drain(tester, () {
      if (find.byType(ReaderDrawer).evaluate().isEmpty) return false;
      final drawer = tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
      return !drawer.isScanningChapters && drawer.chapterWordCounts.length == 2;
    }, '未打开第二章应完成后台字数读取');
    final drawer = tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
    expect(
      drawer.chapters.cast<ChapterInfo>().map(
        (c) => (c.title, c.startByte, c.endByte),
      ),
      chapters.map((c) => (c.title, c.startByte, c.endByte)),
    );
    expect(
      view(tester).page.chapterIndex,
      0,
      reason: '字数必须来自未打开章预载，不能被正文record覆盖',
    );
    if (countOnly) {
      // 251统一阅读口径后，预载也去掉已显示的目录标题；仍用独立原文
      // 固定保存编码的期望，不调用生产字数函数。空白只有CR/TAB/ASCII空格。
      final expected = secondBody.codeUnits.where((unit) => unit > 0x20).length;
      expect(
        drawer.chapterWordCounts[1],
        expected,
        reason: '未缓存、未打开章节字数应按保存编码的正文计算，去除重复标题',
      );
    } else {
      final hits = <SearchHit>[];
      var done = 0;
      await tester.runAsync(
        () => drawer.onSearchIncremental!(
          keyword,
          hits.addAll,
          () => done++,
          () => false,
        ),
      );
      expect(done, 1);
      expect(hits, hasLength(1), reason: '搜索必须沿用保存编码而非片段自动检测');
      final offset = secondBody.indexOf(keyword);
      expect(hits.single.chapterIndex, 1);
      expect(hits.single.matchedText, keyword);
      expect(hits.single.startOffset, offset);
      expect(hits.single.endOffset, offset + keyword.length);
      drawer.onSearchResultsChanged!(hits, true, keyword);
      drawer.onSearchHitTap!(hits.single, keyword);
      await drain(
        tester,
        () =>
            find.byType(ReadView).evaluate().isNotEmpty &&
            view(tester).page.chapterIndex == 1 &&
            view(tester).page.pageText.contains(keyword) &&
            view(tester).searchHitStartOffset == offset,
        '点击搜索结果应进入第二章正确页并高亮',
      );
      expect(view(tester).searchHitEndOffset, offset + keyword.length);
      expect(view(tester).pageStartOffset, greaterThan(0));
    }
    final saved = (await tester.runAsync(
      () => BookDao(db).getBookByUrl(book.bookUrl),
    ))!;
    expect(saved.charset, charset);
    final after = (await tester.runAsync(
      () => storage.getChaptersFromDb(book),
    ))!;
    expect(
      after.map((c) => (c.title, c.startByte, c.endByte, c.isFallback)),
      chapters.map((c) => (c.title, c.startByte, c.endByte, c.isFallback)),
    );
    expect(tester.takeException(), isNull);
    await close(tester);
  }

  for (final countOnly in [false, true]) {
    final operation = countOnly ? '未打开章字数' : '搜索与跳转';
    testWidgets('已有目录重开GB18030四字节：$operation', (tester) async {
      await checkStoredCharset(
        tester,
        charset: 'GB18030',
        encode: gb18030FixtureBytes,
        firstBody: '首章😀保存编码正文可读。${'甲' * 100}',
        secondBody: '未命名第二章正文${'甲😀' * 550}独有𠀀终点\r\t',
        keyword: '𠀀',
        countOnly: countOnly,
      );
    });
    for (final littleEndian in [false, true]) {
      final charset = littleEndian ? 'UTF-16LE' : 'UTF-16BE';
      testWidgets('已有目录重开$charset优先于相反自动端序：$operation', (tester) async {
        await checkStoredCharset(
          tester,
          charset: charset,
          encode: (text) => utf16(text, littleEndian),
          firstBody: '首章保存编码正文可读。${'甲' * 100}',
          secondBody:
              '未命名第二章正文${'甲' * 1100}${littleEndian ? '\u0a00' : ''}独有𠀀终点\r\t',
          keyword: '𠀀',
          automatic: littleEndian
              ? TextEncodingType.utf16be
              : TextEncodingType.utf16le,
          countOnly: countOnly,
        );
      });
    }
    testWidgets('已有目录重开Latin1优先于合法UTF8：$operation', (tester) async {
      await checkStoredCharset(
        tester,
        charset: 'Latin1',
        encode: latin1.encode,
        firstBody: 'FIRST_OPEN readable ${'A' * 100}',
        secondBody: 'SECOND_START ${'A' * 1100} UNIQUE CafÃ© END\r\t',
        keyword: 'Ã©',
        automatic: TextEncodingType.utf8,
        countOnly: countOnly,
      );
    });
  }
  for (final charset in <String?>[null, '', 'unknown-charset']) {
    testWidgets('已有目录charset=$charset保留自动回退', (tester) async {
      await checkStoredCharset(
        tester,
        charset: charset,
        encode: utf8.encode,
        firstBody: '首章自动回退正文可读。${'甲' * 100}',
        secondBody: '第二章自动回退${'甲' * 1100}独有𠀀终点\r\t',
        keyword: '𠀀',
        automatic: TextEncodingType.utf8,
      );
    });
  }
}
