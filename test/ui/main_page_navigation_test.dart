import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('宽窗口首帧使用侧边导航', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final privacyMode = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacyMode.initialize();
    addTearDown(database.close);
    addTearDown(privacyMode.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<PrivacyModeProvider>.value(
        value: privacyMode,
        child: AppDataScope(database: database),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).extended,
      isTrue,
    );
    expect(find.byTooltip('主菜单'), findsOneWidget);
    expect(find.text('主菜单'), findsOneWidget);
    expect(find.text('书架'), findsWidgets);

    final railRect = tester.getRect(find.byType(NavigationRail));
    final searchRect = tester.getRect(find.byType(TextField));
    expect(railRect.top, 0);
    expect(searchRect.left, greaterThanOrEqualTo(railRect.right));
    expect(searchRect.top, greaterThan(kToolbarHeight));
  });

  testWidgets('宽窗口书源页不重复显示主菜单入口', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final privacyMode = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacyMode.initialize();
    addTearDown(database.close);
    addTearDown(privacyMode.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<PrivacyModeProvider>.value(
        value: privacyMode,
        child: AppDataScope(database: database),
      ),
    );
    await tester.pumpAndSettle();

    tester
        .widget<NavigationRail>(find.byType(NavigationRail))
        .onDestinationSelected!(2);
    await tester.pumpAndSettle();

    expect(find.text('书源管理'), findsOneWidget);
    expect(find.byTooltip('主菜单'), findsOneWidget);
    expect(find.text('主菜单'), findsOneWidget);
  });

  testWidgets('启动时应用已保存的界面外观', (tester) async {
    SharedPreferences.setMockInitialValues({
      'app_visual_profile': AppVisualProfile.precisionLibrary.name,
    });
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final privacyMode = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacyMode.initialize();
    addTearDown(database.close);
    addTearDown(privacyMode.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<PrivacyModeProvider>.value(
        value: privacyMode,
        child: AppDataScope(database: database),
      ),
    );
    await tester.pumpAndSettle();

    final mainContext = tester.element(find.byType(MainPage));
    final layout = AppTheme.layoutOf(mainContext);
    expect(layout.dense, isTrue);
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).extended,
      isFalse,
    );
    expect(
      Theme.of(mainContext).colorScheme.primary,
      AppTheme.light(
        profile: AppVisualProfile.precisionLibrary,
      ).colorScheme.primary,
    );
  });
  testWidgets('窄窗口首帧保留底部导航', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final privacyMode = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacyMode.initialize();
    addTearDown(database.close);
    addTearDown(privacyMode.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<PrivacyModeProvider>.value(
        value: privacyMode,
        child: AppDataScope(database: database),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byTooltip('主菜单'), findsOneWidget);
    expect(find.text('书架'), findsWidgets);
  });

  testWidgets('窄窗口书源页可通过统一主菜单打开总菜单', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final privacyMode = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacyMode.initialize();
    addTearDown(database.close);
    addTearDown(privacyMode.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<PrivacyModeProvider>.value(
        value: privacyMode,
        child: AppDataScope(database: database),
      ),
    );
    await tester.pumpAndSettle();

    tester
        .widget<NavigationBar>(find.byType(NavigationBar))
        .onDestinationSelected!(2);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('主菜单'));
    await tester.pumpAndSettle();

    expect(find.byType(Drawer), findsOneWidget);
    expect(find.text('Legado 阅读'), findsOneWidget);
  });

  testWidgets('中等宽度使用紧凑侧边导航', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final privacyMode = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacyMode.initialize();
    addTearDown(database.close);
    addTearDown(privacyMode.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<PrivacyModeProvider>.value(
        value: privacyMode,
        child: AppDataScope(database: database),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final navigationRail = tester.widget<NavigationRail>(
      find.byType(NavigationRail),
    );
    expect(navigationRail.extended, isFalse);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byTooltip('主菜单'), findsOneWidget);
  });
}
