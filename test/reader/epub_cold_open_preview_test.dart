import 'dart:io';
import 'dart:async';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/config/app_constants.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/local_book/epub_open_worker.dart';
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
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/ui/reader/reading_session_controller.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/reader_lifecycle.dart';

const _targetIndex = 1;
const _savedPageIndex = 2;
const _tailSentinel = 'COLD_OPEN_TAIL_249';
const _chapterCount = 6;

Future<File> _writeColdOpenEpub(Directory root) async {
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
<dc:title>EPUB冷开预览测试</dc:title></metadata><manifest>
<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
${[for (var i = 0; i < _chapterCount; i++) '<item id="c$i" href="c$i.xhtml" media-type="application/xhtml+xml"/>'].join('\n')}
</manifest><spine>
${[for (var i = 0; i < _chapterCount; i++) '<itemref idref="c$i"/>'].join('\n')}
</spine></package>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/nav.xhtml', '''
<html xmlns="http://www.w3.org/1999/xhtml"
 xmlns:epub="http://www.idpf.org/2007/ops"><body><nav epub:type="toc"><ol>
${[for (var i = 0; i < _chapterCount; i++) '<li><a href="c$i.xhtml">第${i + 1}章</a></li>'].join('\n')}
</ol></nav></body></html>'''),
    );

  final longBody = '目标正文𠀀😀。' * 18000;
  if (longBody.length <= 102400) {
    throw StateError('合成目标章必须超过worker首屏预览上限');
  }
  for (var i = 0; i < _chapterCount; i++) {
    final body = i == _targetIndex
        ? '$longBody$_tailSentinel'
        : 'CHAPTER_BODY_$i';
    archive.addFile(
      ArchiveFile.string('OEBPS/c$i.xhtml', '''
<html xmlns="http://www.w3.org/1999/xhtml"><body>
<h1>第${i + 1}章</h1><p>$body</p></body></html>'''),
    );
  }

  final file = File(p.join(root.path, 'cold-open.epub'));
  final bytes = ZipEncoder().encode(archive);
  await file.writeAsBytes(bytes, flush: true);
  return file;
}

Future<void> _deleteTestRoot(Directory directory) async {
  // Delete files individually so a persistent Windows handle reports the
  // actual file, rather than the root of a partially removed fixture.
  Future<void> remove(FileSystemEntity entity) async {
    final clock = Stopwatch()..start();
    while (true) {
      try {
        await entity.delete();
        return;
      } on FileSystemException catch (error) {
        if (error.osError?.errorCode != 32 ||
            clock.elapsed >= const Duration(seconds: 5)) {
          rethrow;
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  }

  final entities = await directory.list(recursive: true).toList();
  for (final file in entities.whereType<File>()) {
    await remove(file);
  }
  final directories = entities.whereType<Directory>().toList()
    ..sort((a, b) => b.path.length.compareTo(a.path.length));
  for (final child in directories) {
    await remove(child);
  }
  await remove(directory);
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late String previousProjectRoot;
  late bool previousPrivateStorage;
  late AppDatabase database;
  late LocalBookReaderService reader;
  late TempProgressManager progress;
  late BookshelfProvider shelf;
  late Book book;
  var shelfDisposed = false;
  var databaseClosed = false;

  setUp(() async {
    shelfDisposed = false;
    databaseClosed = false;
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
    previousProjectRoot = PathUtils.projectRoot;
    previousPrivateStorage = PathUtils.isUsingPrivateStorage;
    root = await Directory.systemTemp.createTemp('epub-cold-open-249-');
    PathUtils.init(projectRoot: root.path);
    PathUtils.usePrivateStorage(false);
    await Directory(PathUtils.logDir).create(recursive: true);
    await Directory(PathUtils.cacheDir).create(recursive: true);
    database = AppDatabase.forTesting(NativeDatabase.memory());
    reader = LocalBookReaderService(database);
    progress = TempProgressManager.forTesting(
      p.join(root.path, 'progress.json'),
    );
    await progress.ensureLoaded();

    final source = await _writeColdOpenEpub(root);
    book = Book(
      bookUrl: '${AppConstants.localScheme}${source.path}',
      name: 'EPUB冷开预览测试',
      author: 'Codex',
      totalChapterNum: _chapterCount,
      durChapterTitle: '第${_targetIndex + 1}章',
      durChapterIndex: _targetIndex,
      durChapterPos: _savedPageIndex,
      durChapterTime: 1,
    );
    await BookDao(database).insertOrUpdateEntity(book);
    shelf = BookshelfProvider(database, tempProgress: progress);
    await shelf.loadBooks();
  });

  tearDown(() async {
    progress.resetForTesting();
    reader.releaseEpubSession();
    if (!shelfDisposed) shelf.dispose();
    if (!databaseClosed) {
      await database.close().timeout(const Duration(seconds: 5));
    }
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      null,
    );
    PathUtils.init(projectRoot: previousProjectRoot);
    PathUtils.usePrivateStorage(previousPrivateStorage);
    expect(
      p.isWithin(
        p.canonicalize(Directory.systemTemp.path),
        p.canonicalize(root.path),
      ),
      isTrue,
    );
    await _deleteTestRoot(root);
  });

  ReadView view(WidgetTester tester) =>
      tester.widget<ReadView>(find.byType(ReadView));

  Future<ReaderDrawer> openNavigation(WidgetTester tester) async {
    view(tester).onSearch!('');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    return tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
  }

  Future<void> drain(
    WidgetTester tester,
    bool Function() ready,
    String reason,
  ) async {
    for (var i = 0; i < 500 && !ready(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(ready(), isTrue, reason: reason);
  }

  Future<void> waitForBuild(WidgetTester tester) async {
    var complete = false;
    for (var i = 0; i < 500 && !complete; i++) {
      // The worker saves its catalog in the widget zone. A real-zone await
      // here can wait on that transaction while preventing its clock from
      // advancing, especially now that this read also synchronizes the total.
      await pumpReaderTestTask(
        tester,
        reader.getChaptersFromDb(book).then((rows) {
          complete =
              rows.length == _chapterCount &&
              rows.every((chapter) => chapter.startByte >= 0);
        }),
        '整书目录观察必须与worker事务一起完成',
      );
      if (!complete) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }
    }
    expect(complete, isTrue, reason: 'worker应完成整本EPUB缓存和目录');
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> flushProgress(WidgetTester tester) async {
    var complete = false;
    Object? failure;
    StackTrace? failureStack;
    final flush = ProgressWriteQueue.flush().then<void>(
      (_) => complete = true,
      onError: (Object error, StackTrace stackTrace) {
        failure = error;
        failureStack = stackTrace;
        complete = true;
      },
    );
    await drain(tester, () => complete, '阅读进度写队列必须完成');
    await flush;
    if (failure != null) {
      Error.throwWithStackTrace(failure!, failureStack!);
    }
    expect(ProgressWriteQueue.pendingCount, 0);
  }

  Future<void> finishBackgroundReads(WidgetTester tester) async {
    // The final chapter is never displayed by these cases. Its persisted
    // count is written only after the sequential EPUB reads have completed.
    // A fixed sleep can expire under full-suite contention, leaving a read
    // racing the fixture's cache validation or deletion.
    var ready = false;
    for (var i = 0; i < 500 && !ready; i++) {
      await pumpReaderTestTask(
        tester,
        (database.select(database.caches)..where(
              (row) => row.key.equals(
                'wordcount_${book.bookUrl}_${_chapterCount - 1}',
              ),
            ))
            .get()
            .then((rows) {
              ready = rows.isNotEmpty;
            }),
        '末章字数观察必须与后台写入一起完成',
      );
      if (!ready) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }
    }
    expect(ready, isTrue, reason: '关闭夹具前应完成末章字数读取');
  }

  Future<void> closeReader(WidgetTester tester) async {
    if (databaseClosed) return;
    try {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await flushProgress(tester);
      await flushReaderTestSession(tester, database);
    } finally {
      if (!shelfDisposed) {
        shelfDisposed = true;
        shelf.dispose();
      }
      await closeReaderTestDatabase(tester, database);
      databaseClosed = true;
    }
  }

  Future<void> openReader(
    WidgetTester tester, {
    Future<void> Function()? beforeEpubPreviewCompletionForTesting,
    ReadingSessionController? sessionForTesting,
  }) async {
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
          ChangeNotifierProvider.value(value: config),
          ChangeNotifierProvider(create: (_) => TtsProvider(database)),
        ],
        child: MaterialApp(
          home: ReadPage(
            book: book,
            useIsolate: false,
            beforeEpubPreviewCompletionForTesting:
                beforeEpubPreviewCompletionForTesting,
            sessionForTesting: sessionForTesting,
          ),
        ),
      ),
    );
    await drain(
      tester,
      () => find.byType(ReadView).evaluate().isNotEmpty,
      '真实EPUB worker应先呈现目标章预览',
    );
  }

  testWidgets('TOC worker预览已计首屏，正式补全同页不重复计字', (tester) async {
    final session = ReadingSessionController(elapsedMilliseconds: () => 0);
    final completionStarted = Completer<void>();
    final release = Completer<void>();
    try {
      await openReader(
        tester,
        sessionForTesting: session,
        beforeEpubPreviewCompletionForTesting: () {
          if (!completionStarted.isCompleted) completionStarted.complete();
          return release.future;
        },
      );
      await tester.pump();
      expect(session.isActive, isTrue);
      final previewPage = view(tester).page;
      // This fixture contains these CJK glyphs, plus excluded digits/emoji.
      final expected = previewPage.pageText.runes
          .where((rune) => '目标正文。第章'.runes.contains(rune))
          .length;
      expect(expected, greaterThan(0));
      expect(session.pendingWords, expected);
      await waitForBuild(tester);
      await drain(tester, () => completionStarted.isCompleted, '补全必须仍在门控中');
      expect(session.pendingWords, expected);
      release.complete();
      await drain(
        tester,
        () => !identical(view(tester).page, previewPage),
        '正式分页应替换预览分页',
      );
      expect(session.pendingWords, expected);
    } finally {
      if (!release.isCompleted) release.complete();
      try {
        await finishBackgroundReads(tester);
      } finally {
        await closeReader(tester);
      }
    }
  });

  testWidgets('EPUB冷开恢复页码，窗口重排后整书完成补全目标章尾部', (tester) async {
    final completionStarted = Completer<void>();
    final releaseCompletion = Completer<void>();
    var restoredPageIndex = -1;
    var initialPageWidth = 0.0;
    var initialPageHeight = 0.0;
    var resizedPageWidth = 0.0;
    var resizedPageHeight = 0.0;
    var anchorBeforeResize = -1;
    var previewEndAnchor = -1;
    var reachedTail = false;

    var readerOpened = false;
    try {
      await tester.binding.setSurfaceSize(const Size(1600, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pump();
      await openReader(
        tester,
        beforeEpubPreviewCompletionForTesting: () {
          if (!completionStarted.isCompleted) completionStarted.complete();
          return releaseCompletion.future;
        },
      );
      readerOpened = true;
      restoredPageIndex = view(tester).page.pageIndex;
      initialPageWidth = view(tester).page.pageWidth;
      initialPageHeight = view(tester).page.pageHeight;
      expect(view(tester).page.chapterIndex, _targetIndex);

      await waitForBuild(tester);
      await drain(
        tester,
        () => completionStarted.isCompleted,
        '整书完成回调应在门控中等待用户操作',
      );

      anchorBeforeResize = view(tester).pageStartOffset;
      await tester.binding.setSurfaceSize(const Size(1000, 800));
      await tester.pump(const Duration(milliseconds: 400));
      resizedPageWidth = view(tester).page.pageWidth;
      resizedPageHeight = view(tester).page.pageHeight;
      expect(view(tester).nextPage, isNotNull);
      expect(
        view(tester).pageStartOffset,
        lessThanOrEqualTo(anchorBeforeResize),
      );
      expect(
        view(tester).nextPage!.startOffset,
        greaterThan(anchorBeforeResize),
        reason: '缩放后的当前页应继续覆盖缩放前的页首位置',
      );

      // 在完整正文补全被暂停期间走到预览末页，再停在边界；不要切入
      // 下一章，否则测试本身会撤销预览归属，无法检查迟到回调的重排。
      var previewTurns = 0;
      while (view(tester).nextPage != null && previewTurns < 500) {
        final nextPage = view(tester).onNextPage;
        expect(nextPage, isNotNull);
        await tester.runAsync(() async => nextPage!());
        await tester.pump();
        previewTurns++;
      }
      expect(previewTurns, greaterThan(0));
      expect(view(tester).page.chapterIndex, _targetIndex);
      expect(view(tester).nextPage, isNull, reason: '门控期间应停在截断预览末页');
      expect(view(tester).page.pageText, isNot(contains(_tailSentinel)));
      previewEndAnchor = view(tester).pageStartOffset;

      releaseCompletion.complete();
      await drain(
        tester,
        () => view(tester).nextPage != null,
        '迟到完成回调应以全量正文替换截断预览并保留当前位置',
      );
      expect(view(tester).page.chapterIndex, _targetIndex);
      expect(view(tester).page.pageWidth, closeTo(resizedPageWidth, 0.5));
      expect(view(tester).page.pageHeight, closeTo(resizedPageHeight, 0.5));
      expect(view(tester).pageStartOffset, lessThanOrEqualTo(previewEndAnchor));
      expect(
        view(tester).nextPage!.startOffset,
        greaterThan(previewEndAnchor),
        reason: '补全分页应保留预览末页对应的原文位置',
      );
      for (var i = 0; i < 500 && !reachedTail; i++) {
        final current = view(tester);
        if (current.page.chapterIndex != _targetIndex) break;
        if (current.page.pageText.contains(_tailSentinel)) {
          reachedTail = true;
          break;
        }
        final nextPage = current.onNextPage;
        expect(nextPage, isNotNull);
        await tester.runAsync(() async => nextPage!());
        await tester.pump();
      }

      expect(restoredPageIndex, _savedPageIndex, reason: '冷开首屏应从已保存页码开始');
      expect(
        resizedPageWidth,
        isNot(initialPageWidth),
        reason: '预览期改窗口尺寸后应按新宽度重新分页',
      );
      expect(
        resizedPageHeight,
        isNot(initialPageHeight),
        reason: '窗口高度也应参与分页布局',
      );
      expect(reachedTail, isTrue, reason: '整书worker完成后，目标章尾部哨兵必须可翻页读到');
      expect(view(tester).page.pageText, contains(_tailSentinel));
    } finally {
      if (!releaseCompletion.isCompleted) releaseCompletion.complete();
      try {
        if (readerOpened) await finishBackgroundReads(tester);
      } finally {
        await closeReader(tester);
      }
    }
  });

  testWidgets('EPUB目标章尾部搜索在预览补全后仍定位到原始命中偏移', (tester) async {
    final completionStarted = Completer<void>();
    final releaseCompletion = Completer<void>();
    var readerOpened = false;

    try {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pump();
      await openReader(
        tester,
        beforeEpubPreviewCompletionForTesting: () {
          if (!completionStarted.isCompleted) completionStarted.complete();
          return releaseCompletion.future;
        },
      );
      readerOpened = true;
      await waitForBuild(tester);
      await drain(
        tester,
        () => completionStarted.isCompleted,
        '应在全量章节已完成、目标章仍显示截断预览时暂停补全',
      );

      final drawer = await openNavigation(tester);
      final hits = <SearchHit>[];
      var searchCompleted = false;
      await tester.runAsync(
        () => drawer.onSearchIncremental!(
          _tailSentinel,
          hits.addAll,
          () => searchCompleted = true,
          () => false,
        ),
      );
      expect(searchCompleted, isTrue);
      expect(hits, hasLength(1));
      final tailHit = hits.single;
      expect(tailHit.chapterIndex, _targetIndex);
      expect(
        tailHit.startOffset,
        greaterThan(epubPreviewMaxUnits),
        reason: '唯一尾部命中必须位于首屏截断范围之外',
      );
      drawer.onSearchResultsChanged!(hits, true, _tailSentinel);
      drawer.onSearchHitTap!(tailHit, _tailSentinel);
      await tester.pump();
      expect(view(tester).page.chapterIndex, _targetIndex);
      expect(view(tester).page.pageText, isNot(contains(_tailSentinel)));

      releaseCompletion.complete();
      await drain(
        tester,
        () => view(tester).page.pageText.contains(_tailSentinel),
        '补全后应恢复搜索命中的原始偏移并显示尾部结果',
      );
      expect(view(tester).page.chapterIndex, _targetIndex);
      expect(view(tester).searchHitStartOffset, tailHit.startOffset);
      expect(view(tester).searchHitEndOffset, tailHit.endOffset);
    } finally {
      if (!releaseCompletion.isCompleted) releaseCompletion.complete();
      try {
        if (readerOpened) await finishBackgroundReads(tester);
      } finally {
        await closeReader(tester);
      }
    }
  });

  testWidgets('EPUB补全文在用户切章后不抢回阅读位置', (tester) async {
    final completionStarted = Completer<void>();
    final releaseCompletion = Completer<void>();
    var readerOpened = false;

    try {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pump();
      await openReader(
        tester,
        beforeEpubPreviewCompletionForTesting: () {
          if (!completionStarted.isCompleted) completionStarted.complete();
          return releaseCompletion.future;
        },
      );
      readerOpened = true;
      await waitForBuild(tester);
      await drain(tester, () => completionStarted.isCompleted, '应在迟到补全等待用户交互');

      final drawer = await openNavigation(tester);
      drawer.onChapterTap(_targetIndex + 1);
      await drain(
        tester,
        () =>
            find.byType(ReadView).evaluate().isNotEmpty &&
            view(tester).page.chapterIndex == _targetIndex + 1 &&
            find.byType(ReaderDrawer).evaluate().isEmpty,
        '目录导航应先加载用户选择的下一章',
      );
      final selectedChapterOffset = view(tester).pageStartOffset;
      releaseCompletion.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(view(tester).page.chapterIndex, _targetIndex + 1);
      expect(
        view(tester).pageStartOffset,
        selectedChapterOffset,
        reason: '迟到的EPUB完成回调不得覆盖用户刚选中的章节位置',
      );
    } finally {
      if (!releaseCompletion.isCompleted) releaseCompletion.complete();
      try {
        if (readerOpened) await finishBackgroundReads(tester);
      } finally {
        await closeReader(tester);
      }
    }
  });
}
