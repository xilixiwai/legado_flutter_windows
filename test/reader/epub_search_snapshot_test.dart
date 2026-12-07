import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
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
import 'package:legado_windows/model/text_search_service.dart';
import 'package:legado_windows/utils/path_utils.dart';

import '../local_book/epub_html_link_compatibility_test.dart' show makeEpub;
import '../helpers/reader_lifecycle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late AppDatabase database;
  late Book book;
  late int lastChapterIndex;
  late TempProgressManager progress;
  var databaseClosed = false;

  setUp(() async {
    databaseClosed = false;
    expect(ProgressWriteQueue.pendingCount, 0);
    ProgressWriteQueue.resetForTesting();
    SharedPreferences.setMockInitialValues({
      'config_font_size': 20.0,
      'config_padding_h': 20.0,
      'config_padding_v': 20.0,
      'config_enable_indent': false,
      'config_enable_justify': false,
    });
    dir = await Directory.systemTemp.createTemp('epub-search-flow-');
    final originalDirectory = Directory.current;
    try {
      Directory.current = dir;
      PathUtils.init();
    } finally {
      Directory.current = originalDirectory;
    }
    PathUtils.usePrivateStorage(false);
    database = AppDatabase.forTesting(NativeDatabase.memory());
    progress = TempProgressManager.forTesting('${dir.path}/progress.json');
    await progress.ensureLoaded();
    final file = await makeEpub(
      dir,
      extraDocuments: {
        // Small, distinct functional fixtures, not performance corpus.
        for (var i = 0; i < 12; i++)
          'Text/chapter-$i.xhtml':
              '<body><h1>章节$i</h1>'
              '<p>第$i章的唯一资料包含快照标记、数字${i * 37}与英文 Entry$i。</p>'
              '${i == 7 ? '<p>Unicode前缀𠀀𠮷😀末尾坐标。</p>' : ''}</body>',
      },
    );
    final parsed = await EpubParser().parse(file);
    book = parsed.book;
    lastChapterIndex = parsed.chapters.length - 1;
    await LocalBookReaderService(database).saveChaptersToDb(
      book.bookUrl,
      parsed.chapters
          .map(
            (c) => ChapterInfo(
              title: c.title,
              startByte: c.startIndex,
              endByte: c.endIndex,
            ),
          )
          .toList(),
    );
  });

  tearDown(() async {
    progress.resetForTesting();
    if (!databaseClosed) {
      await database.close().timeout(const Duration(seconds: 5));
    }
    for (final path in [
      PathUtils.getEpubCachePath(book.bookUrl),
      PathUtils.getEpubCacheMetaPath(book.bookUrl),
    ]) {
      final file = File(path);
      if (file.existsSync()) await file.delete();
    }
    await dir.delete(recursive: true);
  });

  ReadView view(WidgetTester tester) =>
      tester.widget<ReadView>(find.byType(ReadView));

  Future<void> drain(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 100 && !ready(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(ready(), isTrue);
  }

  Future<void> open(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
    await drain(tester, () => find.byType(ReadView).evaluate().isNotEmpty);
    // 首帧按窗口尺寸分页后，LayoutBuilder 会按正文可用高度再排一次。
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    // 等待真实 IO 完成，避免 fake_async 在测试结束后冻结尚未关闭的文件句柄。
    var preloaded = false;
    for (var i = 0; i < 400 && !preloaded; i++) {
      var checked = false;
      final task =
          (database.select(database.caches)..where(
                (c) =>
                    c.key.equals('wordcount_${book.bookUrl}_$lastChapterIndex'),
              ))
              .get()
              .then((rows) {
                preloaded = rows.isNotEmpty;
                checked = true;
              });
      await drain(tester, () => checked);
      await task;
      if (!preloaded) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }
    }
    expect(preloaded, isTrue);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    // The create-owned shelf cancels Drift's last listener on unmount.
    await tester.pump(Duration.zero);
    await pumpReaderTestTask(
      tester,
      ProgressWriteQueue.flush(),
      '退出进度写入应在清理夹具前完成',
    );
    await flushReaderTestSession(tester, database);
    await pumpReaderTestTask(tester, progress.persistNow(), '临时进度应落盘');
    expect(progress.diagnosticState['dirty'], isFalse);
    progress.resetForTesting();
  }

  Future<ReaderDrawer> drawer(WidgetTester tester) async {
    view(tester).onSearch!('');
    await tester.pump();
    // 抽屉在首次布局后延迟滚动到当前章，先推进这段 UI 调度。
    await tester.pump(const Duration(milliseconds: 200));
    return tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
  }

  void readerTest(String name, WidgetTesterCallback body) {
    testWidgets(name, (tester) async {
      try {
        await body(tester);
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

  readerTest('EPUB正文保留扩展字和emoji，搜索点击保持UTF16位置', (tester) async {
    await open(tester);
    final panel = await drawer(tester);
    final hits = <SearchHit>[];
    await tester.runAsync(
      () => panel.onSearchIncremental!('𠮷😀', hits.addAll, () {}, () => false),
    );
    expect(hits, hasLength(1));
    expect(hits.single.matchedText, '𠮷😀');
    expect(hits.single.endOffset - hits.single.startOffset, 4);
    panel.onSearchResultsChanged!(hits, true, '𠮷😀');
    panel.onSearchHitTap!(hits.single, '𠮷😀');
    await drain(
      tester,
      () =>
          find.byType(ReadView).evaluate().isNotEmpty &&
          view(tester).page.chapterIndex == hits.single.chapterIndex,
    );
    await tester.pump();
    expect(view(tester).page.pageText, contains('Unicode前缀𠀀𠮷😀末尾坐标。'));
    expect(view(tester).searchHitStartOffset, hits.single.startOffset);
    expect(view(tester).searchHitEndOffset, hits.single.endOffset);
    await close(tester);
  });

  readerTest('EPUB 搜索批间响应事件循环取消，不交付后续批次', (tester) async {
    await open(tester);
    final panel = await drawer(tester);
    var cancelled = false;
    var batches = 0;
    var done = 0;
    await tester.runAsync(
      () => panel.onSearchIncremental!(
        '快照标记',
        (hits) {
          expect(hits, isNotEmpty);
          batches++;
          Timer.run(() => cancelled = true);
        },
        () => done++,
        () => cancelled,
      ),
    );
    expect(cancelled, isTrue);
    expect(batches, 1);
    expect(done, 1);
    await close(tester);
  });

  readerTest('连续改词使用新快照，点击命中仍落到对应正文位置', (tester) async {
    await open(tester);
    final panel = await drawer(tester);
    final hits = <SearchHit>[];
    await tester.runAsync(
      () => panel.onSearchIncremental!(
        'Entry11',
        hits.addAll,
        () {},
        () => false,
      ),
    );
    expect(hits, hasLength(1));
    expect(hits.single.matchedText, 'Entry11');
    final rules = tester
        .element(find.byType(ReadPage))
        .read<ReplaceRuleProvider>();
    await tester.runAsync(
      () => rules.addRule(
        const entity.ReplaceRule(
          name: '搜索位置回归',
          pattern: '快照标记',
          replacement: '长度改变后的替换正文',
        ),
      ),
    );
    final second = <SearchHit>[];
    await tester.runAsync(
      () => panel.onSearchIncremental!(
        'Entry7',
        second.addAll,
        () {},
        () => false,
      ),
    );
    expect(second, hasLength(1));
    expect(second.single.chapterIndex, isNot(hits.single.chapterIndex));
    panel.onSearchResultsChanged!(second, true, 'Entry7');
    panel.onSearchHitTap!(second.single, 'Entry7');
    await drain(
      tester,
      () =>
          find.byType(ReadView).evaluate().isNotEmpty &&
          view(tester).page.chapterIndex == second.single.chapterIndex &&
          view(tester).searchHitStartOffset == second.single.startOffset,
    );
    await tester.pump();
    expect(view(tester).page.pageText, contains('Entry7'));
    expect(view(tester).page.pageText, contains('长度改变后的替换正文'));
    expect(view(tester).searchHitStartOffset, second.single.startOffset);
    expect(view(tester).searchHitEndOffset, second.single.endOffset);
    await close(tester);
  });
}
