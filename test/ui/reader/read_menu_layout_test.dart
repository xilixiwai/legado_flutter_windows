import 'dart:async';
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
import '../../helpers/reader_lifecycle.dart';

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
import 'package:legado_windows/ui/reader/page_entities/page_flip_style.dart';
import 'package:legado_windows/ui/reader/widgets/reader_chrome.dart';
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

/// 实际 ReadPage 的控制条展示回归，不启动音频或网络。
class _ReaderPresentationTts extends TtsProvider {
  _ReaderPresentationTts(super.database);
  @override
  TtsState get state => TtsState.paused;
  @override
  bool get isPaused => true;
  @override
  bool get isPlaying => false;
  @override
  List<String> get sentences => List.filled(86, '合成朗读展示测试句。');
  @override
  int get currentSentenceIndex => 11;
  @override
  Future<void> stop() async {}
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
  Completer<int>? pendingSpeech;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (
          call,
        ) async {
          if (call.method == 'getLanguages' || call.method == 'getVoices') {
            return <dynamic>[];
          }
          if (call.method == 'speak') {
            // awaitSpeakCompletion(true) makes this Future represent actual
            // playback. Completing every sentence immediately auto-advances
            // the chapter while this test is trying to reopen the menu.
            final speech = Completer<int>();
            pendingSpeech = speech;
            return speech.future;
          }
          if (call.method == 'stop') {
            final speech = pendingSpeech;
            pendingSpeech = null;
            if (speech != null && !speech.isCompleted) speech.complete(0);
          }
          return 1;
        });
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
    final speech = pendingSpeech;
    pendingSpeech = null;
    if (speech != null && !speech.isCompleted) speech.complete(0);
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
    final database = activeDatabase;
    if (database == null) return;

    Future<void> drain(Future<void> pending, String reason) async {
      var completed = false;
      Object? failure;
      StackTrace? failureStack;
      // Future 可能同时依赖真实文件 IO 和 FakeAsync 微任务；不能只在
      // runAsync 中 await，否则后者无人推进。错误仍在收尾后原样抛出。
      final completion = pending.then<void>(
        (_) => completed = true,
        onError: (Object error, StackTrace stack) {
          failure = error;
          failureStack = stack;
          completed = true;
        },
      );
      await waitFor(tester, () => completed, reason);
      await completion;
      if (failure != null) {
        Error.throwWithStackTrace(failure!, failureStack!);
      }
    }

    try {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      // 防抖写入可能已打开 .tmp 文件，删除目录前必须完成真实落盘。
      await drain(progress.persistNow(), '测试临时进度必须写完再删除目录');
      await drain(
        ReadingSessionDao.waitForPendingWrites(database),
        '阅读会话写入必须在关闭数据库前完成',
      );
    } finally {
      progress.resetForTesting();
      final shelf = activeShelf;
      activeShelf = null;
      shelf?.dispose();
      // 取消最后一个 Drift 查询订阅会新建 Timer.run。必须推进其所属
      // FakeAsync，再等待 DB.close；留到外部 teardown 会互相等待。
      await tester.pump(Duration.zero);
      await drain(database.close(), '测试数据库必须完成流收尾并关闭');
      activeDatabase = null;
    }
  }

  Future<void> pumpReader(
    WidgetTester tester, {
    AppVisualProfile profile = AppVisualProfile.moonHiddenSea,
    TtsProvider Function(AppDatabase)? ttsFactory,
    bool lightScene = false,
    bool loadSavedThemeBackground = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.reset);

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    activeDatabase = database;
    // 断言或初始化失败也走同一有界清理；正常 closeReader 后此回调幂等。
    addTearDown(() => closeReader(tester));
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
      activeShelf = value;
      await value.loadBooks();
      return value;
    }))!;
    if (loadSavedThemeBackground) {
      // 直接加载已保存的主题来源，避免背景编辑 API 将其标成主动选图。
      SharedPreferences.setMockInitialValues({
        'app_visual_profile': profile.name,
        'config_background_color': Colors.transparent.toARGB32(),
        'config_bg_image_path':
            'assets/themes/moon_hidden_sea/backgrounds/moon_lake.png',
        'config_use_theme_background': true,
      });
    }
    final config = ReadConfigProvider();
    await tester.runAsync(config.load);
    await config.setAppVisualProfile(profile);
    if (!loadSavedThemeBackground) {
      await config.updateGlobalConfig(
        config.globalConfig.copyWith(
          backgroundColor: Colors.transparent,
          backgroundImagePath: config.appBackgroundCatalog
              .background('moon_lake')
              .asset,
          useThemeBackground: false,
        ),
      );
    }
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database),
          ChangeNotifierProvider<BookshelfProvider>.value(value: shelf),
          ChangeNotifierProvider(create: (_) => BookmarkProvider(database)),
          ChangeNotifierProvider(create: (_) => ReadingStatsProvider(database)),
          ChangeNotifierProvider(create: (_) => ReplaceRuleProvider(database)),
          ChangeNotifierProvider(create: (_) => config),
          ChangeNotifierProvider<TtsProvider>(
            create: (_) => (ttsFactory ?? TtsProvider.new)(database),
          ),
        ],
        child: RepaintBoundary(
          key: renderKey,
          child: Consumer<ReadConfigProvider>(
            builder: (context, config, _) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(profile: config.appVisualProfile),
              darkTheme: AppTheme.dark(profile: config.appVisualProfile),
              themeMode: config.isAppDarkMode
                  ? ThemeMode.dark
                  : ThemeMode.light,
              builder: (_, child) => MoonSceneScope(
                needsTextBacking:
                    lightScene ||
                    config.appBackground.userImagePath != null ||
                    config.appBackground.dim < 0,
                panelOpacity: config.uiAppearance.panelOpacity,
                child: lightScene
                    ? ColoredBox(color: Colors.white, child: child!)
                    : AppThemeBackdrop(child: child!),
              ),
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
    await waitFor(
      tester,
      () =>
          find.byType(CircularProgressIndicator).evaluate().isEmpty &&
          find.byType(ReadView).evaluate().isNotEmpty,
      '真实阅读页取证前章节规则处理必须结束',
    );
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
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
    final back = find
        .descendant(of: find.byTooltip('返回书架'), matching: find.byType(Icon))
        .first;
    final backContext = tester.element(back);
    final colors = MoonReaderSettingsColors.of(backContext);
    expect(colors.lightScene, isFalse);
    expect(colors.ink, Colors.white);
    expect(IconTheme.of(backContext).color, colors.ink);
    expect(find.byType(Slider), findsOneWidget);
    await closeReader(tester);
  });

  for (final profile in [AppVisualProfile.moonHiddenSea]) {
    for (final singleBook in [false, true]) {
      testWidgets('正文日夜菜单仅换色：${profile.name}／${singleBook ? '单书滚动' : '全局'}', (
        tester,
      ) async {
        await tester.runAsync(
          () => bookFile.writeAsString(
            List.generate(
              3,
              (chapter) =>
                  '第${chapter + 1}章 模式切换回归\n\n${List.generate(32, (i) => '第$i段，山海间云影流动，少年继续向前。' * 8).join('\n\n')}',
            ).join('\n\n'),
          ),
        );
        await pumpReader(tester, profile: profile);
        final provider = tester
            .element(find.byType(ReadPage))
            .read<ReadConfigProvider>();
        final custom = provider.globalConfig.copyWith(
          fontSize: 24,
          lineHeight: 1.75,
          paragraphSpacing: 13,
          letterSpacing: .4,
          fontFamily: 'serif',
          fontBold: true,
          fontItalic: true,
          pagePaddingHorizontal: 33,
          pagePaddingVertical: 27,
          backgroundColor: const Color(0xFFF6ECD5),
          textColor: const Color(0xFF34291E),
          backgroundImagePath: null,
          flipStyle: singleBook ? PageFlipStyle.scroll : PageFlipStyle.none,
        );
        if (singleBook) {
          await provider.updateBookConfig(bookFile.path, custom);
          await provider.toggleUseGlobalConfig();
        } else {
          await provider.updateGlobalConfig(custom);
        }
        await tester.pump(const Duration(milliseconds: 500));
        await waitFor(
          tester,
          () => tester.widget<ReadView>(find.byType(ReadView)).config.fontBold,
          '自定义排版应已应用',
        );
        await tester.widget<ReadView>(find.byType(ReadView)).onNextPage!();
        await tester.pump(const Duration(milliseconds: 500));
        final before = tester.widget<ReadView>(find.byType(ReadView));
        final state = tester.state(find.byType(ReadView));
        final rect = tester.getRect(find.byType(ReadView));
        expect(before.page.startOffset, greaterThan(0), reason: '覆盖非首屏阅读锚点');
        final shellDark = provider.isAppDarkMode;
        final config = before.config;

        for (final night in [true, false]) {
          if (find.byTooltip('更多').evaluate().isEmpty) {
            await tester.tapAt(const Offset(600, 450));
            await tester.pump(const Duration(milliseconds: 500));
          }
          await tester.tap(find.byTooltip('更多'));
          await tester.pumpAndSettle();
          await tester.tap(find.text(night ? '正文夜间模式' : '正文日间模式'));
          await tester.pump();
          expect(
            find.byType(ReadView),
            findsOneWidget,
            reason: '切换期间不得进入章节加载态',
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          await tester.pump(const Duration(milliseconds: 500));
          final after = tester.widget<ReadView>(find.byType(ReadView));
          expect(after.page, same(before.page));
          expect(after.previousPage, same(before.previousPage));
          expect(after.nextPage, same(before.nextPage));
          expect(after.pageStartOffset, before.pageStartOffset);
          expect(tester.state(find.byType(ReadView)), same(state));
          expect(tester.getRect(find.byType(ReadView)), rect);
          expect(after.config.showNightModeColors, night);
          expect(provider.isAppDarkMode, shellDark);
          expect(after.config.fontFamily, config.fontFamily);
          expect(after.config.fontSize, config.fontSize);
          expect(after.config.fontBold, config.fontBold);
          expect(after.config.fontItalic, config.fontItalic);
          expect(after.config.lineHeight, config.lineHeight);
          expect(after.config.paragraphSpacing, config.paragraphSpacing);
          expect(after.config.letterSpacing, config.letterSpacing);
          expect(
            after.config.pagePaddingHorizontal,
            config.pagePaddingHorizontal,
          );
          expect(after.config.pagePaddingVertical, config.pagePaddingVertical);
          expect(after.config.enableJustify, config.enableJustify);
          expect(after.config.enableIndent, config.enableIndent);
          expect(after.config.enableTextStyles, config.enableTextStyles);
          expect(after.config.indentSource, config.indentSource);
          expect(after.config.lineHeightSource, config.lineHeightSource);
          expect(
            after.config.paragraphSpacingSource,
            config.paragraphSpacingSource,
          );
          expect(after.config.flipStyle, config.flipStyle);
          expect(after.config.textColor, config.textColor);
          expect(after.config.backgroundColor, config.backgroundColor);
          expect(after.config.backgroundImagePath, config.backgroundImagePath);
          expect(
            after.config.backgroundImageOpacity,
            config.backgroundImageOpacity,
          );
          expect(after.config.effectiveTextColor == config.textColor, !night);
          expect(tester.takeException(), isNull);
        }
        await closeReader(tester);
      });
    }
  }

  testWidgets('Moon工具栏无框贴边且仅排除覆盖区绘制，开合保留正文', (tester) async {
    await pumpReader(
      tester,
      profile: AppVisualProfile.moonHiddenSea,
      lightScene: true,
    );
    final before = tester.widget<ReadView>(find.byType(ReadView));
    final state = tester.state(find.byType(ReadView));
    final rect = tester.getRect(find.byType(ReadView));
    await tester.tapAt(const Offset(600, 450));
    await tester.pump(const Duration(milliseconds: 500));
    final top = tester.getRect(find.byType(ReaderTopToolbar));
    final bottom = tester.getRect(find.byType(ReaderBottomToolbar));
    final side = tester.getRect(find.byType(ReaderSideEntry));
    expect(top.left, rect.left);
    expect(top.right, rect.right);
    expect(top.top, rect.top);
    expect(top.height, 56);
    expect(bottom.left, rect.left);
    expect(bottom.right, rect.right);
    expect(bottom.bottom, rect.bottom);
    expect(bottom.height, 164);
    expect(side.left, rect.left);
    expect(side.size, const Size(36, 48));
    for (final isTop in [true, false]) {
      final toolbar = find.byType(
        isTop ? ReaderTopToolbar : ReaderBottomToolbar,
      );
      final colors = MoonReaderSettingsColors.of(tester.element(toolbar));
      final icon = find
          .descendant(of: toolbar, matching: find.byType(Icon))
          .first;
      final ink = IconTheme.of(tester.element(icon)).color!;
      expect(colors.lightScene, isTrue);
      expect(ink, colors.ink);
      final decoration =
          tester
                  .widget<DecoratedBox>(
                    find.byKey(
                      ValueKey(
                        'reader-${isTop ? 'top' : 'bottom'}-toolbar-surface',
                      ),
                    ),
                  )
                  .decoration
              as BoxDecoration;
      final border = decoration.border! as Border;
      expect(decoration.borderRadius, isNull);
      expect(border.left.style, BorderStyle.none);
      expect(border.right.style, BorderStyle.none);
      expect((isTop ? border.top : border.bottom).style, BorderStyle.none);
      expect((isTop ? border.bottom : border.top).width, 1);
      expect((decoration.gradient! as LinearGradient).colors, colors.surface);
      for (final color in (decoration.gradient! as LinearGradient).colors) {
        expect(color.a, inExclusiveRange(0, 1));
        final onWhite = Color.alphaBlend(color, Colors.white);
        final inkOnWhite = Color.alphaBlend(ink, onWhite);
        expect(
          (onWhite.computeLuminance() + .05) /
              (inkOnWhite.computeLuminance() + .05),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
    expect(
      find.descendant(
        of: find.byType(ReadView),
        matching: find.byType(BackdropFilter),
      ),
      findsNothing,
    );
    expect(find.byType(BackdropFilter), findsNWidgets(2));
    Path paperClip() => tester
        .widget<ClipPath>(
          find.byKey(const ValueKey('reader-toolbar-paper-clip')),
        )
        .clipper!
        .getClip(rect.size);
    expect(paperClip().contains(const Offset(1, 1)), isFalse);
    expect(paperClip().contains(Offset(1, rect.height - 1)), isFalse);
    expect(paperClip().contains(side.center - rect.topLeft), isFalse);
    expect(paperClip().contains(rect.size.center(Offset.zero)), isTrue);
    expect(tester.getRect(find.byType(ReadView)), rect);
    expect(tester.state(find.byType(ReadView)), same(state));
    expect(
      tester.widget<ReadView>(find.byType(ReadView)).page,
      same(before.page),
    );
    await tester.tapAt(const Offset(600, 450));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ReaderTopToolbar), findsNothing);
    expect(paperClip().contains(const Offset(1, 1)), isTrue);
    expect(paperClip().contains(Offset(1, rect.height - 1)), isTrue);
    expect(tester.state(find.byType(ReadView)), same(state));
    expect(
      tester.widget<ReadView>(find.byType(ReadView)).page,
      same(before.page),
    );
    expect(tester.takeException(), isNull);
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

  testWidgets('Moon覆盖控件不改变露出正文的背景像素、纸色合成和阅读状态', (tester) async {
    await pumpReader(tester, profile: AppVisualProfile.moonHiddenSea);
    final config = tester
        .element(find.byType(ReadPage))
        .read<ReadConfigProvider>();

    expect(config.globalConfig.useThemeBackground, isFalse);
    final initialView = tester.widget<ReadView>(find.byType(ReadView));
    expect(initialView.config.useAppBackground, isTrue);
    await tester.runAsync(() => config.setUiAppearance(panelOpacity: .18));
    await tester.pumpAndSettle();
    final softened = tester.widget<ReadView>(find.byType(ReadView));
    expect(softened.page, same(initialView.page));
    expect(
      softened.config.backgroundImageOpacity,
      initialView.config.backgroundImageOpacity,
    );
    expect(softened.config.backgroundColor, initialView.config.backgroundColor);
    expect(config.globalConfig.backgroundColor, Colors.transparent);
    await tester.runAsync(() => config.setUiAppearance(reset: true));
    await tester.pumpAndSettle();
    Future<List<int>> exposedPixels() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(renderKey),
      );
      final image = (await tester.runAsync(
        () => boundary.toImage(pixelRatio: 1),
      ))!;
      final data = (await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      ))!;
      final pixels = <int>[];
      for (var y = 400; y < 408; y++) {
        pixels.addAll(
          data.buffer.asUint8List((y * image.width + 1100) * 4, 32),
        );
      }
      image.dispose();
      return pixels;
    }

    for (final paper in [Colors.transparent, const Color(0x803F5872)]) {
      await config.updateGlobalConfig(
        config.globalConfig.copyWith(
          backgroundColor: paper,
          backgroundImageOpacity: .65,
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      final before = tester.widget<ReadView>(find.byType(ReadView));
      final state = tester.state(find.byType(ReadView));
      final rect = tester.getRect(find.byType(ReadView));
      // 无覆盖物时沿用 bb5729e 的底色／图片合成，作为本次像素对照。
      final baseline = await exposedPixels();
      await tester.tapAt(const Offset(600, 450));
      await tester.pump(const Duration(milliseconds: 500));
      expect(await exposedPixels(), orderedEquals(baseline));
      await tester.tap(find.text('目录'));
      await tester.pumpAndSettle();
      final overlay = tester.widget<Container>(
        find.byKey(const ValueKey('reader-navigation-overlay')),
      );
      expect(overlay.color, Colors.transparent);
      final panel = tester.getRect(
        find.byKey(const ValueKey('moon-reader-drawer-panel')),
      );
      expect(panel, Rect.fromLTWH(rect.left, rect.top, 264, rect.height));
      expect(await exposedPixels(), orderedEquals(baseline));
      expect(tester.state(find.byType(ReadView)), same(state));
      expect(tester.getRect(find.byType(ReadView)), rect);
      expect(
        tester.widget<ReadView>(find.byType(ReadView)).page,
        same(before.page),
      );
      expect(
        tester.widget<ReadView>(find.byType(ReadView)).config,
        same(before.config),
      );
      await tester.tapAt(const Offset(1100, 450));
      await tester.pumpAndSettle();
      expect(find.byType(ReaderDrawer), findsNothing);
      expect(await exposedPixels(), orderedEquals(baseline));
    }
    expect(tester.takeException(), isNull);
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
        backgroundImagePath: null,
        textColor: Colors.black87,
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
      final after = tester.widget<ReadView>(find.byType(ReadView));
      expect(after.page, same(before.page));
      expect(after.config.effectiveBackgroundColor, Colors.white);
      expect(after.config.showNightModeColors, isFalse);
      final back = find
          .descendant(of: find.byTooltip('返回书架'), matching: find.byType(Icon))
          .first;
      expect(IconTheme.of(tester.element(back)).color, ReaderChromeColors.ink);
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.activeColor, ReaderChromeColors.progress);
      expect(find.text('目录'), findsOneWidget);
      expect(find.text('朗读'), findsOneWidget);
    }
    await capture(tester, 'toolbar-real-reader-white-paper');
    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    expect(find.text('听书悬浮窗'), findsOneWidget);
    expect(find.byTooltip('刷新正文'), findsNothing, reason: '真实本地书不出现在线操作');
    await tester.tap(find.text('书签列表'));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderDrawer), findsOneWidget);
    expect(find.text('暂无书签'), findsOneWidget);
    expect(tester.state(find.byType(ReadView)), same(beforeState));
    expect(
      tester.widget<ReadView>(find.byType(ReadView)).page,
      same(before.page),
    );
    await tester.tap(
      find.descendant(
        of: find.byType(ReaderDrawer),
        matching: find.byTooltip('关闭'),
      ),
    );
    await tester.pumpAndSettle();
    // 现有导航会收起菜单；再次打开后继续核对目录开合与正文不变。
    await tester.tapAt(const Offset(600, 450));
    await tester.pump(const Duration(milliseconds: 500));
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
      findsOneWidget,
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

  testWidgets('应用主题不改正文，已选山海背景缩略图与主动选图独立可用', (tester) async {
    await pumpReader(tester, loadSavedThemeBackground: true);
    final config = tester
        .element(find.byType(ReadPage))
        .read<ReadConfigProvider>();
    expect(config.globalConfig.useThemeBackground, isTrue);
    if (evidence.isNotEmpty) {
      await config.updateGlobalConfig(
        config.globalConfig.copyWith(fontFamily: 'Microsoft YaHei'),
      );
      await tester.pump(const Duration(milliseconds: 500));
    }
    final original = tester.widget<ReadView>(find.byType(ReadView));
    final originalState = tester.state(find.byType(ReadView));
    final originalSize = tester.getSize(find.byType(ReadView));
    final savedReader = config.globalConfig;
    await config.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
    expect(config.globalConfig, same(savedReader));
    await waitFor(
      tester,
      () =>
          tester
              .widget<ReadView>(find.byType(ReadView))
              .config
              .backgroundColor ==
          const Color(0xFFF7FAFC),
      '已选阅读配置的日间显示为洁净纸面',
    );
    final moon = tester.widget<ReadView>(find.byType(ReadView));
    final sceneAsset = config.appBackgroundCatalog
        .background('moon_lake')
        .asset;
    expect(config.globalConfig.backgroundImagePath, sceneAsset);
    expect(moon.backgroundImage, isNull);
    expect(moon.config.backgroundImagePath, isNull);
    expect(moon.config.backgroundColor, const Color(0xFFF7FAFC));
    expect(moon.config.effectiveBackgroundImageOpacity, 0);
    expect(
      config.globalConfig.backgroundColor,
      Colors.transparent,
      reason: '柔白显示配置不覆盖保存的纸色',
    );
    expect(moon.config.textColor, const Color(0xFF333333));
    expect(moon.page, same(original.page));
    expect(tester.state(find.byType(ReadView)), same(originalState));
    expect(tester.getSize(find.byType(ReadView)), originalSize);
    await capture(tester, 'moon-reader-synced-background');

    await tester.tapAt(const Offset(600, 450));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('设置'));
    await tester.pump(const Duration(milliseconds: 500));
    final thumbnail = find.byWidgetPredicate((widget) {
      if (widget is! Image || widget.image is! ResizeImage) return false;
      final resized = widget.image as ResizeImage;
      if (resized.width != 256) return false;
      final provider = resized.imageProvider;
      return provider is AssetImage && provider.assetName == sceneAsset;
    });
    await waitFor(tester, () => thumbnail.evaluate().isNotEmpty, '有效内置预设显示');
    expect(thumbnail, findsOneWidget, reason: '阅读设置缩略图也必须支持内置asset');
    await tester.ensureVisible(thumbnail);
    await tester.pump(const Duration(milliseconds: 500));
    await waitFor(
      tester,
      () => find
          .descendant(of: thumbnail, matching: find.byType(RawImage))
          .evaluate()
          .any((element) => (element.widget as RawImage).image != null),
      '真实设置缩略图必须完成图片解码',
    );
    expect(find.byIcon(Icons.broken_image_outlined), findsNothing);
    await capture(tester, 'moon-reader-background-settings');
    await tester.tap(find.byTooltip('关闭'));
    await tester.pump(const Duration(milliseconds: 500));

    final data = await rootBundle.load(sceneAsset);
    final file = File('${tempDir.path}/custom-reader.png');
    await tester.runAsync(() => file.writeAsBytes(data.buffer.asUint8List()));
    await config.setBackgroundImagePath(file.path);
    expect(config.globalConfig.useThemeBackground, isFalse);
    await waitFor(tester, () {
      final image = tester
          .widget<ReadView>(find.byType(ReadView))
          .backgroundImage;
      return image != null;
    }, '原有文件背景读取仍可替换内置asset');
    final customImage = tester
        .widget<ReadView>(find.byType(ReadView))
        .backgroundImage!;
    await config.clearBackgroundImage();
    await tester.pump();
    expect(customImage.debugDisposed, isTrue, reason: '清除背景释放上一张ui.Image');
    expect(
      tester.widget<ReadView>(find.byType(ReadView)).backgroundImage,
      isNull,
    );
    await config.updateGlobalConfig(
      config.globalConfig.copyWith(
        backgroundImagePath: 'assets/themes/not-found.png',
      ),
    );
    await tester.pump();
    expect(
      tester.widget<ReadView>(find.byType(ReadView)).config.backgroundColor,
      const Color(0xFFF7FAFC),
      reason: '日间黑字缺图时保留高明度柔白兜底',
    );
    expect(
      config.globalConfig.backgroundColor,
      Colors.transparent,
      reason: '绘制兜底不写回阅读偏好',
    );
    await config.updateGlobalConfig(
      config.globalConfig.copyWith(
        backgroundColor: const Color(0xFFF6ECD5),
        textColor: Colors.black87,
      ),
    );
    await tester.pump();
    expect(
      tester.widget<ReadView>(find.byType(ReadView)).config.backgroundColor,
      const Color(0xFFF6ECD5),
      reason: '用户非透明纸色优先于内置图失败兜底',
    );
    await config.clearBackgroundImage();
    await tester.pump(const Duration(milliseconds: 500));
    final customized = tester.widget<ReadView>(find.byType(ReadView));
    expect(customized.backgroundImage, isNull);
    expect(customized.config.backgroundImagePath, isNull);
    expect(customized.config.backgroundColor, const Color(0xFFF6ECD5));
    expect(customized.page, same(original.page));
    expect(tester.state(find.byType(ReadView)), same(originalState));
    expect(tester.getSize(find.byType(ReadView)), originalSize);
    expect(tester.takeException(), isNull);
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

  for (final profile in [AppVisualProfile.moonHiddenSea]) {
    testWidgets('${profile.name} 朗读控制条不遮挡底部菜单', (tester) async {
      await pumpReader(tester, profile: profile);
      final tts = tester.element(find.byType(ReadPage)).read<TtsProvider>();
      try {
        await tester.tapAt(const Offset(600, 450));
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }

        // Use the real provider with a pending native playback, not an instantly
        // completed chapter. Waiting alternates real IO and widget fake time.
        await tester.tap(find.text('朗读'));
        final controlBar = find.byType(TtsControlBar);
        await waitFor(
          tester,
          () =>
              pendingSpeech != null &&
              tts.isPlaying &&
              controlBar.evaluate().isNotEmpty,
          '朗读必须已经开始且控制条已显示，再比较菜单与控制条',
        );

        expect(controlBar, findsOneWidget);

        // 开始朗读会先收起菜单；重新唤出菜单后再比较实际同时可见的区域。
        if (find.text('目录').evaluate().isEmpty) {
          await tester.tapAt(const Offset(600, 450));
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
        }
        expect(find.text('目录'), findsOneWidget, reason: '朗读中重新唤出底部菜单');

        // 控制条与底部菜单必须纵向分开：控制条整体位于图标行上方。
        final controlBarRect = tester.getRect(controlBar);
        final catalogRect = tester.getRect(find.text('目录'));
        expect(
          controlBarRect.bottom,
          lessThanOrEqualTo(catalogRect.top),
          reason: '控制条压住了底部按钮行，收起它的开关会点不到',
        );
      } finally {
        // Finish native stop while the provider is still mounted and alive.
        try {
          await pumpReaderTestTask(tester, tts.stop(), '朗读应在卸载阅读页前停止');
        } finally {
          await closeReader(tester);
        }
      }
    });
  }

  testWidgets('Moon实际ReadPage朗读条共显及隐藏不影响正文分页配置', (tester) async {
    await pumpReader(
      tester,
      profile: AppVisualProfile.moonHiddenSea,
      ttsFactory: _ReaderPresentationTts.new,
    );
    final config = tester
        .element(find.byType(ReadPage))
        .read<ReadConfigProvider>();
    await config.updateGlobalConfig(
      config.globalConfig.copyWith(
        fontFamily: 'Microsoft YaHei',
        backgroundColor: Colors.white,
        backgroundImagePath: null,
        textColor: Colors.black87,
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    final view = tester.widget<ReadView>(find.byType(ReadView));
    final viewState = tester.state(find.byType(ReadView));
    final viewSize = tester.getSize(find.byType(ReadView));
    await tester.tapAt(const Offset(600, 450));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('控制条'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('朗读 12/86'), findsOneWidget);
    final bar = tester.getRect(
      find.byKey(const ValueKey('reader-tts-surface')),
    );
    final menu = tester.getRect(
      find.byKey(const ValueKey('reader-bottom-toolbar-surface')),
    );
    expect(menu.top - bar.bottom, 10);
    await capture(tester, 'tts-real-reader-menu');
    expect(find.text('悬浮窗'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(TtsControlBar),
        matching: find.byTooltip('设置'),
      ),
    );
    await tester.pumpAndSettle();
    final settings = tester.getRect(
      find.byKey(const ValueKey('reader-tts-settings-surface')),
    );
    expect(settings.width, lessThanOrEqualTo(660));
    expect(settings.height, lessThanOrEqualTo(440));
    expect(settings.bottom, lessThanOrEqualTo(bar.top - 12));
    final foreground = find
        .ancestor(of: find.byType(ReadView), matching: find.byType(ClipPath))
        .last;
    final box = tester.renderObject<RenderBox>(foreground);
    final path = tester.widget<ClipPath>(foreground).clipper!.getClip(box.size);
    expect(
      path.contains(box.globalToLocal(settings.center)),
      isFalse,
      reason: '弹窗覆盖区必须排除正文和纸面，不能仅用低透明渐变盖字',
    );
    expect(tester.state(find.byType(ReadView)), same(viewState));
    expect(tester.getSize(find.byType(ReadView)), viewSize);
    expect(
      tester.widget<ReadView>(find.byType(ReadView)).page,
      same(view.page),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    final restored = tester
        .widget<ClipPath>(foreground)
        .clipper!
        .getClip(box.size);
    expect(restored.contains(box.globalToLocal(settings.center)), isTrue);
    await tester.tap(find.byTooltip('隐藏控制条'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('reader-tts-surface')), findsNothing);
    expect(
      tester.element(find.byType(ReadPage)).read<TtsProvider>().state,
      TtsState.paused,
    );
    final after = tester.widget<ReadView>(find.byType(ReadView));
    expect(tester.state(find.byType(ReadView)), same(viewState));
    expect(tester.getSize(find.byType(ReadView)), viewSize);
    expect(after.page, same(view.page));
    // 固定白纸基线不经缺图 copyWith 回退，可严格验证配置对象未被替换。
    expect(after.config, same(view.config));
    expect(tester.takeException(), isNull);
    await closeReader(tester);
    // ReadPage.dispose 的零延时 TTS 清理需推进 FakeAsync 时间，pump() 只排微任务。
    await tester.pump(const Duration(milliseconds: 1));
  });

  for (final darkPaper in [false, true]) {
    testWidgets('Moon主题设置共享场景且排除${darkPaper ? '深' : '浅'}色纸面和控件绘制', (
      tester,
    ) async {
      await pumpReader(tester, profile: AppVisualProfile.moonHiddenSea);
      final config = tester
          .element(find.byType(ReadPage))
          .read<ReadConfigProvider>();
      await config.updateGlobalConfig(
        config.globalConfig.copyWith(
          backgroundImagePath: null,
          fontFamily: evidence.isEmpty
              ? config.globalConfig.fontFamily
              : 'Microsoft YaHei',
          backgroundColor: darkPaper ? Colors.black : Colors.white,
          textColor: darkPaper ? Colors.white : Colors.black,
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      final before = tester.widget<ReadView>(find.byType(ReadView));
      final beforeState = tester.state(find.byType(ReadView));
      final beforeSize = tester.getSize(find.byType(ReadView));
      await tester.tapAt(const Offset(600, 450));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();
      final panel = find.byKey(const ValueKey('moon-reader-settings-panel'));
      final clip = find
          .ancestor(of: find.byType(ReadView), matching: find.byType(ClipPath))
          .last; // 外层负责设置弹层，内层仅负责工具栏。
      final scene = find.descendant(
        of: find.byType(AppBackgroundImage),
        matching: find.byType(Image),
      );
      Future<void> settleScene() async {
        final image = tester.widget<Image>(scene);
        await tester.runAsync(
          () => precacheImage(image.image, tester.element(scene)),
        );
        await tester.pump();
        await tester.pump();
      }

      Future<List<int>> pixels(Rect area) async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(renderKey),
        );
        final image = (await tester.runAsync(
          () => boundary.toImage(pixelRatio: 1),
        ))!;
        final data = (await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
        ))!;
        final local = area.shift(-boundary.localToGlobal(Offset.zero));
        final result = <int>[];
        for (var y = local.top.ceil(); y < local.bottom.floor(); y++) {
          result.addAll(
            data.buffer.asUint8List(
              (y * image.width + local.left.ceil()) * 4,
              (local.right.floor() - local.left.ceil()) * 4,
            ),
          );
        }
        image.dispose();
        return result;
      }

      await settleScene();
      final originalPage = before.page;
      final originalPaper = before.config.effectiveBackgroundColor;
      // Both snapshots retain the real populated reader and lower controls.
      // Change their paint, then prove the complete surface interior is equal.
      Future<void> verifyExclusion() async {
        final rect = tester.getRect(panel).deflate(26);
        final clipBox = tester.renderObject<RenderBox>(clip);
        final path = tester
            .widget<ClipPath>(clip)
            .clipper!
            .getClip(clipBox.size);
        expect(path.contains(clipBox.globalToLocal(rect.topLeft)), isFalse);
        expect(path.contains(clipBox.globalToLocal(rect.bottomRight)), isFalse);
        // ColoredBox's render type is private to Flutter; its public color
        // property is changed only by this paint-level A/B probe.
        final dynamic paper = tester.renderObject(
          find.descendant(of: clip, matching: find.byType(ColoredBox)).first,
        );
        final oldColor = paper.color;
        final controls = find
            .descendant(
              of: find.byType(ReadPage),
              matching: find.byType(RichText),
            )
            .evaluate()
            .map((e) => e.renderObject)
            .whereType<RenderParagraph>()
            .where((p) => ['朗读', '设置', '目录'].contains(p.text.toPlainText()))
            .toList();
        expect(controls, isNotEmpty);
        final oldText = controls.map((p) => p.text).toList();
        final a = await pixels(rect);
        paper.color = Colors.purple;
        for (final p in controls) {
          p.text = TextSpan(text: 'WW', style: p.text.style);
        }
        await tester.pump();
        expect(
          await pixels(rect),
          orderedEquals(a),
          reason: 'Covered real paper and control paint must be excluded.',
        );
        // Positive control retains those same nonempty states and disables only clips.
        debugDisableClipLayers = true;
        addTearDown(() => debugDisableClipLayers = false);
        for (final e in find.byType(ClipPath).evaluate()) {
          e.renderObject!.markNeedsPaint();
        }
        await tester.pump();
        final exposedB = await pixels(rect);
        paper.color = oldColor;
        for (var i = 0; i < controls.length; i++) {
          controls[i].text = oldText[i];
        }
        await tester.pump();
        expect(
          await pixels(rect),
          isNot(orderedEquals(exposedB)),
          reason: 'The check must detect missing foreground exclusion.',
        );
        debugDisableClipLayers = false;
        for (final e in find.byType(ClipPath).evaluate()) {
          e.renderObject!.markNeedsPaint();
        }
        await tester.pump();
      }

      await verifyExclusion();
      final rect = tester.getRect(panel);
      final sceneProbe = Rect.fromLTWH(rect.right - 80, rect.top + 24, 8, 8);
      final throughGlass = await pixels(sceneProbe);
      final sceneRender = tester.renderObject<RenderImage>(
        find.descendant(of: scene, matching: find.byType(RawImage)),
      );
      final originalAlignment = sceneRender.alignment;
      sceneRender.alignment = Alignment.centerLeft;
      await tester.pump();
      expect(await pixels(sceneProbe), isNot(orderedEquals(throughGlass)));
      sceneRender.alignment = originalAlignment;
      await tester.pump();
      await capture(
        tester,
        'theme-real-reader-${darkPaper ? 'dark' : 'light'}-1200',
      );
      tester.view.physicalSize = const Size(900, 800);
      await tester.pumpAndSettle();
      await settleScene();
      await verifyExclusion();
      await capture(
        tester,
        'theme-real-reader-${darkPaper ? 'dark' : 'light'}-900',
      );
      // Tab changes and no-image resize use the same geometry notification.
      await tester.tap(find.text('更多'));
      await tester.pumpAndSettle();
      await verifyExclusion();
      await tester.tap(find.text('主题'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(tester.state(find.byType(ReadView)), same(beforeState));
      expect(
        tester
            .widget<ReadView>(find.byType(ReadView))
            .config
            .effectiveBackgroundColor,
        originalPaper,
      );
      // Restore the original viewport before asserting original pagination identity.
      tester.view.physicalSize = const Size(1200, 900);
      await tester.pumpAndSettle();
      // The production resize debouncer is a Timer, so settling frame
      // callbacks alone does not complete the legitimate reflow.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(ReadView)), beforeSize);
      // Resizing legitimately repaginates; reopening at the stable size must not.
      final resizedPage = tester.widget<ReadView>(find.byType(ReadView)).page;
      expect(originalPage, isNotNull);
      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ReadView>(find.byType(ReadView)).page,
        same(resizedPage),
      );
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ReadView>(find.byType(ReadView)).page,
        same(resizedPage),
      );
      expect(tester.takeException(), isNull);
      await closeReader(tester);
      await tester.runAsync(progress.persistNow);
      await tester.pump(const Duration(milliseconds: 1));
    });
  }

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
