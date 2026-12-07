import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/config/app_constants.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/reading_session_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/progress_write_queue.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/painter/text_page_painter.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/ui/reader/reading_session_controller.dart';
import 'package:legado_windows/ui/reader/widgets/reader_chrome.dart';
import 'package:legado_windows/ui/theme/app_background.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

enum _Paper { custom, clean, scene, night }

enum _Entry { next, previous, directory }

class _ProgressShelf extends BookshelfProvider {
  _ProgressShelf(super.database, {required super.tempProgress});

  final writes = <({int chapter, int page})>[];

  @override
  void updateBookProgress(
    String bookUrl,
    int chapterIndex,
    int chapterPos,
    String? chapterTitle,
  ) {
    writes.add((chapter: chapterIndex, page: chapterPos));
    super.updateBookProgress(bookUrl, chapterIndex, chapterPos, chapterTitle);
  }
}

// The text, catalog, EPUB decoder and ReadPage callbacks are real. This gate
// only holds the existing content-read boundary so the waiting frame is visible.
class _LoadGate {
  final pending = <int, Completer<void>>{};
  final entered = <int>[];

  Completer<void> hold(int chapter) => pending[chapter] = Completer<void>();

  Future<void> call(int chapter) async {
    final gate = pending[chapter];
    if (gate == null) return;
    entered.add(chapter);
    await gate.future;
  }

  void releaseAll() {
    for (final gate in pending.values) {
      if (!gate.isCompleted) gate.complete();
    }
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  // Register the singleton outside an individual FakeAsync test zone.
  final manager = windowManager;
  const loadingKey = ValueKey('reader-chapter-loading');
  const blockerKey = ValueKey('reader-chapter-loading-input-blocker');
  const renderKey = ValueKey('reader-chapter-transition-render');
  late Uint8List png;
  late Directory root;
  late String oldRoot;
  late bool oldPrivate;
  late AppDatabase db;
  late TempProgressManager progress;
  late _ProgressShelf shelf;
  late ReadConfigProvider config;
  late ReplaceRuleProvider rules;
  late TtsProvider tts;
  late ReadingSessionController session;
  late Book book;
  late _LoadGate gate;
  late File background;

  setUpAll(() async {
    // A real, opaque picture makes a beige/white fallback visible in the pixel
    // assertion and also supplies a valid EPUB image without external assets.
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const Rect.fromLTWH(0, 0, 2, 1),
      Paint()..color = const Color(0xFF1B8D72),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(2, 1);
    try {
      final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      png = Uint8List.fromList(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } finally {
      image.dispose();
      picture.dispose();
    }
  });

  setUp(() async {
    expect(manager, same(windowManager));
    expect(ProgressWriteQueue.pendingCount, 0);
    ProgressWriteQueue.resetForTesting();
    SharedPreferences.setMockInitialValues({});
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (call) async =>
          call.method == 'getLanguages' || call.method == 'getVoices'
          ? <dynamic>[]
          : 1,
    );
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (call) async => call.method == 'isFocused',
    );
    oldRoot = PathUtils.projectRoot;
    oldPrivate = PathUtils.isUsingPrivateStorage;
    root = await Directory.systemTemp.createTemp('reader-transition-');
    PathUtils.init(projectRoot: root.path);
    PathUtils.usePrivateStorage(false);
    background = await File(p.join(root.path, 'paper.png')).writeAsBytes(png);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    progress = TempProgressManager.forTesting(
      p.join(root.path, 'progress.json'),
    );
    await progress.ensureLoaded();
    shelf = _ProgressShelf(db, tempProgress: progress);
    config = ReadConfigProvider();
    await config.load();
    await config.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
    rules = ReplaceRuleProvider(db);
    await rules.loadRules();
    tts = TtsProvider(db);
    session = ReadingSessionController(elapsedMilliseconds: () => 0);
    gate = _LoadGate();
  });

