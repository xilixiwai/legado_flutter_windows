import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legado_windows/data/dao/reading_session_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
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
import 'package:legado_windows/ui/reader/tts_control_bar.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/app_background.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:legado_windows/utils/path_utils.dart';

class _MenuBookshelfProvider extends BookshelfProvider {
  _MenuBookshelfProvider(super.database, {required super.tempProgress});

  @override
  void updateBookProgressSync(
    String bookUrl,
    int chapterIndex,
    int chapterPos,
    String? chapterTitle,
  ) {}
}

/// 阅读菜单的按钮归属回归。
///
/// 朗读和听书悬浮窗的开关属于底部菜单（对齐上游把「朗读」放在底部行的做法），
/// 顶栏只留刷新、缓存、书签这些偶尔用一次的操作。这里断言的是「在哪一栏」，
/// 用纵向位置判断，不依赖具体图标或文案。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const evidence = String.fromEnvironment('MOON_TRANSPARENT_EVIDENCE');
  const renderKey = ValueKey('transparent-real-reader');
  setUpAll(() async {
    if (evidence.isEmpty) return;
    for (final (family, path) in [
      ('Segoe UI', 'segoeui.ttf'),
      ('Microsoft YaHei UI', 'msyh.ttc'),
      ('Microsoft YaHei', 'msyh.ttc'),
    ]) {
      final bytes = await File('C:/Windows/Fonts/$path').readAsBytes();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final entry in manifest) {
      final loader = FontLoader(entry['family']);
      for (final font in entry['fonts']) {
        loader.addFont(rootBundle.load(font['asset']));
      }
      await loader.load();
    }
  });

  Future<void> capture(WidgetTester tester, String name) async {
    if (evidence.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(renderKey),
    );
    final image = (await tester.runAsync(
      () => boundary.toImage(pixelRatio: 1),
    ))!;
    final png = (await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    ))!;
    await tester.runAsync(() async {
      await Directory(evidence).create(recursive: true);
      await File('$evidence/$name.png').writeAsBytes(png.buffer.asUint8List());
    });
    image.dispose();
  }

  late Directory tempDir;
  late File bookFile;
  late TempProgressManager progress;
  late String originalRoot;
  late bool originalPrivate;
  BookshelfProvider? activeShelf;
  AppDatabase? activeDatabase;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (call) async =>
              call.method == 'getLanguages' || call.method == 'getVoices'
              ? <dynamic>[]
              : 1,
        );
    tempDir = await Directory.systemTemp.createTemp('read_menu_test');
    originalRoot = PathUtils.projectRoot;
    originalPrivate = PathUtils.isUsingPrivateStorage;
    activeShelf = null;
    activeDatabase = null;
    PathUtils.init(projectRoot: tempDir.path);
    PathUtils.usePrivateStorage(false);
    progress = TempProgressManager.forTesting(
      '${tempDir.path}/temp_progress.json',
    );
    bookFile = File('${tempDir.path}/sample.txt');
    await bookFile.writeAsString(
      List.generate(
        30,
        (i) =>
            '第${i + 1}章 测试章节\n\n${List.generate(8, (j) => '清晨的阳光透过窗棂，洒在书桌上。少年缓缓睁开眼睛，望着窗外的天空。远处山海间云影流动，故事在安静的阅读中继续。这是第${i + 1}章的第${j + 1}段正文。').join('\n\n')}',
      ).join('\n\n'),
    );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
    progress.resetForTesting();
    PathUtils.init(projectRoot: originalRoot);
    PathUtils.usePrivateStorage(originalPrivate);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> waitFor(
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

  Future<void> closeReader(WidgetTester tester) async {
    final shelf = activeShelf;
    final database = activeDatabase;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(
      () => ReadingSessionDao.waitForPendingWrites(database!),
    );
    shelf?.dispose();
    activeShelf = null;
  }

  Future<void> pumpReader(
    WidgetTester tester, {
    AppVisualProfile profile = AppVisualProfile.quietLibrary,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.reset);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    activeDatabase = database;
    addTearDown(database.close);
    final book = Book(
      bookUrl: bookFile.path,
      name: '测试书籍',
      author: '测试作者',
      origin: 'loc_book',
      originName: '本地书籍',
      tocUrl: bookFile.path,
    );
    // 不跨测试共享绑定旧FakeAsync环境的加载Future，也不读取项目临时进度。
    await tester.runAsync(progress.ensureLoaded);
    final shelf = (await tester.runAsync(() async {
      final value = _MenuBookshelfProvider(database, tempProgress: progress);
      await value.loadBooks();
      return value;
    }))!;
    activeShelf = shelf;
    final config = ReadConfigProvider();
    await tester.runAsync(config.load);
    await config.setAppVisualProfile(profile);
    addTearDown(() {
      activeShelf?.dispose();
      activeShelf = null;
    });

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
        child: RepaintBoundary(
          key: renderKey,
          child: Consumer<ReadConfigProvider>(
            builder: (context, config, _) => MaterialApp(
              theme: AppTheme.light(profile: config.appVisualProfile),
              darkTheme: AppTheme.dark(profile: config.appVisualProfile),
              themeMode: config.isAppDarkMode
                  ? ThemeMode.dark
                  : ThemeMode.light,
              builder: (_, child) => AppThemeBackdrop(child: child!),
              home: ReadPage(book: book, useIsolate: false),
            ),
          ),
        ),
      ),
    );
    // 每项都等正文就绪，避免仅在加载态菜单上得到通过结果。
    await waitFor(
      tester,
      () => find.byType(ReadView).evaluate().isNotEmpty,
      '菜单断言前必须完成真实本地书加载与分页',
    );
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await waitFor(
      tester,
      () => find.text('请稍候，正在重新解析章节').evaluate().isEmpty,
      '真实阅读页取证前章节规则处理必须结束',
    );
  }

  testWidgets('朗读与悬浮窗开关位于底部菜单，不在顶栏', (tester) async {
    await pumpReader(tester);

    // 菜单默认收起，先点正文中央唤出。
    await tester.tapAt(const Offset(600, 450));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final slider = find.byType(Slider);
    expect(slider, findsOneWidget, reason: '底部菜单应已展开');
    final sliderY = tester.getCenter(slider).dy;

    for (final label in ['朗读', '悬浮窗']) {
      final button = find.text(label);
      expect(button, findsOneWidget, reason: '$label 开关应出现在菜单里');
      expect(
        tester.getCenter(button).dy,
        greaterThan(sliderY),
        reason: '$label 应在进度条下方的底部按钮行，而不是顶栏',
      );
    }
    await closeReader(tester);
  });

  testWidgets('切换外壳只改变菜单颜色，正文配置与分页对象保持', (tester) async {
    await pumpReader(tester);
    expect(find.byType(ReadView), findsOneWidget);
    final config = tester
        .element(find.byType(ReadPage))
        .read<ReadConfigProvider>();
    await config.updateGlobalConfig(
      config.globalConfig.copyWith(backgroundColor: const Color(0xFFF6ECD5)),
    );
    await tester.pump();
    final before = tester.widget<ReadView>(find.byType(ReadView));
    await tester.tapAt(const Offset(600, 450));
    await tester.pump();
    await config.setAppDarkMode(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final after = tester.widget<ReadView>(find.byType(ReadView));
    expect(after.config.effectiveBackgroundColor, const Color(0xFFF6ECD5));
    expect(after.config.showNightModeColors, isFalse);
    expect(after.page, same(before.page));
    final back = tester.widget<Icon>(
      find
          .descendant(of: find.byTooltip('返回书架'), matching: find.byType(Icon))
          .first,
    );
    expect(back.color, AppTheme.dark().colorScheme.onSurface);
    expect(find.byType(Slider), findsOneWidget);
    await closeReader(tester);
  });

  testWidgets('上一章下一章移到进度条行，与图标行分开', (tester) async {
    await pumpReader(tester);

    await tester.tapAt(const Offset(600, 450));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final sliderY = tester.getCenter(find.byType(Slider)).dy;
    final catalogY = tester.getCenter(find.text('目录')).dy;

    for (final label in ['上一章', '下一章']) {
      final button = find.text(label);
      expect(button, findsOneWidget);
      final y = tester.getCenter(button).dy;
      expect(y, greaterThan(sliderY), reason: '$label 在进度条下方');
      expect(y, lessThan(catalogY), reason: '$label 应在图标行上方的章节行，不再挤在图标行里');
    }
    await closeReader(tester);
  });

  testWidgets('Moon菜单与导航保留浅色正文纸色与分页', (tester) async {
    await pumpReader(tester, profile: AppVisualProfile.moonHiddenSea);
    final config = tester
        .element(find.byType(ReadPage))
        .read<ReadConfigProvider>();
    await config.updateGlobalConfig(
      config.globalConfig.copyWith(
        backgroundColor: Colors.white,
        fontFamily: evidence.isEmpty
            ? config.globalConfig.fontFamily
            : 'Microsoft YaHei',
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    final before = tester.widget<ReadView>(find.byType(ReadView));
    final beforeState = tester.state(find.byType(ReadView));
    final beforeSize = tester.getSize(find.byType(ReadView));
    await tester.tapAt(const Offset(600, 450));
    await tester.pump(const Duration(milliseconds: 500));
    for (final dark in [false, true]) {
      await config.setAppDarkMode(dark);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final tokens = MoonThemeTokens(dark: dark);
      final after = tester.widget<ReadView>(find.byType(ReadView));
      expect(after.page, same(before.page));
      expect(after.config.effectiveBackgroundColor, Colors.white);
      expect(after.config.showNightModeColors, isFalse);
      final back = tester.widget<Icon>(
        find
            .descendant(of: find.byTooltip('返回书架'), matching: find.byType(Icon))
            .first,
      );
      expect(back.color, tokens.ink);
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.activeColor, tokens.accent);
      expect(find.text('目录'), findsOneWidget);
      expect(find.text('朗读'), findsOneWidget);
    }
    await tester.tap(find.text('目录'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await waitFor(
      tester,
      () => find.text('正在扫描目录…').evaluate().isEmpty,
      '目录必须已完成真实章节扫描',
    );
    final panel = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('moon-reader-drawer-panel')),
    );
    expect(tester.state(find.byType(ReadView)), same(beforeState));
    expect(tester.getSize(find.byType(ReadView)), beforeSize);
    expect(
      tester.widget<ReadView>(find.byType(ReadView)).page,
      same(before.page),
    );
    await capture(tester, 'glass-real-reader-white-paper-dark-ui');
    await config.setAppDarkMode(false);
    await tester.pump(const Duration(milliseconds: 500));
    await capture(tester, 'glass-real-reader-white-paper-light-ui');
    expect(
      ((panel.decoration as BoxDecoration).gradient as LinearGradient).colors,
      [
        const MoonReaderDrawerColors(dark: true).top,
        const MoonReaderDrawerColors(dark: true).bottom,
      ],
    );
    expect(
      find.descendant(
        of: find.byType(ReaderDrawer),
        matching: find.byType(BackdropFilter),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(
      find.descendant(
        of: find.byType(ReaderDrawer),
        matching: find.byTooltip('关闭'),
      ),
    );
    await tester.pump();
    expect(tester.state(find.byType(ReadView)), same(beforeState));
    expect(
      tester.widget<ReadView>(find.byType(ReadView)).page,
      same(before.page),
    );
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      Colors.white,
    );
    if (find.text('目录').evaluate().isEmpty) {
      await tester.tapAt(const Offset(600, 450));
      await tester.pump(const Duration(milliseconds: 500));
    }
    await tester.tap(find.text('目录'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.state(find.byType(ReadView)), same(beforeState));
    expect(tester.getSize(find.byType(ReadView)), beforeSize);
    expect(
      tester.widget<ReadView>(find.byType(ReadView)).page,
      same(before.page),
    );
    await tester.tapAt(const Offset(1100, 450));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ReaderDrawer), findsNothing);
    expect(tester.state(find.byType(ReadView)), same(beforeState));
    await closeReader(tester);
  });

  testWidgets('底部图标行是六个按钮', (tester) async {
    await pumpReader(tester);

    await tester.tapAt(const Offset(600, 450));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    for (final label in ['目录', '详情', '搜索', '朗读', '悬浮窗', '设置']) {
      expect(find.text(label), findsOneWidget, reason: '$label 应在底部图标行');
    }
    await closeReader(tester);
  });

  testWidgets('连续点击下一章并跨越加载重建时菜单保持可用', (tester) async {
    await pumpReader(tester);
    expect(find.byType(ReadView), findsOneWidget);
    await tester.tapAt(const Offset(600, 450));
    await tester.pump(const Duration(milliseconds: 100));
    final next = find.widgetWithText(TextButton, '下一章');
    expect(next, findsOneWidget);
    final point = tester.getCenter(next);
    for (var i = 0; i < 15; i++) {
      await tester.tapAt(point);
      // 第二次按下横跨加载完成，覆盖真实连续点击的按下/松开时序。
      await tester.pump();
      final pointer = await tester.startGesture(point);
      for (var tick = 0; tick < 12; tick++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      await pointer.up();
      await tester.pump();
      expect(find.byType(Slider), findsOneWidget, reason: '连续点击 $i 后菜单被隐藏');
    }
    // 正文原有收起行为仍保留。
    await tester.tapAt(const Offset(600, 450));
    await tester.pump();
    expect(find.byType(Slider), findsNothing);
    // 等待已触发的 IO 完成，再销毁 Reader，排空临时进度的延迟保存。
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await closeReader(tester);
  });

  testWidgets('朗读控制条不遮挡底部菜单', (tester) async {
    await pumpReader(tester);

    await tester.tapAt(const Offset(600, 450));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // 点「朗读」会同步把控制条打开（TTS 本身在测试环境里起不来，不影响这里）。
    await tester.tap(find.text('朗读'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final controlBar = find.byType(TtsControlBar);
    if (controlBar.evaluate().isEmpty) {
      // 测试环境拿不到 TTS 引擎时控制条可能不出现，跳过而不是假装通过。
      await closeReader(tester);
      markTestSkipped('测试环境未能打开朗读控制条');
      return;
    }

    // 开始朗读会先收起菜单；重新唤出菜单后再比较实际同时可见的区域。
    if (find.text('目录').evaluate().isEmpty) {
      await tester.tapAt(const Offset(600, 450));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    // 控制条与底部菜单必须纵向分开：控制条整体位于图标行上方。
    final controlBarRect = tester.getRect(controlBar);
    final catalogRect = tester.getRect(find.text('目录'));
    expect(
      controlBarRect.bottom,
      lessThanOrEqualTo(catalogRect.top),
      reason: '控制条压住了底部按钮行，收起它的开关会点不到',
    );
    await closeReader(tester);
  });

  testWidgets('未朗读时不显示控制条开关', (tester) async {
    await pumpReader(tester);

    await tester.tapAt(const Offset(600, 450));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // 控制条开关只在朗读时有意义，不该常驻占一个位置。
    expect(find.text('控制条'), findsNothing);
    await closeReader(tester);
  });
}
