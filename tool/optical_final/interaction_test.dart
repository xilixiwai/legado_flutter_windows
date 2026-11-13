// Production routes and callbacks; fixtures replace only I/O boundaries.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/text_search_service.dart';
import 'package:legado_windows/ui/book_info/book_info_page.dart';
import 'package:legado_windows/ui/book_info/chapter_list_page.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/ui/search/search_result_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'fixture.dart';
import 'render_test.dart' show settleFinal;

const evidence = bool.fromEnvironment('FINAL_EVIDENCE');
const stage = String.fromEnvironment('FINAL_SUPPLEMENT', defaultValue: 'after');

Future<void> capture(WidgetTester t, GlobalKey key, String name) async {
  expect(t.takeException(), isNull);
  if (!evidence) return;
  debugDisableShadows = false;
  await t.pump();
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final raster = await boundary.toImage(pixelRatio: 1.5);
    final bytes = (await raster.toByteData(
      format: ui.ImageByteFormat.png,
    ))!.buffer.asUint8List();
    final file = File('build/optical-final/$stage/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
    raster.dispose();
  });
  debugDisableShadows = true;
  await t.pump();
}

void main() {
  late FinalFixture f;
  setUp(() => f = FinalFixture());
  tearDown(() async => f.dispose());
  Future<GlobalKey> mount(
    WidgetTester t,
    Widget page, {
    bool dark = false,
  }) async {
    t.view.devicePixelRatio = 1.5;
    t.view.physicalSize = const Size(1920, 1200);
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.runAsync(() => f.initialize(AppVisualProfile.optical, dark));
    if (evidence) {
      await t.runAsync(() async {
        for (final (family, file) in [
          ('Segoe UI', 'segoeui.ttf'),
          ('Microsoft YaHei UI', 'msyh.ttc'),
          ('Roboto', 'msyh.ttc'),
          ('Ahem', 'msyh.ttc'),
        ]) {
          final bytes = await File('C:/Windows/Fonts/$file').readAsBytes();
          await (FontLoader(
            family,
          )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        }
        for (final entry
            in jsonDecode(await rootBundle.loadString('FontManifest.json'))
                as List) {
          final loader = FontLoader(entry['family']);
          for (final font in entry['fonts']) {
            loader.addFont(rootBundle.load(font['asset']));
          }
          await loader.load();
        }
      });
    }
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: f.page(page)));
    await settleFinal(t);
    return key;
  }

  testWidgets(
    'search result to detail to directory and back preserves search state',
    (t) async {
      await mount(t, const Scaffold(body: SizedBox()));
      f.search.presentation('results');
      await t.runAsync(f.sources.loadSources);
      final results = f.search.searchResults
          .map((b) => b.copyWith(origin: f.sources.sources.first.bookSourceUrl))
          .toList();
      await t.pumpWidget(
        f.page(
          Scaffold(body: SearchResultPage(results: results, hasMore: false)),
        ),
      );
      await settleFinal(t);
      final first = f.search.searchResults.first;
      await t.tap(find.text(first.name).first);
      await settleFinal(t);
      expect(find.byType(BookInfoPage), findsOneWidget);
      await t.tap(find.text('目录 240章'));
      await settleFinal(t);
      await t.pumpAndSettle();
      expect(find.byType(ChapterListPage), findsOneWidget);
      await t.tap(find.byTooltip('返回').hitTestable().first);
      await settleFinal(t);
      await t.pumpAndSettle();
      expect(find.byType(BookInfoPage), findsOneWidget);
      await t.tap(find.byTooltip('返回').hitTestable().first);
      await settleFinal(t);
      expect(find.byType(SearchResultPage), findsOneWidget);
      expect(f.search.searchResults.length, 20);
    },
  );

  testWidgets('directory reverse order still returns original chapter index', (
    t,
  ) async {
    int? selected;
    await mount(
      t,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              selected = await Navigator.push<int>(
                context,
                MaterialPageRoute(
                  builder: (_) => const ChapterListPage(
                    book: finalBook,
                    currentChapterIndex: 3,
                  ),
                ),
              );
            },
            child: const Text('目录入口'),
          ),
        ),
      ),
    );
    await t.tap(find.text('目录入口'));
    await settleFinal(t);
    expect(find.text(finalChapters[3].title), findsOneWidget);
    await t.tap(find.byTooltip('正序'));
    await settleFinal(t);
    await t.tap(find.byType(FloatingActionButton));
    await settleFinal(t);
    await t.ensureVisible(find.text(finalChapters[3].title));
    await t.pumpAndSettle();
    await t.tap(find.text(finalChapters[3].title));
    await settleFinal(t);
    expect(selected, 3);
  });

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('drawer callbacks and search highlight $mode', (t) async {
      int? selected;
      SearchHit? chosen;
      String? keyword;
      const hit = SearchHit(
        chapterIndex: 3,
        chapterTitle: '第三章 水岸微光',
        startOffset: 2,
        endOffset: 4,
        matchedText: '水岸',
        contextPreview: '清晨水岸映着群山。',
      );
      final key = await mount(
        t,
        Scaffold(
          body: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 420,
              child: ReaderDrawer(
                chapters: finalChapters,
                currentChapterIndex: 3,
                bookmarks: const [],
                onClose: () {},
                onChapterTap: (i) => selected = i,
                onBookmarkTap: (_) {},
                onBookmarkDelete: (_) {},
                initialSearchKeyword: '水岸',
                initialSearchResults: const [hit],
                onSearchHitTap: (h, k) {
                  chosen = h;
                  keyword = k;
                },
              ),
            ),
          ),
        ),
        dark: dark,
      );
      await t.tap(find.text(finalChapters[3].title));
      expect(selected, 3);
      await t.tap(find.text('搜索'));
      await t.pumpAndSettle();
      await t.tap(find.text('第三章 水岸微光'));
      await t.pump();
      expect(chosen, same(hit));
      expect(keyword, '水岸');
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(-1, -1));
      await mouse.moveTo(t.getCenter(find.text('第三章 水岸微光')));
      await t.pump(const Duration(milliseconds: 200));
      await capture(t, key, 'optical-$mode-reader-search-selected-hover');
      await mouse.removePointer();
    });

    testWidgets(
      'settings preserve reader configuration and persisted appearance $mode',
      (t) async {
        ReadConfig? saved;
        ReadConfig? preview;
        await mount(
          t,
          Scaffold(
            body: readerSettingsPanelForTest(
              config: const ReadConfig(showNightModeColors: true),
              onPreview: (c) => preview = c,
              onSaved: (c) => saved = c,
            ),
          ),
          dark: dark,
        );
        final original = snapshot(f.config.globalConfig);
        for (final tab in ['排版', '更多', '主题']) {
          await t.tap(find.text(tab));
          await t.pumpAndSettle();
        }
        expect(preview, isNull);
        await f.config.setAppVisualProfile(AppVisualProfile.quietLibrary);
        await t.pumpAndSettle();
        await f.config.setAppVisualProfile(AppVisualProfile.optical);
        await t.pumpAndSettle();
        expect(snapshot(f.config.globalConfig), original);
        t.view.physicalSize = const Size(960, 1080);
        t.platformDispatcher.textScaleFactorTestValue = 1.25;
        await t.tap(find.text('排版'));
        await t.pumpAndSettle();
        await t.pumpWidget(const SizedBox());
        await t.pump();
        expect(
          snapshot(saved!),
          snapshot(const ReadConfig(showNightModeColors: true)),
        );
        ReadConfigProvider.clearAppearancePreload();
        final restored = ReadConfigProvider();
        await t.runAsync(restored.load);
        expect(restored.appVisualProfile, AppVisualProfile.optical);
        expect(restored.isAppDarkMode, dark);
        expect(snapshot(restored.globalConfig), original);
        restored.dispose();
        await t.pump();
      },
    );

    testWidgets(
      'settings explicit paragraph source retains manual override $mode',
      (t) async {
        ReadConfig? preview, saved;
        final key = await mount(
          t,
          Scaffold(
            body: readerSettingsPanelForTest(
              config: const ReadConfig(),
              onPreview: (c) => preview = c,
              onSaved: (c) => saved = c,
            ),
          ),
          dark: dark,
        );
        t.view.physicalSize = const Size(960, 1080);
        t.platformDispatcher.textScaleFactorTestValue = 1.25;
        await t.pump();
        await t.tap(find.text('排版'));
        await t.pumpAndSettle();
        final source = find.byKey(const ValueKey('paragraph-source-行距'));
        await t.ensureVisible(source);
        await t.tap(source);
        await t.pumpAndSettle();
        await t.tap(find.text('使用原书段落样式').last);
        await t.pumpAndSettle();
        final slider = find.byWidgetPredicate(
          (w) => w is Slider && w.min == 1 && w.max == 3,
        );
        expect(t.widget<Slider>(slider).onChanged, isNotNull);
        expect(preview!.lineHeightSource, ParagraphStyleSource.automatic);
        expect(preview!.lineHeight, const ReadConfig().lineHeight);
        await capture(t, key, 'optical-$mode-settings-narrow125-source');
        t.widget<Slider>(slider).onChanged!(1.9);
        await t.pumpAndSettle();
        expect(preview!.lineHeightSource, ParagraphStyleSource.user);
        await t.pumpWidget(const SizedBox());
        await t.pump();
        expect(saved!.lineHeightSource, ParagraphStyleSource.user);
        expect(saved!.lineHeight, 1.9);
        expect(saved!.backgroundColor, const ReadConfig().backgroundColor);
        expect(saved!.fontFamily, const ReadConfig().fontFamily);
      },
    );

    testWidgets('real decoded cover expanded and collapsed $mode', (t) async {
      final key = await mount(t, const BookInfoPage(), dark: dark);
      final raster = await t.runAsync(() async {
        final bytes = await File(
          'tool/liquid_study/fixtures/cover-01.jpg',
        ).readAsBytes();
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        codec.dispose();
        return frame.image;
      });
      const url = 'https://fixture.invalid/final-cover.jpg';
      PaintingBinding.instance.imageCache.putIfAbsent(
        const CachedNetworkImageProvider(url),
        () => OneFrameImageStreamCompleter(
          Future.value(ImageInfo(image: raster!)),
        ),
      );
      f.detail.presentBook(
        finalBook.copyWith(
          coverUrl: url,
          intro: List.filled(30, '从平静的水面出发，沿着山间的小径走向远方。').join(),
        ),
      );
      await settleFinal(t);
      await capture(t, key, 'optical-$mode-detail-cover');
      await t.drag(find.byType(CustomScrollView), const Offset(0, -470));
      await settleFinal(t);
      await capture(t, key, 'optical-$mode-detail-cover-collapsed');
      await t.pumpWidget(const SizedBox());
      await t.pump();
      PaintingBinding.instance.imageCache.clear();
    });
  }
}

List<Object?> snapshot(ReadConfig c) => [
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
