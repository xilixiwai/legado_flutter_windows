// All assertions below exercise the real ReadPage, its public child callbacks,
// and the persisted directory produced by EpubParser; no private test seam.
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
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
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../helpers/reader_lifecycle.dart';

const _keyword = 'PARENT_BODY_238𠀀😀';
const _hiddenKeyword = 'HIDDEN_BODY_250_UNIQUE';
const _parentTitle = '正文父卷';
const _pureTitle = '纯导航卷';
const _bodyTokens = [
  'OPENING_238',
  _keyword,
  'CHILD_ONE_238',
  '',
  'CHILD_TWO_238',
];

Future<File> _writeReaderFixture(Directory root) async {
  final archive = Archive()
    ..addFile(
      ArchiveFile.string('META-INF/container.xml', '''
<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
<rootfiles><rootfile full-path="OEBPS/content.opf"
 media-type="application/oebps-package+xml"/></rootfiles></container>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/content.opf', '''
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
<dc:title>EPUB父项阅读链</dc:title></metadata><manifest>
<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
${[for (var i = 0; i < 5; i++) '<item id="c$i" href="c$i.xhtml" media-type="application/xhtml+xml"/>'].join('\n')}
<item id="css" href="visibility.css" media-type="text/css"/>
</manifest><spine>
${[for (var i = 0; i < 5; i++) '<itemref idref="c$i"/>'].join('\n')}
</spine></package>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/nav.xhtml', '''
<html xmlns="http://www.w3.org/1999/xhtml"
 xmlns:epub="http://www.idpf.org/2007/ops"><body><nav epub:type="toc"><ol>
<li><a href="c0.xhtml">序章</a></li>
<li><a href="c1.xhtml">$_parentTitle</a><ol>
<li><a href="c2.xhtml">父卷子章</a></li></ol></li>
<li><a href="c3.xhtml">$_pureTitle</a><ol>
<li><a href="c4.xhtml">导航卷子章</a></li></ol></li>
</ol></nav></body></html>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/visibility.css', '.gone {display:none}'),
    );
  const titles = ['序章', _parentTitle, '父卷子章', _pureTitle, '导航卷子章'];
  for (var i = 0; i < 5; i++) {
    archive.addFile(
      ArchiveFile.string('OEBPS/c$i.xhtml', '''
<html xmlns="http://www.w3.org/1999/xhtml"><head>
<link rel="stylesheet" href="visibility.css"/></head><body><h1>${titles[i]}</h1>
${i == 3 ? '<a id="empty-anchor"></a>  ' : '<p>短章正文前置𠮷😀，${_bodyTokens[i]}。</p>'}
${i == 1 || i == 3 ? '<p class="gone">$_hiddenKeyword</p>' : ''}
</body></html>'''),
    );
  }
  final file = File(p.join(root.path, 'reader-parent.epub'));
  await file.writeAsBytes(ZipEncoder().encode(archive), flush: true);
  return file;
}

List<Object> _chapterSnapshot(List<ChapterInfo> chapters) => [
  for (final chapter in chapters)
    (
      chapter.title,
      chapter.startByte,
      chapter.endByte,
      chapter.isVolume,
      chapter.level,
      chapter.parentId,
      chapter.isFallback,
    ),
];

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late String previousRoot;
  late bool previousPrivate;
  late AppDatabase database;
  late LocalBookReaderService reader;
  late TempProgressManager progress;
  late Book book;
  late File source;
  late List<ChapterInfo> parsedChapters;
  BookshelfProvider? activeShelf;
  var databaseClosed = false;

  setUp(() async {
    expect(
      ProgressWriteQueue.pendingCount,
      0,
      reason: '上一测试必须实际完成退出保存后才能隔离下一个fake-async zone',
    );
    // A completed tail from a previous widget test belongs to its expired
    // fake-async zone. Reset only an already empty queue, never pending work.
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
    root = await Directory.systemTemp.createTemp('epub-parent-reader-238-');
    PathUtils.init(projectRoot: root.path);
    PathUtils.usePrivateStorage(false);
    await Directory(PathUtils.logDir).create(recursive: true);
    await Directory(PathUtils.cacheDir).create(recursive: true);
    database = AppDatabase.forTesting(NativeDatabase.memory());
    databaseClosed = false;
    reader = LocalBookReaderService(database);
    progress = TempProgressManager.forTesting(
      p.join(root.path, 'progress.json'),
    );
    await progress.ensureLoaded();
    source = await _writeReaderFixture(root);
    final result = await EpubParser().parse(source);
    book = result.book;
    parsedChapters = [
      for (final chapter in result.chapters)
        ChapterInfo(
          title: chapter.title,
          startByte: chapter.startIndex,
          endByte: chapter.endIndex,
          isVolume: chapter.isVolume,
          level: chapter.level,
          parentId: chapter.parentId,
        ),
    ];
    // The new-parse cases preserve exactly the parser's flags. The old-cache
    // case below changes one flag explicitly to model a persisted older TOC.
    await reader.saveChaptersToDb(book.bookUrl, parsedChapters);
    await BookDao(database).insertOrUpdateEntity(book);
  });

  tearDown(() async {
    progress.resetForTesting();
    reader.releaseEpubSession();
    expect(
      ProgressWriteQueue.pendingCount,
      0,
      reason: '测试关闭必须先真正排空进度写入，不能重置队列代替保存',
    );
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
    // Diagnose the exact file on Windows sharing errors instead of reporting
    // only the root directory. All paths remain inside this fresh test root.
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

  Future<void> close(WidgetTester tester) async {
    try {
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
    } finally {
      activeShelf?.dispose();
      activeShelf = null;
      await tester.pump(Duration.zero);
    }
  }

  Future<void> prepare(WidgetTester tester) async {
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
          Provider<AppDatabase>.value(value: database),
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
      '已存EPUB目录应进入真实ReadPage正文',
    );
    await tester.pump(const Duration(milliseconds: 500));
    // The last readable chapter is present in both new and old fixtures, so
    // observing its cache is also a meaningful background-IO settling point.
    var wordCountsReady = false;
    for (var i = 0; i < 100 && !wordCountsReady; i++) {
      wordCountsReady =
          await tester.runAsync(() async {
            final rows =
                await (database.select(database.caches)..where(
                      (row) => row.key.equals('wordcount_${book.bookUrl}_4'),
                    ))
                    .get();
            return rows.isNotEmpty;
          }) ??
          false;
      if (!wordCountsReady) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
    }
    expect(wordCountsReady, isTrue, reason: '最后可读章字数预加载应完成');
  }

  Future<ReaderDrawer> panel(WidgetTester tester) async {
    view(tester).onSearch!('');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    return tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
  }

  Future<Finder> directoryTitle(WidgetTester tester, String title) async {
    await panel(tester);
    await tester.tap(find.widgetWithText(Tab, '目录'));
    // The first frame starts TabController's animation; elapsed time in that
    // same first pump does not advance an animation without a start timestamp.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final tile = find.descendant(
      of: find.byType(ReaderDrawer),
      matching: find.text(title),
    );
    await drain(tester, () => tile.evaluate().isNotEmpty, '目录Tab应呈现标题$title');
    await tester.ensureVisible(tile);
    await tester.pump();
    expect(tile, findsOneWidget);
    return tile;
  }

  Future<void> expectChapter(
    WidgetTester tester,
    int index,
    String reason,
  ) async {
    await drain(
      tester,
      () =>
          find.byType(ReadView).evaluate().isNotEmpty &&
          view(tester).page.chapterIndex == index &&
          view(tester).page.pageText.contains(_bodyTokens[index]),
      reason,
    );
    expect(view(tester).page.pageIndex, 0, reason: '所有夹具章节均应在一页内');
  }

  Future<void> turn(WidgetTester tester, bool next, int target) async {
    final callback = next
        ? view(tester).onNextPage
        : view(tester).onPreviousPage;
    expect(callback, isNotNull);
    await tester.runAsync(() async {
      await callback!();
    });
    await expectChapter(
      tester,
      target,
      '${next ? '下一' : '上一'}页在短章边界应进入可读章节$target',
    );
  }

  testWidgets('父项正文参与真实前后章导航，纯导航卷仍跳过', (tester) async {
    await prepare(tester);
    await open(tester);
    await expectChapter(tester, 0, '开始于序章');
    // Before the fix the first step goes directly to child 2. Deliberately
    // assert the consumer outcome before examining parser/DB flags.
    for (final target in [1, 2, 4]) {
      await turn(tester, true, target);
    }
    for (final target in [2, 1, 0]) {
      await turn(tester, false, target);
    }
    final chapters = (await tester.runAsync(
      () => reader.getChaptersFromDb(book),
    ))!;
    expect(chapters.map((c) => c.isVolume), [false, false, false, true, false]);
    expect(_chapterSnapshot(chapters), _chapterSnapshot(parsedChapters));
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('真实目录点击保留父项正文，纯导航卷点击仍去首子章', (tester) async {
    await prepare(tester);
    await open(tester);
    final parentTile = await directoryTitle(tester, _parentTitle);
    await tester.tap(parentTile);
    await tester.pump();
    await expectChapter(tester, 1, '目录点击有正文父项应停在父项，不能重定向到子2');
    expect(view(tester).page.pageText, isNot(contains('CHILD_ONE_238')));
    final pureTile = await directoryTitle(tester, _pureTitle);
    await tester.tap(pureTile);
    await tester.pump();
    await expectChapter(tester, 4, '纯标题导航卷仍应进入首个可读子章');
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('父正文可搜索并跳转，保存目录与进度后重开仍可阅读', (tester) async {
    await prepare(tester);
    await open(tester);
    final search = await panel(tester);
    final hits = <SearchHit>[];
    var completed = 0;
    await tester.runAsync(
      () => search.onSearchIncremental!(
        _keyword,
        hits.addAll,
        () => completed++,
        () => false,
      ),
    );
    expect(completed, 1);
    expect(hits, hasLength(1), reason: '修复前父项被卷过滤，该词零命中');
    final hit = hits.single;
    expect(hit.chapterIndex, 1);
    expect(hit.chapterTitle, _parentTitle);
    expect(hit.matchedText, _keyword);
    expect(
      hit.endOffset - hit.startOffset,
      _keyword.length,
      reason: '坐标仍按UTF16计算，含两组合法代理对',
    );
    search.onSearchResultsChanged!(hits, true, _keyword);
    search.onSearchHitTap!(hit, _keyword);
    await expectChapter(tester, 1, '搜索点击应显示父项独有正文');
    expect(view(tester).searchHitStartOffset, hit.startOffset);
    expect(view(tester).searchHitEndOffset, hit.endOffset);
    final before = (await tester.runAsync(
      () => reader.getChaptersFromDb(book),
    ))!;
    await close(tester);

    final saved = (await tester.runAsync(
      () => BookDao(database).getAllBookEntities(),
    ))!.singleWhere((candidate) => candidate.bookUrl == book.bookUrl);
    expect(saved.durChapterIndex, 1);
    expect(saved.durChapterTitle, _parentTitle);
    book = saved; // A new reader receives the actual persisted shelf entity.
    await open(tester);
    await expectChapter(tester, 1, '数据库书架进度重开应保留父正文落点');
    final reopened = await panel(tester);
    await drain(
      tester,
      () {
        final counts = tester
            .widget<ReaderDrawer>(find.byType(ReaderDrawer))
            .chapterWordCounts;
        return [0, 1, 2, 4].every(counts.containsKey);
      },
      // The original current chapter (0) was recorded only in memory. A
      // reopened reader must finish reading it, even though persisted counts
      // for 1/2/4 are already available before that IO completes.
      '重开后全部可读章字数应就绪，包括上次未持久化的初始章',
    );
    expect(reopened.isScanningChapters, isFalse);
    expect(
      _chapterSnapshot(reopened.chapters.cast<ChapterInfo>()),
      _chapterSnapshot(before),
    );
    expect((reopened.chapters[1] as ChapterInfo).isVolume, isFalse);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('CSS隐藏正文不进入真实搜索，可见命中的UTF16定位保持', (tester) async {
    await prepare(tester);
    await open(tester);
    final search = await panel(tester);
    final hiddenHits = <SearchHit>[];
    var hiddenCompleted = 0;
    await tester.runAsync(
      () => search.onSearchIncremental!(
        _hiddenKeyword,
        hiddenHits.addAll,
        () => hiddenCompleted++,
        () => false,
      ),
    );
    expect(hiddenCompleted, 1);
    expect(hiddenHits, isEmpty, reason: '可读父项中的CSS隐藏正文也不能命中');
    final hits = <SearchHit>[];
    var completed = 0;
    await tester.runAsync(
      () => search.onSearchIncremental!(
        _keyword,
        hits.addAll,
        () => completed++,
        () => false,
      ),
    );
    expect(completed, 1);
    final hit = hits.single;
    expect(hit.chapterIndex, 1);
    expect(hit.chapterTitle, _parentTitle);
    expect(hit.matchedText, _keyword);
    expect(hit.endOffset - hit.startOffset, _keyword.length);
    search.onSearchResultsChanged!(hits, true, _keyword);
    search.onSearchHitTap!(hit, _keyword);
    await expectChapter(tester, 1, '可见搜索命中应定位到可读父项');
    expect(view(tester).page.pageText, isNot(contains(_hiddenKeyword)));
    expect(view(tester).searchHitStartOffset, hit.startOffset);
    expect(view(tester).searchHitEndOffset, hit.endOffset);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('有效旧缓存和已存父卷标记原样复用，不自动迁移目录或正文', (tester) async {
    await prepare(tester);
    final oldChapters = [
      for (var i = 0; i < parsedChapters.length; i++)
        ChapterInfo(
          title: parsedChapters[i].title,
          startByte: parsedChapters[i].startByte,
          endByte: parsedChapters[i].endByte,
          isVolume: i == 1 ? true : parsedChapters[i].isVolume,
          level: parsedChapters[i].level,
          parentId: parsedChapters[i].parentId,
          isFallback: parsedChapters[i].isFallback,
        ),
    ];
    await tester.runAsync(
      () => reader.saveChaptersToDb(book.bookUrl, oldChapters),
    );
    final cache = File(PathUtils.getEpubCachePath(book.bookUrl));
    final meta = File(PathUtils.getEpubCacheMetaPath(book.bookUrl));
    final cacheBytes = (await tester.runAsync(cache.readAsBytes))!;
    final metaBytes = (await tester.runAsync(meta.readAsBytes))!;
    final schema = (await tester.runAsync(
      () => database.customSelect('PRAGMA user_version').getSingle(),
    ))!;
    expect(
      await tester.runAsync(
        () => EpubParser.isCacheValid(source, book.bookUrl),
      ),
      isTrue,
    );

    await open(tester);
    await turn(tester, true, 2);
    final search = await panel(tester);
    expect((search.chapters[1] as ChapterInfo).isVolume, isTrue);
    expect(search.isScanningChapters, isFalse);
    final hits = <SearchHit>[];
    await tester.runAsync(
      () => search.onSearchIncremental!(
        _keyword,
        hits.addAll,
        () {},
        () => false,
      ),
    );
    expect(hits, isEmpty, reason: '旧已存目录保持旧flag，本批未自动升级');
    await close(tester);
    final after = (await tester.runAsync(
      () => reader.getChaptersFromDb(book),
    ))!;
    expect(_chapterSnapshot(after), _chapterSnapshot(oldChapters));
    expect(await tester.runAsync(cache.readAsBytes), cacheBytes);
    expect(await tester.runAsync(meta.readAsBytes), metaBytes);
    final afterSchema = (await tester.runAsync(
      () => database.customSelect('PRAGMA user_version').getSingle(),
    ))!;
    expect(afterSchema.data, schema.data);
    expect(
      await tester.runAsync(
        () => EpubParser.isCacheValid(source, book.bookUrl),
      ),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
}
