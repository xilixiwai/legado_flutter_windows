import 'dart:async';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/main_menu/moon_main_menu.dart';
import 'package:legado_windows/ui/rss/rss_page.dart';
import 'package:legado_windows/ui/search/search_page.dart';
import 'package:legado_windows/ui/settings/app_background_settings.dart';
import 'package:legado_windows/ui/settings/settings_page.dart';
import 'package:legado_windows/ui/theme/app_background.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:legado_windows/utils/logger.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/config/ui_appearance.dart';

const _settingsSceneKey = ValueKey('settings-scene-render');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late BookshelfProvider shelf;
  late ReadConfigProvider read;
  late PrivacyModeProvider privacy;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'fixture_keep': true});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db
        .into(db.books)
        .insert(
          BooksCompanion.insert(
            bookUrl: const Value('fixture://keep'),
            name: const Value('保留的测试书'),
          ),
        );
    read = ReadConfigProvider();
    await read.load();
    await read.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
    shelf = BookshelfProvider(db);
    await shelf.loadBooks();
    await shelf.loadGroups();
    privacy = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacy.initialize();
  });

  tearDown(() async {
    shelf.dispose();
    read.dispose();
    privacy.dispose();
    await db.close();
  });

  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(1440, 960),
    double scale = 1,
    bool light = false,
    Color? sceneBackground,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: db),
          ChangeNotifierProvider.value(value: read),
          ChangeNotifierProvider.value(value: shelf),
          ChangeNotifierProvider.value(value: privacy),
        ],
        child: Consumer<ReadConfigProvider>(
          builder: (_, value, _) => MaterialApp(
            theme: value.isAppDarkMode
                ? AppTheme.dark(profile: value.appVisualProfile)
                : AppTheme.light(profile: value.appVisualProfile),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: MoonSceneScope(
                needsTextBacking: light,
                panelOpacity: value.uiAppearance.panelOpacity,
                child: RepaintBoundary(
                  key: _settingsSceneKey,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (sceneBackground != null)
                        ColoredBox(color: sceneBackground),
                      child!,
                    ],
                  ),
                ),
              ),
            ),
            home: const SettingsPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder buttonFor(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byType(OutlinedButton),
  );

  Future<void> reveal(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        300,
        scrollable: find.byType(Scrollable).first,
      );
    } else {
      await tester.ensureVisible(target);
    }
    await tester.pumpAndSettle();
  }

  Future<void> expectRenderedContrast(
    WidgetTester tester,
    Finder text, {
    required String reason,
  }) async {
    final element = tester.element(text);
    final widget = tester.widget<Text>(text);
    final foreground =
        widget.style?.color ?? DefaultTextStyle.of(element).style.color!;
    final rect = tester.getRect(text);
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_settingsSceneKey),
    );
    // The gap immediately before the glyphs has the same local panel and
    // backing as the text, without sampling an antialiased glyph edge.
    final point = boundary.globalToLocal(Offset(rect.left - 3, rect.center.dy));
    final image = (await tester.runAsync(
      () => boundary.toImage(pixelRatio: 1),
    ))!;
    try {
      final bytes = (await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      ))!;
      final offset = (point.dy.floor() * image.width + point.dx.floor()) * 4;
      final background = Color.fromARGB(
        bytes.getUint8(offset + 3),
        bytes.getUint8(offset),
        bytes.getUint8(offset + 1),
        bytes.getUint8(offset + 2),
      );
      expect(background.a, 1, reason: reason);
      final renderedForeground = Color.alphaBlend(foreground, background);
      final a = renderedForeground.computeLuminance();
      final b = background.computeLuminance();
      final contrast = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
      expect(contrast, greaterThanOrEqualTo(4.5), reason: reason);
    } finally {
      image.dispose();
    }
  }

  Future<void> confirmReaderSetting(WidgetTester tester) async {
    await tester.runAsync(() async {
      final saved = Completer<void>();
      void onSaved() => saved.complete();

      read.addListener(onSaved);
      try {
        await tester.tap(find.text('确定'));
        await saved.future.timeout(const Duration(seconds: 5));
      } finally {
        read.removeListener(onSaved);
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> mountApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tempProgress = TempProgressManager.forTesting(
      'build/task-tmp/app-settings-20261203/progress.json',
    );
    addTearDown(tempProgress.resetForTesting);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: privacy),
          ChangeNotifierProvider(create: (_) => TtsProvider(db)),
        ],
        child: AppDataScope(database: db, tempProgress: tempProgress),
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectSceneRouteReady(WidgetTester tester, Finder page) {
    final route = ModalRoute.of(tester.element(page))!;
    expect(route.animation!.status, AnimationStatus.completed);
    expect(route.reverseTransitionDuration, Duration.zero);
    expect(
      find.ancestor(of: page, matching: find.byType(AppThemeBackdrop)),
      findsOneWidget,
    );
  }

  testWidgets('透明度滑块统一更新表面并独立保存、恢复默认', (tester) async {
    await mount(tester);
    final paper = read.globalConfig;
    Future<void> change(VoidCallback action) async {
      await tester.runAsync(() async {
        final saved = Completer<void>();
        void listener() => saved.complete();
        read.addListener(listener);
        try {
          action();
          await saved.future.timeout(const Duration(seconds: 5));
        } finally {
          read.removeListener(listener);
        }
      });
      await tester.pumpAndSettle();
    }

    final glass = find.byKey(const ValueKey('ui-glass-transparency-slider'));
    final previewPanel = find.descendant(
      of: find.byKey(const ValueKey('ui-glass-transparency-preview')),
      matching: find.byType(MoonGlassPanel),
    );
    expect(previewPanel, findsOneWidget);
    final originalPreview = tester
        .widget<MoonGlassPanel>(previewPanel)
        .gradient!
        .colors;
    final softness = find.byKey(
      const ValueKey('reader-background-softness-slider'),
    );
    await change(() => tester.widget<Slider>(glass).onChanged!(.82));
    expect(read.uiAppearance.panelOpacity, closeTo(.18, .001));
    final theme = Theme.of(tester.element(glass));
    expect(
      theme.extension<MoonThemeTokens>()!.panelOpacity,
      closeTo(.18, .001),
    );
    expect(theme.cardTheme.color!.a, lessThan(.2));
    final changedPreview = tester
        .widget<MoonGlassPanel>(previewPanel)
        .gradient!
        .colors;
    expect(changedPreview.length, originalPreview.length);
    for (var i = 0; i < changedPreview.length; i++) {
      expect(changedPreview[i].a, lessThan(originalPreview[i].a));
    }
    expect(softness, findsNothing);
    expect(
      find.byKey(const ValueKey('ui-glass-transparency-preview')),
      findsOneWidget,
    );
    expect(read.globalConfig, same(paper));
    final reset = find.byKey(const ValueKey('restore-ui-transparency'));
    await tester.ensureVisible(reset);
    await tester.runAsync(() async {
      await tester.tap(reset);
      await Future<void>.delayed(const Duration(milliseconds: 30));
    });
    await tester.pumpAndSettle();
    expect(read.uiAppearance.toJson(), const UiAppearance().toJson());
    expect(
      tester.widget<MoonGlassPanel>(previewPanel).gradient!.colors,
      originalPreview,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '真实应用入口首帧显示设置，侧栏与返回可用',
    (tester) async {
      await mountApp(tester);
      final settingsNavigation = find.widgetWithText(InkWell, '设置');
      final discoverNavigation = find.widgetWithText(InkWell, '发现');
      final selectedSettings = find.ancestor(
        of: settingsNavigation,
        matching: find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.selected == true,
        ),
      );
      await tester.tap(settingsNavigation);
      await tester.pump();
      expect(find.byType(SettingsPage), findsOneWidget);
      expectSceneRouteReady(tester, find.byType(SettingsPage));
      expect(selectedSettings, findsOneWidget);

      await tester.tap(discoverNavigation);
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsNothing);
      expect(find.byType(SearchPage), findsOneWidget);

      await tester.tap(settingsNavigation);
      await tester.pump();
      await tester.tap(find.byTooltip('返回'));
      await tester.pump();
      expect(find.byType(SettingsPage), findsNothing);
      expect(find.byType(SearchPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'RSS 从主菜单首帧沿用共享背景，返回书架',
    (tester) async {
      await mountApp(tester);
      await tester.tap(find.widgetWithText(InkWell, '主菜单'));
      await tester.pumpAndSettle();
      final rss = find.descendant(
        of: find.byType(MoonMainMenu),
        matching: find.widgetWithText(TextButton, 'RSS 阅读'),
      );
      await tester.ensureVisible(rss);
      await tester.pumpAndSettle();
      expect(rss.hitTestable(), findsOneWidget);
      await tester.tap(rss);
      await tester.pump();
      expectSceneRouteReady(tester, find.byType(RssPage));
      await tester.tap(find.widgetWithText(TextButton, '返回'));
      await tester.pumpAndSettle();
      expect(find.byType(RssPage), findsNothing);
      await tester.tap(find.widgetWithText(InkWell, '主菜单'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(rss);
      await tester.pumpAndSettle();
      expect(rss.hitTestable(), findsOneWidget);
      await tester.tap(rss);
      await tester.pump();
      expectSceneRouteReady(tester, find.byType(RssPage));
      await tester.tap(find.widgetWithText(TextButton, '返回'));
      await tester.pumpAndSettle();
      expect(find.byType(RssPage), findsNothing);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('滚动后启用调试模式并展开细分开关，仍可滚动到底', (tester) async {
    final wasEnabled = LogConfig.isDebugMode;
    addTearDown(() => LogConfig.isDebugMode = wasEnabled);
    LogConfig.isDebugMode = false;
    await mount(tester);
    final debugMode = find.widgetWithText(SwitchListTile, '调试模式');
    await reveal(tester, debugMode);
    await tester.drag(find.byType(ListView).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await reveal(tester, debugMode);
    await tester.tap(debugMode);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final flags = find.text('细分调试开关');
    await reveal(tester, flags);
    await tester.tap(flags);
    await tester.pumpAndSettle();
    await reveal(tester, find.text('恢复默认调试开关'));
    expect(find.text('恢复默认调试开关').hitTestable(), findsOneWidget);
    await reveal(tester, find.text('技术栈'));
    expect(find.text('技术栈').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('四组设置读取真实配置，玻璃透出共享背景', (tester) async {
    await tester.runAsync(() async {
      await read.updateGlobalConfig(
        read.globalConfig.copyWith(fontSize: 24, lineHeight: 2.1),
      );
      shelf.setViewMode(BookshelfView.list);
      shelf.setGridColumnCount(6);
    });
    await mount(tester);
    expect(find.text('界面与外观'), findsOneWidget);
    expect(find.text('阅读设置'), findsOneWidget);
    expect(find.text('书架设置'), findsOneWidget);
    expect(find.text('24 号'), findsOneWidget);
    expect(find.text('2.1 倍'), findsOneWidget);
    expect(find.text('列表模式'), findsOneWidget);
    expect(find.text('6 列'), findsOneWidget);
    expect(find.text('自定义规则'), findsOneWidget);
    expect(find.byType(AppBackgroundImage), findsNWidgets(2));
    final preview = find.byKey(const ValueKey('ui-glass-transparency-preview'));
    final previewPanels = find.descendant(
      of: preview,
      matching: find.byType(MoonGlassPanel),
    );
    final groupPanels = find
        .byType(MoonGlassPanel)
        .evaluate()
        .where((element) => !previewPanels.evaluate().contains(element));
    final glass = groupPanels.map(
      (element) => element.widget as MoonGlassPanel,
    );
    expect(glass, isNotEmpty);
    for (final panel in glass) {
      expect(panel.shadow, isFalse);
      expect(panel.frosted, isFalse);
      expect(panel.gradient!.colors.every((color) => color.a < .31), isTrue);
    }
    expect(preview, findsOneWidget);
    expect(tester.widget<ClipRRect>(preview).clipBehavior, isNot(Clip.none));
    expect(previewPanels, findsOneWidget);
    final previewPanel = tester.widget<MoonGlassPanel>(previewPanels);
    expect(previewPanel.shadow, isFalse);
    expect(previewPanel.frosted, isTrue);
    final localFrost = find.descendant(
      of: preview,
      matching: find.byType(BackdropFilter),
    );
    expect(localFrost, findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(
      find.ancestor(of: localFrost, matching: find.byType(ClipRRect)),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('字号、行距和书架布局沿原弹窗保存并回显', (tester) async {
    await mount(tester);
    await tester.tap(buttonFor('${read.globalConfig.fontSize.toInt()} 号'));
    await tester.pumpAndSettle();
    tester
        .widget<Slider>(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Slider),
          ),
        )
        .onChanged!(28);
    await tester.pump();
    await confirmReaderSetting(tester);
    expect(read.globalConfig.fontSize, 28);
    expect(find.text('28 号'), findsOneWidget);

    await tester.tap(
      buttonFor('${read.globalConfig.lineHeight.toStringAsFixed(1)} 倍'),
    );
    await tester.pumpAndSettle();
    tester
        .widget<Slider>(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Slider),
          ),
        )
        .onChanged!(2.2);
    await tester.pump();
    await confirmReaderSetting(tester);
    expect(read.globalConfig.lineHeight, 2.2);
    expect(find.text('2.2 倍'), findsOneWidget);

    await reveal(tester, buttonFor('网格模式'));
    await tester.tap(buttonFor('网格模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('列表'));
    await tester.pumpAndSettle();
    expect(shelf.viewMode, BookshelfView.list);
    expect(find.text('列表模式'), findsOneWidget);
    final reloaded = ReadConfigProvider();
    await tester.runAsync(reloaded.load);
    expect(reloaded.globalConfig.fontSize, 28);
    expect(reloaded.globalConfig.lineHeight, 2.2);
    reloaded.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('更多阅读设置、缓存与关于仍可访问', (tester) async {
    await mount(tester);
    await reveal(tester, find.text('更多阅读设置'));
    await tester.tap(find.text('更多阅读设置'));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('记住阅读位置'));
    final remember = find.widgetWithText(SwitchListTile, '记住阅读位置');
    final previous = read.globalConfig.rememberPosition;
    await tester.tap(remember);
    await tester.pumpAndSettle();
    expect(read.globalConfig.rememberPosition, !previous);
    await reveal(tester, find.text('翻页动画'));
    expect(find.text('翻页动画').hitTestable(), findsOneWidget);
    await reveal(tester, find.text('临时书缓存保留天数'));
    expect(find.text('临时书缓存保留天数').hitTestable(), findsOneWidget);
    await reveal(tester, find.text('版本'));
    expect(find.text('技术栈'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('深色模式仅更新外壳，应用背景入口沿用原页面', (tester) async {
    await mount(tester);
    final before = read.globalConfig;
    final previous = read.isAppDarkMode;
    await tester.tap(buttonFor(previous ? '开启' : '关闭'));
    await tester.pumpAndSettle();
    expect(read.isAppDarkMode, !previous);
    expect(read.globalConfig, same(before));
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('app_dark_mode'), !previous);
    await tester.tap(buttonFor('跟随主题'));
    await tester.pumpAndSettle();
    expect(find.byType(AppBackgroundSettingsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('数据管理显示当前资料库，取消恢复和清空保留数据', (tester) async {
    await tester.runAsync(
      () => privacy.setPasswordAndUnlock('fixture-password'),
    );
    await mount(tester);
    await reveal(tester, find.text('恢复数据'));
    expect(find.textContaining('备份与管理隐私资料库'), findsOneWidget);
    await tester.tap(find.text('恢复数据'));
    await tester.pumpAndSettle();
    expect(find.textContaining('恢复将覆盖当前隐私资料库中的书籍'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('清空数据'));
    await tester.pumpAndSettle();
    expect(find.text('确定要清空所有数据吗？此操作不可恢复！'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    final books = await tester.runAsync(() => db.select(db.books).get());
    expect(books!.single.bookUrl, 'fixture://keep');
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('fixture_keep'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('640宽150%文字与浅深前景，操作可滚动到达', (tester) async {
    for (final dark in [false, true]) {
      await tester.runAsync(() => read.setAppDarkMode(dark));
      for (final scene in [
        (
          name: '默认暗场景',
          background: const Color(0xFF122C49),
          backing: false,
          opacity: .26,
        ),
        (name: '纯白自选图', background: Colors.white, backing: true, opacity: .26),
        (
          name: '纯黑自选图 dim=0',
          background: Colors.black,
          backing: true,
          opacity: .26,
        ),
        (
          name: '纯黑自选图 dim=0 16%面板',
          background: Colors.black,
          backing: true,
          opacity: .16,
        ),
        (
          name: '纯黑自选图 dim=0 44%面板',
          background: Colors.black,
          backing: true,
          opacity: .44,
        ),
      ]) {
        final reason = 'dark=$dark ${scene.name}';
        await tester.runAsync(
          () => read.setUiAppearance(panelOpacity: scene.opacity),
        );
        await mount(
          tester,
          size: const Size(640, 900),
          scale: 1.5,
          light: scene.backing,
          sceneBackground: scene.background,
        );
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        final heading = tester.widget<Text>(find.text('界面与外观'));
        expect(
          heading.style!.color,
          scene.backing ? const Color(0xFF19365D) : Colors.white,
          reason: reason,
        );
        await expectRenderedContrast(
          tester,
          find.text('界面与外观'),
          reason: '$reason 主文字',
        );
        await expectRenderedContrast(
          tester,
          find.text('月隐山海'),
          reason: '$reason 次文字',
        );
        await reveal(tester, find.text('清空数据'));
        expect(find.text('清空数据').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('历史主题回退当前设置且没有旧主题选择按钮', (tester) async {
    await tester.runAsync(
      () => read.setAppVisualProfile(AppVisualProfile.quietLibrary),
    );
    await mount(tester);
    expect(read.appVisualProfile, AppVisualProfile.moonHiddenSea);
    expect(find.text('应用外观'), findsNothing);
    expect(find.text('应用主题'), findsOneWidget);
    expect(find.text('月隐山海'), findsOneWidget);
    final themeInfo = tester.widget<ListTile>(
      find.ancestor(of: find.text('应用主题'), matching: find.byType(ListTile)),
    );
    expect(themeInfo.onTap, isNull);
    expect(themeInfo.trailing, isNull);
    final route = buildMoonPageRoute<void>(
      tester.element(find.byType(SettingsPage)),
      builder: (_) => const SettingsPage(),
    );
    expect(route.transitionDuration, Duration.zero);
    await reveal(tester, find.text('更多阅读设置'));
    expect(find.text('更多阅读设置').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
