import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/ui/source/book_source_page.dart';
import 'package:legado_windows/ui/subscription/subscription_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_chrome.dart';

import '../helpers/reader_lifecycle.dart';

/// 主导航的重建开销回归。
///
/// 这些用例都不测时间，只测「同一个东西有没有被重复创建」——切页时页面 State
/// 是否被销毁重建、页面 Widget 实例是否每帧都换新、主题是否每次都重算。时间会
/// 随机器波动，这些结构性事实不会。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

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

  Future<void> pumpMainPage(WidgetTester tester, {required Size size}) async {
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
    final privacyMode = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    ownedPrivacy = privacyMode;
    await privacyMode.initialize();

    await tester.pumpWidget(
      ChangeNotifierProvider<PrivacyModeProvider>.value(
        value: privacyMode,
        child: AppDataScope(database: database),
      ),
    );
    await tester.pumpAndSettle();
  }

  void selectPage(WidgetTester tester, int index) {
    tester.widget<MoonFrame>(find.byType(MoonFrame)).onSelected(index);
  }

  testMainWidgets('切走再切回书源页不重建 State', (tester) async {
    await pumpMainPage(tester, size: const Size(1400, 900));

    selectPage(tester, 2);
    await tester.pumpAndSettle();
    final firstState = tester.state(find.byType(BookSourcePage));

    selectPage(tester, 0);
    await tester.pumpAndSettle();
    selectPage(tester, 2);
    await tester.pumpAndSettle();

    expect(
      tester.state(find.byType(BookSourcePage)),
      same(firstState),
      reason: '书源页离屏时若被卸载，切回来要重新 initState 并重新布局整张列表',
    );
  });

  testMainWidgets('切走再切回订阅页不重建 State', (tester) async {
    await pumpMainPage(tester, size: const Size(1400, 900));

    selectPage(tester, 3);
    await tester.pumpAndSettle();
    final firstState = tester.state(find.byType(SubscriptionPage));

    selectPage(tester, 0);
    await tester.pumpAndSettle();
    selectPage(tester, 3);
    await tester.pumpAndSettle();

    expect(
      tester.state(find.byType(SubscriptionPage)),
      same(firstState),
      reason: '订阅页每次挂载都会在 initState 里重新查库',
    );
  });

  testMainWidgets('书架搜索框输入不换掉其它页面的 Widget 实例', (tester) async {
    await pumpMainPage(tester, size: const Size(1400, 900));

    // 先让书源页和订阅页进入树。
    selectPage(tester, 2);
    await tester.pumpAndSettle();
    selectPage(tester, 3);
    await tester.pumpAndSettle();
    selectPage(tester, 0);
    await tester.pumpAndSettle();

    Widget pageWidget<T extends Widget>() =>
        tester.widget<T>(find.byType(T, skipOffstage: false));

    final sourceBefore = pageWidget<BookSourcePage>();
    final subscriptionBefore = pageWidget<SubscriptionPage>();

    await tester.enterText(find.byType(TextField).first, '测');
    await tester.pumpAndSettle();

    // IndexedStack 的孩子拿到同一个实例时，Flutter 会跳过整棵子树的重建。
    expect(pageWidget<BookSourcePage>(), same(sourceBefore));
    expect(pageWidget<SubscriptionPage>(), same(subscriptionBefore));
  });

  testMainWidgets('窄窗口开关主菜单保留当前书源页State', (tester) async {
    await pumpMainPage(tester, size: const Size(800, 600));
    selectPage(tester, 2);
    await tester.pumpAndSettle();
    final sourceState = tester.state(find.byType(BookSourcePage));
    await tester.tap(find.byTooltip('主菜单'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('书源管理'), findsOneWidget);
    expect(tester.state(find.byType(BookSourcePage)), same(sourceState));
    expect(tester.takeException(), isNull);
  });

  test('同一外观的主题只构建一次', () {
    expect(AppTheme.light(), same(AppTheme.light()));
    expect(AppTheme.dark(), same(AppTheme.dark()));
    expect(AppTheme.light(), isNot(same(AppTheme.dark())));
  });
}
