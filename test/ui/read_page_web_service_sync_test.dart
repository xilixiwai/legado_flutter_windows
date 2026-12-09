import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    hide Book, Bookmark;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/bookmark.dart';
import 'package:legado_windows/data/entities/book_source.dart' as source;
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/book_content.dart';
import 'package:legado_windows/model/progress_write_queue.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/model/text_search_service.dart';
import 'package:legado_windows/model/web_service_book_binding.dart';
import 'package:legado_windows/model/web_service_import_service.dart';
import 'package:legado_windows/model/web_service_reader_service.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/reading_stats_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/page_entities/page_flip_style.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/ui/reader/widgets/reader_chrome.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:legado_windows/utils/window_utils.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import '../helpers/reader_lifecycle.dart';

// Use a real loopback transport instead of a production injection seam. No
// request in this fixture names an external host or a user's Android device.
class _LoopbackHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)
        ..idleTimeout = Duration.zero
        ..findProxy = (_) => 'DIRECT';
}

class _Phone {
  late HttpServer server;
  final requests = <({String path, Map<String, String> query})>[];
  final writes = <Map<String, dynamic>>[];
  WebServiceBookProgress? progress;
  Completer<void>? probeGate;
  Completer<void>? writeGate;
  bool offline = false;

  String get url => 'http://127.0.0.1:${server.port}';

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) => unawaited(_respond(request)));
  }

  Future<void> _respond(HttpRequest request) async {
    requests.add((path: request.uri.path, query: request.uri.queryParameters));
    try {
      Object payload = <String, dynamic>{'isSuccess': true};
      if (request.uri.path == '/getBookshelf') {
        await probeGate?.future;
        payload = {
          'isSuccess': !offline,
          'data': [
            if (progress case final value?)
              {
                'bookUrl': _ReaderFixture.remoteUrl,
                'name': '安卓同步契约样本',
                'author': '离线作者',
                ...value.toRemoteJson(),
              },
          ],
        };
      } else if (request.uri.path == '/saveBookProgress') {
        final text = await utf8.decoder.bind(request).join();
        writes.add((jsonDecode(text) as Map).cast<String, dynamic>());
        await writeGate?.future;
      } else {
        // Every TOC/body is planted in its real scoped DAO cache. A fallback
        // HTTP read is observable and cannot silently manufacture test data.
        payload = {'isSuccess': false, 'errorMsg': 'not cached on phone'};
      }
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(payload));
      await request.response.close();
    } on HttpException {
      // The short progress lookup/flush is allowed to cancel this response.
    } on SocketException {
      // Closing a bounded lookup can disconnect before a held response ends.
    }
  }

  void release() {
    for (final gate in [probeGate, writeGate]) {
      if (gate != null && !gate.isCompleted) gate.complete();
    }
  }

  Future<void> close() async {
    release();
    await server.close(force: true);
  }
}

// ReadPage observes a real ChangeNotifier and the same public TTS state
// contract. Completion and sentence callbacks cross an asynchronous boundary,
// so the stub cannot hide listener ordering with synchronous completion.
class _ScriptedTts extends TtsProvider {
  _ScriptedTts(super.database);

  TtsState _scriptedState = TtsState.stopped;
  List<String> _scriptedSentences = const [];
  int _scriptedIndex = 0;
  bool _naturalCompletion = false;

  @override
  TtsState get state => _scriptedState;
  @override
  bool get isPlaying => state == TtsState.playing;
  @override
  bool get isPaused => state == TtsState.paused;
  @override
  bool get isPreparing => false;
  @override
  bool get ttsCompletedNaturally => _naturalCompletion;
  @override
  List<String> get sentences => _scriptedSentences;
  @override
  int get currentSentenceIndex => _scriptedIndex;

  @override
  Future<void> speakText(String text) async {
    await Future<void>.delayed(Duration.zero);
    _scriptedSentences = text
        .split('\n')
        .where((s) => s.trim().isNotEmpty)
        .toList();
    _scriptedIndex = 0;
    _naturalCompletion = false;
    _scriptedState = TtsState.playing;
    notifyListeners();
  }

  Future<void> advanceToLastSentence() async {
    await Future<void>.delayed(Duration.zero);
    _scriptedIndex = _scriptedSentences.length - 1;
    notifyListeners();
  }

  Future<void> completeChapter() async {
    await Future<void>.delayed(Duration.zero);
    _naturalCompletion = true;
    _scriptedState = TtsState.stopped;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    await Future<void>.delayed(Duration.zero);
    _naturalCompletion = false;
    _scriptedState = TtsState.stopped;
    notifyListeners();
  }
}

