import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/ui/main_menu/moon_main_menu.dart';

import '../helpers/reader_lifecycle.dart';

/// 回归用例：隐私模式入口在抽屉里。
///
/// `3d1038bb` 把内联抽屉抽成独立 `_MainDrawer` 后，入口拿到的 BuildContext
/// 随抽屉卸载而失效，`PrivacyModeDialog.show` 会在 `context.mounted` 处提前
/// 返回，密码校验根本不执行——表现为“输入密码后什么都没发生”。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> Function()? closeCurrentApp;
  void testPrivacyWidgets(String description, WidgetTesterCallback callback) {
    testWidgets(description, (tester) async {
      closeCurrentApp = null;
      try {
        await callback(tester);
      } finally {
        await closeCurrentApp?.call();
      }
    });
  }

  /// PBKDF2 走真实后台 isolate，fake async 推不动，需要 runAsync 配合 pump。
  Future<void> driveRealAsync(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<PrivacyModeProvider> pumpAppWithPassword(WidgetTester tester) async {
    // 窄窗口使用月隐山海紧凑主菜单；加高以免密码入口需要滚动。
    await tester.binding.setSurfaceSize(const Size(800, 1600));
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

    late PrivacyModeProvider privacyMode;
    await tester.runAsync(() async {
      privacyMode = PrivacyModeProvider(
        preferences: await SharedPreferences.getInstance(),
        pbkdf2Iterations: 1,
      );
      ownedPrivacy = privacyMode;
      await privacyMode.initialize();
      await privacyMode.setPasswordAndUnlock('secret123');
      privacyMode.lock();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<PrivacyModeProvider>.value(
        value: privacyMode,
        child: AppDataScope(database: database),
      ),
    );
    await tester.pumpAndSettle();
    return privacyMode;
  }

  Future<void> openPrivacyDialogFromDrawer(WidgetTester tester) async {
    await tester.tap(find.byTooltip('主菜单'));
    await tester.pumpAndSettle();
    expect(find.byType(MoonMainMenu), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(MoonMainMenu),
        matching: find.text('隐私模式'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder dialogTextField() => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(TextField),
  );

  testPrivacyWidgets('抽屉关闭后仍能完成隐私解锁', (tester) async {
    final privacyMode = await pumpAppWithPassword(tester);
    await openPrivacyDialogFromDrawer(tester);

    // 抽屉已关闭，密码对话框还在：这正是旧实现会在这里断掉的地方。
    expect(find.byType(MoonMainMenu), findsNothing);
    expect(find.text('开启隐私模式'), findsOneWidget);

    await tester.enterText(dialogTextField(), 'secret123');
    await tester.tap(find.text('开启'));
    await driveRealAsync(tester);

    expect(privacyMode.isPrivateMode, isTrue);
    expect(find.text('开启隐私模式'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testPrivacyWidgets('抽屉入口输错密码时给出提示且保持公共资料库', (tester) async {
    final privacyMode = await pumpAppWithPassword(tester);
    await openPrivacyDialogFromDrawer(tester);

    await tester.enterText(dialogTextField(), 'not-the-password');
    await tester.tap(find.text('开启'));
    await driveRealAsync(tester);

    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('密码错误，请重试'),
      ),
      findsOneWidget,
    );
    expect(privacyMode.isPrivateMode, isFalse);
  });
}
