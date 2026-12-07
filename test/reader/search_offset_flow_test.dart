// Real drawer input/result clicks, with independently assembled UTF-16 oracles.
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/config/app_constants.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart' as source;
import 'package:legado_windows/data/entities/replace_rule.dart' as entity;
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
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  var online = false;
  var readableChapters = 2;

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
    dir = await Directory.systemTemp.createTemp('search-offset-245-');
    PathUtils.init(projectRoot: dir.path);
    PathUtils.usePrivateStorage(false);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    progress = TempProgressManager.forTesting('${dir.path}/progress.json');
    await progress.ensureLoaded();
    online = false;
  });

  tearDown(() async {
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
    await drain(tester, () => done, '退出后的异步保存应完成');
    await observed;
    if (failure != null) Error.throwWithStackTrace(failure!, trace!);
  }

  Future<ReaderDrawer> drawer(WidgetTester tester) async {
    view(tester).onSearch!('');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    return tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
  }

  Future<void> close(WidgetTester tester) async {
    try {
      if (!online && find.byType(ReadView).evaluate().isNotEmpty) {
        await drawer(tester);
        await drain(tester, () {
          final panel = tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
          return panel.chapterWordCounts.length == readableChapters;
        }, '等待合成TXT字数任务结束再释放内存库');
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

  Future<void> open(
    WidgetTester tester,
    List<String> bodies, {
    required bool useOnline,
    bool styles = true,
    List<String> titles = const ['Chapter 0', 'Chapter 1'],
    List<bool> volumes = const [false, false],
    List<entity.ReplaceRule> rules = const [],
  }) async {
    online = useOnline;
    readableChapters = volumes.where((isVolume) => !isVolume).length;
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
    final file = (await tester.runAsync(
      () => File(
        '${dir.path}/coordinates.txt',
      ).writeAsBytes(utf8.encode(bodies.join())),
    ))!;
    final book = Book(
      bookUrl: online
          ? 'https://coordinates.invalid/book245'
          : '${AppConstants.localScheme}${file.path}',
      origin: online ? 'https://coordinates.invalid' : AppConstants.localOrigin,
      name: '搜索坐标回归',
      charset: 'UTF-8',
    );
    await tester.runAsync(() async {
      await BookDao(db).insertOrUpdateEntity(book);
      if (online) {
        await db
            .into(db.bookSources)
            .insert(
              BookSourcesCompanion.insert(
                bookSourceUrl: book.origin,
                bookSourceName: '仅消费已存正文的合成书源',
              ),
            );
        final cache = CacheDao(db);
        await cache.saveCache(
          BookChapterListService.tocCacheKey(book.bookUrl),
          jsonEncode([
            for (var i = 0; i < 2; i++)
              BookChapter(
                url: '${book.bookUrl}/$i',
                baseUrl: book.bookUrl,
                bookUrl: book.bookUrl,
                title: titles[i],
                index: i,
                isVolume: volumes[i],
              ).toJson(),
          ]),
          0,
        );
        for (var i = 0; i < 2; i++) {
          await cache.saveCache(
            BookContentService.contentCacheKey(
              book.bookUrl,
              '${book.bookUrl}/$i',
            ),
            bodies[i],
            0,
          );
        }
      } else {
        await LocalBookReaderService(db).saveChaptersToDb(book.bookUrl, [
          ChapterInfo(
            title: titles[0],
            startByte: 0,
            endByte: utf8.encode(bodies[0]).length,
            isVolume: volumes[0],
          ),
          ChapterInfo(
            title: titles[1],
            startByte: utf8.encode(bodies[0]).length,
            endByte: utf8.encode(bodies.join()).length,
            isVolume: volumes[1],
          ),
        ]);
      }
    });
    final activeShelf = (await tester.runAsync(() async {
      final value = BookshelfProvider(db, tempProgress: progress);
      shelf = value;
      await value.loadBooks();
      return value;
    }))!;
    final config = ReadConfigProvider();
    final replacements = ReplaceRuleProvider(db);
    await tester.runAsync(() async {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool('config_enable_text_styles', styles);
      await config.load();
      await replacements.loadRules();
      for (final rule in rules) {
        await replacements.addRule(rule);
      }
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: db),
          ChangeNotifierProvider<BookshelfProvider>.value(value: activeShelf),
          ChangeNotifierProvider(create: (_) => BookmarkProvider(db)),
          ChangeNotifierProvider(create: (_) => ReadingStatsProvider(db)),
          ChangeNotifierProvider(create: (_) => replacements),
          ChangeNotifierProvider(create: (_) => config),
          ChangeNotifierProvider(create: (_) => TtsProvider(db)),
        ],
        child: MaterialApp(
          home: ReadPage(
            book: book,
            useIsolate: false,
            source: online
                ? const source.BookSource(
                    bookSourceUrl: 'https://coordinates.invalid',
                    bookSourceName: '仅消费已存正文的合成书源',
                  )
                : null,
          ),
        ),
      ),
    );
    await drain(
      tester,
      () => find.byType(ReadView).evaluate().isNotEmpty,
      '合成书实际阅读器应完成加载',
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> searchAndClick(
    WidgetTester tester, {
    required String keyword,
    required int chapter,
    required int start,
    required int end,
    String? resultTitle,
  }) async {
    await drawer(tester);
    final input = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.hintText == '输入关键词搜索...',
    );
    await tester.enterText(input, keyword);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    final tile = find.descendant(
      of: find.byType(ReaderDrawer),
      matching: find.byKey(ValueKey('${chapter}_$start')),
    );
    await drain(
      tester,
      () => find.textContaining(RegExp(r'^共 \d+ 个结果$')).evaluate().isNotEmpty,
      '实际输入的搜索应完成',
    );
    expect(tile, findsOneWidget, reason: '实际输入应生成固定UTF16坐标结果');
    if (resultTitle != null) {
      expect(
        find.descendant(
          of: tile,
          matching: find.text(resultTitle, findRichText: true),
        ),
        findsOneWidget,
      );
    }
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await drain(
      tester,
      () =>
          find.byType(ReadView).evaluate().isNotEmpty &&
          view(tester).page.chapterIndex == chapter,
      '实际结果点击应加载目标章节',
    );
    await tester.pump();
    // These numbers are raw/visible source UTF-16 counts, not values read back
    // from SearchHit, a production converter, page starts or a prior run.
    expect(view(tester).searchHitStartOffset, start);
    expect(view(tester).searchHitEndOffset, end);
    expect(view(tester).page.pageText, contains(keyword));
    final line = view(
      tester,
    ).page.lines.singleWhere((line) => line.lineText.contains(keyword));
    expect(line.startOffset + line.lineText.indexOf(keyword), start);
    expect(view(tester).pageStartOffset, lessThanOrEqualTo(start));
    if (view(tester).nextPage != null) {
      expect(view(tester).nextPage!.startOffset, greaterThan(start));
    }
  }

  for (final useOnline in [false, true]) {
    final kind = useOnline ? '缓存在线' : 'TXT';
    for (final rawPrefix in [true, false]) {
      for (final crossChapter in [false, true]) {
        testWidgets(
          '$kind标题替换后${rawPrefix ? 'raw' : 'display'}前缀实际搜索${crossChapter ? '跨章' : '同章'}点击',
          (tester) async {
            final chapter = crossChapter ? 1 : 0;
            final prefix = rawPrefix
                ? 'Chapter $chapter'
                : 'Shown𠀀😀 $chapter';
            const keyword = 'NEEDLE𠀀😀';
            final body = '$prefix\n\ntag${('  alpha  \n\n') * 80}  $keyword\n';
            // 阅读先以display标题去重，再执行仅正文规则：seed𠀀😀 = 8，
            // 80段各11码元、缩进2；raw标题前缀额外保留9+2码元。
            final start = rawPrefix ? 901 : 890;
            await open(
              tester,
              [
                crossChapter ? 'Other chapter with separate body.\n' : body,
                crossChapter ? body : 'Other chapter with separate body.\n',
              ],
              useOnline: useOnline,
              rules: const [
                entity.ReplaceRule(
                  name: '仅标题改名',
                  pattern: 'Chapter ',
                  replacement: 'Shown𠀀😀 ',
                  scopeTitle: true,
                  scopeContent: false,
                ),
                entity.ReplaceRule(
                  name: '仅正文改变长度',
                  pattern: 'tag',
                  replacement: 'seed𠀀😀',
                  scopeTitle: false,
                  scopeContent: true,
                ),
              ],
            );
            await searchAndClick(
              tester,
              keyword: keyword,
              chapter: chapter,
              start: start,
              end: start + 10,
              resultTitle: 'Chapter $chapter',
            );
            expect(view(tester).page.pageIndex, greaterThan(0));
            await close(tester);
          },
        );
      }
    }
    testWidgets('$kind显示标题变空仍按阅读正文搜索且保留raw结果标签', (tester) async {
      await open(
        tester,
        [
          'Chapter 0\n\nBefore𠀀😀NEEDLE足够长的正文',
          'Other chapter has enough readable text.\n',
        ],
        useOnline: useOnline,
        rules: const [
          entity.ReplaceRule(
            name: '隐藏显示标题',
            pattern: 'Chapter 0',
            replacement: '',
            scopeTitle: true,
            scopeContent: false,
          ),
        ],
      );
      // raw标题9 + 两个换行2 + Before6 + 两个增补字符4。
      await searchAndClick(
        tester,
        keyword: 'NEEDLE',
        chapter: 0,
        start: 21,
        end: 27,
        resultTitle: 'Chapter 0',
      );
      await close(tester);
    });
    for (final excluded in ['empty', 'end', 'volume']) {
      testWidgets('$kind标题替换保留$excluded章的原始筛选边界', (tester) async {
        final title = switch (excluded) {
          'empty' => '',
          'end' => '(本章完)原始标题',
          _ => 'Chapter 1',
        };
        await open(
          tester,
          [
            'Other chapter has enough readable text.\n',
            'NEEDLE𠀀😀 only in the chapter that should be skipped.\n',
          ],
          useOnline: useOnline,
          titles: ['Chapter 0', title],
          volumes: [false, excluded == 'volume'],
          rules: [
            entity.ReplaceRule(
              name: '过滤前不使用显示标题',
              pattern: '^${RegExp.escape(title)}\$',
              replacement: 'Visible chapter',
              isRegex: true,
              scopeTitle: true,
              scopeContent: false,
            ),
          ],
        );
        await drawer(tester);
        final input = find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.hintText == '输入关键词搜索...',
        );
        await tester.enterText(input, 'NEEDLE𠀀😀');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pump();
        await drain(
          tester,
          () => find.text('输入关键词搜索全文').evaluate().isNotEmpty,
          'raw空标题、本章完和卷项仍应跳过',
        );
        expect(find.text('共 1 个结果'), findsNothing);
        await close(tester);
      });
    }
    for (final crlf in [false, true]) {
      for (final crossChapter in [false, true]) {
        testWidgets(
          '$kind ${crlf ? 'CRLF' : 'LF'}多段缩进实际搜索${crossChapter ? '跨章' : '同章'}点击',
          (tester) async {
            final newline = crlf ? '\r\n' : '\n';
            const keyword = 'NEEDLE𠀀😀';
            final body =
                'lead\n${('  alpha  $newline$newline') * 80}  $keyword  $newline';
            // lead\n = 5, each paragraph pair = 11/13, indentation = 2.
            final start = crlf ? 1047 : 887;
            expect(keyword.length, 10);
            expect(body.substring(start, start + 10), keyword);
            await open(tester, [
              crossChapter ? 'Other chapter with separate body.\n' : body,
              crossChapter ? body : 'Other chapter with separate body.\n',
            ], useOnline: useOnline);
            await searchAndClick(
              tester,
              keyword: keyword,
              chapter: crossChapter ? 1 : 0,
              start: start,
              end: start + 10,
            );
            expect(view(tester).page.pageIndex, greaterThan(0));
            await close(tester);
          },
        );
      }
    }
    for (final styles in [true, false]) {
      testWidgets('$kind样式$styles标记不参与搜索坐标且可跨粗体边界命中', (tester) async {
        const raw =
            ' 甲😀 \r\n\r\n  **乙𠀀**  \r\n \t丙😀丁\n  x<b>AB</b><i>CD</i>y';
        await open(
          tester,
          [raw, 'Other chapter has enough readable text.\n'],
          useOnline: useOnline,
          styles: styles,
        );
        await searchAndClick(
          tester,
          keyword: '𠀀',
          chapter: 0,
          start: 12,
          end: 14,
        );
        await searchAndClick(
          tester,
          keyword: '丙😀丁',
          chapter: 0,
          start: 20,
          end: 24,
        );
        await searchAndClick(
          tester,
          keyword: '乙𠀀',
          chapter: 0,
          start: 11,
          end: 14,
        );
        await searchAndClick(
          tester,
          keyword: 'ABCD',
          chapter: 0,
          start: 28,
          end: 32,
        );
        await drawer(tester);
        final input = find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.hintText == '输入关键词搜索...',
        );
        await tester.enterText(input, '**');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pump();
        await drain(
          tester,
          () => find.text('输入关键词搜索全文').evaluate().isNotEmpty,
          '隐藏标记查询应完成且没有可见文本命中',
        );
        expect(find.text('共 1 个结果'), findsNothing);
        await close(tester);
      });
    }
    testWidgets('$kind未闭合样式保持字面与原UTF16坐标', (tester) async {
      await open(tester, [
        'unclosed **NEEDLE𠀀😀 and normal text',
        'Other chapter has enough readable text.\n',
      ], useOnline: useOnline);
      await searchAndClick(
        tester,
        keyword: 'NEEDLE𠀀😀',
        chapter: 0,
        start: 11,
        end: 21,
      );
      await close(tester);
    });
    testWidgets('$kind短样式正文保留既有原文长度筛选', (tester) async {
      await open(tester, [
        '**NEEDLE**',
        'Other chapter has enough readable text.\n',
      ], useOnline: useOnline);
      await searchAndClick(
        tester,
        keyword: 'NEEDLE',
        chapter: 0,
        start: 0,
        end: 6,
      );
      await close(tester);
    });
    testWidgets('$kind真实上下命中保留换行和增补字符坐标', (tester) async {
      const keyword = 'HIT𠀀😀';
      final body = 'a\n  $keyword\n${('  alpha  \n\n') * 80}  $keyword';
      await open(tester, [
        body,
        'Other chapter has enough readable text.\n',
      ], useOnline: useOnline);
      await searchAndClick(
        tester,
        keyword: keyword,
        chapter: 0,
        start: 4,
        end: 11,
      );
      final firstPage = view(tester).page.pageIndex;
      await tester.tap(find.byIcon(Icons.keyboard_arrow_down).last);
      await tester.pump();
      await drain(
        tester,
        () => view(tester).searchHitStartOffset == 894,
        '真实下一个命中应到后面的独立UTF16位置',
      );
      expect(view(tester).searchHitEndOffset, 901);
      expect(view(tester).page.pageText, contains(keyword));
      expect(view(tester).page.pageIndex, greaterThan(firstPage));
      await tester.tap(find.byIcon(Icons.keyboard_arrow_up).last);
      await tester.pump();
      expect(view(tester).searchHitStartOffset, 4);
      expect(view(tester).searchHitEndOffset, 11);
      expect(view(tester).page.pageIndex, firstPage);
      await close(tester);
    });
    testWidgets('$kind单段无空白保持原UTF16坐标', (tester) async {
      await open(tester, [
        'AAAA𠀀😀NEEDLE末尾正文',
        'Other chapter has enough readable text.\n',
      ], useOnline: useOnline);
      await searchAndClick(
        tester,
        keyword: 'NEEDLE',
        chapter: 0,
        start: 8,
        end: 14,
      );
      await close(tester);
    });
  }
}
