import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/rss_provider.dart';
import 'package:legado_windows/ui/rss/rss_page.dart';
import 'package:legado_windows/ui/rss/rss_source_list_moon.dart';
import 'package:legado_windows/ui/theme/app_background.dart';
import 'package:legado_windows/ui/theme/app_background_config.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:provider/provider.dart';

class _Rss extends RssProvider {
  _Rss(super.db);
  final refreshed = <String>[];
  final failures = <String>{};
  Completer<void>? loadGate;
  Completer<int>? refreshGate;
  bool failLoad = false;
  Future<void> pendingLoad = Future.value();
  Future<void>? pendingWrite;
  Future<void>? pendingArticles;

  @override
  Future<void> loadSources() => pendingLoad = _load();

  Future<void> _load() async {
    if (loadGate != null) await loadGate!.future;
    if (failLoad) throw StateError('synthetic load failure');
    await super.loadSources();
  }

  @override
  Future<int> refreshArticles(String url) async {
    refreshed.add(url);
    if (refreshGate != null) return refreshGate!.future;
    if (failures.contains(url)) throw StateError('synthetic refresh failure');
    return 2;
  }

  @override
  Future<void> addSource(String url, {String? name}) =>
      pendingWrite = super.addSource(url, name: name);

  @override
  Future<void> deleteSource(String url) =>
      pendingWrite = super.deleteSource(url);

