// No supplied charset: cold detection -> persisted charset/ranges -> search/jump.
import 'dart:io';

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

import '../fixtures/utf16_stream_fixture.dart';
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
    dir = await Directory.systemTemp.createTemp('utf16-detection-flow-');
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

  for (final encoding in [
    TextEncodingType.utf16le,
    TextEncodingType.utf16be,
    TextEncodingType.gb18030,
  ]) {
    testWidgets('无charset无BOM冷开自动识别并持久化与搜索 $encoding', (tester) async {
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

      // Include text whose byte-swapped form also passes the existing Chinese
      // check, so this consumer test exercises the ambiguous detector branch.
      const firstTitle = '第1章 未命名开篇唯一标记';
      const header = '$firstTitle\n';
      final isGb18030 = encoding == TextEncodingType.gb18030;
      final filler = isGb18030
          ? 'a' * (65534 - gb18030FixtureBytes(header).length)
          : '甲' * ((65534 ~/ 2) - header.length);
      final parts = [
        '$header$filler𠀀\n',
        '第2章 继续\n这里是后章独有落点。\n${'后续普通正文。' * 60}\n',
      ];
      final fixture = (
        parts: parts,
        titles: [firstTitle, '第2章 继续'],
        bytes: isGb18030
            ? gb18030FixtureBytes(parts.join())
            : Utf16StreamFixture(encoding, false, parts, [
                firstTitle,
                '第2章 继续',
              ]).bytes,
        text: parts.join(),
      );
      final secondStart = isGb18030 ? 65539 : 65540;
      final file = (await tester.runAsync(
        () => File('${dir.path}/boundary.txt').writeAsBytes(fixture.bytes),
      ))!;
      final book = Book(
        bookUrl: '${AppConstants.localScheme}${file.path}',
        origin: AppConstants.localOrigin,
        name: 'TXT自动编码回归',
      );
      expect(book.charset, isNull);
      await tester.runAsync(() => BookDao(db).insertOrUpdateEntity(book));
      final reader = LocalBookReaderService(db);
      expect(
        (await tester.runAsync(() => reader.getChaptersFromDb(book)))!,
        isEmpty,
      );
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
          child: MaterialApp(home: ReadPage(book: book, useIsolate: false)),
        ),
      );
      await drain(
        tester,
        () => find.byType(ReadView).evaluate().isNotEmpty,
        '冷开TXT应加载正文',
      );
      await panel(tester);
      await drain(tester, () {
        if (find.byType(ReaderDrawer).evaluate().isEmpty) return false;
        final current = tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
        return !current.isScanningChapters && current.chapters.length == 2;
      }, '必须消费完整扫描目录，而非quick init临时整书章节');
      final complete = tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
      final ui = complete.chapters.cast<ChapterInfo>();
      expect(ui[1].startByte, secondStart);
      expect(ui.first.endByte, secondStart);
      final stored = (await tester.runAsync(
        () => reader.getChaptersFromDb(book),
      ))!;
      final storedBook = (await tester.runAsync(
        () => BookDao(db).getBookByUrl(book.bookUrl),
      ))!;
      expect(
        storedBook.charset,
        isGb18030
            ? 'GB18030'
            : encoding == TextEncodingType.utf16le
            ? 'UTF-16LE'
            : 'UTF-16BE',
      );
      expect(stored.map((c) => c.title), fixture.titles);
      expect(stored.map((c) => c.startByte), [0, secondStart]);
      expect(stored.first.endByte, secondStart);
      expect(stored.last.endByte, fixture.bytes.length);
      expect(stored.every((c) => !c.isFallback && !c.isVolume), isTrue);
      final readBack = <String>[];
      for (final chapter in stored) {
        readBack.add(
          (await tester.runAsync(
            () => reader.readChapterContent(book, chapter),
          ))!,
        );
      }
      expect(readBack, fixture.parts);
      expect(readBack.join(), fixture.text);

      const keyword = '𠀀';
      final hits = <SearchHit>[];
      var done = 0;
      await tester.runAsync(
        () => complete.onSearchIncremental!(
          keyword,
          hits.addAll,
          () => done++,
          () => false,
        ),
      );
      expect(done, 1);
      expect(hits, hasLength(1));
      expect(hits.single.chapterIndex, 0);
      expect(hits.single.matchedText, keyword);
      expect(hits.single.startOffset, filler.length);
      expect(hits.single.endOffset, filler.length + 2);
      complete.onChapterTap(1);
      complete.onClose();
      await tester.pump();
      await drain(
        tester,
        () =>
            find.byType(ReadView).evaluate().isNotEmpty &&
            view(tester).page.chapterIndex == 1 &&
            view(tester).page.pageText.contains('这里是后章独有落点。'),
        '实际目录跳转应读到边界后的第二章',
      );
      final fresh = await panel(tester);
      fresh.onSearchResultsChanged!(hits, true, keyword);
      fresh.onSearchHitTap!(hits.single, keyword);
      await drain(
        tester,
        () =>
            find.byType(ReadView).evaluate().isNotEmpty &&
            view(tester).page.chapterIndex == 0 &&
            view(tester).page.pageText.contains(keyword) &&
            view(tester).searchHitStartOffset == filler.length,
        '搜索点击应返回首章后页并高亮完整增补字符',
      );
      expect(view(tester).searchHitEndOffset, filler.length + 2);
      expect(view(tester).pageStartOffset, greaterThan(0));
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }
}
