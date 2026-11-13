// Development measurement entry: real ReadPage, separate DB/preferences/cache.
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show FrameTiming;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:path_provider_windows/path_provider_windows.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_windows/shared_preferences_windows.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/model/local_book/local_book_import_service.dart';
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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = Directory.current.absolute.path;
  if (!File('$root/.epub-open-sandbox').existsSync()) {
    throw StateError('Isolated measurement marker required');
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
  final book = await LocalBookImportService(
    db,
  ).addBookFromFile(File(request['sample'] as String));
  if (book == null) throw StateError('Sample import failed');
  final config = ReadConfigProvider();
  await config.load();
  final nav = GlobalKey<NavigatorState>();
  await windowManager.ensureInitialized();
  await windowManager.setSize(const Size(1100, 800));
  await windowManager.setTitle('EPUB isolated measurement');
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
          body: Center(child: Text('Isolated EPUB measurement: prepared')),
        ),
      ),
    ),
  );
  await windowManager.show();
  await Future<void>.delayed(const Duration(milliseconds: 700));
  final results = <Map<String, dynamic>>[];
  try {
    for (var run = 0; run < (request['opens'] as int? ?? 1); run++) {
      final frames = <int>[];
      void timings(List<FrameTiming> values) {
        frames.addAll(values.map((f) => f.totalSpan.inMicroseconds));
      }

      WidgetsBinding.instance.addTimingsCallback(timings);
      final clock = Stopwatch()..start();
      var previous = 0;
      var maxGap = 0;
      final timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
        final now = clock.elapsedMicroseconds;
        final gap = now - previous;
        if (gap > maxGap) maxGap = gap;
        previous = now;
      });
      double ms() => clock.elapsedMicroseconds / 1000;
      final row = <String, dynamic>{
        'condition': run == 0 ? request['condition'] : 'hot-process',
        'trigger': 'N: callback to real ReadPage',
      };
      final processLog = File('$root/${request['condition']}.log');
      final logStart = await processLog.length();
      unawaited(
        nav.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => ReadPage(
              book: book.copyWith(durChapterIndex: 0, durChapterPos: 0),
            ),
          ),
        ),
      );
      await _until(() => _widgets<ReadPage>().isNotEmpty);
      row['responseMs'] = ms();
      await _until(() => _widgets<ReadView>().isNotEmpty);
      row['firstPageMs'] = ms();
      row['firstPageChapter'] = _widgets<ReadView>().first.page.chapterIndex;
      await _openDrawer();
      await _until(() => _widgets<ReaderDrawer>().isNotEmpty);
      row['tocUsableMs'] = ms();
      var drawer = _widgets<ReaderDrawer>().first;
      row['chapters'] = drawer.chapters.length;
      row['titles'] = drawer.chapters
          .take(12)
          .map((dynamic c) => c.title)
          .toList();
      final body = request['bodyIndex'] as int;
      drawer.onChapterTap(body);
      await _until(
        () => _widgets<ReadView>().any((v) => v.page.chapterIndex == body),
      );
      var skipped = 0;
      while (_widgets<ReadView>().first.page.lines
              .where((l) => !l.isTitle && !l.isImage)
              .fold<int>(0, (sum, l) => sum + l.chars.length) <
          80) {
        if (++skipped > 20) throw StateError('No readable body page');
        final old = _widgets<ReadView>().first.page;
        await Future<void>.sync(_widgets<ReadView>().first.onNextPage!);
        await _until(
          () => _widgets<ReadView>().any((v) => !identical(v.page, old)),
        );
      }
      row['bodyReadableMs'] = ms();
      row['bodyPagesSkipped'] = skipped;
      row['bodyText'] = _widgets<ReadView>().first.page.lines
          .take(3)
          .map((l) => l.chars.map((c) => c.char).join())
          .join(' ');
      await _openDrawer();
      await _until(() => _widgets<ReaderDrawer>().isNotEmpty);
      drawer = _widgets<ReaderDrawer>().first;
      final last = drawer.chapters.length - 1;
      final jump = ms();
      drawer.onChapterTap(last);
      await _until(
        () => _widgets<ReadView>().any((v) => v.page.chapterIndex == last),
      );
      row['jumpUsableMs'] = ms();
      row['jumpLatencyMs'] = ms() - jump;
      // Observe all chapter counts without confusing this optional work with opening.
      await _openDrawer();
      await _until(() => _widgets<ReaderDrawer>().isNotEmpty);
      final background = Stopwatch()..start();
      Future<String> recentLog() async {
        final bytes = await processLog.readAsBytes();
        return utf8.decode(
          bytes.sublist(logStart.clamp(0, bytes.length)),
          allowMalformed: true,
        );
      }

      var log = await recentLog();
      final preloadStarted = log.contains('[字数预加载] 开始');
      while (preloadStarted &&
          !log.contains('[字数预加载] 完成') &&
          background.elapsed.inSeconds <
              (request['backgroundSeconds'] as int? ?? 120)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        log = await recentLog();
      }
      drawer = _widgets<ReaderDrawer>().first;
      row['wordCountReady'] = drawer.chapterWordCounts.length;
      row['wordCountCompleteMs'] = log.contains('[字数预加载] 完成') ? ms() : null;
      row['wordCountStatus'] = !preloadStarted
          ? 'not scheduled on initial parse path'
          : log.contains('[字数预加载] 完成')
          ? 'completed'
          : 'observation budget exceeded';

      // 后台整书构建观测：worker 阶段化路径下首屏不代表缓存就绪。首次打开
      // 后等待「缓存提交完成」（新旧路径统一在提交时输出）再进入下一次
      // 打开，使第二次打开成为真正的缓存路径重开。
      final budget = request['backgroundSeconds'] as int? ?? 120;
      if (run == 0 &&
          !log.contains('[EPUB] 缓存提交完成') &&
          background.elapsed.inSeconds < budget) {
        while (background.elapsed.inSeconds < budget) {
          log = await recentLog();
          if (log.contains('[EPUB] 缓存提交完成')) break;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
      log = await recentLog();
      final cacheCommitted = log.contains('[EPUB] 缓存提交完成');
      row['fullBuildObserved'] = cacheCommitted;
      row['fullTextCacheReadyByMs'] = cacheCommitted ? ms() : null;
      final caches = Directory(
        '$root${Platform.pathSeparator}book_cache',
      );
      if (caches.existsSync()) {
        row['cacheFilePresent'] = caches.listSync().any(
          (entity) => entity.path.endsWith('_epub.txt'),
        );
      }
      row['maxEventLoopGapMs'] = maxGap / 1000;
      timer.cancel();
      WidgetsBinding.instance.removeTimingsCallback(timings);
      frames.sort();
      row['frameMaxMs'] = frames.isEmpty ? null : frames.last / 1000;
      row['frameP95Ms'] = frames.isEmpty
          ? null
          : frames[(frames.length * .95).floor().clamp(0, frames.length - 1)] /
                1000;
      results.add(row);
      await File('$root/result.json').writeAsString(jsonEncode(results));
      drawer.onClose();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      nav.currentState!.pop();
      await _until(() => _widgets<ReadPage>().isEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }
    await db.close();
    exit(0);
  } catch (error, stack) {
    await File(
      '$root/error.txt',
    ).writeAsString([error, stack].join(String.fromCharCode(10)));
    exit(1);
  }
}
