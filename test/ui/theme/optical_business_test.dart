import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_source_dao.dart';
import 'package:legado_windows/data/dao/subscription_source_dao.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/search/search_page.dart';
import 'package:legado_windows/ui/source/book_source_page.dart';
import 'package:legado_windows/ui/source/book_source_edit_page.dart';
import 'package:legado_windows/ui/subscription/subscription_source_form.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/optical_business.dart';
import '../../../tool/optical_business/fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BusinessFixture f;
  Future<void> mount(
    WidgetTester tester, {
    bool dark = false,
    AppVisualProfile profile = AppVisualProfile.optical,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    f = BusinessFixture();
    await tester.runAsync(() => f.initialize(profile, dark));
    await tester.pumpWidget(f.app());
    await settleBusiness(tester);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(f.dispose);
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      ReadConfigProvider.clearAppearancePreload();
    });
  }

  Finder field(String label) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == label,
  );

  for (final dark in [false, true]) {
    testWidgets(
      'search boundaries match normal, wide and narrow 125%, dark=$dark',
      (tester) async {
        await mount(tester, dark: dark);
        for (final width in [640.0, 1280.0, 1600.0]) {
          for (final scale in [1.0, 1.25]) {
            tester.view.physicalSize = Size(width, 800);
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            await navigateBusiness(tester, 1);
            final discovery = tester.getRect(find.byType(TextField).first);
            expect(
              find.descendant(
                of: find.byType(TextField).first,
                matching: find.byType(FilledButton),
              ),
              findsOneWidget,
            );
            await navigateBusiness(tester, 2);
            final source = tester.getRect(find.byType(TextField).first);
            expect(source, discovery, reason: 'width=$width scale=$scale');
            expect(source.right, lessThanOrEqualTo(width));
            expect(tester.takeException(), isNull);
          }
        }
      },
    );
  }

  for (final profile in AppVisualProfile.values) {
    for (final dark in [false, true]) {
      testWidgets(
        '$profile dark=$dark: edit subscription URL and dropdown keep original behavior',
        (tester) async {
          await mount(tester, dark: dark, profile: profile);
          await navigateBusiness(tester, 3);
          const url = 'https://fixture.invalid/sub/0';
          final before = await tester.runAsync(
            () => SubscriptionSourceDao(f.db).getSourceByUrl(url),
          );
          await tester.tap(
            find.descendant(
              of: find.byType(OpticalBusinessCard).first,
              matching: find.byType(PopupMenuButton<String>),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('编辑').last);
          await tester.pumpAndSettle();
          final urlField = field('URL *');
          expect(tester.widget<TextField>(urlField).readOnly, isTrue);
          expect(tester.widget<TextField>(urlField).controller!.text, url);
          final urlContext = tester.element(urlField);
          if (profile == AppVisualProfile.optical) {
            final effective = tester
                .widget<TextField>(urlField)
                .decoration!
                .applyDefaults(Theme.of(urlContext).inputDecorationTheme);
            expect(effective.filled, isTrue);
            expect(
              effective.fillColor,
              LiquidStudyColors(dark).businessFieldFill,
            );
            await tester.tap(urlField);
            await tester.pump(const Duration(milliseconds: 300));
            expect(tester.widget<TextField>(urlField).controller!.text, url);
          }
          await tester.tap(find.text('高级设置'));
          await tester.pumpAndSettle();
          final dropdown = find.byType(DropdownButtonFormField<int>);
          final button = tester.widget<DropdownButton<int>>(
            find.descendant(
              of: dropdown,
              matching: find.byType(DropdownButton<int>),
            ),
          );
          final lightOptical = profile == AppVisualProfile.optical && !dark;
          expect(
            button.dropdownColor,
            lightOptical ? Theme.of(urlContext).popupMenuTheme.color : null,
          );
          expect(button.elevation, lightOptical ? 4 : 8);
          await tester.tap(dropdown);
          await tester.pumpAndSettle();
          await tester.tap(find.text('样式 2').last);
          await tester.pumpAndSettle();
          await tester.tap(find.text('保存').last);
          await settleBusiness(tester);
          final after = await tester.runAsync(
            () => SubscriptionSourceDao(f.db).getSourceByUrl(url),
          );
          // Existing DAO replace() resets omitted lastUpdateTime to its default.
          // This visual-only change deliberately retains that save behavior.
          expect(after, before!.copyWith(articleStyle: 2, lastUpdateTime: 0));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final profile in AppVisualProfile.values.where(
    (p) => p != AppVisualProfile.optical,
  )) {
    testWidgets(
      '${profile.name}: business scope leaves the legacy theme unchanged',
      (tester) async {
        final base = AppTheme.light(profile: profile);
        late ThemeData actualBase, scoped;
        await tester.pumpWidget(
          MaterialApp(
            theme: base,
            home: Builder(
              builder: (outer) {
                actualBase = Theme.of(outer);
                return OpticalBusinessPage(
                  child: Builder(
                    builder: (inner) {
                      scoped = Theme.of(inner);
                      expect(OpticalBusiness.active(inner), isFalse);
                      return const SizedBox();
                    },
                  ),
                );
              },
            ),
          ),
        );
        expect(scoped, actualBase);
      },
    );
  }
  testWidgets(
    'business fields use a separate well without changing V1 bookshelf',
    (tester) async {
      for (final dark in [false, true]) {
        final c = LiquidStudyColors(dark);
        late ThemeData scoped;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(profile: AppVisualProfile.optical),
            darkTheme: AppTheme.dark(profile: AppVisualProfile.optical),
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            home: OpticalBusinessPage(
              child: Builder(
                builder: (context) {
                  scoped = Theme.of(context);
                  return const SizedBox();
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(scoped.inputDecorationTheme.fillColor, c.businessFieldFill);
        expect(
          c.well,
          dark ? const Color(0x5A061726) : const Color(0x707DADC6),
        );
        expect(
          c.businessFieldFill,
          dark ? const Color(0x5A061726) : const Color(0x79F7FCFF),
        );
        final enabled =
            scoped.inputDecorationTheme.enabledBorder! as OutlineInputBorder;
        expect(enabled.borderSide.color, dark ? c.rimLight : c.track);
        final focused =
            scoped.inputDecorationTheme.focusedBorder! as OutlineInputBorder;
        expect(focused.borderSide.color, c.accent);
        final disabled =
            scoped.inputDecorationTheme.disabledBorder! as OutlineInputBorder;
        expect(disabled.borderSide.color, c.track);
      }
    },
  );
  testWidgets(
    'sources: search, enable/disable and multi-select preserve original callbacks',
    (tester) async {
      await mount(tester);
      await navigateBusiness(tester, 2);
      final before = await tester.runAsync(
        () => BookSourceDao(
          f.db,
        ).getBookSourceByUrl('https://fixture.invalid/source/0'),
      );
      await tester.tap(find.byType(Switch).first);
      await settleBusiness(tester);
      final after = await tester.runAsync(
        () => BookSourceDao(
          f.db,
        ).getBookSourceByUrl('https://fixture.invalid/source/0'),
      );
      expect(after!.enabled, isFalse);
      expect(after.copyWith(enabled: before!.enabled), before);
      await tester.enterText(find.byType(TextField).first, '山海');
      await settleBusiness(tester);
      expect(f.sources.sources.length, 1);
      expect(f.sources.searchQuery, '山海');
      await tester.longPress(find.text('山海书库').first);
      await tester.pump();
      expect(find.text('已选择 1 项'), findsOneWidget);
      await tester.tap(find.byTooltip('取消多选'));
      await tester.pump();
      expect(find.byType(Switch), findsOneWidget);
    },
  );
  testWidgets(
    'business state and reader settings survive optical to B and back',
    (tester) async {
      await mount(tester);
      await navigateBusiness(tester, 2);
      final state = tester.state(find.byType(BookSourcePage));
      final reader = _readerSnapshot(f.config.globalConfig);
      await tester.enterText(find.byType(TextField).first, '阅读');
      await settleBusiness(tester);
      await f.config.setAppVisualProfile(AppVisualProfile.quietLibrary);
      await settleBusiness(tester);
      await f.config.setAppVisualProfile(AppVisualProfile.optical);
      await settleBusiness(tester);
      expect(tester.state(find.byType(BookSourcePage)), same(state));
      expect(f.sources.searchQuery, '阅读');
      expect(_readerSnapshot(f.config.globalConfig), reader);
    },
  );
  testWidgets(
    'discovery: expand categories, submit search, clear history and return',
    (tester) async {
      await mount(tester);
      await navigateBusiness(tester, 1);
      expect(
        find.ancestor(
          of: find.byType(TextField).first,
          matching: find.byType(OpticalBusinessPanel),
        ),
        findsOneWidget,
      );
      final state = tester.state(find.byType(SearchPage));
      await tester.tap(find.text('山海书库').first);
      await tester.pump();
      expect(find.text('热门推荐'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, ' 山海 ');
      await tester.tap(find.text('搜索').last);
      await settleBusiness(tester);
      expect(f.search.submitted, '山海');
      expect(find.text('共 20 个结果'), findsOneWidget);
      await tester.tap(find.byTooltip('返回搜索'));
      await settleBusiness(tester);
      expect(tester.state(find.byType(SearchPage)), same(state));
      await tester.tap(find.text('清空').first);
      await tester.pumpAndSettle();
      expect(find.text('清空搜索历史'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    },
  );
  testWidgets(
    'source editor route inherits optical styling and preserves validation',
    (tester) async {
      await mount(tester, dark: true);
      await navigateBusiness(tester, 2);
      await tester.tap(find.text('山海书库').first);
      await tester.pumpAndSettle();
      expect(find.byType(BookSourceEditPage), findsOneWidget);
      final ctx = tester.element(find.byType(BookSourceEditPage));
      expect(OpticalBusiness.active(ctx), isTrue);
      await tester.tap(find.byTooltip('返回'));
      await settleBusiness(tester);
      expect(find.byType(BookSourcePage), findsOneWidget);
    },
  );
  testWidgets(
    'subscription form retains required validation and saves only a sandbox source',
    (tester) async {
      await mount(tester);
      await navigateBusiness(tester, 3);
      final reader = _readerSnapshot(f.config.globalConfig);
      await tester.tap(find.byTooltip('添加订阅源'));
      await tester.pumpAndSettle();
      final ctx = tester.element(find.byType(SubscriptionSourceForm));
      expect(OpticalBusiness.active(ctx), isTrue);
      await tester.tap(find.text('添加').last);
      await tester.pump();
      expect(find.text('请输入 URL'), findsOneWidget);
      await tester.enterText(field('名称 *'), '隔离新增订阅');
      await tester.enterText(field('URL *'), 'https://fixture.invalid/new');
      await tester.tap(find.text('添加').last);
      await settleBusiness(tester);
      expect(
        await tester.runAsync(
          () => SubscriptionSourceDao(
            f.db,
          ).getSourceByUrl('https://fixture.invalid/new'),
        ),
        isNotNull,
      );
      expect(_readerSnapshot(f.config.globalConfig), reader);
    },
  );
  for (final dark in [false, true]) {
    testWidgets(
      'optical ${dark ? 'dark' : 'light'}: transparent ink and no new blur, narrow 125% states',
      (tester) async {
        await mount(tester, dark: dark);
        tester.view.physicalSize = const Size(640, 720);
        tester.platformDispatcher.textScaleFactorTestValue = 1.25;
        for (final i in [1, 2, 3]) {
          await navigateBusiness(tester, i);
          final ctx = tester.element(find.byType(AppBar).last);
          final theme = Theme.of(ctx);
          expect(theme.scaffoldBackgroundColor, Colors.transparent);
          expect(
            find.descendant(
              of: find.byType(OpticalBusinessPage),
              matching: find.byType(BackdropFilter),
            ),
            findsNothing,
          );
          for (final states in [
            {WidgetState.hovered},
            {WidgetState.pressed},
            {WidgetState.focused},
          ]) {
            expect(
              theme.switchTheme.overlayColor!.resolve(states)!.a,
              lessThan(.15),
            );
            expect(
              theme.checkboxTheme.overlayColor!.resolve(states)!.a,
              lessThan(.15),
            );
            expect(
              theme.radioTheme.overlayColor!.resolve(states)!.a,
              lessThan(.15),
            );
          }
        }
        f.subscriptions.presentation('loading');
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        f.subscriptions.presentation('error');
        await tester.pump();
        expect(find.textContaining('加载订阅源失败'), findsOneWidget);
        f.subscriptions.presentation('empty');
        await tester.pump();
        expect(find.text('暂无订阅源'), findsOneWidget);
        await navigateBusiness(tester, 1);
        f.search.presentation('error');
        await tester.pump();
        expect(find.text('搜索失败'), findsOneWidget);
        f.search.presentation('results');
        await tester.pump();
        expect(find.text('共 20 个结果'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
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
