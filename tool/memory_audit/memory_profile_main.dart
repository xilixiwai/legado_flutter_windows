// Memory-audit measurement entry (tool-only; not product code).
// Drives the real ReadPage through a scripted full-lifecycle sequence on real
// EPUB samples and emits [MEM-STAGE] markers for the external sampler.
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:path_provider_windows/path_provider_windows.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_windows/shared_preferences_windows.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/local_book_import_service.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/reading_stats_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/utils/logger.dart';
import 'package:legado_windows/utils/path_utils.dart';

class _Paths extends PathProviderWindows {
  _Paths(this.root);
  final String root;
  @override
  Future<String> getApplicationSupportPath() async => '$root/preferences';
  @override
  Future<String> getApplicationDocumentsPath() async => '$root/documents';
  @override
  Future<String> getTemporaryPath() async => '$root/temp';
  @override
  Future<String> getApplicationCachePath() async => '$root/cache';
}

List<T> _widgets<T extends Widget>() {
  final found = <T>[];
  void visit(Element e) {
    if (e.widget is T) found.add(e.widget as T);
    e.visitChildren(visit);
  }

  final root = WidgetsBinding.instance.rootElement;
  if (root != null) visit(root);
  return found;
}

Future<void> _until(bool Function() ready) async {
  final watch = Stopwatch()..start();
  while (!ready()) {
    if (watch.elapsed.inSeconds > 180) {
      throw TimeoutException('Reader endpoint');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
}

Future<void> _openDrawer() async {
  GestureDetector? handle;
  bool visit(Element e) {
    var arrow =
        e.widget is Icon && (e.widget as Icon).icon == Icons.arrow_forward_ios;
    e.visitChildren((child) {
      if (visit(child)) arrow = true;
    });
    if (arrow &&
        handle == null &&
        e.widget is GestureDetector &&
        (e.widget as GestureDetector).onTap != null) {
      handle = e.widget as GestureDetector;
    }
    return arrow;
  }

  visit(WidgetsBinding.instance.rootElement!);
  if (handle == null) {
    _widgets<ReadView>().first.onToggleMenu!();
    await _until(() {
      visit(WidgetsBinding.instance.rootElement!);
      return handle != null;
    });
  }
  handle!.onTap!();
}

void stage(String name) {
  final rss = ProcessInfo.currentRss;
  LogHelper.info(
    '[MEM-STAGE] $name rss=$rss ws=$rss',
  );
}

Future<void> _waitForLogMarker(
  File log,
  int startLength,
  List<String> markers, {
  required int budgetSeconds,
}) async {
  final deadline = DateTime.now().add(Duration(seconds: budgetSeconds));
  while (DateTime.now().isBefore(deadline)) {
    final bytes = await log.readAsBytes();
    if (bytes.length > startLength) {
      final text = utf8.decode(bytes.sublist(startLength), allowMalformed: true);
      if (markers.every(text.contains)) return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw TimeoutException('等待标记 $markers 超时');
}

/// 等待任一标记出现（TOC 快路径与 spine 兜底路径日志不同时使用）。
Future<void> _waitForAnyLogMarker(
  File log,
  int startLength,
  List<String> markers, {
  required int budgetSeconds,
}) async {
  final deadline = DateTime.now().add(Duration(seconds: budgetSeconds));
  while (DateTime.now().isBefore(deadline)) {
    final bytes = await log.readAsBytes();
    if (bytes.length > startLength) {
      final text = utf8.decode(bytes.sublist(startLength), allowMalformed: true);
      for (final marker in markers) {
        if (text.contains(marker)) return;
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw TimeoutException('等待任一标记 $markers 超时');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = Directory.current.absolute.path;
  if (!File('$root/.memory-audit-sandbox').existsSync()) {
    throw StateError('Memory-audit sandbox marker required');
  }
  final request =
      jsonDecode(await File('$root/request.json').readAsString())
          as Map<String, dynamic>;
  final paths = _Paths(root);
  for (final name in ['preferences', 'documents', 'temp', 'cache', 'data']) {
    Directory('$root/$name').createSync(recursive: true);
  }
  PathProviderPlatform.instance = paths;
  SharedPreferencesStorePlatform.instance = SharedPreferencesWindows()
    ..pathProvider = paths;
  PathUtils.init(projectRoot: root);
  await PathUtils.ensureDirectories();
  final db = AppDatabase.forTesting(
    NativeDatabase(File('$root/data/legado.db')),
  );
  final bookA = await LocalBookImportService(db)
      .addBookFromFile(File(request['sampleA'] as String));
  if (bookA == null) throw StateError('Sample A import failed');
  Book? bookB;
  if (request['sampleB'] != null) {
    bookB = await LocalBookImportService(db)
        .addBookFromFile(File(request['sampleB'] as String));
    if (bookB == null) throw StateError('Sample B import failed');
  }
  final config = ReadConfigProvider();
  await config.load();
  final nav = GlobalKey<NavigatorState>();
  await windowManager.ensureInitialized();
  await windowManager.setSize(const Size(1100, 800));
  await windowManager.setTitle('Memory audit measurement');
  runApp(
    MultiProvider(
      providers: [
        Provider<AppDatabase>.value(value: db),
        ChangeNotifierProvider(
          create: (_) => BookshelfProvider(
            db,
            tempProgress: TempProgressManager.forTesting(
              '$root/data/progress.json',
            ),
          ),
        ),
        ChangeNotifierProvider(create: (_) => BookmarkProvider(db)),
        ChangeNotifierProvider(create: (_) => ReadingStatsProvider(db)),
        ChangeNotifierProvider(create: (_) => ReplaceRuleProvider(db)),
        ChangeNotifierProvider.value(value: config),
        ChangeNotifierProvider(create: (_) => TtsProvider(db)),
      ],
      child: MaterialApp(
        navigatorKey: nav,
        home: const Scaffold(
          body: Center(child: Text('Memory audit: prepared')),
        ),
      ),
    ),
  );
  await windowManager.show();
  await Future<void>.delayed(const Duration(milliseconds: 700));
  stage('startup_done');
  try {
    // ── 打开样本 A（剑来）：首开 + 后台构建 + 提交 ──
    final processLog = File('$root/audit.log');
    await processLog.writeAsString('');
    final logStartA = await processLog.length();
    unawaited(
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => ReadPage(
            book: bookA.copyWith(durChapterIndex: 0, durChapterPos: 0),
          ),
        ),
      ),
    );
    await _until(() => _widgets<ReadPage>().isNotEmpty);
    stage('reader_open_A');
    await _until(() => _widgets<ReadView>().isNotEmpty);
    stage('first_page_A');

    await _openDrawer();
    await _until(() => _widgets<ReaderDrawer>().isNotEmpty);
    final drawerA = _widgets<ReaderDrawer>().first;
    final bodyA = request['bodyIndexA'] as int? ?? 17;
    drawerA.onChapterTap(bodyA);
    await _until(
      () => _widgets<ReadView>().any((v) => v.page.chapterIndex == bodyA),
    );
    stage('body_A');

    // ── 构建期阶段窗口：构建中 → 提交中 → 提交完成 → worker 退出 ──
    await _waitForAnyLogMarker(
      processLog,
      logStartA,
      ['[EPUB-Worker] 会话打开', '[EPUB-Worker] 无 TOC，回退整体解析'],
      budgetSeconds: 300,
    );
    stage('building_A');
    await _waitForLogMarker(
      processLog,
      logStartA,
      ['[EPUB] 开始提交缓存'],
      budgetSeconds: 300,
    );
    stage('committing_A');
    await _waitForLogMarker(
      processLog,
      logStartA,
      ['[EPUB] 缓存提交完成'],
      budgetSeconds: 300,
    );
    stage('commit_done_A');
    await _waitForLogMarker(
      processLog,
      logStartA,
      ['[EPUB-Worker] 整书构建完成'],
      budgetSeconds: 60,
    );
    stage('worker_done_A');

    // 字数预载（构建完成后补启）应把字数逐章落库到 caches 表。
    await Future<void>.delayed(const Duration(seconds: 15));
    final wordCountRows = await db.customSelect(
      "SELECT COUNT(*) AS c FROM caches WHERE kind = 'wordcount' "
      'AND book_url = ?',
      variables: [Variable.withString(bookA.bookUrl)],
    ).getSingle();
    LogHelper.info('[MEM] wordcount rows=${wordCountRows.data['c']}');
    stage('wordcount_A');

    // ── 远距离跳章（索引按章节数收敛，适配小章数样本）──
    final last = drawerA.chapters.length - 1;
    final jumps = <int>[];
    for (final raw in [last, 100, 200, 350, last]) {
      final index = raw.clamp(0, last);
      if (!jumps.contains(index)) jumps.add(index);
    }
    for (final index in jumps) {
      await _openDrawer();
      await _until(() => _widgets<ReaderDrawer>().isNotEmpty);
      _widgets<ReaderDrawer>().first.onChapterTap(index);
      await _until(
        () => _widgets<ReadView>().any((v) => v.page.chapterIndex == index),
      );
    }
    stage('far_jumps_A');

    // ── 连续翻页 30 页（先回到多页章节；到书尾/无翻页即止）──
    final pagingIndex = 1.clamp(0, drawerA.chapters.length - 1);
    await _openDrawer();
    await _until(() => _widgets<ReaderDrawer>().isNotEmpty);
    _widgets<ReaderDrawer>().first.onChapterTap(pagingIndex);
    await _until(
      () => _widgets<ReadView>().any((v) => v.page.chapterIndex == pagingIndex),
    );
    var turned = 0;
    for (var i = 0; i < 30; i++) {
      final view = _widgets<ReadView>().first;
      final old = view.page;
      await Future<void>.sync(view.onNextPage!);
      try {
        await _until(() => _widgets<ReadView>().any((v) => !identical(v.page, old)));
        turned++;
      } on TimeoutException {
        break;
      }
    }
    LogHelper.info('[MEM] paging turned=$turned');
    stage('paging_30_A');

    // ── 搜索快照（与书内搜索同一代码路径）──
    final readerService = LocalBookReaderService(db);
    final snapshot = await readerService.createEpubSearchSnapshot(bookA);
    if (snapshot != null) {
      var hits = 0;
      // 必须在构建完成后重新取 drawer widget：持有旧引用会读到占位
      // 偏移（startByte=-1）的章节表，readChapter 触发 substring(-1)，
      // 这是此前 "474 次读取失败/hits=0" 测量伪影的来源。
      await _openDrawer();
      await _until(() => _widgets<ReaderDrawer>().isNotEmpty);
      final freshDrawer = _widgets<ReaderDrawer>().first;
      final chapters = freshDrawer.chapters;
      for (final chapter in chapters) {
        final text = snapshot.readChapter(chapter);
        if (text.contains('天苍青') || text.contains('第一章')) hits++;
      }
      LogHelper.info('[MEM] search chapters=${chapters.length} hits=$hits');
    }
    stage('search_snapshot_A');

    // ── 图片章节浏览 ──
    for (final index in [0, 1]) {
      await _openDrawer();
      await _until(() => _widgets<ReaderDrawer>().isNotEmpty);
      _widgets<ReaderDrawer>().first.onChapterTap(index);
      await _until(
        () => _widgets<ReadView>().any((v) => v.page.chapterIndex == index),
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    stage('images_A');

    // ── 关闭样本 A ──
    drawerA.onClose();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    nav.currentState!.pop();
    await _until(() => _widgets<ReadPage>().isEmpty);
    stage('closed_A');
    await Future<void>.delayed(const Duration(milliseconds: 3000));
    stage('after_close_A');

    // ── 打开样本 B（图片密集 335 图）──
    final bookBNonNull = bookB;
    if (bookBNonNull != null) {
      final logStartB = await processLog.length();
      unawaited(
        nav.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => ReadPage(
              book: bookBNonNull.copyWith(durChapterIndex: 0, durChapterPos: 0),
            ),
          ),
        ),
      );
      await _until(() => _widgets<ReadView>().isNotEmpty);
      stage('first_page_B');
      await _waitForLogMarker(
        processLog,
        logStartB,
        ['[EPUB] 开始提交缓存'],
        budgetSeconds: 300,
      );
      stage('committing_B');
      await _waitForLogMarker(
        processLog,
        logStartB,
        ['[EPUB] 缓存提交完成'],
        budgetSeconds: 300,
      );
      stage('commit_done_B');
      await _waitForLogMarker(
        processLog,
        logStartB,
        ['[EPUB-Worker] 整书构建完成'],
        budgetSeconds: 60,
      );
      stage('worker_done_B');
      await _openDrawer();
      await _until(() => _widgets<ReaderDrawer>().isNotEmpty);
      final drawerB = _widgets<ReaderDrawer>().first;
      final half = (drawerB.chapters.length / 2).floor();
      for (final index in [half, half + 1, half + 2]) {
        await _openDrawer();
        await _until(() => _widgets<ReaderDrawer>().isNotEmpty);
        _widgets<ReaderDrawer>().first.onChapterTap(index);
        await _until(
          () => _widgets<ReadView>().any((v) => v.page.chapterIndex == index),
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 2000));
      stage('images_B');
      drawerB.onClose();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      nav.currentState!.pop();
      await _until(() => _widgets<ReadPage>().isEmpty);
      stage('closed_B');
      await Future<void>.delayed(const Duration(milliseconds: 3000));
      stage('after_close_B');
    }

    // ── 重开样本 A（有效缓存路径）──
    unawaited(
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => ReadPage(
            book: bookA.copyWith(durChapterIndex: 0, durChapterPos: 0),
          ),
        ),
      ),
    );
    await _until(() => _widgets<ReadView>().isNotEmpty);
    stage('reopen_A_cache');
    await Future<void>.delayed(const Duration(milliseconds: 3000));
    stage('reopen_settled_A');
    await _openDrawer();
    await _until(() => _widgets<ReaderDrawer>().isNotEmpty);
    _widgets<ReaderDrawer>().first.onClose();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    nav.currentState!.pop();
    await _until(() => _widgets<ReadPage>().isEmpty);
    stage('before_exit');
    await db.close();
    exit(0);
  } catch (error, stack) {
    stage('error');
    await File(
      '${Directory.current.absolute.path}${Platform.pathSeparator}error.txt',
    ).writeAsString([error, stack].join(String.fromCharCode(10)));
    exit(1);
  }
}