  tearDown(() async {
    expect(ProgressWriteQueue.pendingCount, 0);
    progress.resetForTesting();
    shelf.dispose();
    config.dispose();
    rules.dispose();
    tts.dispose();
    await db.close();
    PathUtils.init(projectRoot: oldRoot);
    PathUtils.usePrivateStorage(oldPrivate);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      null,
    );
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      null,
    );
    expect(p.isWithin(Directory.systemTemp.path, root.path), isTrue);
    await root.delete(recursive: true);
  });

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

  Future<void> finish(WidgetTester tester, Future<void> work) async {
    var done = false;
    Object? failure;
    work.then<void>(
      (_) => done = true,
      onError: (Object error, StackTrace stack) {
        failure = error;
        done = true;
      },
    );
    await drain(tester, () => done, '有界等待异步清理');
    if (failure != null) throw failure!;
  }

  ReadView view(WidgetTester tester) => tester.widget(find.byType(ReadView));
  bool at(WidgetTester tester, int chapter) =>
      find.byType(ReadView).evaluate().length == 1 &&
      view(tester).page.chapterIndex == chapter &&
      find.byKey(loadingKey).evaluate().isEmpty;

  Future<void> fixture(
    WidgetTester tester, {
    bool epub = false,
    bool emptyLast = false,
  }) async {
    // Real file and Drift work runs outside the widget test's FakeAsync zone.
    await tester.runAsync(() async {
      final contents = [
        for (var i = 0; i < 4; i++)
          emptyLast && i == 3 ? '' : '这是第${i + 1}章独有的正文，山海与故事静静展开。',
      ];
      final service = LocalBookReaderService(db);
      if (epub) {
        final archive = Archive()
          ..addFile(
            ArchiveFile.string(
              'META-INF/container.xml',
              '<container><rootfiles><rootfile full-path="content.opf"/>'
                  '</rootfiles></container>',
            ),
          )
          ..addFile(
            ArchiveFile.string(
              'content.opf',
              '''
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>切章图片样本</dc:title></metadata>
<manifest>
${[for (var i = 0; i < 4; i++) '<item id="c$i" href="c$i.xhtml" media-type="application/xhtml+xml"/>'].join()}
<item id="image" href="old-page.png" media-type="image/png"/></manifest>
<spine>${[for (var i = 0; i < 4; i++) '<itemref idref="c$i"/>'].join()}</spine></package>''',
            ),
          )
          ..addFile(ArchiveFile('old-page.png', png.length, png));
        for (var i = 0; i < 4; i++) {
          archive.addFile(
            ArchiveFile.string(
              'c$i.xhtml',
              '<html><body><h1>Chapter ${i + 1}</h1>'
                  '<p>${contents[i]}</p>'
                  '${i == 1 ? '<img src="old-page.png"/>' : ''}'
                  '</body></html>',
            ),
          );
        }
        final file = await File(
          p.join(root.path, 'sample.epub'),
        ).writeAsBytes(ZipEncoder().encode(archive));
        final parsed = await EpubParser().parse(file);
        book = parsed.book.copyWith(bookUrl: 'local://${file.path}');
        expect(parsed.chapters, hasLength(4));
        await service.saveChaptersToDb(book.bookUrl, [
          for (final chapter in parsed.chapters)
            ChapterInfo(
              title: chapter.title,
              startByte: chapter.startIndex,
              endByte: chapter.endIndex,
            ),
        ]);
      } else {
        final parts = [
          for (var i = 0; i < 4; i++)
            emptyLast && i == 3 ? '' : 'Chapter ${i + 1}\n${contents[i]}\n',
        ];
        final file = await File(
          p.join(root.path, 'sample.txt'),
        ).writeAsString(parts.join());
        book = Book(
          bookUrl: 'local://${file.path}',
          origin: 'local',
          name: '切章过渡测试',
          charset: 'UTF-8',
        );
        var offset = 0;
        await service.saveChaptersToDb(book.bookUrl, [
          for (var i = 0; i < 4; i++)
            ChapterInfo(
              title: 'Chapter ${i + 1}',
              startByte: offset,
              endByte: offset += utf8.encode(parts[i]).length,
            ),
        ]);
      }
      await BookDao(db).insertOrUpdateEntity(book);
      await shelf.loadBooks();
    });
  }

  Future<void> open(
    WidgetTester tester,
    _Paper paper, {
    bool waitUntilReady = true,
  }) async {
    final base = const ReadConfig().copyWith(
      backgroundColor: switch (paper) {
        _Paper.custom => ReaderColors.beige,
        _Paper.clean => const Color(0xFFF7FAFC),
        _Paper.scene || _Paper.night => Colors.transparent,
      },
      backgroundImagePath: paper == _Paper.custom ? background.path : null,
      useThemeBackground: false,
    );
    await config.updateGlobalConfig(base);
    await config.setNightMode(paper == _Paper.night);
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: db),
          ChangeNotifierProvider<BookshelfProvider>.value(value: shelf),
          ChangeNotifierProvider<ReadConfigProvider>.value(value: config),
          ChangeNotifierProvider<ReplaceRuleProvider>.value(value: rules),
          ChangeNotifierProvider(create: (_) => BookmarkProvider(db)),
          ChangeNotifierProvider<TtsProvider>.value(value: tts),
        ],
        child: RepaintBoundary(
          key: renderKey,
          child: MaterialApp(
            theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
            builder: (_, child) => MoonSceneScope(
              needsTextBacking: false,
              panelOpacity: config.uiAppearance.panelOpacity,
              child: AppThemeBackdrop(child: child!),
            ),
            home: ReadPage(
              book: book,
              initialChapterIndex: 1,
              useIsolate: false,
              sessionForTesting: session,
              beforeChapterContentLoadForTesting: gate.call,
            ),
          ),
        ),
      ),
    );
    if (!waitUntilReady) return;
    await drain(tester, () => at(tester, 1), '真实本地目录及初始第2章就绪');
    if (paper == _Paper.custom) {
      await drain(
        tester,
        () => view(tester).backgroundImage != null,
        '自定义图片完成真实解码',
      );
    }
    await drain(
      tester,
      () => find
          .descendant(
            of: find.byType(AppBackgroundImage),
            matching: find.byType(RawImage),
          )
          .evaluate()
          .any((element) => (element.widget as RawImage).image != null),
      '共享背景完成解码后再比较过渡帧',
    );
    await tester.pump();
  }

  Future<List<int>> backgroundPixels(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(renderKey),
    );
    final image = (await tester.runAsync(
      () => boundary.toImage(pixelRatio: 1),
    ))!;
    try {
      final data = (await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      ))!;
      // This right-hand paper patch avoids toolbar, drawer and loading text.
      // The shared scene or decoded custom picture must stay visible here.
      return [
        for (var y = 180; y < 280; y += 10)
          for (var x = 900; x < 1060; x += 10)
            ...data.buffer.asUint8List(
              data.offsetInBytes + (y * image.width + x) * 4,
              4,
            ),
      ];
    } finally {
      image.dispose();
    }
  }

  TextPagePainter placeholderPainter(WidgetTester tester) =>
      tester
              .widget<CustomPaint>(
                find.byWidgetPredicate(
                  (widget) =>
                      widget is CustomPaint &&
                      widget.painter is TextPagePainter,
                ),
              )
              .painter!
          as TextPagePainter;

  Future<ReaderBottomToolbar> toolbar(WidgetTester tester) async {
    if (find.byType(ReaderBottomToolbar).evaluate().isEmpty) {
      view(tester).onToggleMenu!();
      await tester.pump();
    }
    return tester.widget(find.byType(ReaderBottomToolbar));
  }

  Future<ReaderDrawer> directory(WidgetTester tester) async {
    (await toolbar(tester)).onDirectory();
    await tester.pump();
    return tester.widget(find.byType(ReaderDrawer));
  }

  Future<void> begin(WidgetTester tester, _Entry entry, int target) async {
    switch (entry) {
      case _Entry.next:
        (await toolbar(tester)).onNext!();
      case _Entry.previous:
        (await toolbar(tester)).onPrevious!();
      case _Entry.directory:
        (await directory(tester)).onChapterTap(target);
    }
    // Inspect the first possible frame too, before the I/O gate is reached.
    await tester.pump();
  }

  void transitionTest(String name, WidgetTesterCallback body) {
    testWidgets(name, (tester) async {
      try {
        await body(tester);
      } finally {
        gate.releaseAll();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 500));
        await finish(tester, session.end());
        await finish(tester, ProgressWriteQueue.flush());
        await finish(tester, ReadingSessionDao.waitForPendingWrites(db));
        await finish(tester, progress.persistNow());
        await tester.pump(const Duration(milliseconds: 500));
      }
    });
  }

  for (final paper in _Paper.values) {
    for (final entry in _Entry.values) {
      transitionTest('${paper.name}/${entry.name} 等待帧保留完整旧页与Key', (
        tester,
      ) async {
        await fixture(tester);
        await open(tester, paper);
        final before = view(tester);
        final state = tester.state(find.byType(ReadView));
        final pixels = await backgroundPixels(tester);
        expect(
          before.config.useAppBackground,
          paper == _Paper.scene || paper == _Paper.night,
        );
        if (paper == _Paper.custom) {
          expect(before.config.backgroundColor, ReaderColors.beige);
          expect(before.backgroundImage, isNotNull);
        }
        final target = switch (entry) {
          _Entry.next => 2,
          _Entry.previous => 0,
          _Entry.directory => 3,
        };
        final release = gate.hold(target);
        await begin(tester, entry, target);
        expect(view(tester).page, same(before.page));
        expect(view(tester).key, before.key);
        await drain(
          tester,
          () => gate.entered.contains(target),
          '受控慢加载必须实际进入目标章节',
        );
        expect(find.byKey(loadingKey), findsOneWidget);
        final frozen = view(tester);
        expect(frozen.page, same(before.page));
        expect(frozen.nextPage, same(before.nextPage));
        expect(frozen.previousPage, same(before.previousPage));
        expect(frozen.key, before.key);
        expect(tester.state(find.byType(ReadView)), same(state));
        expect(frozen.config, same(before.config));
        expect(frozen.backgroundImage, same(before.backgroundImage));
        expect(await backgroundPixels(tester), pixels);
        expect(
          tester.widget<AbsorbPointer>(find.byKey(blockerKey)).absorbing,
          isTrue,
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(view(tester).page.chapterIndex, 1);
        expect(await backgroundPixels(tester), pixels);
        release.complete();
        await drain(tester, () => at(tester, target), '成功后原子切到目标章节');
        expect(view(tester).key, isNot(before.key));
        expect(tester.state(find.byType(ReadView)), isNot(same(state)));
        expect(view(tester).page.chapterIndex, target);
        expect(
          tester.widget<AbsorbPointer>(find.byKey(blockerKey)).absorbing,
          isFalse,
        );
        if (paper == _Paper.custom) {
          expect(view(tester).backgroundImage, same(before.backgroundImage));
          expect(before.backgroundImage!.debugDisposed, isFalse);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  transitionTest('首次打开无快照时使用同一背景绘制器并在成功后退出loading', (tester) async {
    await fixture(tester);
    final release = gate.hold(1);
    await open(tester, _Paper.custom, waitUntilReady: false);
    await drain(tester, () => gate.entered.contains(1), '首次正文请求已挂起');
    expect(find.byType(ReadView), findsNothing);
    expect(find.byKey(loadingKey), findsOneWidget);
    expect(placeholderPainter(tester).drawContent, isFalse);
    expect(
      placeholderPainter(tester).config.effectiveBackgroundColor,
      ReaderColors.beige,
    );
    release.complete();
    await drain(
      tester,
      () => at(tester, 1) && view(tester).backgroundImage != null,
      '首开完成后发布真实正文及背景图',
    );
    expect(find.byKey(loadingKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  transitionTest('loading鼠标键盘及旧回调不误写目标章进度', (tester) async {
    await fixture(tester);
    await open(tester, _Paper.custom);
    final oldView = view(tester);
    final release = gate.hold(2);
    await begin(tester, _Entry.next, 2);
    await drain(tester, () => gate.entered.contains(2), '下一章开始等待');
    final writes = List.of(shelf.writes);
    final saved = (await tester.runAsync(
      () => BookDao(db).getBookEntityByUrl(book.bookUrl),
    ))!;
    await tester.tapAt(const Offset(1100, 450));
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await Future<void>.sync(() => oldView.onNextPage!());
    await Future<void>.sync(() => oldView.onPreviousPage!());
    await tester.pump(const Duration(milliseconds: 250));
    expect(shelf.writes, writes);
    final after = (await tester.runAsync(
      () => BookDao(db).getBookEntityByUrl(book.bookUrl),
    ))!;
    expect(after.durChapterIndex, saved.durChapterIndex);
    expect(after.durChapterPos, saved.durChapterPos);
    expect(view(tester).page, same(oldView.page));
    release.complete();
    await drain(tester, () => at(tester, 2), '解锁后仍是原请求目标章');
  });

  transitionTest('失败清除快照并展示同背景错误态，目录仍可恢复', (tester) async {
    await fixture(tester);
    await open(tester, _Paper.custom);
    final before = view(tester);
    final pixels = await backgroundPixels(tester);
    final callback = (await directory(tester)).onChapterTap;
    final release = gate.hold(2);
    callback(2);
    await drain(tester, () => gate.entered.contains(2), '目录目标开始等待');
    release.completeError(StateError('受控正文读取失败'));
    await drain(
      tester,
      () => find.text('章节加载失败').evaluate().isNotEmpty,
      '失败应退出冻结画面并给出错误态',
    );
    expect(find.byKey(loadingKey), findsNothing);
    expect(find.byType(ReadView), findsNothing);
    expect(
      placeholderPainter(tester).backgroundImage,
      same(before.backgroundImage),
    );
    expect(
      placeholderPainter(tester).config.effectiveBackgroundColor,
      before.config.effectiveBackgroundColor,
    );
    expect(await backgroundPixels(tester), pixels);
    expect(
      tester.widget<AbsorbPointer>(find.byKey(blockerKey)).absorbing,
      isFalse,
    );
    callback(3);
    await drain(tester, () => at(tester, 3), '失败后新请求仍能正常加载');
    expect(tester.takeException(), isNull);
  });

  transitionTest('连续目录请求只发布最新generation，迟到旧请求不换页', (tester) async {
    await fixture(tester);
    await open(tester, _Paper.clean);
    final callback = (await directory(tester)).onChapterTap;
    final first = gate.hold(2);
    final latest = gate.hold(3);
    final oldKey = view(tester).key;
    callback(2);
    await drain(tester, () => gate.entered.contains(2), '第一请求挂起');
    callback(3);
    await drain(tester, () => gate.entered.contains(3), '最新请求挂起');
    expect(view(tester).key, oldKey);
    expect(view(tester).page.chapterIndex, 1);
    latest.complete();
    await drain(tester, () => at(tester, 3), '最新请求先发布');
    final latestPage = view(tester).page;
    first.complete();
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(view(tester).page, same(latestPage));
    expect(find.byKey(loadingKey), findsNothing);
  });

  transitionTest('空章结束等待且不保留旧章身份', (tester) async {
    await fixture(tester, emptyLast: true);
    await open(tester, _Paper.clean);
    final release = gate.hold(3);
    final oldKey = view(tester).key;
    await begin(tester, _Entry.directory, 3);
    await drain(tester, () => gate.entered.contains(3), '空章开始加载');
    release.complete();
    await drain(
      tester,
      () => find.byKey(loadingKey).evaluate().isEmpty,
      '真正空章也必须结束等待',
    );
    if (find.byType(ReadView).evaluate().isNotEmpty) {
      expect(view(tester).page.chapterIndex, 3);
      expect(view(tester).key, isNot(oldKey));
    } else {
      expect(find.text('章节内容为空'), findsOneWidget);
    }
  });

  transitionTest('同帧连续目录点击只启动最新目标，旧排队回调不抢占', (tester) async {
    await fixture(tester);
    await open(tester, _Paper.scene);
    final callback = (await directory(tester)).onChapterTap;
    final latest = gate.hold(3);
    final oldKey = view(tester).key;
    callback(2);
    callback(3);
    await tester.pump();
    await drain(tester, () => gate.entered.contains(3), '同帧最后一次点击开始加载');
    expect(gate.entered, isNot(contains(2)));
    expect(view(tester).key, oldKey);
    expect(view(tester).page.chapterIndex, 1);
    latest.complete();
    await drain(tester, () => at(tester, 3), '同帧最后一次目标成功接管');
    expect(tester.takeException(), isNull);
  });

  transitionTest('EPUB冻结页图片存活到新帧接管后才释放', (tester) async {
    await fixture(tester, epub: true);
    await open(tester, _Paper.custom);
    await drain(
      tester,
      () => view(tester).inlineImages.isNotEmpty,
      'EPUB初始正文图片必须真实解码',
    );
    final before = view(tester);
    final oldImages = List<ui.Image>.of(before.inlineImages.values);
    final release = gate.hold(3);
    await begin(tester, _Entry.directory, 3);
    await drain(tester, () => gate.entered.contains(3), '含图旧页冻结');
    expect(view(tester).page, same(before.page));
    expect(view(tester).inlineImages.keys, before.inlineImages.keys);
    for (final image in oldImages) {
      expect(image.debugDisposed, isFalse);
      expect(view(tester).inlineImages.values, contains(same(image)));
    }
    await tester.pump(const Duration(milliseconds: 250));
    for (final image in oldImages) {
      expect(image.debugDisposed, isFalse);
    }
    release.complete();
    await drain(tester, () => at(tester, 3), '无图新章替换含图旧章');
    await tester.pump();
    await drain(
      tester,
      () => oldImages.every((image) => image.debugDisposed),
      '新帧接管后释放不再引用的旧EPUB图片',
    );
    expect(tester.takeException(), isNull);
  });

  transitionTest('背景路径切换保留旧帧引用，新帧后释放并可重新加载原路径', (tester) async {
    await fixture(tester);
    await open(tester, _Paper.custom);
    final oldImage = view(tester).backgroundImage!;
    final release = gate.hold(2);
    await begin(tester, _Entry.next, 2);
    await drain(tester, () => gate.entered.contains(2), '背景持有期间切章');
    final another = await tester.runAsync(
      () => File(p.join(root.path, 'another.png')).writeAsBytes(png),
    );
    await config.setBackgroundImagePath(another!.path);
    await tester.pump();
    expect(view(tester).backgroundImage, same(oldImage));
    expect(oldImage.debugDisposed, isFalse);
    release.complete();
    await drain(
      tester,
      () => at(tester, 2) && view(tester).backgroundImage != oldImage,
      '成功发布采用新路径背景',
    );
    await tester.pump();
    expect(oldImage.debugDisposed, isTrue);
    await config.setBackgroundImagePath(background.path);
    await drain(
      tester,
      () =>
          view(tester).config.backgroundImagePath == background.path &&
          view(tester).backgroundImage != null &&
          view(tester).backgroundImage != oldImage,
      '回切原路径仍能重新读取并解码',
    );
    expect(tester.takeException(), isNull);
  });

  transitionTest('缺失背景同路径恢复后可重试，成功图片随后跨章复用', (tester) async {
    await fixture(tester);
    await open(tester, _Paper.clean);
    final restored = File(p.join(root.path, 'restored.png'));
    await config.setBackgroundImagePath(restored.path);
    await tester.pump();
    final first = gate.hold(2);
    await begin(tester, _Entry.next, 2);
    await drain(tester, () => gate.entered.contains(2), '缺失图片章请求开始');
    first.complete();
    await drain(tester, () => at(tester, 2), '缺失图片不能卡住正文');
    expect(view(tester).backgroundImage, isNull);
    await tester.runAsync(() => restored.writeAsBytes(png));
    final second = gate.hold(3);
    await begin(tester, _Entry.next, 3);
    await drain(tester, () => gate.entered.contains(3), '恢复图片后的同路径重试');
    second.complete();
    await drain(
      tester,
      () => at(tester, 3) && view(tester).backgroundImage != null,
      '同路径失败未被永久缓存，文件恢复后成功解码',
    );
    final image = view(tester).backgroundImage;
    await begin(tester, _Entry.previous, 2);
    await drain(tester, () => at(tester, 2), '返回已读章继续复用成功图片');
    expect(view(tester).backgroundImage, same(image));
    expect(image!.debugDisposed, isFalse);
    expect(tester.takeException(), isNull);
  });

  transitionTest('冻结加载中退出一次释放背景及EPUB图片，迟到正文不再发布', (tester) async {
    await fixture(tester, epub: true);
    await open(tester, _Paper.custom);
    await drain(
      tester,
      () => view(tester).inlineImages.isNotEmpty,
      '退出前必须有真实EPUB图片',
    );
    final before = view(tester);
    final images = List<ui.Image>.of(before.inlineImages.values);
    final image = before.backgroundImage!;
    final release = gate.hold(3);
    await begin(tester, _Entry.directory, 3);
    await drain(tester, () => gate.entered.contains(3), '退出时目标章仍在等待');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(image.debugDisposed, isTrue);
    expect(images.every((image) => image.debugDisposed), isTrue);
    release.complete();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(ReadView), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