class _ReaderFixture {
  static const remoteUrl = '/storage/emulated/0/Books/同步😀样本.txt';
  static const loadingKey = ValueKey('reader-chapter-loading');
  final phone = _Phone();
  final navigator = GlobalKey<NavigatorState>();
  late Directory directory;
  late String previousRoot;
  late bool previousPrivate;
  late AppDatabase database;
  late TempProgressManager temporaryProgress;
  late BookshelfProvider shelf;
  late ReadConfigProvider config;
  late ReplaceRuleProvider rules;
  late BookmarkProvider bookmarks;
  late ReadingStatsProvider stats;
  late _ScriptedTts tts;
  late Book book;
  late WebServiceBookBinding binding;
  late List<BookChapter> chapters;
  bool serviceDirectory = true;
  final heldLoads = <int, Completer<void>>{};
  final enteredLoads = <int>[];

  Future<void> prepare({
    WebServiceBookProgress? pending,
    WebServiceBookProgress? remote,
    bool imported = false,
    bool offline = false,
    int localChapter = 1,
    int localPage = 0,
    int localTime = 100,
    bool holdProbe = false,
    bool serviceDirectory = true,
  }) async {
    this.serviceDirectory = serviceDirectory;
    previousRoot = PathUtils.projectRoot;
    previousPrivate = PathUtils.isUsingPrivateStorage;
    directory = await Directory.systemTemp.createTemp('read-web-sync-');
    PathUtils.init(projectRoot: directory.path);
    PathUtils.usePrivateStorage(false);
    await phone.start();
    phone.progress = remote;
    phone.offline = offline;
    if (holdProbe) phone.probeGate = Completer<void>();
    database = AppDatabase.forTesting(NativeDatabase.memory());
    temporaryProgress = TempProgressManager.forTesting(
      '${directory.path}/progress.json',
    );
    await temporaryProgress.ensureLoaded();
    final bookUrl = WebServiceBookBinding.localBookUrl(phone.url, remoteUrl);
    book = Book(
      bookUrl: bookUrl,
      origin: WebServiceBookBinding.localOrigin,
      name: '安卓同步契约样本',
      author: '离线作者',
      durChapterIndex: localChapter,
      durChapterPos: localPage,
      durChapterTime: localTime,
    );
    if (imported) {
      final importedProgress = pending!;
      await WebServiceImportService(database).importBooks(
        [
          book.copyWith(
            bookUrl: remoteUrl,
            origin: 'loc_book',
            durChapterIndex: importedProgress.chapterIndex,
            durChapterPos: importedProgress.charPos,
            durChapterTime: importedProgress.durChapterTime,
            durChapterTitle: importedProgress.chapterTitle,
          ),
        ],
        const [],
        serverUrl: phone.url,
      );
      book = (await BookDao(database).getBookEntityByUrl(bookUrl))!;
    } else {
      await BookDao(database).insertOrUpdateEntity(book);
      await WebServiceReaderService.bindBook(
        CacheDao(database),
        bookUrl: bookUrl,
        serverUrl: phone.url,
        remoteBookUrl: remoteUrl,
        name: book.name,
        author: book.author,
        remoteOrigin: 'loc_book',
        pendingRemoteProgress: pending,
      );
    }
    binding = (await WebServiceReaderService.getBinding(
      CacheDao(database),
      bookUrl,
    ))!;
    chapters = [
      for (final item in [
        (2, '第一卷', true),
        (9, '第九章 山海', false),
        (15, '第二卷', true),
        (18, '第十八章 星空', false),
        (31, '第三十一章 归途', false),
      ])
        BookChapter(
          bookUrl: bookUrl,
          baseUrl: remoteUrl,
          url: 'phone-chapter/${item.$1}',
          title: item.$2,
          index: item.$1,
          isVolume: item.$3,
        ),
    ];
    final cache = CacheDao(database);
    if (serviceDirectory) {
      await WebServiceReaderService.saveCachedChapters(
        cache,
        bookUrl: bookUrl,
        chapters: chapters,
        binding: binding,
      );
    } else {
      await cache.saveCache(
        BookChapterListService.tocCacheKey(bookUrl),
        jsonEncode(chapters.map((chapter) => chapter.toJson()).toList()),
        0,
      );
    }
    for (final chapter in chapters.where((chapter) => !chapter.isVolume)) {
      final content = [
        for (var i = 0; i < 140; i++)
          '第${chapter.index}章第$i段😀，山海与星辰伴随这段测试正文。每段拥有独立编号，便于核对字符位置。',
      ].join('\n');
      await cache.saveCache(
        serviceDirectory
            ? WebServiceReaderService.contentCacheKey(
                bookUrl: bookUrl,
                chapterUrl: chapter.url,
                serverUrl: phone.url,
                remoteBookUrl: remoteUrl,
                remoteChapterIndex: chapter.remoteChapterIndex,
              )
            : BookContentService.contentCacheKey(bookUrl, chapter.url),
        content,
        0,
      );
    }
    shelf = BookshelfProvider(database, tempProgress: temporaryProgress);
    await shelf.loadBooks();
    config = ReadConfigProvider();
    await config.load();
    await config.updateGlobalConfig(
      const ReadConfig(
        fontSize: 20,
        pagePaddingHorizontal: 20,
        pagePaddingVertical: 20,
        enableIndent: false,
        enableJustify: false,
        preloadCount: 0,
        flipStyle: PageFlipStyle.scroll,
      ),
    );
    rules = ReplaceRuleProvider(database);
    await rules.loadRules();
    bookmarks = BookmarkProvider(database);
    stats = ReadingStatsProvider(database);
    tts = _ScriptedTts(database);
  }

