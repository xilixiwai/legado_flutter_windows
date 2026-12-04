import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart' hide BookSource;
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/ui/source/book_source_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_chrome.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:provider/provider.dart';

const _evidencePath = String.fromEnvironment('BOOK_SOURCE_MOON_EVIDENCE');
const _rootKey = ValueKey('book-source-moon-evidence');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase database;
  late BookSourceProvider sources;

  setUpAll(() async {
    if (_evidencePath.isEmpty) return;
    await Directory(_evidencePath).create(recursive: true);
    for (final (family, file) in [
      ('Segoe UI', 'segoeui.ttf'),
      ('Microsoft YaHei', 'msyh.ttc'),
      ('Microsoft YaHei UI', 'msyh.ttc'),
    ]) {
      final bytes = await File('C:/Windows/Fonts/$file').readAsBytes();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final entry in manifest) {
      final loader = FontLoader(entry['family'] as String);
      for (final font in entry['fonts'] as List) {
        loader.addFont(rootBundle.load((font as Map)['asset'] as String));
      }
      await loader.load();
    }
  });

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    sources = BookSourceProvider(database);
    await sources.loadSources();
    for (var index = 0; index < 45; index++) {
      await sources.addSource(
        BookSource(
          bookSourceUrl: 'https://fixture.invalid/source/$index',
          bookSourceName: switch (index) {
            0 => '山海书库',
            1 => '长名称书源：历史人文与科学探索文库',
            _ => '阅读书源 $index',
          },
          bookSourceGroup: index.isEven ? '文学 · 人文' : '科学 · 随笔',
          bookSourceType: index == 0 ? 1 : (index == 1 ? 2 : 0),
          customOrder: index,
          enabled: index != 0,
          loginUrl: index == 0 ? 'https://fixture.invalid/login' : null,
        ),
      );
    }
  });

  tearDown(() async {
    sources.dispose();
    SourceCookieStore.clearPersistence();
    SourceCookieStore.replaceAll({});
    await database.close();
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    Size size = const Size(1600, 1000),
    double textScale = 1,
    double devicePixelRatio = 1,
    bool dark = false,
    bool brightScene = false,
    AppVisualProfile profile = AppVisualProfile.moonHiddenSea,
  }) async {
    tester.view.devicePixelRatio = devicePixelRatio;
    tester.view.physicalSize = Size(
      size.width * devicePixelRatio,
      size.height * devicePixelRatio,
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database),
          ChangeNotifierProvider<BookSourceProvider>.value(value: sources),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(profile: profile),
          darkTheme: AppTheme.dark(profile: profile),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: MoonSceneScope(
              needsTextBacking: brightScene,
              child: RepaintBoundary(
                key: _rootKey,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (brightScene)
                      const ColoredBox(color: Color(0xFFF9FBFF))
                    else
                      Image.asset(
                        'assets/themes/moon_hidden_sea/backgrounds/moon_lake.png',
                        fit: BoxFit.cover,
                      ),
                    child!,
                  ],
                ),
              ),
            ),
          ),
          home: Scaffold(
            backgroundColor: Colors.transparent,
            body: MoonFrame(
              selectedIndex: 2,
              onSelected: (_) {},
              onOpenMenu: () {},
              onSettings: () {},
              onStats: () {},
              onImport: () {},
              privateMode: false,
              child: const BookSourcePage(showMainMenuButton: false),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (!brightScene) {
      for (var attempt = 0; attempt < 100; attempt++) {
        final loaded = find
            .byType(RawImage)
            .evaluate()
            .any((element) => (element.widget as RawImage).image != null);
        if (loaded) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
    }
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (_evidencePath.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_rootKey),
    );
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1));
    final data = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.png),
    );
    await tester.runAsync(
      () => File(
        '$_evidencePath/$name.png',
      ).writeAsBytes(data!.buffer.asUint8List()),
    );
  }

  Future<Color> readRootPixel(WidgetTester tester, Offset point) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_rootKey),
    );
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1));
    final data = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    final bytes = data!.buffer.asUint8List();
    final offset = (point.dy.toInt() * 1600 + point.dx.toInt()) * 4;
    final color = Color.fromARGB(
      bytes[offset + 3],
      bytes[offset],
      bytes[offset + 1],
      bytes[offset + 2],
    );
    image!.dispose();
    return color;
  }

  Color renderedTextColor(WidgetTester tester, Finder text) => tester
      .widget<RichText>(
        find.descendant(of: text, matching: find.byType(RichText)),
      )
      .text
      .style!
      .color!;

  for (final brightScene in [false, true]) {
    final sceneName = brightScene ? '浅色自选背景' : '默认山海深色模式';

    testWidgets('$sceneName：分组菜单半透明亮字，勾选与筛选保持一致', (tester) async {
      await pumpPage(tester, dark: !brightScene, brightScene: brightScene);
      await tester.tap(find.byTooltip('按分组筛选'));
      await tester.pumpAndSettle();

      final allItem = find.byWidgetPredicate(
        (widget) => widget is PopupMenuItem<String> && widget.value == '',
      );
      final menu = tester.widget<Material>(
        find.ancestor(of: allItem, matching: find.byType(Material)).first,
      );
      expect(menu.color!.a, inExclusiveRange(0, 1));
      expect(
        renderedTextColor(
          tester,
          find.descendant(of: allItem, matching: find.text('全部分组')),
        ),
        Colors.white,
      );
      expect(
        tester.widget<CheckedPopupMenuItem<String>>(allItem).checked,
        isTrue,
      );

      final groupItem = find.byWidgetPredicate(
        (widget) =>
            widget is PopupMenuItem<String> && widget.value == '文学 · 人文',
      );
      await tester.tap(groupItem);
      await tester.pumpAndSettle();
      expect(sources.filterGroup, '文学 · 人文');
      expect(find.text('显示 1–20 项，共 23 项'), findsOneWidget);

      await tester.tap(find.byTooltip('按分组筛选'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<CheckedPopupMenuItem<String>>(groupItem).checked,
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(CheckedPopupMenuItem<String>), findsNothing);
      expect(sources.filterGroup, '文学 · 人文');

      await tester.tap(find.byTooltip('按分组筛选'));
      await tester.pumpAndSettle();
      await tester.tap(allItem);
      await tester.pumpAndSettle();
      expect(sources.filterGroup, isNull);
      expect(find.text('显示 1–20 项，共 45 项'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$sceneName：每页菜单展开文字可读，收起值与分页正常', (tester) async {
      await pumpPage(tester, dark: !brightScene, brightScene: brightScene);
      final context = tester.element(find.byType(BookSourcePage));
      final pageInk = MoonBookSourceManagerColors.of(context).ink;
      expect(renderedTextColor(tester, find.text('20')), pageInk);

      await tester.tap(find.byType(DropdownButton<int>));
      await tester.pumpAndSettle();
      final option = find.text('50').last;
      final dropdown = tester.widget<DropdownButton<int>>(
        find.byType(DropdownButton<int>),
      );
      expect(dropdown.dropdownColor!.a, inExclusiveRange(0, 1));
      final optionInk = renderedTextColor(tester, option);
      expect(optionInk, Colors.white);
      final backing = Color.alphaBlend(
        dropdown.dropdownColor!,
        brightScene ? const Color(0xFFF9FBFF) : const Color(0xFF142641),
      );
      expect(
        (optionInk.computeLuminance() + .05) /
            (backing.computeLuminance() + .05),
        greaterThanOrEqualTo(4.5),
      );

      await tester.tap(option);
      await tester.pumpAndSettle();
      expect(find.text('显示 1–45 项，共 45 项'), findsOneWidget);
      expect(renderedTextColor(tester, find.text('50')), pageInk);
      await tester.tap(find.byType(DropdownButton<int>));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('显示 1–45 项，共 45 项'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('月隐山海打开书源编辑页不闪默认路由深色遮罩', (tester) async {
    await pumpPage(tester, brightScene: true);
    const samplePoint = Offset(1590, 500);
    final sceneBefore = await readRootPixel(tester, samplePoint);

    await tester.tap(find.text('添加书源'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byTooltip('返回'), findsOneWidget);
    expect(await readRootPixel(tester, samplePoint), sceneBefore);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Moon source manager filters real source types and paginates', (
    tester,
  ) async {
    await pumpPage(tester);
    expect(find.text('管理您的书源，添加或整理可用的阅读来源'), findsOneWidget);
    expect(find.byTooltip('下一页'), findsOneWidget);
    expect(find.text('显示 1–20 项，共 45 项'), findsOneWidget);
    expect(find.text('山海书库'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    final allFilter = tester.getRect(find.text('全部').first);
    final addSourceAction = tester.getRect(find.text('添加书源'));
    expect(
      (allFilter.center.dy - addSourceAction.center.dy).abs(),
      lessThan(2),
    );
    await capture(tester, 'book-source-moon-wide-scene-default');

    await tester.tap(find.byTooltip('下一页'));
    await tester.pumpAndSettle();
    expect(find.text('阅读书源 20'), findsOneWidget);
    expect(find.text('显示 21–40 项，共 45 项'), findsOneWidget);
    await tester.tap(find.byTooltip('上一页'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('50'));
    await tester.pumpAndSettle();
    expect(find.text('显示 1–45 项，共 45 项'), findsOneWidget);

    await tester.tap(find.text('音频').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('共 1 项'), findsOneWidget);
    expect(find.text('山海书库'), findsOneWidget);
    expect(find.byType(Checkbox), findsOneWidget);
    await capture(tester, 'book-source-moon-audio-filter');
    await tester.tap(find.text('多选模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('全选'));
    await tester.pumpAndSettle();
    expect(find.text('已选择 1 项'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'search, enabled switch and bulk select keep their existing data actions',
    (tester) async {
      await pumpPage(tester);
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(
        sources.allSources
            .firstWhere((source) => source.bookSourceType == 1)
            .enabled,
        isTrue,
      );

      await tester.enterText(find.byType(TextField).first, '没有这个书源');
      await tester.pumpAndSettle();
      expect(find.text('没有找到符合条件的书源'), findsOneWidget);
      await tester.tap(find.text('清除筛选'));
      await tester.pumpAndSettle();
      expect(sources.searchQuery, isEmpty);
      expect(find.text('山海书库'), findsOneWidget);

      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      expect(find.text('已选择 1 项'), findsOneWidget);
      await capture(tester, 'book-source-moon-selected');
      await tester.tap(find.text('启用选中'));
      await tester.pumpAndSettle();
      final selected = await database.select(database.bookSources).get();
      expect(selected.first.enabled, isTrue);
      expect(find.byType(Switch), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('bright-scene foreground, dark palette, and source menu render', (
    tester,
  ) async {
    await pumpPage(tester, brightScene: true);
    final context = tester.element(find.byType(BookSourcePage));
    expect(
      MoonBookSourceManagerColors.of(context).ink,
      const Color(0xFF19365D),
    );
    await capture(tester, 'book-source-moon-bright-scene');
    await tester.tap(find.byTooltip('书源操作').first);
    await tester.pumpAndSettle();
    expect(find.text('编辑'), findsOneWidget);
    expect(find.text('导出'), findsOneWidget);
    expect(find.text('登录'), findsOneWidget);
    await capture(tester, 'book-source-moon-row-menu');
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await pumpPage(tester, dark: true);
    final darkContext = tester.element(find.byType(BookSourcePage));
    expect(MoonBookSourceManagerColors.of(darkContext).ink, Colors.white);
    await capture(tester, 'book-source-moon-dark');
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow 125 percent layout stays scrollable without overflow', (
    tester,
  ) async {
    await pumpPage(
      tester,
      size: const Size(640, 720),
      textScale: 1.25,
      devicePixelRatio: 1.5,
    );
    expect(find.text('书源管理'), findsOneWidget);
    expect(find.byType(ListView), findsOneWidget);
    await capture(tester, 'book-source-moon-narrow-125');
    expect(tester.takeException(), isNull);
  });

  testWidgets('other themes retain the existing management page', (
    tester,
  ) async {
    await pumpPage(tester, profile: AppVisualProfile.quietLibrary);
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.text('管理您的书源，添加或整理可用的阅读来源'), findsNothing);
    expect(find.byType(ListTile), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
