import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/providers/book_detail_provider.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/chapter_provider.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/reading_stats_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/rss_provider.dart';
import 'package:legado_windows/providers/search_provider.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/providers/rule_sub_provider.dart';
import 'package:legado_windows/ui/bookshelf/bookshelf_page.dart';
import 'package:legado_windows/ui/main_menu/moon_main_menu.dart';
import 'package:legado_windows/ui/rss/rss_page.dart';
import 'package:legado_windows/ui/theme/app_icons.dart';
import 'package:legado_windows/ui/theme/app_background.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_chrome.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:legado_windows/ui/theme/moon_window_chrome.dart';
import 'package:legado_windows/ui/theme/moon_shelf_search.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/reader_lifecycle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase database;
  late PrivacyModeProvider privacyMode;
  late ReadConfigProvider readConfig;
  late List<String> windowCalls;
  var databaseClosed = false;
  Future<void> Function()? closeCurrentApp;

  setUp(() async {
    windowCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('window_manager'), (
          call,
        ) async {
          windowCalls.add(call.method);
          if (call.method == 'isMaximized' || call.method == 'isFullScreen') {
            return false;
          }
          return null;
        });
    SharedPreferences.setMockInitialValues({});
    database = AppDatabase.forTesting(NativeDatabase.memory());
    databaseClosed = false;
    privacyMode = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacyMode.initialize();
    readConfig = ReadConfigProvider();
    await readConfig.load();
  });

  tearDown(() async {
    privacyMode.dispose();
    readConfig.dispose();
    if (!databaseClosed) {
      await database.close().timeout(const Duration(seconds: 5));
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('window_manager'), null);
  });

  void testMainWidgets(String description, WidgetTesterCallback callback) {
    testWidgets(description, (tester) async {
      closeCurrentApp = null;
      try {
        await callback(tester);
      } finally {
        await closeCurrentApp?.call();
      }
    });
  }

  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(1280, 900),
    double textScale = 1,
    AppVisualProfile profile = AppVisualProfile.moonHiddenSea,
    bool dark = false,
    bool withCaption = false,
  }) async {
    await readConfig.setAppVisualProfile(profile);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    var captionSearch = withCaption ? MoonShelfSearchState() : null;
    Future<void> closeApp() async {
      if (databaseClosed) return;
      try {
        await tester.pumpWidget(const SizedBox.shrink());
      } finally {
        try {
          await closeReaderTestDatabase(tester, database);
          databaseClosed = true;
        } finally {
          final ownedSearch = captionSearch;
          captionSearch = null;
          ownedSearch?.dispose();
        }
      }
    }

    closeCurrentApp = closeApp;
    addTearDown(closeApp);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database),
          ChangeNotifierProvider<BookSourceProvider>(
            create: (_) => BookSourceProvider(database),
          ),
          ChangeNotifierProvider<SearchProvider>(
            create: (_) => SearchProvider(database),
          ),
          ChangeNotifierProvider<ChapterProvider>(
            create: (_) => ChapterProvider(database),
          ),
          ChangeNotifierProvider<BookDetailProvider>(
            create: (_) => BookDetailProvider(database),
          ),
          ChangeNotifierProvider<BookshelfProvider>(
            create: (_) => BookshelfProvider(database),
          ),
          ChangeNotifierProvider<ReplaceRuleProvider>(
            create: (_) => ReplaceRuleProvider(database),
          ),
          ChangeNotifierProvider<BookmarkProvider>(
            create: (_) => BookmarkProvider(database),
          ),
          ChangeNotifierProvider<ReadingStatsProvider>(
            create: (_) => ReadingStatsProvider(database),
          ),
          ChangeNotifierProvider<ReadConfigProvider>.value(value: readConfig),
          ChangeNotifierProvider<RuleSubProvider>(
            create: (_) => RuleSubProvider(database),
          ),
          ChangeNotifierProvider<RssProvider>(
            create: (_) => RssProvider(database),
          ),
          ChangeNotifierProvider<SubscriptionProvider>(
            create: (_) => SubscriptionProvider(database),
          ),
          ChangeNotifierProvider<PrivacyModeProvider>.value(value: privacyMode),
        ],
        child: MaterialApp(
          theme: AppTheme.light(profile: profile),
          darkTheme: AppTheme.dark(profile: profile),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: const MainPage(),
          builder: (context, child) => MoonSceneScope(
            needsTextBacking: false,
            child: withCaption
                ? MoonWindowChrome(
                    enabled: profile == AppVisualProfile.moonHiddenSea,
                    shelfSearch: captionSearch,
                    showShelfSearch: true,
                    backdropBuilder: (content) =>
                        AppThemeBackdrop(child: content),
                    child: child ?? const SizedBox.shrink(),
                  )
                : AppThemeBackdrop(child: child ?? const SizedBox.shrink()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester, {bool compact = false}) async {
    final entry = compact ? find.byTooltip('主菜单') : find.text('主菜单');
    expect(entry, findsOneWidget);
    expect(entry.hitTestable(), findsOneWidget);
    if (compact) {
      expect(tester.view.physicalSize.width, lessThan(1060));
    }
    await tester.tap(entry);
    await tester.pumpAndSettle();
  }

  testMainWidgets('月隐山海主菜单使用玻璃侧栏，移除重复品牌区且Esc可关闭', (tester) async {
    await mount(tester);
    expect(find.byType(MoonFrame), findsOneWidget);

    await openMenu(tester);

    final menu = find.byType(MoonMainMenu);
    expect(menu, findsOneWidget);
    expect(find.byType(Drawer), findsNothing);
    expect(
      find.descendant(of: menu, matching: find.text('Legado 阅读')),
      findsNothing,
    );
    expect(
      find.descendant(of: menu, matching: find.text('Windows 桌面版')),
      findsNothing,
    );
    expect(
      find.descendant(of: menu, matching: find.byIcon(AppIcons.readingTools)),
      findsNothing,
    );
    expect(
      find.descendant(of: menu, matching: find.byIcon(AppIcons.close)),
      findsNothing,
    );
    expect(
      find.descendant(of: menu, matching: find.text('书源与规则')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: menu, matching: find.text('阅读工具')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: menu, matching: find.text('系统')),
      findsOneWidget,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byType(MoonMainMenu), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testMainWidgets('主菜单透明贴边并沿用默认侧栏单右线（dark=$dark）', (tester) async {
      await mount(tester, size: const Size(1440, 1000), dark: dark);
      final boundary = find.byKey(const ValueKey('moon-sidebar-boundary'));
      final navDecoration = tester.widget<DecoratedBox>(boundary).decoration;
      await openMenu(tester);

      final menu = find.byType(MoonMainMenu);
      expect(tester.getRect(menu), tester.getRect(boundary));
      expect(tester.getRect(menu).left, 0);
      expect(tester.getRect(menu).bottom, 1000);
      expect(
        find.descendant(of: menu, matching: find.byType(BackdropFilter)),
        findsNothing,
      );
      expect(
        find.descendant(of: menu, matching: find.byType(MoonGlassPanel)),
        findsNothing,
      );
      final decoration =
          tester.widget<DecoratedBox>(boundary).decoration as BoxDecoration;
      expect(decoration, navDecoration);
      expect(decoration.color, isNull);
      expect(decoration.gradient, isNull);
      expect(decoration.borderRadius, isNull);
      expect(decoration.boxShadow, isNull);
      final border = decoration.border! as Border;
      expect(border.top, BorderSide.none);
      expect(border.left, BorderSide.none);
      expect(border.bottom, BorderSide.none);
      expect(border.right.width, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testMainWidgets('菜单按20%和210至240限宽，普通高度显示系统且小窗大字可滚动', (tester) async {
    // 800x640 window minus the existing 68px caption leaves 572px for the menu.
    await mount(tester, size: const Size(800, 572));
    await openMenu(tester, compact: true);
    final menu = find.byType(MoonMainMenu);
    final about = find.descendant(of: menu, matching: find.text('关于'));
    expect(about.hitTestable(), findsOneWidget);
    expect(tester.getRect(about).bottom, lessThan(tester.getRect(menu).bottom));
    final group = find.descendant(of: menu, matching: find.text('书源与规则'));
    expect(tester.widget<Text>(group).style!.fontSize, 14);
    final entry = find.descendant(of: menu, matching: find.text('批量换源'));
    expect(DefaultTextStyle.of(tester.element(entry)).style.fontSize, 13);
    for (final icon
        in find.descendant(of: menu, matching: find.byType(Icon)).evaluate()) {
      final widget = icon.widget as Icon;
      expect(widget.size ?? IconTheme.of(icon).size, inInclusiveRange(16, 18));
    }
    for (final (width, expectedWidth) in [
      (800.0, 210.0),
      (1150.0, 230.0),
      (1280.0, 240.0),
      (1440.0, 240.0),
      (1920.0, 240.0),
    ]) {
      tester.view.physicalSize = Size(width, 572);
      await tester.pumpAndSettle();
      expect(tester.getSize(menu).width, expectedWidth);
      expect(tester.getRect(find.byType(BookshelfPage)).left, expectedWidth);
    }
    tester.view.physicalSize = const Size(800, 400);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    await tester.pumpAndSettle();
    expect(about.hitTestable(), findsNothing);
    await tester.ensureVisible(about);
    await tester.pumpAndSettle();
    expect(about.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testMainWidgets('分界线中点收起，左窗边中点展开，保留书架搜索及菜单关闭行为', (tester) async {
    await mount(tester, withCaption: true);
    final shelf = find.byType(BookshelfPage);
    final shelfState = tester.state(shelf);
    final search = find.descendant(
      of: find.byType(MoonShelfSearch),
      matching: find.byType(TextField),
    );
    final toggle = find.byKey(const ValueKey('moon-sidebar-toggle'));
    final background = find.byType(AppBackgroundImage);
    final backgroundRect = tester.getRect(background);
    await tester.enterText(search, '保留');
    await tester.pumpAndSettle();
    expect(tester.getRect(shelf).left, 184);
    final caption = find.byKey(const ValueKey('moon-window-caption'));
    expect(find.descendant(of: caption, matching: toggle), findsNothing);
    final divider = tester.getRect(
      find.byKey(const ValueKey('moon-sidebar-boundary')),
    );
    expect(
      tester.getRect(toggle).center,
      Offset(divider.right, divider.center.dy),
    );
    expect(tester.getSize(toggle), const Size(20, 40));
    expect(find.byTooltip('收起侧边栏'), findsOneWidget);
    expect(
      tester.widget<IconButton>(toggle).icon,
      isA<Icon>().having(
        (icon) => icon.icon,
        'direction',
        AppIcons.collapseSidebar,
      ),
    );

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byTooltip('展开'), findsOneWidget);
    expect(tester.getRect(toggle).left, 0);
    expect(tester.getRect(toggle).center.dy, 450);
    expect(
      tester.widget<IconButton>(toggle).icon,
      isA<Icon>().having(
        (icon) => icon.icon,
        'direction',
        AppIcons.expandSidebar,
      ),
    );
    expect(find.byKey(const ValueKey('moon-sidebar-boundary')), findsNothing);
    expect(tester.getRect(shelf).left, 0);
    expect(tester.getSize(shelf).width, 1280);
    expect(tester.state(shelf), same(shelfState));
    expect(tester.widget<TextField>(search).controller!.text, '保留');
    expect(tester.getRect(background), backgroundRect);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    for (final size in [
      const Size(800, 640),
      const Size(1440, 1000),
      const Size(1280, 900),
    ]) {
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      await tester.pumpAndSettle();
      final edge = tester.getRect(
        find.byKey(const ValueKey('moon-sidebar-boundary')),
      );
      expect(tester.getRect(toggle).center, Offset(edge.right, edge.center.dy));
      expect(toggle.hitTestable(), findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.getRect(toggle).left, 0);
      expect(tester.getRect(toggle).center.dy, size.height / 2);
      expect(toggle.hitTestable(), findsOneWidget);
      expect(tester.getRect(shelf).left, 0);
      expect(tester.getSize(shelf).width, size.width);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
    }
    await openMenu(tester);
    expect(tester.getRect(shelf).left, 240);
    final menu = find.byType(MoonMainMenu);
    expect(menu, findsOneWidget);
    expect(toggle, findsNothing);
    expect(find.text('返回导航'), findsNothing);
    expect(
      find.descendant(of: menu, matching: find.byType(IconButton)),
      findsNothing,
    );
    expect(
      tester.getRect(find.text('书源与规则')).top,
      lessThan(tester.getRect(menu).top + 40),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(tester.getRect(shelf).left, 184);
    expect(tester.state(shelf), same(shelfState));
    expect(tester.widget<TextField>(search).controller!.text, '保留');
    expect(background, findsOneWidget);
    expect(windowCalls, isNot(contains('startDragging')));
    expect(tester.takeException(), isNull);
  });

  testMainWidgets('顶栏搜索始终相对窗口居中，窄窗大字不挤品牌和窗口控件', (tester) async {
    await mount(tester, size: const Size(1440, 900), withCaption: true);
    final search = find.byType(MoonShelfSearch);
    for (final width in [1440.0, 1150.0, 1060.0, 1059.0, 960.0, 800.0, 640.0]) {
      tester.view.physicalSize = Size(width, 900);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      await tester.pumpAndSettle();
      final rect = tester.getRect(search);
      expect(rect.center.dx, width / 2);
      expect(rect.width, lessThanOrEqualTo(440));
      expect(
        rect.left,
        greaterThan(
          tester.getRect(find.byKey(const ValueKey('moon-window-drag'))).right,
        ),
      );
      expect(
        rect.right,
        lessThan(tester.getRect(find.byType(MoonShelfActions)).left),
      );
      expect(rect.overlaps(tester.getRect(find.byTooltip('最小化'))), isFalse);
      expect(tester.takeException(), isNull);
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: search, matching: find.byType(TextField)),
          )
          .focusNode!
          .hasFocus,
      isTrue,
    );
    windowCalls.clear();
    await tester.tap(find.byTooltip('最小化'));
    await tester.pump();
    expect(windowCalls, contains('minimize'));
    expect(windowCalls, isNot(contains('startDragging')));
    windowCalls.clear();
    await tester.drag(
      find.byKey(const ValueKey('moon-window-drag-space')),
      const Offset(50, 0),
    );
    await tester.pumpAndSettle();
    expect(windowCalls, contains('startDragging'));
    expect(tester.takeException(), isNull);
  });

  testMainWidgets('主菜单从书源分组开始，隐私状态同行并保留点击外侧关闭', (tester) async {
    await mount(
      tester,
      size: const Size(800, 640),
      withCaption: true,
      textScale: 1.5,
    );
    await openMenu(tester, compact: true);
    final menu = find.byType(MoonMainMenu);
    final privacy = find.descendant(of: menu, matching: find.text('隐私模式'));
    final status = find.descendant(of: menu, matching: find.text('未开启'));
    await tester.ensureVisible(privacy);
    await tester.pumpAndSettle();
    expect(tester.getRect(status).center.dy, tester.getRect(privacy).center.dy);
    expect(
      tester.getRect(status).left,
      greaterThan(tester.getRect(privacy).right),
    );
    final entry = find.descendant(of: menu, matching: find.text('批量换源'));
    final group = find.descendant(of: menu, matching: find.text('书源与规则'));
    expect(
      tester.getRect(entry).left - tester.getRect(group).left,
      lessThanOrEqualTo(12),
    );
    expect(find.text('返回导航'), findsNothing);
    expect(
      find.descendant(of: menu, matching: find.byType(IconButton)),
      findsNothing,
    );
    await tester.tapAt(const Offset(700, 300));
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(find.byTooltip('主菜单'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testMainWidgets('主菜单与完整书架并排，共用背景且开关不重建书架或丢失搜索', (tester) async {
    await database
        .into(database.books)
        .insert(
          BooksCompanion.insert(
            bookUrl: const Value('fixture://retained-book'),
            name: const Value('保留的书架测试书'),
            author: const Value('测试作者'),
          ),
        );
    await mount(tester, size: const Size(1440, 1000));
    final shelf = find.byType(BookshelfPage);
    final shelfState = tester.state(shelf);
    final search = find.descendant(of: shelf, matching: find.byType(TextField));
    final background = find.byType(AppBackgroundImage);
    final backgroundRect = tester.getRect(background);
    await tester.enterText(search, '保留');
    await tester.pumpAndSettle();
    expect(find.text('保留的书架测试书'), findsOneWidget);

    await openMenu(tester);

    final menu = find.byType(MoonMainMenu);
    final menuRect = tester.getRect(menu);
    void expectInContent(Finder target) {
      final rect = tester.getRect(target);
      expect(rect.left, greaterThanOrEqualTo(menuRect.right));
      expect(rect.right, lessThanOrEqualTo(1440));
    }

    expectInContent(shelf);
    expectInContent(search);
    expectInContent(find.byKey(const ValueKey('moon-hero-copy')));
    expectInContent(find.text('全部'));
    expectInContent(find.text('保留的书架测试书'));
    expect(tester.state(shelf), same(shelfState));
    expect(tester.widget<TextField>(search).controller!.text, '保留');
    expect(background, findsOneWidget);
    expect(tester.getRect(background), backgroundRect);
    expect(
      find.descendant(of: menu, matching: find.byType(Image)),
      findsNothing,
    );

    final totals = find.byKey(const ValueKey('moon-reading-totals'));
    await tester.ensureVisible(totals);
    await tester.pumpAndSettle();
    expectInContent(totals);
    expect(find.text('累计阅读'), findsOneWidget);
    expect(find.text('阅读趋势'), findsOneWidget);
    expectInContent(find.text('阅读趋势'));

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(tester.state(shelf), same(shelfState));
    expect(tester.widget<TextField>(search).controller!.text, '保留');
    expect(tester.getRect(background), backgroundRect);
    await tester.ensureVisible(find.byKey(const ValueKey('moon-hero-copy')));
    await openMenu(tester);
    tester.view.physicalSize = const Size(960, 1000);
    await tester.pumpAndSettle();
    expect(tester.getRect(shelf).left, tester.getRect(menu).right);
    expect(
      tester.getRect(search).left,
      greaterThan(tester.getRect(menu).right),
    );
    expect(tester.getRect(background), const Rect.fromLTWH(0, 0, 960, 1000));
    expect(tester.state(shelf), same(shelfState));
    expect(tester.takeException(), isNull);
  });

  testMainWidgets('菜单外侧点击关闭，RSS操作关闭菜单并沿用现有页面', (tester) async {
    await mount(tester);
    await openMenu(tester);

    await tester.tapAt(const Offset(900, 500));
    await tester.pumpAndSettle();
    expect(find.byType(MoonMainMenu), findsNothing);
    expect(find.byType(MainPage), findsOneWidget);

    await openMenu(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(MoonMainMenu),
        matching: find.text('RSS 阅读'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MoonMainMenu), findsNothing);
    expect(find.byType(RssPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testMainWidgets('月隐山海隐私入口先关闭菜单再打开原对话框', (tester) async {
    await mount(tester);
    await openMenu(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(MoonMainMenu),
        matching: find.text('隐私模式'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MoonMainMenu), findsNothing);
    expect(find.byType(MainPage), findsOneWidget);
    expect(find.text('设置隐私密码'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testMainWidgets('窄窗与150%文字缩放可滚动访问系统菜单项', (tester) async {
    await mount(tester, size: const Size(800, 640), textScale: 1.5);
    await openMenu(tester, compact: true);

    expect(
      tester.getRect(find.byType(BookshelfPage)).left,
      tester.getRect(find.byType(MoonMainMenu)).right,
    );
    final about = find.descendant(
      of: find.byType(MoonMainMenu),
      matching: find.text('关于'),
    );
    await tester.ensureVisible(about);
    await tester.pumpAndSettle();

    expect(about, findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tapAt(const Offset(700, 300));
    await tester.pumpAndSettle();
    expect(find.byType(MoonMainMenu), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testMainWidgets('右上角月亮按钮保存应用深浅模式且不改变正文', (tester) async {
    await mount(tester, withCaption: true);
    final reader = readConfig.globalConfig;
    final night = readConfig.isNightMode;
    final previous = readConfig.isAppDarkMode;
    final toggle = find.byTooltip('切换应用深浅模式');
    expect(toggle, findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(readConfig.isAppDarkMode, !previous);
    expect(readConfig.appVisualProfile, AppVisualProfile.moonHiddenSea);
    expect(readConfig.isNightMode, night);
    expect(readConfig.globalConfig, same(reader));
    expect(
      (await SharedPreferences.getInstance()).getBool('app_dark_mode'),
      !previous,
    );
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(readConfig.isAppDarkMode, previous);
    expect(tester.takeException(), isNull);
  });

  testMainWidgets('历史主题调用回退月隐山海并使用当前主菜单', (tester) async {
    await mount(tester, profile: AppVisualProfile.precisionLibrary);
    await openMenu(tester);
    expect(readConfig.appVisualProfile, AppVisualProfile.moonHiddenSea);
    expect(find.byType(Drawer), findsNothing);
    expect(find.byType(MoonMainMenu), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(MoonMainMenu), findsNothing);
    tester.view.physicalSize = const Size(960, 900);
    await tester.pumpAndSettle();
    await openMenu(tester, compact: true);
    expect(readConfig.appVisualProfile, AppVisualProfile.moonHiddenSea);
    expect(find.byType(Drawer), findsNothing);
    expect(find.byType(MoonMainMenu), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
