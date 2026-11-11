import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/settings/settings_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Liquid 主题切换验证：设置入口、业务状态保留与明暗独立。
/// SettingsPage 需要 AppDatabase（缓存统计 FutureBuilder）与书架 Provider。
///
/// 注意：load() 末尾有延迟一拍的 notifyListeners，不能在 testWidgets 的
/// FakeAsync 区里直接 await（假定时器只在 pump 时推进会死等），
/// 因此在 setUp 的正常 zone 中完成加载。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late BookshelfProvider shelf;
  late PrivacyModeProvider privacy;
  late ReadConfigProvider provider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ReadConfigProvider.clearAppearancePreload();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    shelf = BookshelfProvider(db);
    privacy = PrivacyModeProvider(pbkdf2Iterations: 1);
    provider = ReadConfigProvider();
    await provider.load();
  });

  tearDown(() async {
    ReadConfigProvider.clearAppearancePreload();
    provider.dispose();
    shelf.dispose();
    privacy.dispose();
    await db.close();
  });

  Widget buildHost({required Widget home}) {
    // 与真实 _LegadoAppState 一致：Consumer 包裹 MaterialApp，
    // 外观/明暗变化时才以新 ThemeData 重建。
    return MultiProvider(
      providers: [
        Provider<AppDatabase>.value(value: db),
        ChangeNotifierProvider<BookshelfProvider>.value(value: shelf),
        ChangeNotifierProvider<PrivacyModeProvider>.value(value: privacy),
        ChangeNotifierProvider<ReadConfigProvider>.value(value: provider),
      ],
      child: Consumer<ReadConfigProvider>(
        builder: (context, config, _) => MaterialApp(
          theme: AppTheme.light(profile: config.appVisualProfile),
          darkTheme: AppTheme.dark(profile: config.appVisualProfile),
          themeMode: config.isAppDarkMode ? ThemeMode.dark : ThemeMode.light,
          home: home,
        ),
      ),
    );
  }

  testWidgets('外观选择弹窗列出四种外观并可切换到 Liquid 流光', (tester) async {
    await tester.pumpWidget(buildHost(home: const SettingsPage()));
    await tester.pumpAndSettle();

    // 外观入口副标题展示当前方案（此前是残缺文案）。
    expect(find.text('当前：静水书房 · 浅色'), findsOneWidget);

    await tester.tap(find.text('应用外观'));
    await tester.pumpAndSettle();

    for (final name in [
      '静水书房',
      '紧凑工具',
      '编辑排版',
      '流光 Liquid',
    ]) {
      expect(find.text(name), findsWidgets, reason: '弹窗应列出 $name');
    }

    await tester.tap(find.text('流光 Liquid'));
    await tester.pumpAndSettle();

    expect(provider.appVisualProfile, AppVisualProfile.liquid);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_visual_profile'), 'liquid');
    // 选择后弹窗关闭，入口副标题随之更新。
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('当前：流光 Liquid · 浅色'), findsOneWidget);
  });

  testWidgets('切换 Liquid 外壳保留业务状态：输入内容与滚动位置不丢', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);

    final themeKey = GlobalKey();

    // TextField 光标会持续闪烁调度帧，本测试用有限 pump 代替 pumpAndSettle。
    await tester.pumpWidget(
      buildHost(
        home: Scaffold(
          key: themeKey,
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: TextField(controller: controller),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: List.generate(
                    60,
                    (index) => ListTile(title: Text('条目 $index')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    // 产生业务状态：输入文本 + 滚动列表。
    await tester.enterText(find.byType(TextField), '搜索关键词不应丢失');
    await tester.pump(const Duration(milliseconds: 100));
    scrollController.jumpTo(240);
    await tester.pump(const Duration(milliseconds: 100));
    expect(scrollController.offset, 240);

    // 切换到 Liquid：仅 ThemeData 变化，页面 Element 与 State 保留。
    // MaterialApp 走 AnimatedTheme 默认 200ms 过渡：第一泵触发重建并启动
    // 动画，第二泵越过 200ms 取最终色。
    await provider.setAppVisualProfile(AppVisualProfile.liquid);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(provider.appVisualProfile, AppVisualProfile.liquid);

    expect(find.text('搜索关键词不应丢失'), findsOneWidget);
    expect(scrollController.offset, 240, reason: '滚动位置不因换主题重置');
    final context = themeKey.currentContext!;
    expect(
      Theme.of(context).scaffoldBackgroundColor,
      AppTheme.light(
        profile: AppVisualProfile.liquid,
      ).scaffoldBackgroundColor,
      reason: '外壳画布已切换为 Liquid 水色',
    );
    expect(controller.text, '搜索关键词不应丢失');
  });

  testWidgets('切换 Liquid 后浅深模式保持独立，可单独切换', (tester) async {
    await tester.pumpWidget(buildHost(home: const SettingsPage()));
    await tester.pumpAndSettle();

    // 先把正文夜间置为 true：随后的主题切换与外壳深色都不得改变它。
    await provider.setNightMode(true);
    await tester.pumpAndSettle();
    expect(provider.isAppDarkMode, isFalse, reason: '正文夜间不联动外壳深色');

    await tester.tap(find.text('应用外观'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('流光 Liquid'));
    await tester.pumpAndSettle();
    expect(provider.isAppDarkMode, isFalse, reason: '切主题不改明暗');

    await tester.tap(find.text('深色模式'));
    await tester.pumpAndSettle();
    expect(provider.isAppDarkMode, isTrue);
    expect(provider.appVisualProfile, AppVisualProfile.liquid);
    expect(provider.isNightMode, isTrue, reason: '外壳深色不联动正文夜间');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('app_dark_mode'), isTrue);
    expect(prefs.getBool('night_mode'), isTrue);
  });
}
