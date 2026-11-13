import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/bookshelf/bookshelf_page.dart';
import 'package:legado_windows/ui/bookshelf/liquid_study_book_card.dart';
import 'package:legado_windows/ui/settings/settings_page.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/optical_chrome.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const longAuthor = '这是一位用于验证完整悬停提示且不会改变书卡布局的很长很长的作者名称';
  late AppDatabase db;
  late PrivacyModeProvider privacy;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'app_visual_profile': 'optical',
      'app_dark_mode': false,
      'night_mode': true,
      'bookshelf_grid_columns': 6,
    });
    ReadConfigProvider.clearAppearancePreload();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await BookDao(db).insertOrUpdateEntities(
      List.generate(
        120,
        (i) => Book(
          bookUrl: i.isEven ? 'https://test.invalid/$i' : 'local://test-$i',
          origin: i.isEven ? 'https://test.invalid' : 'loc_book',
          name: '书籍 ${i.toString().padLeft(3, '0')}：一段用于验证长书名的文字',
          author: i == 0 ? longAuthor : '作者 $i',
          order: i,
          totalChapterNum: 100,
        ),
      ),
    );
    privacy = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacy.initialize();
  });
  tearDown(() async {
    ReadConfigProvider.clearAppearancePreload();
    privacy.dispose();
    await db.close();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(1280, 800),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: privacy,
        child: AppDataScope(
          database: db,
          tempProgress: TempProgressManager.forTesting(
            'build/liquid-integration/test-progress.json',
          ),
        ),
      ),
    );
    await settle(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }

  ReadConfigProvider config(WidgetTester tester) =>
      tester.element(find.byType(MainPage)).read<ReadConfigProvider>();
  BookshelfProvider shelf(WidgetTester tester) =>
      tester.element(find.byType(MainPage)).read<BookshelfProvider>();

  test(
    'all prior names and the new optical name round-trip without migration',
    () async {
      expect(AppTheme.defaultProfile, AppVisualProfile.quietLibrary);
      for (final profile in AppVisualProfile.values) {
        expect(ReadConfigProvider.parseAppVisualProfile(profile.name), profile);
      }
      expect(
        ReadConfigProvider.parseAppVisualProfile(null),
        AppVisualProfile.quietLibrary,
      );
      expect(
        ReadConfigProvider.parseAppVisualProfile('unknown'),
        AppVisualProfile.quietLibrary,
      );
      SharedPreferences.setMockInitialValues({});
      final provider = ReadConfigProvider();
      await provider.load();
      expect(provider.appVisualProfile, AppVisualProfile.quietLibrary);
      expect(
        (await SharedPreferences.getInstance()).containsKey(
          'app_visual_profile',
        ),
        isFalse,
      );
      provider.dispose();
    },
  );

  test(
    'optical profile + dark mode restore with the reader config untouched',
    () async {
      SharedPreferences.setMockInitialValues({
        'app_visual_profile': 'quietLibrary',
        'night_mode': true,
        'config_font_size': 23.0,
        'config_line_height': 1.8,
        'config_background_color': 0xff123456,
        'book_cfg_kept': 'sentinel',
      });
      final provider = ReadConfigProvider();
      await provider.load();
      final before = _readerSnapshot(provider.globalConfig);
      await provider.setAppVisualProfile(AppVisualProfile.optical);
      await provider.setAppDarkMode(true);
      expect(_readerSnapshot(provider.globalConfig), before);
      provider.dispose();
      ReadConfigProvider.clearAppearancePreload();
      await ReadConfigProvider.preloadAppearance();
      expect(ReadConfigProvider.preloadedProfile, AppVisualProfile.optical);
      final restarted = ReadConfigProvider();
      await restarted.load();
      expect(restarted.appVisualProfile, AppVisualProfile.optical);
      expect(restarted.isAppDarkMode, isTrue);
      expect(restarted.isNightMode, isTrue);
      expect(_readerSnapshot(restarted.globalConfig), before);
      expect(
        (await SharedPreferences.getInstance()).getString('book_cfg_kept'),
        'sentinel',
      );
      restarted.dispose();
    },
  );

  testWidgets(
    'production settings lists optical and keeps all four existing profiles',
    (tester) async {
      await mount(tester);
      final ctx = tester.element(find.byType(MainPage));
      Navigator.of(
        ctx,
      ).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
      await settle(tester);
      await tester.tap(find.text('应用外观'));
      await tester.pumpAndSettle();
      for (final profile in AppVisualProfile.values) {
        await tester.scrollUntilVisible(
          find.text(profile.displayName).last,
          120,
          scrollable: find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(find.text(profile.displayName), findsWidgets);
      }
      await tester.tap(find.text('光汐').last);
      await tester.pumpAndSettle();
      expect(
        (await SharedPreferences.getInstance()).getString('app_visual_profile'),
        'optical',
      );
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  for (final scale in [1.0, 1.25]) {
    testWidgets('production sort row fits at $scale with narrow long text', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await mount(tester, size: const Size(640, 720));
      final sort = find.byKey(const ValueKey('optical-sort'));
      expect(tester.getRect(sort).right, greaterThan(620));
      final text = find.descendant(of: sort, matching: find.text('最近阅读'));
      expect(
        tester.getRect(sort).contains(tester.getRect(text).topLeft),
        isTrue,
      );
      expect(
        tester.getRect(sort).contains(tester.getRect(text).bottomRight),
        isTrue,
      );
      await tester.tap(sort);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (w) =>
              w is CheckedPopupMenuItem<BookshelfSort> &&
              w.value == BookshelfSort.name,
        ),
      );
      await settle(tester);
      expect(shelf(tester).sortBy, BookshelfSort.name);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'author tooltip uses real mouse hover and preserves the card geometry',
    (tester) async {
      await mount(tester);
      await tester.tap(find.byKey(const ValueKey('study-multiselect')));
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey('study-search')), '000');
      await settle(tester);
      final author = find.text(longAuthor).first;
      final before = tester.getRect(find.byType(LiquidStudyBookCard).first);
      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await pointer.addPointer(location: const Offset(-10, -10));
      await pointer.moveTo(tester.getCenter(author));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 850));
      expect(find.text(longAuthor), findsNWidgets(2));
      final after = tester.getRect(find.byType(LiquidStudyBookCard).first);
      expect(after.size, before.size);
      await tester.tap(author);
      await tester.pump();
      expect(find.text('已选择 1 本'), findsOneWidget);
      await pointer.moveTo(const Offset(0, 0));
      await tester.pumpAndSettle();
      expect(find.text(longAuthor), findsOneWidget);
      await pointer.removePointer();
    },
  );

  testWidgets(
    'secondary click retains the real context menu and selection actions',
    (tester) async {
      await mount(tester);
      await tester.tap(
        find.byType(LiquidStudyBookCard).first,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      for (final text in ['阅读', '书籍详情', '多选', '管理分组', '删除']) {
        expect(find.text(text), findsWidgets);
      }
      await tester.tap(find.text('多选').last);
      await tester.pumpAndSettle();
      expect(find.text('已选择 1 本'), findsOneWidget);
      expect(find.byTooltip('批量删除'), findsOneWidget);
      await tester.tap(find.text('完成'));
      await tester.pumpAndSettle();
      expect(find.text('已选择 1 本'), findsNothing);
    },
  );

  testWidgets(
    'real shelf state + query + scroll survive theme changes and navigation',
    (tester) async {
      await mount(tester);
      final originalState = tester.state(find.byType(BookshelfPage));
      await tester.tap(find.byKey(const ValueKey('study-multiselect')));
      await tester.pump();
      await tester.tap(find.byType(LiquidStudyBookCard).first);
      await tester.enterText(find.byKey(const ValueKey('study-search')), '书籍');
      await settle(tester);
      final scroll = tester
          .widget<GridView>(find.byKey(const ValueKey('shelf-grid')))
          .controller!;
      scroll.jumpTo(220);
      await tester.pump();
      await config(tester).setAppVisualProfile(AppVisualProfile.quietLibrary);
      await settle(tester);
      expect(
        identical(originalState, tester.state(find.byType(BookshelfPage))),
        isTrue,
      );
      expect(find.text('书籍'), findsOneWidget);
      await config(tester).setAppVisualProfile(AppVisualProfile.optical);
      await settle(tester);
      expect(
        identical(originalState, tester.state(find.byType(BookshelfPage))),
        isTrue,
      );
      expect(scroll.offset, 220);
      expect(find.text('已选择 1 本'), findsOneWidget);
      tester
          .widget<OpticalNavigation>(find.byType(OpticalNavigation))
          .onDestinationSelected!(1);
      await settle(tester);
      tester
          .widget<OpticalNavigation>(find.byType(OpticalNavigation))
          .onDestinationSelected!(0);
      await settle(tester);
      expect(
        identical(originalState, tester.state(find.byType(BookshelfPage))),
        isTrue,
      );
      expect(shelf(tester).searchKeyword, '书籍');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('real filtering, import and menu remain connected', (
    tester,
  ) async {
    await mount(tester);
    await tester.tap(find.byKey(const ValueKey('optical-group--2')));
    await settle(tester);
    expect(shelf(tester).books.length, 60);
    expect(
      shelf(tester).books.every((book) => book.origin == 'loc_book'),
      isTrue,
    );
    await tester.tap(find.byKey(const ValueKey('optical-groups')));
    await tester.pumpAndSettle();
    expect(find.text('网络未分组'), findsWidgets);
    Navigator.of(tester.element(find.byType(MainPage))).pop();
    await tester.pumpAndSettle();
    tester
        .widget<OpticalNavigation>(find.byType(OpticalNavigation))
        .onImport!();
    await tester.pumpAndSettle();
    expect(find.text('导入文件（多选）'), findsWidgets);
  });

  testWidgets('long lists stay lazy and fit narrow high DPI dark mode', (
    tester,
  ) async {
    await mount(tester);
    expect(find.byType(LiquidStudyBookCard).evaluate().length, lessThan(40));
    await tester.drag(
      find.byKey(const ValueKey('shelf-grid')),
      const Offset(0, -2100),
    );
    await tester.pumpAndSettle();
    tester.view.devicePixelRatio = 1.5;
    tester.view.physicalSize = const Size(960, 1080);
    tester.platformDispatcher.textScaleFactorTestValue = 1.25;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await config(tester).setAppDarkMode(true);
    await settle(tester);
    expect(find.byType(OpticalNavigation), findsOneWidget);
    expect(find.byType(LiquidStudyBookCard).evaluate().length, lessThan(40));
    expect(tester.takeException(), isNull);
  });
}

List<Object?> _readerSnapshot(ReadConfig c) => [
  c.indentSource,
  c.lineHeightSource,
  c.paragraphSpacingSource,
  c.fontSize,
  c.lineHeight,
  c.paragraphSpacing,
  c.letterSpacing,
  c.fontFamily,
  c.textColor,
  c.backgroundColor,
  c.pagePaddingHorizontal,
  c.pagePaddingVertical,
  c.enableJustify,
  c.enableIndent,
  c.rememberPosition,
  c.showNightModeColors,
  c.backgroundImagePath,
  c.backgroundImageOpacity,
  c.flipStyle,
  c.progressDisplay,
  c.enableTextStyles,
  c.fontBold,
  c.fontItalic,
  c.preloadCount,
];
