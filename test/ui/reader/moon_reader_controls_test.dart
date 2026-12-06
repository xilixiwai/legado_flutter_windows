import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/config/app_constants.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/bookmark.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/text_search_service.dart';
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/app_background.dart';
import 'package:legado_windows/ui/theme/app_background_config.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';

const _transparentDirectory = String.fromEnvironment(
  'MOON_TRANSPARENT_EVIDENCE',
);
const _directory = String.fromEnvironment(
  'MOON_READER_RENDER_EVIDENCE',
  defaultValue: _transparentDirectory,
);
const _renderOnly = String.fromEnvironment('MOON_READER_RENDER_ONLY');
const _renderKey = ValueKey('moon-reader-controls-render');
const _bookmark = Bookmark(
  id: 23,
  bookUrl: 'sample:moon',
  chapterName: '第二章 山海之间的长书签标题',
  content: '这是一段保存于书签中的摘录，用于检查目录旁的文字层级。',
);
const _hit = SearchHit(
  chapterIndex: 1,
  chapterTitle: '第二章 山海之间',
  startOffset: 10,
  endOffset: 12,
  matchedText: '山海',
  contextPreview: '沿着山海之间的小径，继续寻找下一段故事。',
);
const _moreBookmarks = [
  _bookmark,
  Bookmark(
    id: 24,
    bookUrl: 'sample:moon',
    chapterName: '第八章 重逢',
    content: '“越过山岭，再去看看海的另一边。”',
  ),
  Bookmark(
    id: 25,
    bookUrl: 'sample:moon',
    chapterName: '第二十章 星空之下',
    content: '故事还在继续，记住此刻的月色。',
  ),
];
const _moreHits = [
  _hit,
  SearchHit(
    chapterIndex: 4,
    chapterTitle: '第五章 山海心志',
    startOffset: 40,
    endOffset: 42,
    matchedText: '山海',
    contextPreview: '山海间的约定，令人动容，沿着微光继续前行。',
  ),
  SearchHit(
    chapterIndex: 10,
    chapterTitle: '第十一章 山海崛起',
    startOffset: 80,
    endOffset: 82,
    matchedText: '山海',
    contextPreview: '……山海终于展现出了非凡的天赋……',
  ),
];

