import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/source/book_source_page.dart';
import 'package:legado_windows/ui/subscription/subscription_page.dart';
import 'package:legado_windows/ui/search/search_page.dart';
import 'package:legado_windows/ui/theme/moon_chrome.dart';
import 'package:legado_windows/ui/main_menu/moon_main_menu.dart';

import '../helpers/reader_lifecycle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ReadConfigProvider.clearAppearancePreload();
  });
  tearDown(ReadConfigProvider.clearAppearancePreload);

  Future<void> Function()? closeCurrentApp;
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

  Future<void> mount(WidgetTester tester, Size size) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    PrivacyModeProvider? ownedPrivacy;
    var databaseClosed = false;
    Future<void> closeApp() async {
      if (databaseClosed) return;
      try {
        await tester.pumpWidget(const SizedBox.shrink());
      } finally {
        try {
          await closeReaderTestDatabase(tester, database);
          databaseClosed = true;
        } finally {
          final privacy = ownedPrivacy;
          ownedPrivacy = null;
          privacy?.dispose();
        }
      }
    }

    closeCurrentApp = closeApp;
    addTearDown(closeApp);
    final privacy = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    ownedPrivacy = privacy;
    await privacy.initialize();
    await tester.pumpWidget(
      ChangeNotifierProvider<PrivacyModeProvider>.value(
        value: privacy,
        child: AppDataScope(database: database),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final size in [const Size(1200, 800), const Size(800, 600)]) {
    testMainWidgets('${size.width}宽首帧使用月隐山海侧栏且主菜单可用', (tester) async {
      await mount(tester, size);
      expect(find.byType(MoonFrame), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
      final menu = size.width < 1060 ? find.byTooltip('主菜单') : find.text('主菜单');
      expect(menu, findsOneWidget);
      final frame = tester.getRect(find.byType(MoonFrame));
      final search = tester.getRect(find.byType(TextField).first);
      expect(search.left, greaterThan(frame.left));
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(find.byType(MoonMainMenu), findsOneWidget);
      expect(find.byType(Drawer), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testMainWidgets('${size.width}宽发现书源订阅沿当前侧栏切换', (tester) async {
      await mount(tester, size);
      for (final entry in [
        (1, SearchPage),
        (2, BookSourcePage),
        (3, SubscriptionPage),
      ]) {
        tester.widget<MoonFrame>(find.byType(MoonFrame)).onSelected(entry.$1);
        await tester.pumpAndSettle();
        expect(
          tester.widget<MoonFrame>(find.byType(MoonFrame)).selectedIndex,
          entry.$1,
        );
        expect(find.byType(entry.$2), findsOneWidget);
        expect(
          size.width < 1060 ? find.byTooltip('主菜单') : find.text('主菜单'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    });
  }

  testMainWidgets('历史主题启动后归一到月隐山海且不再使用旧导航', (tester) async {
    SharedPreferences.setMockInitialValues({
      'app_visual_profile': 'precisionLibrary',
    });
    await mount(tester, const Size(1200, 800));
    final context = tester.element(find.byType(MainPage));
    expect(
      context.read<ReadConfigProvider>().appVisualProfile,
      AppVisualProfile.moonHiddenSea,
    );
    expect(AppTheme.layoutOf(context).dense, isFalse);
    expect(
      Theme.of(context).colorScheme.primary,
      AppTheme.light().colorScheme.primary,
    );
    expect(
      (await SharedPreferences.getInstance()).getString('app_visual_profile'),
      'moonHiddenSea',
    );
    expect(find.byType(MoonFrame), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
