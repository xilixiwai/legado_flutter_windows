import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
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
import 'package:legado_windows/utils/path_utils.dart';

import '../local_book/epub_html_link_compatibility_test.dart' show makeEpub;
import '../helpers/reader_lifecycle.dart';

const _document = 'OEBPS/Text/part0023.xhtml';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late AppDatabase database;
  late Book book;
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
    dir = await Directory.systemTemp.createTemp('epub-feedback-');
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
    // 复用真实故障的目录、html/xhtml 和 name 返回结构，仅用合成正文。
    final file = await makeEpub(
      dir,
      extraDocuments: {
        'Text/part0023.xhtml':
            '<body><h1>正文</h1><a name="w1"></a>'
            '<p>正文<a href="../Text/part0023.html#m1">[1]</a>'
            '第二条<a href="../Text/part0023.html#m2">[2]</a></p>'
            '<p id="m1">短注。</p><p id="m2">第二条参考内容，保留原有排版。</p>'
            '${List.filled(45, '<p>用于分页的正常正文，不能被参考跳转高亮。</p>').join()}'
            '<p id="last">同章最后一个目标。</p></body>',
        'Text/references.xhtml':
            '<body><h1>文献</h1><p id="r1">跨章参考。'
            '<a href="../Text/part0023.html#w1">返回正文</a></p>'
            '<ol><li id="list-note"><p>参考第一段。</p>'
            '<p>第二段含有<span><strong>嵌套强调</strong></span>和<em>斜体</em>。</p></li>'
            '<li><p>下一条不能高亮。</p></li></ol></body>',
      },
    );
    final parsed = await EpubParser().parse(file);
    book = parsed.book;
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
          (database.select(database.caches)
                ..where((c) => c.key.equals('wordcount_${book.bookUrl}_1')))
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

  Future<void> follow(WidgetTester tester, String target) async {
    var done = false;
    final task = Future.sync(
      () => view(tester).onLinkTap!(target),
    ).whenComplete(() => done = true);
    await drain(tester, () => done);
    await task;
    await tester.pump();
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

  readerTest('真实故障结构：点击同页短注产生目标反馈并在两秒后恢复', (tester) async {
    await open(tester);
    final original = view(tester).page;
    final config = view(tester).config;
    var y = config.pagePaddingVertical;
    Offset? hit;
    for (final line in original.lines) {
      y += line.topSpacing;
      var x = config.pagePaddingHorizontal;
      for (final char in line.chars) {
        if (char.linkTarget == '$_document#m1') {
          hit ??= Offset(x + char.width / 2, y + 10);
        }
        x += char.width;
      }
      y += line.lineHeight;
    }
    expect(hit, isNotNull);
    await tester.tapAt(tester.getTopLeft(find.byType(ReadView)) + hit!);
    await tester.pump();
    expect(view(tester).epubLinkHighlight!.value, '$_document#m1');
    expect(identical(view(tester).page, original), isTrue);
    expect(view(tester).config, same(config));
    await tester.pump(const Duration(milliseconds: 2100));
    expect(view(tester).epubLinkHighlight!.value, isNull);
    expect(identical(view(tester).page, original), isTrue);
    await close(tester);
  });

  readerTest('同章其他页定位后高亮目标段落', (tester) async {
    await open(tester);
    final initial = view(tester).page;
    await follow(tester, '$_document#last');
    final current = view(tester);
    expect(current.page.chapterIndex, initial.chapterIndex);
    expect(current.page.pageIndex, greaterThan(initial.pageIndex));
    expect(current.page.anchorLineForTarget('$_document#last'), isNotNull);
    expect(current.epubLinkHighlight!.value, '$_document#last');
    await close(tester);
  });

  readerTest('跨章参考及 name 返回沿用加载定位并在目标页反馈', (tester) async {
    await open(tester);
    await follow(tester, 'OEBPS/Text/references.xhtml#r1');
    expect(view(tester).page.chapterIndex, 1);
    expect(
      view(tester).epubLinkHighlight!.value,
      'OEBPS/Text/references.xhtml#r1',
    );
    await follow(tester, '$_document#w1');
    expect(view(tester).page.chapterIndex, 0);
    expect(view(tester).epubLinkHighlight!.value, '$_document#w1');
    await close(tester);
  });

  readerTest('连续不同目标替换高亮及计时，无效目标清除成功反馈', (tester) async {
    await open(tester);
    await follow(tester, '$_document#m1');
    await tester.pump(const Duration(milliseconds: 1200));
    await follow(tester, '$_document#m2');
    await tester.pump(const Duration(milliseconds: 900));
    expect(view(tester).epubLinkHighlight!.value, '$_document#m2');
    await follow(tester, '$_document#missing');
    expect(view(tester).epubLinkHighlight!.value, isNull);
    await follow(tester, 'invalid-target');
    expect(view(tester).epubLinkHighlight!.value, isNull);
    await close(tester);
  });

  readerTest('同目标重复点击重新计时，退出后无残留定时器', (tester) async {
    await open(tester);
    await follow(tester, '$_document#m1');
    await tester.pump(const Duration(milliseconds: 1200));
    await follow(tester, '$_document#m1');
    await tester.pump(const Duration(milliseconds: 900));
    expect(view(tester).epubLinkHighlight!.value, '$_document#m1');
    await close(tester);
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });

  readerTest('跨章列表目标反馈包含编号和第二段，重复引用保持范围', (tester) async {
    await open(tester);
    const target = 'OEBPS/Text/references.xhtml#list-note';
    for (var i = 0; i < 2; i++) {
      await follow(tester, target);
      final page = view(tester).page;
      final range = page.highlightRangeForTarget(target)!;
      expect(range.listMarker, isTrue);
      final lines = page.lines.sublist(range.start, range.end);
      expect(lines.first.listMarker, isNotNull);
      expect(lines.map((l) => l.lineText).join(), contains('第二段'));
      expect(lines.map((l) => l.lineText).join(), isNot(contains('下一条')));
    }
    await close(tester);
  });

  readerTest('旧跨章查找迟到时不会覆盖后点击的同页目标', (tester) async {
    await open(tester);
    var oldDone = false;
    final oldRequest = Future.sync(
      () => view(tester).onLinkTap!('OEBPS/Text/references.xhtml#r1'),
    ).whenComplete(() => oldDone = true);
    await follow(tester, '$_document#m2');
    await drain(tester, () => oldDone);
    await oldRequest;
    expect(view(tester).page.chapterIndex, 0);
    expect(view(tester).epubLinkHighlight!.value, '$_document#m2');
    await close(tester);
  });
}
