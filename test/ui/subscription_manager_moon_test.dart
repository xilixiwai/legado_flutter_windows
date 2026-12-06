import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';
import 'package:legado_windows/ui/subscription/subscription_manager_moon.dart';
import 'package:legado_windows/ui/subscription/subscription_page.dart';
import 'package:legado_windows/ui/theme/app_background.dart';
import 'package:legado_windows/ui/theme/app_background_config.dart';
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
  const sceneRender = ValueKey('subscription-scene-render');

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
    AppBackgroundConfig? background,
    AppVisualProfile profile = AppVisualProfile.moonHiddenSea,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider<SubscriptionProvider>.value(
        value: sources,
        child: RepaintBoundary(
          key: sceneRender,
          child: MaterialApp(
            theme: dark
                ? AppTheme.dark(profile: profile)
                : AppTheme.light(profile: profile),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: MoonSceneScope(
                needsTextBacking: background?.requiresTextBacking ?? lightScene,
                child: background == null
                    ? child!
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          AppBackgroundImage(
                            config: background,
                            catalog: AppBackgroundCatalog.fallback,
                          ),
                          child!,
                        ],
                      ),
              ),
            ),
            home: const SubscriptionPage(showMainMenuButton: false),
          ),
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

  testWidgets('外壳与场景配色独立，透明表面保持alpha', (tester) async {
    for (final dark in [false, true]) {
      for (final lightScene in [false, true]) {
        await pump(tester, lightScene: lightScene, dark: dark);
        final context = tester.element(find.byType(MoonSubscriptionManager));
        final colors = MoonSubscriptionColors.of(context);
        expect(colors.ink, lightScene ? const Color(0xFF19365D) : Colors.white);
        expect(colors.surface.every((color) => color.a < .31), isTrue);
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('外壳与明暗自选图四态均有真实标题和列表对比度至少4.5', (tester) async {
    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('subscription-contrast-'),
    ))!;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(() => directory.delete(recursive: true));
    });
    for (final source in [Colors.white, Colors.black]) {
      // Start a new image subtree: a retained frame from the previous file
      // must not satisfy the 16x16 fixture decode check.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(source, BlendMode.src);
      final picture = recorder.endRecording();
      final fixture = (await tester.runAsync(() => picture.toImage(16, 16)))!;
      final png = (await tester.runAsync(
        () => fixture.toByteData(format: ui.ImageByteFormat.png),
      ))!;
      final file = File('${directory.path}/${source.toARGB32()}.png');
      await tester.runAsync(() => file.writeAsBytes(png.buffer.asUint8List()));
      fixture.dispose();
      picture.dispose();
      for (final dark in [false, true]) {
        for (final dim in [0.0, .3, -.2]) {
          await pump(
            tester,
            dark: dark,
            lightScene: true,
            background: AppBackgroundConfig(userImagePath: file.path, dim: dim),
          );
          for (var attempt = 0; attempt < 100; attempt++) {
            if (tester
                .widgetList<RawImage>(find.byType(RawImage))
                .any(
                  (widget) =>
                      widget.image?.width == 16 && widget.image?.height == 16,
                )) {
              break;
            }
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 5)),
            );
            await tester.pump();
          }
          expect(
            tester
                .widgetList<RawImage>(find.byType(RawImage))
                .any(
                  (widget) =>
                      widget.image?.width == 16 && widget.image?.height == 16,
                ),
            isTrue,
          );
          final context = tester.element(find.byType(MoonSubscriptionManager));
          expect(
            MoonSubscriptionColors.of(
              context,
            ).surface.every((color) => color.a < .31),
            isTrue,
          );
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(sceneRender),
          );
          final rendered = (await tester.runAsync(
            () => boundary.toImage(pixelRatio: 1),
          ))!;
          final pixels = (await tester.runAsync(
            () => rendered.toByteData(format: ui.ImageByteFormat.rawRgba),
          ))!;
          for (final label in [
            '订阅源',
            '添加和管理你的内容订阅源，获取更多优质内容。',
            '名称',
            '山海随笔',
            firstUrl,
            '2026-12-02 10:25',
          ]) {
            final text = find.text(label);
            final paragraph = tester.renderObject<RenderParagraph>(text);
            final point = tester.getRect(text).centerLeft - const Offset(2, 0);
            final offset =
                (point.dy.floor() * rendered.width + point.dx.floor()) * 4;
            final background = Color.fromARGB(
              pixels.getUint8(offset + 3),
              pixels.getUint8(offset),
              pixels.getUint8(offset + 1),
              pixels.getUint8(offset + 2),
            );
            expect(background.a, 1);
            final foreground = Color.alphaBlend(
              paragraph.text.style!.color!,
              background,
            );
            final a = foreground.computeLuminance();
            final b = background.computeLuminance();
            final ratio = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
            expect(
              ratio,
              greaterThanOrEqualTo(4.5),
              reason: '$label dark=$dark source=$source dim=$dim',
            );
          }
          rendered.dispose();
          expect(tester.takeException(), isNull);
        }
      }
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

  testWidgets('历史主题回退当前订阅管理页', (tester) async {
    await pump(tester, profile: AppVisualProfile.quietLibrary);
    expect(find.byType(MoonSubscriptionManager), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('山海随笔'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
