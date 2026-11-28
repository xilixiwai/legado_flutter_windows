import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    hide Book, BookGroup;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_group.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/bookshelf/bookshelf_page.dart';
import 'package:legado_windows/ui/bookshelf/moon_book_card.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_chrome.dart';
import 'package:legado_windows/ui/reader/reading_stats_page.dart';
import 'package:legado_windows/ui/settings/app_background_settings.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const bookCount = 80;
  late AppDatabase database;
  late PrivacyModeProvider privacy;
  late TempProgressManager tempProgress;
  var scope = 0;
  const renderKey = ValueKey('moon-test-render');

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'app_visual_profile': 'moonHiddenSea',
      'app_dark_mode': false,
      'bookshelf_grid_columns': 6,
      'subscription_builtin_source_suppressed': true,
    });
    ReadConfigProvider.clearAppearancePreload();
    database = AppDatabase.forTesting(NativeDatabase.memory());
    await BookDao(database).insertOrUpdateEntities(
      List.generate(
        bookCount,
        (i) => Book(
          bookUrl: i.isEven
              ? 'https://moon.test.invalid/$i'
              : 'local://moon-$i',
          origin: i.isEven ? 'https://moon.test.invalid' : 'loc_book',
          name: '书籍 ${i.toString().padLeft(3, '0')}：用于验证真实书架的长书名',
          author: '作者 $i',
          order: i,
          totalChapterNum: 100,
          durChapterIndex: i == 0 ? 25 : 0,
          durChapterTime: i == 0 ? 1000 : 0,
          durChapterTitle: i == 0 ? '第二十五章' : null,
          latestChapterTitle: i.isEven ? '最新章节 $i' : null,
        ),
      ),
    );
    privacy = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacy.initialize();
    // No read progress is written in these tests; the nonexistent path only
    // provides an isolated TempProgressManager scope for AppDataScope.
    tempProgress = TempProgressManager.forTesting(
      'build/moon-shelf-integration-${scope++}/progress.json',
    );
  });

  tearDown(() async {
    ReadConfigProvider.clearAppearancePreload();
    tempProgress.resetForTesting();
    privacy.dispose();
    await database.close();
  });

  Future<void> settle(WidgetTester tester) async {
    // Real SQLite/asset futures need event-loop time outside fake async.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  BookshelfProvider shelf(WidgetTester tester) =>
      tester.element(find.byType(MainPage)).read<BookshelfProvider>();

  ReadConfigProvider config(WidgetTester tester) =>
      tester.element(find.byType(MainPage)).read<ReadConfigProvider>();

  Finder shelfSearch() => find.byWidgetPredicate(
    (widget) =>
        widget is TextField && widget.decoration?.hintText == '搜索书名或作者…',
  );

  Future<void> mount(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: privacy,
        child: RepaintBoundary(
          key: renderKey,
          child: AppDataScope(database: database, tempProgress: tempProgress),
        ),
      ),
    );
    await settle(tester);
    for (
      var attempt = 0;
      attempt < 100 && shelfSearch().evaluate().isEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(shelf(tester).isLoading, isFalse);
    expect(shelfSearch(), findsOneWidget);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }

  void closeOverlay(WidgetTester tester) {
    Navigator.of(tester.element(find.byType(MainPage))).pop();
  }

  testWidgets('moon shelf keeps real filters, sort, list and batch actions', (
    tester,
  ) async {
    await mount(tester);
    expect(find.byType(MoonFrame), findsOneWidget);
    expect(shelf(tester).books, hasLength(bookCount));
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('moon-continue')))
          .onPressed,
      isNotNull,
    );

    await tester.enterText(shelfSearch(), '作者 17');
    await settle(tester);
    expect(shelf(tester).books.single.author, '作者 17');
    expect(find.byType(MoonBookCard), findsOneWidget);
    await tester.tap(find.byTooltip('清空搜索'));
    await settle(tester);
    expect(shelf(tester).books, hasLength(bookCount));

    await tester.tap(find.widgetWithText(ChoiceChip, '本地'));
    await settle(tester);
    expect(shelf(tester).selectedGroupId, BookGroup.idLocal);
    expect(shelf(tester).books, hasLength(bookCount ~/ 2));
    expect(
      shelf(tester).books.every((book) => book.origin == 'loc_book'),
      isTrue,
    );

    await tester.tap(find.byTooltip('书架排序'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is CheckedPopupMenuItem<BookshelfSort> &&
            widget.value == BookshelfSort.name,
      ),
    );
    await settle(tester);
    expect(shelf(tester).sortBy, BookshelfSort.name);
    expect(shelf(tester).books.first.name, startsWith('书籍 001'));
    expect(
      (await SharedPreferences.getInstance()).getInt('bookshelf_sort_mode'),
      BookshelfSort.name.index,
    );

    await tester.tap(find.byTooltip('列表视图'));
    await settle(tester);
    expect(shelf(tester).viewMode, BookshelfView.list);
    expect(find.byType(MoonBookCard), findsNothing);
    expect(
      find.widgetWithText(ListTile, shelf(tester).books.first.name),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('网格视图'));
    await settle(tester);

    await tester.ensureVisible(find.byType(MoonBookCard).first);
    await tester.tap(
      find.byType(MoonBookCard).first,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    for (final label in ['阅读', '书籍详情', '多选', '管理分组', '删除']) {
      expect(find.text(label), findsWidgets);
    }
    await tester.tap(find.text('多选').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(MoonBookCard).at(1));
    await tester.pump();
    expect(find.text('已选择 2 本'), findsWidgets);
    expect(
      tester
          .widgetList<MoonBookCard>(find.byType(MoonBookCard))
          .where((card) => card.selected),
      hasLength(2),
    );

    await tester.tap(find.byTooltip('批量移动到分组'));
    await settle(tester);
    expect(find.text('批量操作 2 本书'), findsOneWidget);
    closeOverlay(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('批量删除'));
    await tester.pumpAndSettle();
    expect(find.text('确定删除选中的 2 本书？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(await BookDao(database).getAllBooks(), hasLength(bookCount));

    await tester.tap(find.text('导入书籍'));
    await tester.pumpAndSettle();
    expect(find.text('导入文件（多选）'), findsOneWidget);
    expect(find.text('导入文件夹'), findsOneWidget);
    closeOverlay(tester);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'moon query, selection, state and scroll survive theme and tabs',
    (tester) async {
      await mount(tester);
      final originalState = tester.state(find.byType(BookshelfPage));
      await tester.enterText(shelfSearch(), '书籍');
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('moon-multiselect')));
      await tester.pump();
      await Scrollable.ensureVisible(
        tester.element(find.byType(MoonBookCard).first),
        alignment: .5,
      );
      await tester.pump();
      await tester.tap(find.byType(MoonBookCard).first);
      await tester.pump();
      final scroll = tester
          .widget<CustomScrollView>(
            find.byKey(const ValueKey('moon-shelf-scroll')),
          )
          .controller!;
      scroll.jumpTo(220);
      await tester.pump();

      await config(tester).setAppVisualProfile(AppVisualProfile.quietLibrary);
      await settle(tester);
      expect(
        identical(originalState, tester.state(find.byType(BookshelfPage))),
        isTrue,
      );
      expect(shelf(tester).searchKeyword, '书籍');
      expect(scroll.offset, 220);
      await config(tester).setAppVisualProfile(AppVisualProfile.moonHiddenSea);
      await settle(tester);
      expect(
        identical(originalState, tester.state(find.byType(BookshelfPage))),
        isTrue,
      );
      expect(tester.widget<TextField>(shelfSearch()).controller!.text, '书籍');
      expect(find.text('已选择 1 本'), findsWidgets);
      expect(scroll.offset, 220);

      await tester.tap(find.text('发现').first);
      await settle(tester);
      expect(tester.widget<MoonFrame>(find.byType(MoonFrame)).selectedIndex, 1);
      await tester.tap(find.text('书架').first);
      await settle(tester);
      expect(
        identical(originalState, tester.state(find.byType(BookshelfPage))),
        isTrue,
      );
      expect(shelf(tester).searchKeyword, '书籍');
      expect(scroll.offset, 220);
      expect(find.text('已选择 1 本'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'moon shelf stays lazy and fits 640 logical pixels at 125 percent',
    (tester) async {
      await mount(tester);
      expect(find.byType(MoonBookCard).evaluate().length, lessThan(30));
      tester.view.devicePixelRatio = 1.5;
      tester.view.physicalSize = const Size(960, 1080);
      tester.platformDispatcher.textScaleFactorTestValue = 1.25;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await config(tester).setAppDarkMode(true);
      await settle(tester);
      expect(find.byTooltip('书架'), findsOneWidget);
      expect(find.byType(MoonBookCard).evaluate().length, lessThan(30));
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('书架排序'));
      await tester.pumpAndSettle();
      expect(
        find.byType(CheckedPopupMenuItem<BookshelfSort>),
        findsNWidgets(4),
      );
      expect(tester.takeException(), isNull);
      closeOverlay(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('moon-multiselect')));
      await tester.pump();
      await Scrollable.ensureVisible(
        tester.element(find.byType(MoonBookCard).first),
        alignment: .5,
      );
      await tester.pump();
      await tester.tap(find.byType(MoonBookCard).first);
      await tester.pump();
      expect(find.text('已选择 1 本'), findsWidgets);
      expect(find.byTooltip('批量删除'), findsOneWidget);
      expect(
        tester.getRect(find.byTooltip('批量删除')).bottom,
        lessThanOrEqualTo(720),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('moon navigation hit targets, keyboard focus and return routes', (
    tester,
  ) async {
    await mount(tester);
    for (final (label, index) in [('发现', 1), ('书源', 2), ('订阅', 3), ('书架', 0)]) {
      await tester.tap(find.text(label).first);
      await settle(tester);
      expect(
        tester.widget<MoonFrame>(find.byType(MoonFrame)).selectedIndex,
        index,
      );
      expect(tester.takeException(), isNull);
    }
    await tester.tap(shelfSearch());
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    expect(FocusManager.instance.primaryFocus, isNotNull);
    expect(
      tester.widget<TextField>(shelfSearch()).focusNode!.hasFocus,
      isFalse,
    );
    // Start from another shelf control so the shortcut is tested through focus,
    // rather than by calling its callback.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(tester.widget<TextField>(shelfSearch()).focusNode!.hasFocus, isTrue);
    await tester.enterText(shelfSearch(), '作者 17');
    await settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(shelf(tester).searchKeyword, isEmpty);
    expect(shelf(tester).books, hasLength(bookCount));

    await tester.tap(find.text('设置').first);
    await settle(tester);
    await tester.tap(find.text('应用背景').first);
    await settle(tester);
    expect(find.byType(AppBackgroundSettingsPage), findsOneWidget);
    expect(find.byTooltip('关闭窗口'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await settle(tester);
    await tester.tap(find.byTooltip('返回'));
    await settle(tester);
    expect(find.byType(MoonFrame), findsOneWidget);
    await tester.tap(find.text('统计').first);
    await settle(tester);
    expect(find.byType(ReadingStatsPage), findsOneWidget);
    expect(find.byTooltip('关闭窗口'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await settle(tester);
    await tester.tap(find.text('主菜单').first);
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsOneWidget);
    closeOverlay(tester);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'moon drawer keeps only supplementary tools at wide and compact widths',
    (tester) async {
      await mount(tester);
      for (final width in [1280.0, 640.0]) {
        tester.view.physicalSize = Size(width, 800);
        await tester.pumpAndSettle();
        final menu = width < 1060 ? find.byTooltip('主菜单') : find.text('主菜单');
        await tester.tap(menu.first);
        await tester.pumpAndSettle();
        final drawer = find.byType(Drawer);
        Finder inside(String value) =>
            find.descendant(of: drawer, matching: find.text(value));
        expect(inside('主要'), findsNothing);
        for (final section in ['书源与规则', '阅读工具', '系统']) {
          await tester.ensureVisible(inside(section));
          await tester.tap(inside(section));
          await tester.pumpAndSettle();
        }
        for (final duplicate in ['书架', '发现', '书源', '订阅', '阅读统计', '设置']) {
          expect(inside(duplicate), findsNothing);
        }
        for (final tool in [
          '批量换源',
          '分组管理',
          '书源订阅',
          '替换规则',
          '章节规则',
          'RSS 阅读',
          'TTS 书源',
          '隐私模式',
          '日志查看',
          '关于',
        ]) {
          expect(inside(tool), findsOneWidget);
        }
        final scrollArea = find.descendant(
          of: drawer,
          matching: find.byType(ListView),
        );
        for (
          var attempt = 0;
          attempt < 8 && inside('关于').hitTestable().evaluate().isEmpty;
          attempt++
        ) {
          await tester.drag(scrollArea, const Offset(0, -180));
          await tester.pumpAndSettle();
        }
        expect(inside('关于').hitTestable(), findsOneWidget);
        await tester.tap(inside('关于'));
        await tester.pumpAndSettle();
        expect(find.text('关于 Legado'), findsOneWidget);
        closeOverlay(tester);
        await tester.pumpAndSettle();
        expect(find.byType(MoonFrame), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('moon text stays readable over a bright custom background', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('moon-ui-white-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.white, BlendMode.src);
    final picture = recorder.endRecording();
    final white = await tester.runAsync(() => picture.toImage(16, 16));
    final png = await tester.runAsync(
      () => white!.toByteData(format: ui.ImageByteFormat.png),
    );
    final file = File('${directory.path}/white.png')
      ..writeAsBytesSync(png!.buffer.asUint8List());
    white!.dispose();
    picture.dispose();
    await mount(tester);
    tester.view.physicalSize = const Size(1280, 1100);
    await tester.pump();
    final originalReader = config(tester).globalConfig;
    await config(tester).setAppBackground(
      config(tester).appBackground.copyWith(userImagePath: file.path, dim: -.2),
    );
    await settle(tester);
    final chosen = config(tester).appBackground;
    final findings = <String, double>{};
    const evidence = String.fromEnvironment('MOON_UI_EVIDENCE');

    Future<void> inspect(
      String state,
      List<Finder> labels, {
      bool saveEvidence = false,
    }) async {
      await tester.pump();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(renderKey),
      );
      final image = (await tester.runAsync(
        () => boundary.toImage(pixelRatio: 1),
      ))!;
      final bytes = await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      Color pixel(Offset point) {
        final offset = (point.dy.floor() * image.width + point.dx.floor()) * 4;
        return Color.fromARGB(
          255,
          bytes!.getUint8(offset),
          bytes.getUint8(offset + 1),
          bytes.getUint8(offset + 2),
        );
      }

      if (saveEvidence && evidence.isNotEmpty) {
        final encoded = await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.png),
        );
        File(
          '$evidence/$state.png',
        ).writeAsBytesSync(encoded!.buffer.asUint8List());
      }
      expect(
        pixel(const Offset(2, 100)).computeLuminance(),
        greaterThan(.8),
        reason: 'The scene must remain bright; no global dark overlay.',
      );
      for (final label in labels) {
        final paragraph = tester.renderObject<RenderParagraph>(label);
        final rect = tester.getRect(label);
        final foreground = paragraph.text.style!.color!;
        final background = pixel(rect.centerLeft - const Offset(2, 0));
        final a = foreground.computeLuminance(),
            b = background.computeLuminance();
        findings['$state: ${paragraph.text.toPlainText()}'] =
            (a > b ? a + .05 : b + .05) / (a > b ? b + .05 : a + .05);
      }
      image.dispose();
    }

    for (final dark in [false, true]) {
      await config(tester).setAppDarkMode(dark);
      await settle(tester);
      final card = find.byType(MoonBookCard).first;
      await inspect('bright-shelf-$dark', [
        find.text('在书中，\n遇见更大的世界'),
        find.text('阅读，是一场永不落幕的旅行'),
        find.descendant(of: card, matching: find.textContaining('书籍')).first,
        find.descendant(of: card, matching: find.textContaining('作者')).first,
        find.text('发现').first,
        find.text('书架').first,
        find.text('搜索书名或作者…'),
      ], saveEvidence: true);
      final local = find.widgetWithText(ChoiceChip, '本地');
      await tester.tap(local);
      await settle(tester);
      expect(tester.widget<ChoiceChip>(local).selected, isTrue);
      await inspect('selected-$dark', [find.text('本地')]);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(1, 1));
      await mouse.moveTo(tester.getCenter(local));
      await tester.pumpAndSettle();
      await inspect('chip-hover-$dark', [find.text('本地')]);
      final chipFocus = Focus.of(tester.element(find.text('本地')));
      chipFocus.requestFocus();
      await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(chipFocus.hasFocus, isTrue);
      expect(
        FocusManager.instance.highlightMode,
        FocusHighlightMode.traditional,
      );
      await inspect('chip-focus-$dark', [find.text('本地')]);
      chipFocus.unfocus();
      final navigation = find.text('书架').first;
      await mouse.moveTo(tester.getCenter(navigation));
      await tester.pumpAndSettle();
      await inspect('nav-hover-$dark', [navigation]);
      final navigationFocus = Focus.of(tester.element(navigation));
      navigationFocus.requestFocus();
      await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(navigationFocus.hasFocus, isTrue);
      await inspect('nav-focus-$dark', [navigation]);
      navigationFocus.unfocus();
      await mouse.removePointer();
    }
    expect(config(tester).appBackground, chosen);
    expect(config(tester).globalConfig, same(originalReader));
    if (evidence.isNotEmpty) {
      File('$evidence/contrast.txt').writeAsStringSync(
        findings.entries
            .map((entry) => '${entry.key}: ${entry.value}')
            .join('\n'),
      );
    }
    for (final finding in findings.entries) {
      expect(finding.value, greaterThanOrEqualTo(4.5), reason: finding.key);
    }
    expect(tester.takeException(), isNull);
  });
}