  Future<void> open(WidgetTester tester, {bool waitForReady = true}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(700, 600);
    await tester.binding.setSurfaceSize(const Size(700, 600));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database),
          ChangeNotifierProvider<BookshelfProvider>.value(value: shelf),
          ChangeNotifierProvider<ReadConfigProvider>.value(value: config),
          ChangeNotifierProvider<ReplaceRuleProvider>.value(value: rules),
          ChangeNotifierProvider<BookmarkProvider>.value(value: bookmarks),
          ChangeNotifierProvider<ReadingStatsProvider>.value(value: stats),
          ChangeNotifierProvider<TtsProvider>.value(value: tts),
        ],
        child: MaterialApp(
          navigatorKey: navigator,
          theme: AppTheme.light(),
          home: const Scaffold(body: Text('返回书架')),
        ),
      ),
    );
    unawaited(
      navigator.currentState!.push<void>(
        MaterialPageRoute(
          builder: (_) => ReadPage(
            book: book,
            source: serviceDirectory
                ? null
                : const source.BookSource(
                    bookSourceUrl: 'https://ordinary-cache.invalid',
                    bookSourceName: '普通书源缓存回退',
                  ),
            useIsolate: false,
            beforeChapterContentLoadForTesting: (index) async {
              enteredLoads.add(index);
              await heldLoads[index]?.future;
            },
          ),
        ),
      ),
    );
    await tester.pump();
    if (waitForReady) await waitReady(tester);
  }

  bool ready(WidgetTester tester, [int? chapter]) =>
      find.byType(ReadView).evaluate().length == 1 &&
      find.byKey(loadingKey).evaluate().isEmpty &&
      (chapter == null || view(tester).page.chapterIndex == chapter);

  ReadView view(WidgetTester tester) =>
      tester.widget<ReadView>(find.byType(ReadView));

  Future<void> waitReady(WidgetTester tester, [int? chapter]) =>
      _drain(tester, () => ready(tester, chapter), '绑定服务的真实缓存正文应完成分页');

  Future<ReaderBottomToolbar> toolbar(WidgetTester tester) async {
    if (find.byType(ReaderBottomToolbar).evaluate().isEmpty) {
      view(tester).onToggleMenu!();
      await tester.pump();
    }
    return tester.widget<ReaderBottomToolbar>(find.byType(ReaderBottomToolbar));
  }

  Future<ReaderDrawer> drawer(WidgetTester tester) async {
    (await toolbar(tester)).onDirectory();
    await tester.pump();
    return tester.widget<ReaderDrawer>(find.byType(ReaderDrawer));
  }

  Future<void> jumpChapter(WidgetTester tester, int chapter) async {
    (await drawer(tester)).onChapterTap(chapter);
    await tester.pump();
    await waitReady(tester, chapter);
  }

  Future<void> expectWrite(
    WidgetTester tester,
    int oldCount, {
    int? rawIndex,
  }) async {
    await tester.pump(const Duration(milliseconds: 650));
    await _drain(tester, () => phone.writes.length > oldCount, '用户导航必须上报稳定显示页');
    final current = view(tester);
    final write = phone.writes.last;
    expect(
      write['durChapterIndex'],
      rawIndex ?? chapters[current.page.chapterIndex].index,
    );
    expect(write['durChapterPos'], current.pageStartOffset);
    expect(write['durChapterTitle'], chapters[current.page.chapterIndex].title);
    expect(write['name'], book.name);
    expect(write['author'], book.author);
    expect(write['durChapterTime'], isA<int>());
    expect(write['durChapterTime'] as int, greaterThan(0));
    await _ioTicks(tester);
  }

  String serviceContentKey(int index) =>
      WebServiceReaderService.contentCacheKey(
        bookUrl: book.bookUrl,
        chapterUrl: chapters[index].url,
        serverUrl: phone.url,
        remoteBookUrl: remoteUrl,
        remoteChapterIndex: chapters[index].remoteChapterIndex,
      );

  Future<void> close(WidgetTester tester) async {
    for (final gate in heldLoads.values) {
      if (!gate.isCompleted) gate.complete();
    }
    phone.release();
    try {
      await tester.pumpWidget(const SizedBox.shrink());
      // Drawer initial scroll and deferred native-reader cleanup both run after
      // unmount; advance their clocks before disposing their dependencies.
      await tester.pump(const Duration(milliseconds: 200));
      await pumpReaderTestTask(
        tester,
        ProgressWriteQueue.flush(),
        '退出进度队列必须排空',
      );
      await pumpReaderTestTask(
        tester,
        temporaryProgress.persistNow(),
        '临时阅读进度必须落盘',
      );
      await flushReaderTestSession(tester, database);
    } finally {
      shelf.dispose();
      config.dispose();
      rules.dispose();
      bookmarks.dispose();
      stats.dispose();
      tts.dispose();
      await tester.pump(Duration.zero);
      await closeReaderTestDatabase(tester, database);
      await tester.runAsync(phone.close);
      temporaryProgress.resetForTesting();
      expect(ProgressWriteQueue.pendingCount, 0);
      PathUtils.init(projectRoot: previousRoot);
      PathUtils.usePrivateStorage(previousPrivate);
      // Only this fixture's freshly created directory is removed.
      final resolvedDirectory = await tester.runAsync(
        directory.resolveSymbolicLinks,
      );
      final resolvedTemp = await tester.runAsync(
        Directory.systemTemp.resolveSymbolicLinks,
      );
      expect(p.isWithin(resolvedTemp!, resolvedDirectory!), isTrue);
      await tester.runAsync(() => directory.delete(recursive: true));
      await tester.binding.setSurfaceSize(null);
      tester.view.reset();
    }
  }
}