  @override
  Future<void> loadArticles(String url) =>
      pendingArticles = super.loadArticles(url);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late _Rss provider;
  const firstUrl = 'https://fixture.invalid/feed';
  const secondUrl = 'https://fixture.invalid/paused';
  const sceneRender = ValueKey('rss-source-scene-render');

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db
        .into(db.rssSources)
        .insert(
          RssSourcesCompanion.insert(
            sourceUrl: firstUrl,
            sourceName: const Value('山海随笔'),
          ),
        );
    await db
        .into(db.rssSources)
        .insert(
          RssSourcesCompanion.insert(
            sourceUrl: secondUrl,
            sourceName: const Value('一个很长的已暂停订阅源名称：文学人文与科学探索'),
            enabled: const Value(false),
          ),
        );
    await db
        .into(db.rssArticles)
        .insert(
          RssArticlesCompanion.insert(
            origin: firstUrl,
            title: '真实库文章',
            link: 'https://fixture.invalid/article',
          ),
        );
    provider = _Rss(db);
    await provider.loadSources();
    await provider.markAsRead(firstUrl, 'https://fixture.invalid/article');
  });

  tearDown(() async {
    provider.dispose();
    await db.close();
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    Size size = const Size(1280, 900),
    double scale = 1,
    bool lightScene = false,
    bool dark = false,
    bool waitForLoad = true,
    double panelOpacity = .26,
    AppBackgroundConfig? background,
    AppVisualProfile profile = AppVisualProfile.moonHiddenSea,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ChangeNotifierProvider<RssProvider>.value(
        value: provider,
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
                panelOpacity: panelOpacity,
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
            home: const RssPage(),
          ),
        ),
      ),
    );
    if (waitForLoad) await tester.runAsync(() => provider.pendingLoad);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> expectSceneContrast(
    WidgetTester tester,
    List<String> labels, {
    required String reason,
    String? captureName,
  }) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(sceneRender),
    );
    final rendered = (await tester.runAsync(
      () => boundary.toImage(pixelRatio: 1),
    ))!;
    try {
      final pixels = (await tester.runAsync(
        () => rendered.toByteData(format: ui.ImageByteFormat.rawRgba),
      ))!;
      for (final label in labels) {
        final text = find.text(label);
        final paragraph = tester.renderObject<RenderParagraph>(text);
        final point = boundary.globalToLocal(
          tester.getRect(text).centerLeft - const Offset(2, 0),
        );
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
        final a = foreground.computeLuminance(),
            b = background.computeLuminance();
        expect(
          a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05),
          greaterThanOrEqualTo(4.5),
          reason: '$label $reason',
        );
      }
      const evidence = String.fromEnvironment('T4_VISUAL_EVIDENCE');
      if (evidence.isNotEmpty && captureName != null) {
        final png = (await tester.runAsync(
          () => rendered.toByteData(format: ui.ImageByteFormat.png),
        ))!;
        await tester.runAsync(
          () => File(
            '$evidence/$captureName.png',
          ).writeAsBytes(png.buffer.asUint8List()),
        );
      }
    } finally {
      rendered.dispose();
    }
  }

  testWidgets('真实源、启用源刷新及原文章导航与返回', (tester) async {
    await pumpPage(tester);
    expect(find.byType(MoonRssSourceList), findsOneWidget);
    expect(find.text('山海随笔'), findsOneWidget);
    expect(find.text(firstUrl), findsOneWidget);
    expect(find.text('暂无订阅的RSS源'), findsNothing);
    await tester.tap(find.text('刷新全部'));
    await tester.pumpAndSettle();
    expect(provider.refreshed, [firstUrl]);
    expect(find.text('刷新完成，2 篇文章'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('查看山海随笔文章'));
      await provider.pendingArticles;
    });
    await tester.pumpAndSettle();
    expect(provider.currentSourceUrl, firstUrl);
    expect(find.text('真实库文章'), findsOneWidget);
    expect(find.byType(MoonRssSourceList), findsNothing);
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('返回'));
      await provider.pendingLoad;
    });
    await tester.pumpAndSettle();
    expect(provider.currentSourceUrl, isNull);
    expect(find.byType(MoonRssSourceList), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('添加校验地址与重复源，名称真实落库，首次刷新失败保留新增源', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('添加RSS源'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '新订阅源');
    await tester.enterText(fields.at(1), 'not-a-url');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.text('请输入有效的 HTTP 或 HTTPS 地址'), findsOneWidget);
    await tester.enterText(fields.at(1), firstUrl);
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.text('此RSS源已存在'), findsOneWidget);
    const addedUrl = 'https://fixture.invalid/new';
    provider.failures.add(addedUrl);
    await tester.enterText(fields.at(1), addedUrl);
    await tester.runAsync(() async {
      await tester.tap(find.text('确定'));
      await provider.pendingWrite;
    });
    await tester.pumpAndSettle();
    final saved = await (db.select(
      db.rssSources,
    )..where((row) => row.sourceUrl.equals(addedUrl))).getSingle();
    expect(saved.sourceName, '新订阅源');
    expect(provider.refreshed, [addedUrl]);
    expect(find.text('添加成功'), findsOneWidget);
    expect(find.text('RSS源已添加，刷新失败，请稍后重试'), findsOneWidget);
    provider.failures.clear();
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(provider.refreshed, [addedUrl, addedUrl]);
    expect(find.text('RSS源已添加，刷新失败，请稍后重试'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('删除取消与确认沿用实际源、文章及已读记录清理', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.byTooltip('删除山海随笔'));
    await tester.pumpAndSettle();
    expect(find.textContaining('已下载的文章和已读记录也会被删除'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(provider.sources, hasLength(2));
    await tester.tap(find.byTooltip('删除山海随笔'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(
        find.descendant(
          of: find.byType(MoonRssDeleteDialog),
          matching: find.text('删除'),
        ),
      );
      await provider.pendingWrite;
    });
    await tester.pumpAndSettle();
    expect(provider.sources, hasLength(1));
    expect(await db.select(db.rssArticles).get(), isEmpty);
    expect(
      await provider.isRead(firstUrl, 'https://fixture.invalid/article'),
      isFalse,
    );
    expect(find.text('删除成功'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('批量部分失败保留错误，重试仅请求失败源，刷新中禁用操作', (tester) async {
    await provider.toggleEnabled(secondUrl, true);
    await pumpPage(tester);
    provider.failures.add(firstUrl);
    await tester.tap(find.text('刷新全部'));
    await tester.pumpAndSettle();
    expect(provider.refreshed, [firstUrl, secondUrl]);
    expect(find.text('部分RSS源刷新失败，请稍后重试'), findsOneWidget);
    expect(find.textContaining('刷新完成'), findsNothing);
    provider.failures.clear();
    provider.refreshGate = Completer<int>();
    await tester.tap(find.text('重试'));
    await tester.pump();
    expect(find.text('正在刷新RSS源...'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '刷新全部'))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '添加RSS源'))
          .onPressed,
      isNull,
    );
    expect(provider.refreshed, [firstUrl, secondUrl, firstUrl]);
    provider.refreshGate!.complete(3);
    await tester.pumpAndSettle();
    expect(find.text('刷新完成，3 篇文章'), findsOneWidget);
    expect(find.text('部分RSS源刷新失败，请稍后重试'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('首次加载与失败不伪装为空态，重试后显示真实空列表', (tester) async {
    await provider.deleteSource(firstUrl);
    await provider.deleteSource(secondUrl);
    provider.loadGate = Completer<void>();
    await pumpPage(tester, waitForLoad: false);
    expect(find.text('正在加载RSS源...'), findsOneWidget);
    expect(find.text('暂无订阅的RSS源'), findsNothing);
    provider.failLoad = true;
    await tester.runAsync(() async {
      provider.loadGate!.complete();
      // The page catches this same failed Future and presents the error.
      try {
        await provider.pendingLoad;
      } on StateError {
        /* synthetic */
      }
    });
    await tester.pumpAndSettle();
    expect(find.text('加载RSS源失败，请重试'), findsOneWidget);
    expect(find.text('暂无订阅的RSS源'), findsNothing);
    provider.failLoad = false;
    provider.loadGate = null;
    await tester.runAsync(() async {
      await tester.tap(find.text('重试'));
      await provider.pendingLoad;
    });
    await tester.pumpAndSettle();
    expect(find.text('暂无订阅的RSS源'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('640px与150%文字适配，弹窗真实边界排除下层，Escape恢复绘制', (tester) async {
    await pumpPage(
      tester,
      size: const Size(640, 800),
      scale: 1.5,
      lightScene: true,
    );
    expect(
      tester.widget<Text>(find.text('RSS订阅')).style!.color,
      const Color(0xFF19365D),
    );
    await tester.tap(find.text('添加RSS源'));
    await tester.pumpAndSettle();
    final clipFinder = find
        .descendant(
          of: find.byType(MoonRssSourceList),
          matching: find.byWidgetPredicate(
            (widget) => widget is ClipPath && widget.clipper != null,
          ),
        )
        .first;
    final clip = tester.widget<ClipPath>(clipFinder);
    final dialog = tester.getRect(find.byType(MoonRssDialogFrame));
    final localCenter = dialog.center - tester.getTopLeft(clipFinder);
    expect(
      clip.clipper!.getClip(tester.getSize(clipFinder)).contains(localCenter),
      isFalse,
    );
    expect(find.text('源名称'), findsOneWidget);
    expect(find.text('源地址'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(MoonRssAddDialog), findsNothing);
    final restored = tester.widget<ClipPath>(clipFinder);
    expect(
      restored.clipper!
          .getClip(tester.getSize(clipFinder))
          .contains(localCenter),
      isTrue,
    );
    expect(provider.sources, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('深色场景使用亮前景，历史主题回退当前源列表', (tester) async {
    await pumpPage(tester, dark: true, lightScene: false);
    expect(tester.widget<Text>(find.text('RSS订阅')).style!.color, Colors.white);
    await pumpPage(tester, profile: AppVisualProfile.quietLibrary);
    expect(find.byType(MoonRssSourceList), findsOneWidget);
    expect(find.text('RSS订阅'), findsOneWidget);
    expect(find.text('山海随笔'), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('外壳与明暗自选图独立，标题和列表真实合成对比度至少4.5', (tester) async {
    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('rss-source-contrast-'),
    ))!;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(() => directory.delete(recursive: true));
    });
    for (final source in [Colors.white, Colors.black]) {
      // Unmount before changing the file so gaplessPlayback cannot retain the
      // previous 16x16 fixture while satisfying the decode check below.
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
        for (final appearance in [
          (dim: 0.0, opacity: .26),
          (dim: .3, opacity: .26),
          (dim: -.2, opacity: .26),
          (dim: 0.0, opacity: .16),
          (dim: 0.0, opacity: .44),
        ]) {
          final dim = appearance.dim;
          await pumpPage(
            tester,
            dark: dark,
            lightScene: true,
            panelOpacity: appearance.opacity,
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
          final context = tester.element(find.byType(MoonRssSourceList));
          if (appearance.opacity == .26) {
            expect(
              MoonRssColors.of(context).surface.every((color) => color.a < .31),
              isTrue,
            );
          }
          final reason =
              'dark=$dark source=$source dim=$dim opacity=${appearance.opacity}';
          await expectSceneContrast(
            tester,
            ['RSS订阅', '订阅你喜爱的内容源，及时获取最新文章', 'RSS源列表', '山海随笔', firstUrl],
            reason: reason,
            captureName:
                dark &&
                    source == Colors.black &&
                    dim == 0 &&
                    appearance.opacity == .26
                ? 'rss-dark-black-dim0'
                : null,
          );
          if (dark &&
              source == Colors.black &&
              dim == 0 &&
              appearance.opacity == .44) {
            await tester.tap(find.text('添加RSS源'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('确定'));
            await tester.pumpAndSettle();
            await expectSceneContrast(
              tester,
              ['留空使用网站名称', '请输入有效的 HTTP 或 HTTPS 地址'],
              reason: '$reason 输入提示与错误字',
              captureName: 'rss-dark-black-form-44',
            );
            await tester.tap(find.text('取消'));
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull);
        }
      }
    }
  });
}
