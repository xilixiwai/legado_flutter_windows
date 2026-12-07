// Real EPUB parser, drawer input and result clicks with a fixed UTF-16 oracle.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/replace_rule.dart' as entity;
import 'package:legado_windows/model/local_book/epub_parser.dart';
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
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/reader_lifecycle.dart';
import '../local_book/epub_html_link_compatibility_test.dart' show makeEpub;

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late String originalRoot;
  late bool originalPrivate;
  late AppDatabase db;
  late TempProgressManager progress;
  late ReplaceRuleProvider rules;
  late ReadConfigProvider config;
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
    });
    originalRoot = PathUtils.projectRoot;
    originalPrivate = PathUtils.isUsingPrivateStorage;
    dir = await Directory.systemTemp.createTemp('search-title-epub-246-');
    PathUtils.init(projectRoot: dir.path);
    PathUtils.usePrivateStorage(false);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    progress = TempProgressManager.forTesting('${dir.path}/progress.json');
    await progress.ensureLoaded();
    config = ReadConfigProvider();
    await config.load();
    rules = ReplaceRuleProvider(db);
    await rules.addRule(
      const entity.ReplaceRule(
        name: '只修改显示标题',
        pattern: '合成章节',
        replacement: '显示𠀀😀标题',
        scopeTitle: true,
        scopeContent: false,
      ),
    );
  });

  tearDown(() async {
    progress.resetForTesting();
    expect(ProgressWriteQueue.pendingCount, 0);
    shelf?.dispose();
    shelf = null;
    rules.dispose();
    config.dispose();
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
    await drain(tester, () => done, '退出后的异步进度保存应完成');
    await observed;
    if (failure != null) Error.throwWithStackTrace(failure!, trace!);
  }

  Future<void> drawer(WidgetTester tester) async {
    view(tester).onSearch!('');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }

  Future<void> close(WidgetTester tester) async {
    try {
      if (find.byType(ReadView).evaluate().isNotEmpty) {
        await drawer(tester);
        await drain(tester, () {
          final panel = tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
          return panel.chapterWordCounts.length == 3;
        }, '等待合成EPUB的字数读取结束再释放内存库');
        // A live record is published before the full background read finishes.
        // Wait for the final persisted chapter before deleting fixture files.
        final bookUrl = tester
            .widget<ReadPage>(find.byType(ReadPage))
            .book
            .bookUrl;
        var persisted = false;
        for (var i = 0; i < 400 && !persisted; i++) {
          persisted =
              await tester.runAsync(() async {
                final rows = await (db.select(
                  db.caches,
                )..where((c) => c.key.equals('wordcount_${bookUrl}_2'))).get();
                return rows.isNotEmpty;
              }) ??
              false;
          if (!persisted) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump(const Duration(milliseconds: 10));
          }
        }
        expect(persisted, isTrue, reason: '末章完整字数应落库后再释放夹具');
      }
    } finally {
      try {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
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

  Future<void> open(WidgetTester tester, int target) async {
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
    final book = (await tester.runAsync(() async {
      final file = await makeEpub(
        dir,
        toc: true,
        extraDocuments: {
          for (var i = 1; i <= 2; i++)
            'Text/title-$i.xhtml':
                '<body><p>Before𠀀😀NEEDLE后面足够文字。</p></body>',
        },
      );
      final parsed = await EpubParser().parse(file);
      expect(parsed.chapters, hasLength(3));
      expect(parsed.chapters[target].title, '合成章节$target');
      final cached = await File(
        PathUtils.getEpubCachePath(parsed.book.bookUrl),
      ).readAsString();
      // No heading in this document: the real parser prepends the raw TOC
      // title. The alignment marker occupies 26 UTF-16 positions in layout.
      final expectedPrefix =
          '合成章节$target\n\n[[LEGADO_EPUB_BLOCK|left]]Before𠀀😀';
      expect(expectedPrefix.length, 43);
      final chapter = parsed.chapters[target];
      expect(
        cached.substring(chapter.startIndex, chapter.endIndex),
        '${expectedPrefix}NEEDLE后面足够文字。',
      );
      final savedBook = parsed.book.copyWith(durChapterIndex: 1);
      await BookDao(db).insertOrUpdateEntity(savedBook);
      await LocalBookReaderService(db).saveChaptersToDb(
        savedBook.bookUrl,
        parsed.chapters
            .map(
              (chapter) => ChapterInfo(
                title: chapter.title,
                startByte: chapter.startIndex,
                endByte: chapter.endIndex,
              ),
            )
            .toList(),
      );
      return savedBook;
    }))!;
    final activeShelf = (await tester.runAsync(() async {
      final value = BookshelfProvider(db, tempProgress: progress);
      shelf = value;
      await value.loadBooks();
      return value;
    }))!;
    expect(rules.allEnabledRules.single.scopeContent, isFalse);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: db),
          ChangeNotifierProvider<BookshelfProvider>.value(value: activeShelf),
          ChangeNotifierProvider(create: (_) => BookmarkProvider(db)),
          ChangeNotifierProvider(create: (_) => ReadingStatsProvider(db)),
          ChangeNotifierProvider<ReplaceRuleProvider>.value(value: rules),
          ChangeNotifierProvider<ReadConfigProvider>.value(value: config),
          ChangeNotifierProvider(create: (_) => TtsProvider(db)),
        ],
        child: MaterialApp(
          home: ReadPage(book: book, initialChapterIndex: 1, useIsolate: false),
        ),
      ),
    );
    await drain(
      tester,
      () =>
          find.byType(ReadView).evaluate().isNotEmpty &&
          view(tester).page.chapterIndex == 1,
      '实际阅读器应从目录第1项打开',
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  for (final crossChapter in [false, true]) {
    testWidgets('EPUB标题替换后的实际搜索${crossChapter ? '跨章' : '同章'}点击', (
      tester,
    ) async {
      final target = crossChapter ? 2 : 1;
      await open(tester, target);
      await drawer(tester);
      final input = find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.hintText == '输入关键词搜索...',
      );
      await tester.enterText(input, 'NEEDLE');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      final tile = find.descendant(
        of: find.byType(ReaderDrawer),
        matching: find.byKey(ValueKey('${target}_43')),
      );
      await drain(
        tester,
        () => find.textContaining(RegExp(r'^共 \d+ 个结果$')).evaluate().isNotEmpty,
        '实际搜索应完成',
      );
      expect(tile, findsOneWidget, reason: '搜索应保留raw标题、两个换行和块标记占用的UTF16位置43');
      expect(
        find.descendant(
          of: tile,
          matching: find.text('合成章节$target', findRichText: true),
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await drain(
        tester,
        () =>
            find.byType(ReadView).evaluate().isNotEmpty &&
            view(tester).page.chapterIndex == target,
        '点击实际结果应加载目标章',
      );
      await tester.pump();
      expect(view(tester).searchHitStartOffset, 43);
      expect(view(tester).searchHitEndOffset, 49);
      expect(view(tester).page.pageText, contains('NEEDLE'));
      expect(view(tester).page.pageText, contains('合成章节$target'));
      final line = view(
        tester,
      ).page.lines.singleWhere((line) => line.lineText.contains('NEEDLE'));
      expect(line.startOffset + line.lineText.indexOf('NEEDLE'), 43);
      await close(tester);
    });
  }
}