Future<void> _drain(
  WidgetTester tester,
  bool Function() predicate,
  String reason,
) async {
  for (var i = 0; i < 400 && !predicate(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(predicate(), isTrue, reason: reason);
}

Future<void> _ioTicks(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
  }
}

void _expectCharacterPage(ReadView view, int characterOffset) {
  expect(view.pageStartOffset, lessThanOrEqualTo(characterOffset));
  expect(view.page.pageIndex, greaterThan(0), reason: 'UTF-16字符位置不能误作桌面页码');
  final next = view.nextPage;
  if (next != null && next.chapterIndex == view.page.chapterIndex) {
    expect(next.startOffset, greaterThan(characterOffset));
  }
}

void _loopbackTestWidgets(String description, WidgetTesterCallback callback) {
  testWidgets(description, (tester) async {
    await HttpOverrides.runWithHttpOverrides(
      () => callback(tester),
      _LoopbackHttpOverrides(),
    );
  });
}

void main() {
  final testBinding = TestWidgetsFlutterBinding.ensureInitialized();
  // WindowManager is a singleton; do not first create it in a test FakeAsync.
  final manager = windowManager;

  setUp(() {
    expect(manager, same(windowManager));
    expect(ProgressWriteQueue.pendingCount, 0);
    ProgressWriteQueue.resetForTesting();
    WindowUtils.resetWebServiceProgressSyncForTesting();
    SharedPreferences.setMockInitialValues({});
    testBinding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (call) async =>
          call.method == 'getLanguages' || call.method == 'getVoices'
          ? <dynamic>[]
          : 1,
    );
    testBinding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (call) async => call.method == 'isFocused',
    );
  });

  tearDown(() {
    WindowUtils.resetWebServiceProgressSyncForTesting();
    testBinding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      null,
    );
    testBinding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      null,
    );
  });

  _loopbackTestWidgets(
    'Option A newer phone progress maps raw chapter and UTF-16 page, consumes pending, and never echoes restoration or resize',
    (tester) async {
      final fixture = _ReaderFixture();
      await tester.runAsync(
        () => fixture.prepare(
          pending: const WebServiceBookProgress(
            chapterIndex: 9,
            charPos: 300,
            durChapterTime: 150,
            chapterTitle: '第九章 山海',
          ),
          remote: const WebServiceBookProgress(
            chapterIndex: 18,
            charPos: 4000,
            durChapterTime: 200,
            chapterTitle: '第十八章 星空',
          ),
        ),
      );
      try {
        final firstLayoutGate = fixture.heldLoads[3] = Completer<void>();
        await fixture.open(tester, waitForReady: false);
        await _drain(
          tester,
          () => fixture.enteredLoads.contains(3),
          '远程位置已选中，首次排版仍等待正文',
        );
        expect(find.text('已同步手机端进度'), findsNothing, reason: '加载成功前不能提前声称已同步');
        final retained = await tester.runAsync(
          () => WebServiceReaderService.getBinding(
            CacheDao(fixture.database),
            fixture.book.bookUrl,
          ),
        );
        expect(
          retained!.pendingRemoteProgress,
          isNotNull,
          reason: '排版成功前保留导入的pending',
        );
        firstLayoutGate.complete();
        await fixture.waitReady(tester, 3);
        await _drain(
          tester,
          () => find.text('已同步手机端进度').evaluate().isNotEmpty,
          '成功显示手机进度后应给出轻提示',
        );
        expect(
          fixture.view(tester).page.chapterIndex,
          3,
          reason: 'Android原始18映射到显示索引3，卷标题不参与正文',
        );
        _expectCharacterPage(fixture.view(tester), 4000);
        await _ioTicks(tester);
        final consumed = await tester.runAsync(
          () => WebServiceReaderService.getBinding(
            CacheDao(fixture.database),
            fixture.book.bookUrl,
          ),
        );
        expect(consumed!.pendingRemoteProgress, isNull);
        await tester.pump(const Duration(seconds: 3));
        expect(fixture.phone.writes, isEmpty, reason: '初始恢复不能反向回写手机');
        final originalPageWidth = fixture.view(tester).page.pageWidth;
        tester.view.physicalSize = const Size(850, 700);
        await tester.binding.setSurfaceSize(const Size(850, 700));
        // Layout schedules the debounce; only the following clock advance can
        // execute it. A ready old page alone does not prove resize completed.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await fixture.waitReady(tester, 3);
        expect(fixture.view(tester).page.pageWidth, isNot(originalPageWidth));
        await tester.pump(const Duration(seconds: 3));
        expect(fixture.phone.writes, isEmpty, reason: '窗口重排不能反向回写手机');
        expect(tester.takeException(), isNull);
      } finally {
        await fixture.close(tester);
      }
    },
  );

  _loopbackTestWidgets(
    'imported pending at the same timestamp restores raw chapter and character page while the phone is offline',
    (tester) async {
      final fixture = _ReaderFixture();
      const pending = WebServiceBookProgress(
        chapterIndex: 18,
        charPos: 4000,
        durChapterTime: 200,
        chapterTitle: '第十八章 星空',
      );
      await tester.runAsync(
        () => fixture.prepare(pending: pending, imported: true, offline: true),
      );
      try {
        expect(fixture.book.durChapterIndex, 18);
        expect(fixture.book.durChapterTime, pending.durChapterTime);
        expect(fixture.book.durChapterPos, 0);
        await fixture.open(tester);
        expect(fixture.view(tester).page.chapterIndex, 3);
        _expectCharacterPage(fixture.view(tester), pending.charPos);
        await _ioTicks(tester);
        final consumed = await tester.runAsync(
          () => WebServiceReaderService.getBinding(
            CacheDao(fixture.database),
            fixture.book.bookUrl,
          ),
        );
        expect(consumed!.pendingRemoteProgress, isNull);
        await tester.pump(const Duration(seconds: 3));
        expect(fixture.phone.writes, isEmpty);
        expect(
          fixture.phone.requests.where(
            (request) => request.path == '/getBookContent',
          ),
          isEmpty,
          reason: '绑定离线缓存应使用原始远程身份命中',
        );
        expect(tester.takeException(), isNull);
      } finally {
        await fixture.close(tester);
      }
    },
  );

  _loopbackTestWidgets(
    'short phone lookup timeout fails open to the local page without a write or success hint',
    (tester) async {
      final fixture = _ReaderFixture();
      await tester.runAsync(
        () => fixture.prepare(localPage: 2, localTime: 500, holdProbe: true),
      );
      try {
        await fixture.open(tester, waitForReady: false);
        await _drain(
          tester,
          () => fixture.phone.requests.any(
            (request) => request.path == '/getBookshelf',
          ),
          '短探测应已发出回环请求',
        );
        expect(fixture.ready(tester), isFalse);
        await tester.pump(const Duration(milliseconds: 1201));
        await fixture.waitReady(tester, 1);
        expect(fixture.view(tester).page.pageIndex, 2);
        expect(find.text('已同步手机端进度'), findsNothing);
        await tester.pump(const Duration(seconds: 3));
        expect(fixture.phone.writes, isEmpty);
        expect(tester.takeException(), isNull);
      } finally {
        await fixture.close(tester);
      }
    },
  );

  _loopbackTestWidgets(
    'an older imported pending snapshot cannot replace newer desktop progress',
    (tester) async {
      final fixture = _ReaderFixture();
      await tester.runAsync(
        () => fixture.prepare(
          localPage: 2,
          localTime: 500,
          pending: const WebServiceBookProgress(
            chapterIndex: 18,
            charPos: 4000,
            durChapterTime: 200,
            chapterTitle: '第十八章 星空',
          ),
          offline: true,
        ),
      );
      try {
        await fixture.open(tester);
        expect(fixture.view(tester).page.chapterIndex, 1);
        expect(fixture.view(tester).page.pageIndex, 2);
        await _ioTicks(tester);
        final consumed = await tester.runAsync(
          () => WebServiceReaderService.getBinding(
            CacheDao(fixture.database),
            fixture.book.bookUrl,
          ),
        );
        expect(consumed!.pendingRemoteProgress, isNull);
        expect(find.text('已同步手机端进度'), findsNothing);
        await tester.pump(const Duration(seconds: 3));
        expect(fixture.phone.writes, isEmpty);
        expect(tester.takeException(), isNull);
      } finally {
        await fixture.close(tester);
      }
    },
  );

  _loopbackTestWidgets(
    'missing offline body retains pending characters without a success hint until a real body loads',
    (tester) async {
      final fixture = _ReaderFixture();
      const pending = WebServiceBookProgress(
        chapterIndex: 18,
        charPos: 4000,
        durChapterTime: 200,
        chapterTitle: '第十八章 星空',
      );
      await tester.runAsync(
        () => fixture.prepare(pending: pending, imported: true, offline: true),
      );
      try {
        final cache = CacheDao(fixture.database);
        final key = fixture.serviceContentKey(3);
        final body = await tester.runAsync(() => cache.getCacheValue(key));
        expect(body, isNotEmpty);
        await tester.runAsync(() => cache.deleteCache(key));
        await fixture.open(tester);
        await _ioTicks(tester);
        await tester.pump(const Duration(milliseconds: 400));
        expect(fixture.view(tester).page.chapterIndex, 3);
        expect(find.text('已同步手机端进度'), findsNothing);
        final retained = await tester.runAsync(
          () => WebServiceReaderService.getBinding(cache, fixture.book.bookUrl),
        );
        expect(
          retained!.pendingRemoteProgress,
          pending,
          reason: '仅标题页不代表正文加载成功，不能消费字符坐标',
        );
        expect(fixture.phone.writes, isEmpty);

        // A missing body must not advance local time on exit, otherwise the
        // next open would consider its retained phone characters stale.
        await fixture.navigator.currentState!.maybePop();
        await tester.pump();
        await _drain(
          tester,
          () => find.byType(ReadPage).evaluate().isEmpty,
          '正文缺失时也应正常返回',
        );
        await pumpReaderTestTask(
          tester,
          ProgressWriteQueue.flush(),
          '空正文退出不应改写本地进度',
        );
        await flushReaderTestSession(tester, fixture.database);
        final unchanged = await tester.runAsync(
          () => BookDao(
            fixture.database,
          ).getBookEntityByUrl(fixture.book.bookUrl),
        );
        expect(unchanged!.durChapterTime, pending.durChapterTime);
        expect(unchanged.durChapterIndex, pending.chapterIndex);
        expect(unchanged.durChapterPos, 0);
        await tester.runAsync(() => cache.saveCache(key, body!, 0));
        await fixture.open(tester);
        await _drain(
          tester,
          () =>
              fixture.ready(tester, 3) &&
              fixture.view(tester).page.pageIndex > 0,
          '重开必须实际完成正文分页与字符定位',
        );
        _expectCharacterPage(fixture.view(tester), pending.charPos);
        await _ioTicks(tester);
        // Complete MaterialPageRoute's SnackBar Hero transition before counting
        // widgets; the flight can hold a second copy of the same single hint.
        await tester.pump(const Duration(milliseconds: 400));
        final consumed = await tester.runAsync(
          () => WebServiceReaderService.getBinding(cache, fixture.book.bookUrl),
        );
        expect(consumed!.pendingRemoteProgress, isNull);
        expect(find.text('已同步手机端进度'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await fixture.close(tester);
      }
    },
  );

  _loopbackTestWidgets(
    'real full-text search reads scoped phone bodies without a source and reports the selected hit',
    (tester) async {
      final fixture = _ReaderFixture();
      await tester.runAsync(() => fixture.prepare(offline: true));
      try {
        await fixture.open(tester);
        final drawer = await fixture.drawer(tester);
        final hits = <SearchHit>[];
        var done = false;
        await pumpReaderTestTask(
          tester,
          drawer.onSearchIncremental!(
            '第18章第80段😀',
            hits.addAll,
            () => done = true,
            () => false,
          ),
          '绑定书籍的真实全文搜索必须完成',
        );
        expect(done, isTrue);
        expect(hits, hasLength(1));
        expect(hits.single.chapterIndex, 3);
        expect(hits.single.startOffset, greaterThan(3000));
        drawer.onSearchHitTap!(hits.single, '第18章第80段😀');
        await tester.pump();
        await fixture.waitReady(tester, 3);
        _expectCharacterPage(fixture.view(tester), hits.single.startOffset);
        await fixture.expectWrite(tester, 0, rawIndex: 18);
        expect(
          fixture.phone.requests.where((r) => r.path == '/getBookContent'),
          isEmpty,
        );
        expect(tester.takeException(), isNull);
      } finally {
        await fixture.close(tester);
      }
    },
  );

  _loopbackTestWidgets(
    'normal turns, scroll boundary preview, chapter controls and directory keep original remote indices and page offsets',
    (tester) async {
      final fixture = _ReaderFixture();
      await tester.runAsync(fixture.prepare);
      try {
        await fixture.open(tester);
        expect(fixture.phone.writes, isEmpty);
        var count = fixture.phone.writes.length;
        await Future<void>.sync(() => fixture.view(tester).onNextPage!());
        await tester.pump();
        expect(fixture.view(tester).page.pageIndex, 1);
        await fixture.expectWrite(tester, count, rawIndex: 9);
        count = fixture.phone.writes.length;
        await Future<void>.sync(() => fixture.view(tester).onPreviousPage!());
        await tester.pump();
        await fixture.expectWrite(tester, count, rawIndex: 9);

        (await fixture.toolbar(tester)).onProgress(1);
        await tester.pump();
        final lastPage = fixture.view(tester).page.pageIndex;
        expect(lastPage, greaterThan(5));
        // Close the toolbar before exercising the same callback used after a
        // boundary animation; the scroll resolver reads real scoped content.
        fixture.view(tester).onToggleMenu!();
        await tester.pump();
        await pumpReaderTestTask(
          tester,
          fixture.view(tester).resolveNextBoundaryPage!().then<void>((_) {}),
          '跨章预览应完成',
        );
        count = fixture.phone.writes.length;
        await pumpReaderTestTask(
          tester,
          Future<void>.sync(() => fixture.view(tester).onNextPage!()),
          '边界翻页应提交下一章',
        );
        await fixture.waitReady(tester, 3);
        await fixture.expectWrite(tester, count, rawIndex: 18);

        count = fixture.phone.writes.length;
        (await fixture.toolbar(tester)).onNext!();
        await tester.pump();
        await fixture.waitReady(tester, 4);
        await fixture.expectWrite(tester, count, rawIndex: 31);
        count = fixture.phone.writes.length;
        await fixture.jumpChapter(tester, 1);
        await fixture.expectWrite(tester, count, rawIndex: 9);
        expect(tester.takeException(), isNull);
      } finally {
        await fixture.close(tester);
      }
    },
  );

  _loopbackTestWidgets(
    'search and bookmark jumps report the final mapped character page, then asynchronous TTS follows and changes chapter',
    (tester) async {
      final fixture = _ReaderFixture();
      await tester.runAsync(fixture.prepare);
      try {
        await fixture.open(tester);
        var count = fixture.phone.writes.length;
        (await fixture.drawer(tester)).onSearchHitTap!(
          const SearchHit(
            chapterIndex: 3,
            chapterTitle: '第十八章 星空',
            startOffset: 4000,
            endOffset: 4002,
            matchedText: '正文',
            contextPreview: '正文',
          ),
          '正文',
        );
        await tester.pump();
        await fixture.waitReady(tester, 3);
        _expectCharacterPage(fixture.view(tester), 4000);
        await fixture.expectWrite(tester, count, rawIndex: 18);

        count = fixture.phone.writes.length;
        (await fixture.drawer(tester)).onSearchHitTap!(
          const SearchHit(
            chapterIndex: 3,
            chapterTitle: '第十八章 星空',
            startOffset: 1500,
            endOffset: 1502,
            matchedText: '正文',
            contextPreview: '正文',
          ),
          '正文',
        );
        await tester.pump();
        _expectCharacterPage(fixture.view(tester), 1500);
        await fixture.expectWrite(tester, count, rawIndex: 18);

        count = fixture.phone.writes.length;
        (await fixture.drawer(tester)).onBookmarkTap(
          Bookmark(
            bookUrl: fixture.book.bookUrl,
            chapterName: fixture.chapters[1].title,
            chapterUrl: fixture.chapters[1].url,
            pagePos: 'offset:3000',
          ),
        );
        await tester.pump();
        await fixture.waitReady(tester, 1);
        _expectCharacterPage(fixture.view(tester), 3000);
        await fixture.expectWrite(tester, count, rawIndex: 9);

        count = fixture.phone.writes.length;
        (await fixture.toolbar(tester)).onTts();
        await _drain(
          tester,
          () => fixture.tts.isPlaying && fixture.tts.sentences.isNotEmpty,
          'TTS启动必须异步完成',
        );
        final beforeSentence = fixture.view(tester).page.pageIndex;
        await pumpReaderTestTask(
          tester,
          fixture.tts.advanceToLastSentence(),
          '逐句回调应异步推进',
        );
        expect(
          fixture.view(tester).page.pageIndex,
          greaterThan(beforeSentence),
        );
        await fixture.expectWrite(tester, count, rawIndex: 9);
        count = fixture.phone.writes.length;
        await pumpReaderTestTask(
          tester,
          fixture.tts.completeChapter(),
          '自然完成应异步切章',
        );
        await fixture.waitReady(tester, 3);
        await fixture.expectWrite(tester, count, rawIndex: 18);
        expect(tester.takeException(), isNull);
      } finally {
        await fixture.close(tester);
      }
    },
  );

  _loopbackTestWidgets(
    'ordinary source directory fallback cannot treat source indices as Android progress or content coordinates',
    (tester) async {
      final fixture = _ReaderFixture();
      await tester.runAsync(
        () => fixture.prepare(serviceDirectory: false, offline: true),
      );
      try {
        await fixture.open(tester);
        expect(fixture.view(tester).page.chapterIndex, 1);
        expect(fixture.view(tester).page.pageText, isNotEmpty);
        await Future<void>.sync(() => fixture.view(tester).onNextPage!());
        await tester.pump();
        expect(fixture.view(tester).page.pageIndex, 1);
        (await fixture.toolbar(tester)).onNext!();
        await tester.pump();
        await fixture.waitReady(tester, 3);
        await tester.pump(const Duration(seconds: 3));
        expect(
          fixture.phone.writes,
          isEmpty,
          reason: '普通书源目录中的index未经Android契约验证，不能回写',
        );
        expect(
          fixture.phone.requests.where(
            (request) => request.path == '/getBookContent',
          ),
          isEmpty,
          reason: '普通目录不能作为Android正文索引',
        );
        await fixture.navigator.currentState!.maybePop();
        await tester.pump();
        await _drain(
          tester,
          () => find.byType(ReadPage).evaluate().isEmpty,
          '未取得服务目录也应正常返回',
        );
        expect(
          fixture.phone.writes,
          isEmpty,
          reason: '退出快照也不能把普通书源目录写入Android',
        );
        expect(tester.takeException(), isNull);
      } finally {
        await fixture.close(tester);
      }
    },
  );

  _loopbackTestWidgets(
    'exiting during chapter load flushes the frozen old chapter with a bounded deadline and rejects the late load',
    (tester) async {
      final fixture = _ReaderFixture();
      await tester.runAsync(fixture.prepare);
      try {
        await fixture.open(tester);
        await Future<void>.sync(() => fixture.view(tester).onNextPage!());
        await tester.pump();
        await fixture.expectWrite(tester, 0, rawIndex: 9);
        final oldOffset = fixture.view(tester).pageStartOffset;
        final oldPage = fixture.view(tester).page.pageIndex;
        final gate = fixture.heldLoads[3] = Completer<void>();
        fixture.phone.writeGate = Completer<void>();
        final count = fixture.phone.writes.length;
        (await fixture.toolbar(tester)).onNext!();
        await _drain(
          tester,
          () => fixture.enteredLoads.contains(3),
          '切章应停在真实加载边界',
        );
        expect(find.byKey(_ReaderFixture.loadingKey), findsOneWidget);
        expect(fixture.view(tester).page.chapterIndex, 1);
        await fixture.navigator.currentState!.maybePop();
        await tester.pump();
        await _drain(
          tester,
          () => fixture.phone.writes.length > count,
          '返回必须立即flush冻结的旧可见快照',
        );
        expect(fixture.phone.writes.last['durChapterIndex'], 9);
        expect(fixture.phone.writes.last['durChapterPos'], oldOffset);
        expect(find.byType(ReadPage), findsOneWidget, reason: 'flush等待时保留页面');
        gate.complete();
        await _ioTicks(tester);
        expect(
          fixture.view(tester).page.chapterIndex,
          1,
          reason: '退出意图后迟到加载不能发布新章',
        );
        await tester.pump(const Duration(seconds: 2));
        await _drain(
          tester,
          () => find.byType(ReadPage).evaluate().isEmpty,
          '网络未响应也必须有界返回',
        );
        expect(find.text('返回书架'), findsOneWidget);
        await pumpReaderTestTask(
          tester,
          ProgressWriteQueue.flush(),
          '退出冻结进度必须落盘',
        );
        final saved = await tester.runAsync(
          () => BookDao(
            fixture.database,
          ).getBookEntityByUrl(fixture.book.bookUrl),
        );
        expect(saved!.durChapterIndex, 1);
        expect(saved.durChapterPos, oldPage);
        expect(
          fixture.phone.writes.every((write) => write['durChapterIndex'] == 9),
          isTrue,
        );
        expect(tester.takeException(), isNull);
      } finally {
        await fixture.close(tester);
      }
    },
  );
}
