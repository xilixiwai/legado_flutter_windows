import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';
import 'package:legado_windows/ui/subscription/subscription_manager_moon.dart';
import 'package:legado_windows/ui/subscription/subscription_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Subscriptions extends SubscriptionProvider {
  _Subscriptions(super.database);
  final refreshed = <String>[];
  Future<Object?>? pendingOperation;
  bool forceLoading = false;
  String? forceError;
  @override
  bool get isLoading => forceLoading || super.isLoading;
  @override
  String? get errorMessage => forceError ?? super.errorMessage;
  @override
  Future<void> refreshSource(
    String sourceUrl, {
    String? requestUrl,
    String? articleSourceUrl,
  }) async => refreshed.add(sourceUrl);

  @override
  Future<bool> deleteSource(String sourceUrl) {
    final operation = super.deleteSource(sourceUrl);
    pendingOperation = operation;
    return operation;
  }

  @override
  Future<int> importFromJson(List<SubscriptionSourceConfig> configs) {
    final operation = super.importFromJson(configs);
    pendingOperation = operation;
    return operation;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late _Subscriptions sources;
  const firstUrl = 'https://fixture.invalid/feed';

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'subscription_builtin_source_suppressed': true,
    });
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db
        .into(db.subscriptionSources)
        .insert(
          SubscriptionSourcesCompanion.insert(
            sourceUrl: firstUrl,
            sourceName: const Value('山海随笔'),
            lastUpdateTime: Value(
              DateTime(2026, 12, 2, 10, 25).millisecondsSinceEpoch,
            ),
          ),
        );
    await db
        .into(db.subscriptionSources)
        .insert(
          SubscriptionSourcesCompanion.insert(
            sourceUrl: 'https://fixture.invalid/disabled',
            sourceName: const Value('已暂停的长名称订阅源：文学人文与科学探索'),
            enabled: const Value(false),
          ),
        );
    sources = _Subscriptions(db);
    await sources.loadSources();
  });
  tearDown(() async {
    sources.dispose();
    await db.close();
  });

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(1216, 928),
    double scale = 1,
    bool lightScene = false,
    bool dark = false,
    AppVisualProfile profile = AppVisualProfile.moonHiddenSea,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider<SubscriptionProvider>.value(
        value: sources,
        child: MaterialApp(
          theme: dark
              ? AppTheme.dark(profile: profile)
              : AppTheme.light(profile: profile),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: MoonSceneScope(needsTextBacking: lightScene, child: child!),
          ),
          home: const SubscriptionPage(showMainMenuButton: false),
        ),
      ),
    );
    await tester.runAsync(() => sources.loadSources());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byTooltip('山海随笔的更多操作'));
    await tester.pumpAndSettle();
  }

  testWidgets('真实数据、绝对更新时间和四操作显示，刷新仅包含启用源', (tester) async {
    await pump(tester);
    expect(find.text('最近更新时间'), findsOneWidget);
    expect(find.text('2026-12-02 10:25'), findsOneWidget);
    expect(find.text('已禁用'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    await tester.tap(find.text('刷新全部'));
    await tester.pumpAndSettle();
    expect(sources.refreshed, [firstUrl]);
    await openMenu(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('编辑'), findsNothing);
    await tester.tap(find.text('清空所有'));
    await tester.pumpAndSettle();
    expect(find.textContaining('确定删除全部 2 个订阅源'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(sources.sources, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('菜单连接启停和删除确认，取消不删除，确认落库', (tester) async {
    await pump(tester);
    await openMenu(tester);
    await tester.runAsync(() => tester.tap(find.text('禁用')));
    await tester.pumpAndSettle();
    expect(
      sources.sources.firstWhere((s) => s.sourceUrl == firstUrl).enabled,
      isFalse,
    );
    await openMenu(tester);
    expect(find.text('启用'), findsOneWidget);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.textContaining('关联的文章也会被删除'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(sources.sources, hasLength(2));
    await openMenu(tester);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('删除'));
      await sources.pendingOperation;
    });
    await tester.pumpAndSettle();
    expect(await db.select(db.subscriptionSources).get(), hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('添加和编辑保留完整字段校验及原数据，JSON解析导入可用', (tester) async {
    await pump(tester);
    await tester.tap(find.text('添加订阅源'));
    await tester.pumpAndSettle();
    expect(find.byType(Tab), findsNWidgets(4));
    await tester.tap(find.text('添加'));
    await tester.pumpAndSettle();
    expect(find.text('请输入名称 *'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await openMenu(tester);
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, '山海随笔'), findsOneWidget);
    expect(find.byType(Tab), findsNWidgets(4));
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('JSON导入'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField),
      '[{"sourceUrl":"https://fixture.invalid/import","sourceName":"导入样本"}]',
    );
    await tester.tap(find.text('解析'));
    await tester.pumpAndSettle();
    expect(find.text('导入 (1)'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('导入 (1)'));
      await sources.pendingOperation;
    });
    await tester.pumpAndSettle();
    expect(sources.sources.map((s) => s.sourceName), contains('导入样本'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('640窄窗150%文字下列表、菜单和完整表单可达', (tester) async {
    await pump(tester, size: const Size(568, 800), scale: 1.5);
    expect(tester.takeException(), isNull);
    await openMenu(tester);
    expect(find.text('编辑').hitTestable(), findsOneWidget);
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('高级设置'));
    await tester.tap(find.text('高级设置'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
  });

  testWidgets('浅场景深字与深主题亮字，透明表面保持alpha', (tester) async {
    for (final dark in [false, true]) {
      await pump(tester, lightScene: true, dark: dark);
      final context = tester.element(find.byType(MoonSubscriptionManager));
      final colors = MoonSubscriptionColors.of(context);
      expect(colors.ink, dark ? Colors.white : const Color(0xFF19365D));
      expect(colors.surface.every((color) => color.a < .31), isTrue);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('空态、加载、错误重试和清空确认可达', (tester) async {
    await db.delete(db.subscriptionSources).go();
    await sources.loadSources();
    await pump(tester);
    expect(find.text('暂无订阅源'), findsOneWidget);
    sources.forceLoading = true;
    await pump(tester);
    expect(find.text('正在加载订阅源…'), findsOneWidget);
    sources.forceLoading = false;
    sources.forceError = '加载失败样本';
    await pump(tester);
    expect(find.text('重试'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('其他主题保留原列表和浮动按钮', (tester) async {
    await pump(tester, profile: AppVisualProfile.quietLibrary);
    expect(find.byType(MoonSubscriptionManager), findsNothing);
    expect(find.byType(FloatingActionButton), findsNWidgets(2));
    expect(find.text('山海随笔'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