class _UncachedFixture extends Fake implements CacheDao {
  @override
  Future<String?> getCacheValue(String key) async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (_directory.isEmpty) return;
    final bytes = await File('C:/Windows/Fonts/msyh.ttc').readAsBytes();
    for (final family in [
      'Segoe UI',
      'Microsoft YaHei UI',
      'Microsoft YaHei',
      'Roboto',
    ]) {
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final entry in manifest) {
      final loader = FontLoader(entry['family']);
      for (final font in entry['fonts']) {
        loader.addFont(rootBundle.load(font['asset']));
      }
      await loader.load();
    }
  });

  Future<void> pumpDrawer(
    WidgetTester tester, {
    bool dark = false,
    Color paper = Colors.white,
    Widget? backdrop,
    double width = 264,
    double textScale = 1.25,
    int currentIndex = 1,
    int initialTab = 0,
    bool scanning = false,
    bool online = false,
    List<dynamic>? chapters,
    List<Bookmark> bookmarks = _moreBookmarks,
    List<SearchHit> results = _moreHits,
    String initialKeyword = '山海',
    bool searchDone = true,
    Future<void> Function(
      String,
      Function(List<SearchHit>),
      VoidCallback,
      bool Function(),
    )?
    search,
    void Function(List<SearchHit>, bool, String)? resultsChanged,
    VoidCallback? close,
    ValueChanged<int>? chapterTap,
    ValueChanged<Bookmark>? bookmarkTap,
    ValueChanged<int>? bookmarkDelete,
    void Function(SearchHit, String)? searchTap,
  }) async {
    tester.view.devicePixelRatio = 1.5;
    tester.view.physicalSize = const Size(960, 1080);
    addTearDown(tester.view.reset);
    const profile = AppVisualProfile.moonHiddenSea;
    await tester.pumpWidget(
      MaterialApp(
        theme: dark
            ? AppTheme.dark(profile: profile)
            : AppTheme.light(profile: profile),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: MoonSceneScope(
              needsTextBacking: backdrop == null && paper == Colors.white,
              child: RepaintBoundary(
                key: _renderKey,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    backdrop ?? ColoredBox(color: paper),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: width,
                        child: ReaderDrawer(
                          key: ValueKey(
                            '$dark-$paper-$width-$textScale-$online',
                          ),
                          chapters:
                              chapters ??
                              List.generate(
                                12,
                                (i) => ChapterInfo(
                                  title: i == 0
                                      ? '第一卷 山与海'
                                      : i == 5
                                      ? '第二卷 云外的来客'
                                      : '第${i + 1}章 山海之间的故事',
                                  startByte: i * 100,
                                  endByte: (i + 1) * 100,
                                  isVolume: i == 0 || i == 5,
                                ),
                              ),
                          currentChapterIndex: currentIndex,
                          initialTab: initialTab,
                          isScanningChapters: scanning,
                          book: online
                              ? const Book(
                                  bookUrl: 'fixture:online',
                                  origin: 'fixture:source',
                                )
                              : null,
                          cacheDao: online ? _UncachedFixture() : null,
                          chapterWordCounts: const {
                            1: 1234,
                            2: 2310,
                            3: 1860,
                            4: 2040,
                            6: 3120,
                          },
                          bookmarks: bookmarks,
                          onClose: close ?? () {},
                          onChapterTap: chapterTap ?? (_) {},
                          onBookmarkTap: bookmarkTap ?? (_) {},
                          onBookmarkDelete: bookmarkDelete ?? (_) {},
                          initialSearchKeyword: initialKeyword,
                          initialSearchResults: results,
                          initialSearchDone: searchDone,
                          onSearchIncremental: search,
                          onSearchResultsChanged: resultsChanged,
                          onSearchHitTap: searchTap,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (scanning || !searchDone) {
      await tester.pump(const Duration(milliseconds: 400));
    } else {
      await tester.pumpAndSettle();
    }
  }

  testWidgets(
    'Moon drawer keeps its frosted backing within a flush panel and readable foreground',
    (tester) async {
      for (final dark in [false, true]) {
        final samples = <Color>[];
        for (final paper in [Colors.white, Colors.black]) {
          await pumpDrawer(tester, dark: dark, paper: paper);
          final tokens = MoonReaderDrawerColors(
            dark: dark,
            darkInk: paper == Colors.white,
          );
          final panel = tester.widget<DecoratedBox>(
            find.byKey(const ValueKey('moon-reader-drawer-panel')),
          );
          final decoration = panel.decoration as BoxDecoration;
          expect((decoration.gradient! as LinearGradient).colors, [
            tokens.top,
            tokens.bottom,
          ]);
          expect(decoration.borderRadius, isNull);
          expect(decoration.boxShadow, isNull);
          final border = decoration.border! as Border;
          expect(border.top.style, BorderStyle.none);
          expect(border.left.style, BorderStyle.none);
          expect(border.bottom.style, BorderStyle.none);
          expect(border.right.width, 1);
          expect(
            border.right.color,
            MoonThemeTokens.of(tester.element(find.byType(ReaderDrawer))).edge,
          );
          final filter = find.byType(BackdropFilter);
          expect(filter, findsOneWidget);
          final clip = find
              .ancestor(of: filter, matching: find.byType(ClipRect))
              .first;
          expect(
            tester.getRect(clip),
            tester.getRect(find.byType(ReaderDrawer)),
          );
          expect(tokens.top.a, inExclusiveRange(.1, .35));
          expect(tokens.bottom.a, inExclusiveRange(.1, .35));
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(_renderKey),
          );
          final image = (await tester.runAsync(
            () => boundary.toImage(pixelRatio: 1),
          ))!;
          final pixels = (await tester.runAsync(
            () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
          ))!;
          final offset = (600 * image.width + 4) * 4;
          samples.add(
            Color.fromARGB(
              255,
              pixels.getUint8(offset),
              pixels.getUint8(offset + 1),
              pixels.getUint8(offset + 2),
            ),
          );
          image.dispose();
          final selected = tester.widget<Material>(
            find.byKey(const ValueKey('moon-chapter-1')),
          );
          expect(selected.color, tokens.selected);
          for (final stop in [tokens.top, tokens.bottom]) {
            final surface = Color.alphaBlend(stop, paper);
            for (final foreground in [tokens.ink, tokens.muted]) {
              expect(_contrast(foreground, surface), greaterThanOrEqualTo(4.5));
              for (final state in [
                tokens.selected,
                tokens.pillTop,
                tokens.pillBottom,
              ]) {
                expect(
                  _contrast(foreground, Color.alphaBlend(state, surface)),
                  greaterThanOrEqualTo(4.5),
                );
              }
            }
          }
          expect(tester.takeException(), isNull);
          if (paper == Colors.white) {
            await _capture(
              tester,
              'reference-directory-${dark ? 'dark' : 'light'}-420-125.png',
            );
          }
        }
        expect(
          (samples[0].r - samples[1].r) * 255,
          greaterThan(100),
          reason: 'The same interior pixel must transmit the changed backdrop.',
        );
      }
    },
  );

  testWidgets('Moon目录按窗口比例收窄，紧凑页签与底部操作在高字号下可用', (tester) async {
    for (final (viewport, expected) in [
      (800.0, 240.0),
      (1200.0, 264.0),
      (1920.0, 280.0),
    ]) {
      final width = ReaderNavigationLayout.widthForViewport(viewport);
      expect(width, expected);
      for (final scale in [1.0, 1.25, 2.0]) {
        await pumpDrawer(tester, width: width, textScale: scale);
        final panel = tester.getRect(
          find.byKey(const ValueKey('moon-reader-drawer-panel')),
        );
        expect(panel.left, 0);
        expect(panel.top, 0);
        expect(panel.width, width);
        expect(panel.bottom, 720);
        expect(
          tester.getSize(find.byType(TabBar)).height,
          scale == 2
              ? ReaderNavigationLayout.stackedTabHeight
              : ReaderNavigationLayout.tabHeight,
        );
        final button = find.widgetWithText(TextButton, '回到当前章节');
        expect(tester.getSize(button).height, lessThanOrEqualTo(40));
        await tester.tap(find.text('书签'));
        await tester.pumpAndSettle();
        expect(find.text(_bookmark.chapterName).hitTestable(), findsOneWidget);
        await tester.tap(find.widgetWithText(Tab, '搜索'));
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
    expect(ReaderNavigationLayout.widthForViewport(200), 200);
  });

  testWidgets(
    'Moon chapter bookmark delete and search callbacks retain exact identities',
    (tester) async {
      int? chapter;
      Bookmark? bookmark;
      int? deleted;
      SearchHit? hit;
      String? keyword;
      var closed = 0;
      await pumpDrawer(
        tester,
        chapterTap: (value) => chapter = value,
        bookmarkTap: (value) => bookmark = value,
        bookmarkDelete: (value) => deleted = value,
        close: () => closed++,
        searchTap: (value, text) {
          hit = value;
          keyword = text;
        },
      );
      await tester.tap(find.text('第2章 山海之间的故事'));
      expect(chapter, 1);
      expect(closed, 1);
      await tester.tap(find.text('第一卷 山与海'));
      expect(chapter, 0);
      expect(closed, 2);
      await tester.tap(find.text('书签'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_bookmark.chapterName));
      expect(bookmark, same(_bookmark));
      expect(closed, 3);
      bookmark = null;
      await tester.tap(find.byTooltip('删除书签').first);
      expect(deleted, 23);
      expect(bookmark, isNull);
      expect(closed, 3);
      await _capture(tester, 'drawer-light-paper-bookmark-125.png');
      await tester.tap(find.text('搜索').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(_hit.chapterTitle, findRichText: true));
      expect(hit, same(_hit));
      expect(keyword, '山海');
      final preview = tester
          .widgetList<RichText>(find.byType(RichText))
          .firstWhere((text) => text.text.toPlainText() == _hit.contextPreview);
      expect(
        preview.text.style?.color,
        const MoonReaderDrawerColors(dark: false, darkInk: true).ink,
      );
      expect(preview.text.style?.fontFamily, 'Segoe UI');
      expect(preview.textScaler.scale(12), 15);
      expect(
        preview.text.style?.fontFamilyFallback,
        contains('Microsoft YaHei UI'),
      );
      final highlight = (preview.text as TextSpan).children!
          .whereType<TextSpan>()
          .firstWhere((span) => span.text == '山海');
      expect(
        highlight.style?.backgroundColor,
        const MoonReaderDrawerColors(dark: false).highlightBackground,
      );
      expect(
        highlight.style?.color,
        const MoonReaderDrawerColors(dark: false).highlightInk,
      );
      await _capture(tester, 'drawer-light-paper-search-125.png');
      await tester.tap(find.byTooltip('关闭'));
      expect(closed, 4);
      expect(tester.takeException(), isNull);
    },
  );

  if (_transparentDirectory.isNotEmpty) {
    testWidgets('render thin glass over the actual landscape asset', (
      tester,
    ) async {
      final catalog = await AppBackgroundCatalog.loadBundled();
      for (final (tab, name) in [
        (0, 'directory'),
        (1, 'bookmark'),
        (2, 'search'),
      ]) {
        await pumpDrawer(
          tester,
          initialTab: tab,
          backdrop: AppBackgroundImage(
            config: catalog.defaults,
            catalog: catalog,
          ),
        );
        for (var attempt = 0; attempt < 40; attempt++) {
          if (tester
              .widgetList<RawImage>(find.byType(RawImage))
              .any((image) => image.image != null)) {
            break;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        expect(find.byType(BackdropFilter), findsOneWidget);
        await _capture(tester, 'glass-component-$name-420-125.png');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    });
  }

  testWidgets(
    'Moon tabs preserve results and clearing or stopping rejects stale search batches',
    (tester) async {
      final batches = <void Function(List<SearchHit>)>[];
      final completions = <VoidCallback>[];
      final cancelled = <bool Function()>[];
      final updates = <String>[];
      await pumpDrawer(
        tester,
        initialTab: 2,
        initialKeyword: '',
        results: const [],
        search: (keyword, batch, done, isCancelled) async {
          batches.add(batch);
          completions.add(done);
          cancelled.add(isCancelled);
        },
        resultsChanged: (hits, done, keyword) =>
            updates.add('$keyword:${hits.length}:$done'),
      );
      await tester.enterText(find.byType(TextField), '山海');
      await tester.tap(find.widgetWithText(TextButton, '搜索'));
      await tester.pump();
      expect(find.text('停止'), findsOneWidget);
      batches[0]([_hit]);
      await tester.pump(const Duration(milliseconds: 110));
      expect(find.textContaining('已找到 1'), findsOneWidget);
      await tester.tap(find.text('书签'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.tap(find.widgetWithText(Tab, '搜索'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '山海',
      );
      expect(find.text(_hit.chapterTitle, findRichText: true), findsOneWidget);
      await tester.tap(find.byTooltip('清空搜索'));
      await tester.pumpAndSettle();
      expect(cancelled[0](), isTrue);
      batches[0]([_hit]);
      completions[0]();
      await tester.pump(const Duration(milliseconds: 110));
      expect(find.text(_hit.chapterTitle, findRichText: true), findsNothing);
      await tester.enterText(find.byType(TextField), '星空');
      await tester.tap(find.widgetWithText(TextButton, '搜索'));
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, '停止'));
      batches[1]([_hit]);
      completions[1]();
      await tester.pumpAndSettle();
      expect(cancelled[1](), isTrue);
      expect(find.text(_hit.chapterTitle, findRichText: true), findsNothing);
      expect(updates, ['山海:1:false']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Moon current chapter positioning retains flat volume indices', (
    tester,
  ) async {
    final chapters = List.generate(
      80,
      (i) => ChapterInfo(
        title: '定位样本 $i',
        startByte: i * 100,
        endByte: (i + 1) * 100,
        isVolume: i % 10 == 0,
      ),
    );
    await pumpDrawer(
      tester,
      chapters: chapters,
      currentIndex: 63,
      results: const [],
      initialKeyword: '',
    );
    final listFinder = find.byType(ListView).first;
    final list = tester.widget<ListView>(listFinder);
    final controller = list.controller!;
    expect(
      find.byKey(const ValueKey('moon-chapter-63')).hitTestable(),
      findsOneWidget,
    );
    controller.jumpTo(0);
    await tester.pump();
    await tester.tap(find.text('回到当前章节'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    final expected =
        (63 * list.itemExtent! - controller.position.viewportDimension / 3)
            .clamp(0, controller.position.maxScrollExtent);
    expect(controller.offset, closeTo(expected, .1));
    expect(
      find.byKey(const ValueKey('moon-chapter-63')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Moon narrow long copy all tabs and text scale remain usable', (
    tester,
  ) async {
    final chapters = List.generate(
      8,
      (i) => BookChapter(
        url: 'fixture:$i',
        baseUrl: '',
        bookUrl: 'fixture:online',
        index: i,
        title: i == 0 ? '第一卷 很长的卷标题用于窄窗口检查' : '第${i + 1}章 山海之间很长很长的章节标题',
        isVolume: i == 0,
        wordCount: '1234567890字',
      ),
    );
    for (final width in [280.0, 320.0, 420.0]) {
      for (final dark in [false, true]) {
        for (final scale in [1.25, 2.0]) {
          await pumpDrawer(
            tester,
            width: width,
            dark: dark,
            textScale: scale,
            chapters: chapters,
          );
          expect(tester.takeException(), isNull);
          if (width == 280 && !dark && scale == 1.25) {
            await _capture(tester, 'narrow-directory-280-125.png');
          }
          await tester.tap(find.text('书签'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (width == 280 && !dark && scale == 1.25) {
            await _capture(tester, 'narrow-bookmark-280-125.png');
          }
          await tester.tap(find.text('搜索').first);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final preview = tester
              .widgetList<RichText>(find.byType(RichText))
              .firstWhere(
                (text) => text.text.toPlainText() == _hit.contextPreview,
              );
          expect(preview.textScaler.scale(12), 12 * scale);
          if (width == 280 && !dark && scale == 1.25) {
            await _capture(tester, 'narrow-search-280-125.png');
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 1));
        }
      }
    }
  });

  testWidgets('Moon scanning uncached and empty states reflect actual inputs', (
    tester,
  ) async {
    final chapters = List.generate(
      6,
      (i) => BookChapter(
        url: 'fixture:$i',
        baseUrl: '',
        bookUrl: 'fixture:online',
        index: i,
        title: i == 0 ? '第一卷 扫描中的目录' : '第${i + 1}章 山海之间',
        isVolume: i == 0,
      ),
    );
    await pumpDrawer(tester, chapters: chapters, online: true, scanning: true);
    expect(find.text('正在扫描目录…'), findsOneWidget);
    expect(find.text('未缓存'), findsWidgets);
    await _capture(tester, 'scanning-uncached-420-125.png', animating: true);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await pumpDrawer(
      tester,
      chapters: const [],
      bookmarks: const [],
      results: const [],
      initialKeyword: '',
    );
    expect(find.text('正在扫描目录…'), findsNothing);
    expect(find.text('暂无章节'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '回到当前章节'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('书签'));
    await tester.pumpAndSettle();
    expect(find.text('暂无书签'), findsOneWidget);
    expect(find.text('暂无更多书签'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('目录始终使用月隐山海并保留当前章节选中状态', (tester) async {
    await pumpDrawer(tester);
    expect(find.byType(ReaderDrawer), findsOneWidget);
    final panel = tester.getRect(
      find.byKey(const ValueKey('moon-reader-drawer-panel')),
    );
    expect(panel.left, 0);
    expect(panel.top, 0);
    expect(panel.right, 264);
    expect(panel.width, 264);
    expect(panel.bottom, 720);
    expect(find.byType(BackdropFilter), findsOneWidget);
    final currentChapter = tester.widget<Material>(
      find.byKey(const ValueKey('moon-chapter-1')),
    );
    expect(
      currentChapter.color,
      const MoonReaderDrawerColors(dark: false).selected,
    );
    expect(tester.takeException(), isNull);
  });
}

double _contrast(Color foreground, Color background) {
  final first = foreground.computeLuminance();
  final second = background.computeLuminance();
  return ((first > second ? first : second) + .05) /
      ((first < second ? first : second) + .05);
}

Future<void> _capture(
  WidgetTester tester,
  String name, {
  bool animating = false,
}) async {
  if (_directory.isEmpty) return;
  if (_transparentDirectory.isNotEmpty && !name.startsWith('glass-')) return;
  if (_renderOnly.isNotEmpty && !name.contains(_renderOnly)) return;
  if (animating) {
    await tester.pump(const Duration(milliseconds: 50));
  } else {
    await tester.pumpAndSettle();
  }
  if (name.contains('search')) {
    final preview = tester
        .widgetList<RichText>(find.byType(RichText))
        .firstWhere((text) => text.text.toPlainText() == _hit.contextPreview);
    double textWidth(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: preview.text.style),
        textDirection: TextDirection.ltr,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    expect(
      textWidth('iiii'),
      isNot(textWidth('WWWW')),
      reason: 'Raw RichText must use the real fixture font, not Ahem boxes',
    );
  }
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_renderKey),
  );
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1.5));
  final bytes = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  await tester.runAsync(() async {
    await Directory(_directory).create(recursive: true);
    await File('$_directory/$name').writeAsBytes(bytes!.buffer.asUint8List());
  });
  image!.dispose();
}
