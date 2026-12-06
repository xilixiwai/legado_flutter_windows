import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/reading_session_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/progress_write_queue.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/model/text_search_service.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/ui/reader/reading_session_controller.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

// Exercises the real ReadPage callbacks; only the speech engine and clock are
// controlled. Counts use fixture glyphs, independently of the session counter.
class _Speech extends TtsProvider {
  _Speech(super.db);
  List<String> spoken = [];
  int sentence = 0;
  bool playing = false;
  @override
  List<Map<String, dynamic>> get availableVoices => [
    {'name': 'fixture'},
  ];
  @override
  List<String> get sentences => spoken;
  @override
  int get currentSentenceIndex => sentence;
  @override
  bool get isPlaying => playing;
  @override
  bool get isPaused => false;
  @override
  TtsState get state => playing ? TtsState.playing : TtsState.stopped;
  @override
  Future<void> speakText(String text) async {
    spoken = text.split('\n').where((line) => line.isNotEmpty).toList();
    playing = true;
    sentence = 0;
    notifyListeners();
  }

  void seekLast() {
    sentence = spoken.length - 1;
    notifyListeners();
  }

  void pauseFixture() {
    playing = false;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    playing = false;
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  // Register the platform singleton outside individual FakeAsync test zones.
  final manager = windowManager;
  late Directory root;
  late String oldRoot;
  late bool oldPrivate;
  late AppDatabase db;
  late TempProgressManager progress;
  late BookshelfProvider shelf;
  late ReadConfigProvider config;
  late ReplaceRuleProvider rules;
  late _Speech speech;
  late ReadingSessionController session;
  late Book book;
  var now = 0;
  const bodies = ['甲乙丙丁戊己庚辛壬癸', '子丑寅卯辰巳午未申酉'];
  final longBody = List.filled(180, bodies[0]).join();

  setUp(() async {
    now = 0;
    expect(ProgressWriteQueue.pendingCount, 0);
    ProgressWriteQueue.resetForTesting();
    SharedPreferences.setMockInitialValues({
      'config_font_size': 20.0,
      'config_enable_indent': false,
      'config_enable_justify': false,
      'config_flip_style': 0,
    });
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
    root = await Directory.systemTemp.createTemp('reading-session-s2-');
    PathUtils.init(projectRoot: root.path);
    PathUtils.usePrivateStorage(false);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    progress = TempProgressManager.forTesting(
      p.join(root.path, 'progress.json'),
    );
    await progress.ensureLoaded();
    shelf = BookshelfProvider(db, tempProgress: progress);
    config = ReadConfigProvider();
    await config.load();
    rules = ReplaceRuleProvider(db);
    await rules.loadRules();
    speech = _Speech(db);
    session = ReadingSessionController(elapsedMilliseconds: () => now);
  });

  tearDown(() async {
    // All Futures originating in the widget's FakeAsync zone are drained by
    // flowTest while it can still pump. Awaiting the saved DAO/queue tails
    // again from this outer zone can leave their continuations suspended.
    expect(session.isActive, isFalse);
    expect(ProgressWriteQueue.pendingCount, 0);
    progress.resetForTesting();
    shelf.dispose();
    rules.dispose();
    speech.dispose();
    config.dispose();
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
    final files = await root.list(recursive: true).toList();
    for (final file in files.whereType<File>()) {
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (true) {
        try {
          await file.delete();
          break;
        } on FileSystemException catch (error) {
          if (error.osError?.errorCode != 32 ||
              DateTime.now().isAfter(deadline)) {
            rethrow;
          }
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      }
    }
    await root.delete(recursive: true);
  });

  Future<void> fixture({
    bool cold = false,
    bool epub = false,
    bool long = false,
    bool longSecond = false,
    String? firstBody,
  }) async {
    final contents = [
      firstBody ?? (long ? longBody : bodies[0]),
      longSecond ? List.filled(180, bodies[1]).join() : bodies[1],
    ];
    if (epub) {
      final archive = Archive()
        ..addFile(
          ArchiveFile.string(
            'META-INF/container.xml',
            '<container><rootfiles><rootfile full-path="content.opf"/></rootfiles></container>',
          ),
        )
        ..addFile(
          ArchiveFile.string('content.opf', '''
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>S2样本</dc:title></metadata>
<manifest><item id="a" href="a.xhtml" media-type="application/xhtml+xml"/>
<item id="b" href="b.xhtml" media-type="application/xhtml+xml"/></manifest>
<spine><itemref idref="a"/><itemref idref="b"/></spine></package>'''),
        );
      for (var i = 0; i < 2; i++) {
        archive.addFile(
          ArchiveFile.string(
            '${i == 0 ? 'a' : 'b'}.xhtml',
            '<html><body><p>${contents[i]}</p></body></html>',
          ),
        );
      }
      final file = await File(
        p.join(root.path, 'cold.epub'),
      ).writeAsBytes(ZipEncoder().encode(archive));
      book = Book(
        bookUrl: 'local://${file.path}',
        origin: 'local',
        name: 'S2 EPUB',
      );
    } else {
      final parts = [
        for (var i = 0; i < 2; i++) 'Chapter ${i + 1}\n${contents[i]}\n',
      ];
      final file = await File(
        p.join(root.path, 'sample.txt'),
      ).writeAsString(parts.join());
      book = Book(
        bookUrl: 'local://${file.path}',
        origin: 'local',
        name: 'S2 TXT',
        charset: 'UTF-8',
      );
      if (!cold) {
        final firstBytes = utf8.encode(parts[0]).length;
        await LocalBookReaderService(db).saveChaptersToDb(book.bookUrl, [
          ChapterInfo(title: 'Chapter 1', startByte: 0, endByte: firstBytes),
          ChapterInfo(
            title: 'Chapter 2',
            startByte: firstBytes,
            endByte: utf8.encode(parts.join()).length,
          ),
        ]);
      }
    }
    await BookDao(db).insertOrUpdateEntity(book);
    await shelf.loadBooks();
  }

  ReadView view(WidgetTester tester) => tester.widget(find.byType(ReadView));
  bool atChapter(WidgetTester tester, int index) =>
      find.byType(ReadView).evaluate().isNotEmpty &&
      view(tester).page.chapterIndex == index;
  Future<void> drain(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 500 && !ready(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(ready(), isTrue);
  }

  Future<void> finish(WidgetTester tester, Future<void> operation) async {
    var done = false;
    Object? error;
    operation.then<void>(
      (_) => done = true,
      onError: (Object e, StackTrace s) {
        error = e;
        done = true;
      },
    );
    await drain(tester, () => done);
    if (error != null) throw error!;
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 600);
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
          ChangeNotifierProvider<TtsProvider>.value(value: speech),
        ],
        child: MaterialApp(
          home: ReadPage(
            book: book,
            useIsolate: false,
            sessionForTesting: session,
          ),
        ),
      ),
    );
    await drain(
      tester,
      () => find.byType(ReadView).evaluate().isNotEmpty && session.isActive,
    );
    await tester.pump();
  }

  Future<ReaderDrawer> navigation(WidgetTester tester) async {
    view(tester).onSearch!('');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    return tester.widget(find.byType(ReaderDrawer));
  }

  void flowTest(String name, WidgetTesterCallback body) {
    testWidgets(name, (tester) async {
      try {
        await body(tester);
      } finally {
        if (find.byType(ReadView).evaluate().isNotEmpty) {
          await navigation(tester);
          await drain(tester, () {
            final panels = find.byType(ReaderDrawer);
            return panels.evaluate().isNotEmpty &&
                tester.widget<ReaderDrawer>(panels).chapterWordCounts.length >=
                    2;
          });
        }
        // Dispose while still in the test body, then advance existing drawer
        // and preload callbacks before Flutter checks pending timers.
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

  Future<void> event(WidgetTester tester, String name) async {
    expect(manager.hasListeners, isTrue);
    final reply = binding.defaultBinaryMessenger.handlePlatformMessage(
      'window_manager',
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('onEvent', {'eventName': name}),
      ),
      (_) {},
    );
    await tester.pump();
    await reply;
    await tester.pump();
  }

  flowTest('正常首屏、跨章首屏与返回已看内容分别计入且去重', (tester) async {
    await tester.runAsync(() => fixture());
    await open(tester);
    expect(session.pendingWords, 10);
    (await navigation(tester)).onChapterTap(1);
    await drain(tester, () => atChapter(tester, 1));
    await tester.pump();
    expect(session.pendingWords, 20);
    (await navigation(tester)).onChapterTap(0);
    await drain(tester, () => atChapter(tester, 0));
    await tester.pump();
    expect(session.pendingWords, 20);
  });

  for (final epub in [false, true]) {
    flowTest('${epub ? 'EPUB无目录worker' : 'TXT快速'}冷开首屏即统计', (tester) async {
      await tester.runAsync(() => fixture(cold: true, epub: epub));
      await open(tester);
      expect(session.pendingWords, greaterThanOrEqualTo(10));
      now = 350;
      await tester.pumpWidget(const SizedBox.shrink());
      await finish(tester, ReadingSessionDao.waitForPendingWrites(db));
      final stats = await tester.runAsync(
        () => ReadingSessionDao(db).getTotalStats(),
      );
      expect(stats!['wordsRead'], greaterThanOrEqualTo(10));
      expect(stats['durationMs'], 350);
    });
  }

  flowTest('同页进度滑块、回看和纯重排不重计，搜索新页计字', (tester) async {
    await tester.runAsync(() => fixture(long: true));
    await open(tester);
    final first = session.pendingWords;
    expect(first, greaterThan(0));
    view(tester).onToggleMenu!();
    await tester.pump();
    final slider = tester.widget<Slider>(find.byType(Slider).first);
    slider.onChanged!(slider.value);
    slider.onChanged!(slider.value);
    await tester.pump();
    expect(session.pendingWords, first);
    view(tester).onToggleMenu!();
    await tester.pump();
    await finish(tester, Future.sync(() => view(tester).onNextPage!()));
    await tester.pump();
    final second = session.pendingWords;
    expect(second, greaterThan(first));
    await finish(tester, Future.sync(() => view(tester).onPreviousPage!()));
    await tester.pump();
    expect(session.pendingWords, second);
    tester.view.physicalSize = const Size(760, 600);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(session.pendingWords, second);
    final drawer = await navigation(tester);
    drawer.onSearchHitTap!(
      const SearchHit(
        chapterIndex: 0,
        chapterTitle: 'Chapter 1',
        startOffset: 1500,
        endOffset: 1501,
        matchedText: '甲',
        contextPreview: '甲',
      ),
      '甲',
    );
    await tester.pump();
    await tester.pump();
    expect(view(tester).page.pageIndex, greaterThan(1));
    expect(session.pendingWords, greaterThan(second));
    final afterSearch = session.pendingWords;
    final repeated = await navigation(tester);
    repeated.onSearchHitTap!(
      const SearchHit(
        chapterIndex: 0,
        chapterTitle: 'Chapter 1',
        startOffset: 1500,
        endOffset: 1501,
        matchedText: '甲',
        contextPreview: '甲',
      ),
      '甲',
    );
    await tester.pump();
    expect(session.pendingWords, afterSearch);
  });

  flowTest('跨章搜索只计最终目标页，不计加载中的默认首屏', (tester) async {
    await tester.runAsync(() => fixture(longSecond: true));
    await open(tester);
    final first = session.pendingWords;
    expect(first, 10);
    (await navigation(tester)).onSearchHitTap!(
      const SearchHit(
        chapterIndex: 1,
        chapterTitle: 'Chapter 2',
        startOffset: 1500,
        endOffset: 1501,
        matchedText: '子',
        contextPreview: '子',
      ),
      '子',
    );
    await drain(
      tester,
      () => atChapter(tester, 1) && view(tester).page.pageIndex > 1,
    );
    await tester.pump();
    final target = view(tester).page;
    final expected = target.pageText.runes
        .where(bodies[1].runes.contains)
        .length;
    expect(expected, greaterThan(0));
    expect(session.pendingWords - first, expected);
  });

  flowTest('生成缩进不计字，切换缩进重排不重计，真实全角字符保留', (tester) async {
    await tester.runAsync(() async {
      await config.updateGlobalConfig(
        config.globalConfig.copyWith(enableIndent: true),
      );
      await fixture(firstBody: '甲乙　丙丁戊己庚辛壬癸');
    });
    await open(tester);
    expect(
      view(tester).page.lines.any((line) => line.plainText.startsWith('　　')),
      isTrue,
    );
    expect(session.pendingWords, 11);
    for (final enableIndent in [false, true]) {
      final before = view(tester).page;
      await finish(
        tester,
        config.updateGlobalConfig(
          config.globalConfig.copyWith(enableIndent: enableIndent),
        ),
      );
      await drain(tester, () => !identical(view(tester).page, before));
      await tester.pump();
      expect(session.pendingWords, 11);
    }
  });

  flowTest('后台未读章首屏由同页TTS激活后立即计字', (tester) async {
    await tester.runAsync(() => fixture());
    await open(tester);
    expect(session.pendingWords, 10);
    await event(tester, 'blur');
    (await navigation(tester)).onChapterTap(1);
    await drain(tester, () => atChapter(tester, 1));
    await tester.pump();
    expect(session.pendingWords, 10);
    final pageIndex = view(tester).page.pageIndex;
    view(tester).onToggleMenu!();
    await tester.pump();
    await tester.tap(find.text('朗读'));
    await drain(tester, () => speech.playing);
    await tester.pump();
    expect(view(tester).page.pageIndex, pageIndex);
    expect(session.pendingWords, 20);
  });

  flowTest('生命周期与窗口失焦/最小化暂停，后台TTS跟页计时计字', (tester) async {
    await tester.runAsync(() => fixture(long: true));
    await open(tester);
    final first = session.pendingWords;
    now = 100;
    await event(tester, 'blur');
    now = 10100;
    await event(tester, 'focus');
    now = 10200;
    await event(tester, 'minimize');
    now = 20200;
    await event(tester, 'restore');
    now = 20300;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    now = 30300;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    view(tester).onToggleMenu!();
    await tester.pump();
    await tester.tap(find.text('朗读'));
    await drain(tester, () => speech.playing);
    now = 30400;
    await event(tester, 'blur');
    speech.seekLast();
    await tester.pump();
    expect(view(tester).page.pageIndex, greaterThan(0));
    expect(session.pendingWords, greaterThan(first));
    now = 32400;
    speech.pauseFixture();
    now = 42400;
    await tester.pumpWidget(const SizedBox.shrink());
    await finish(tester, ReadingSessionDao.waitForPendingWrites(db));
    final stats = await tester.runAsync(
      () => ReadingSessionDao(db).getTotalStats(),
    );
    expect(stats!['durationMs'], 2400);
  });
}
