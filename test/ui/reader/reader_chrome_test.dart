import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/widgets/reader_chrome.dart';
import 'package:legado_windows/ui/theme/app_icons.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

const _evidence = String.fromEnvironment('READER_CHROME_EVIDENCE');
const _renderKey = ValueKey('reader-chrome-render');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (_evidence.isEmpty) return;
    final bytes = await File('C:/Windows/Fonts/msyh.ttc').readAsBytes();
    for (final family in [
      'Microsoft YaHei',
      'Microsoft YaHei UI',
      'Segoe UI',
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

  Future<void> capture(WidgetTester tester, String name) async {
    if (_evidence.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_renderKey),
    );
    final image = (await tester.runAsync(
      () => boundary.toImage(pixelRatio: 1),
    ))!;
    final png = (await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    ))!;
    await tester.runAsync(() async {
      await Directory(_evidence).create(recursive: true);
      await File('$_evidence/$name.png').writeAsBytes(png.buffer.asUint8List());
    });
    image.dispose();
  }

  Future<void> pumpChrome(
    WidgetTester tester, {
    Size size = const Size(1440, 1024),
    bool dark = false,
    bool online = true,
    bool playing = true,
    bool controlVisible = true,
    bool overlayVisible = false,
    int total = 324,
    double textScale = 1,
    Color? background,
    List<String>? events,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    void action(String name) => events?.add(name);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _renderKey,
        child: MaterialApp(
          theme: dark
              ? AppTheme.dark(profile: AppVisualProfile.moonHiddenSea)
              : AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(textScale),
            ),
            child: Builder(
              builder: (context) {
                final layout = readerChromeLayout(context);
                return Scaffold(
                  body: RepaintBoundary(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (background == null)
                          Image.asset(
                            'assets/themes/moon_hidden_sea/backgrounds/moon_lake.png',
                            fit: BoxFit.cover,
                          )
                        else
                          ColoredBox(color: background),
                        if (background != null)
                          Text(
                            List.filled(
                              180,
                              '阅读进度 ChapterContent / 正文缓存 · window_state = active; 0123456789 ABCdef <> {} [] ; ',
                            ).join('\n'),
                            style: TextStyle(
                              color: dark ? Colors.white : Colors.black,
                              fontSize: 16,
                              height: 1.65,
                            ),
                          ),
                        Positioned(
                          left: layout.inset,
                          right: layout.inset,
                          top: layout.verticalInset,
                          child: ReaderTopToolbar(
                            bookName: '月隐山海',
                            chapterTitle: '第一章 星落山河',
                            bookmarked: false,
                            onBack: () => action('back'),
                            onDirectory: () => action('directory'),
                            onBookmark: () => action('bookmark'),
                            onMore: () => showReaderOverflowMenu(context, [
                              ReaderOverflowAction(
                                '听书悬浮窗',
                                AppIcons.readerOverlay,
                                () => action('overlay'),
                                selected: overlayVisible,
                              ),
                              ReaderOverflowAction(
                                '书签列表',
                                AppIcons.bookmark,
                                () => action('bookmarks'),
                              ),
                            ]),
                            onRefresh: online ? () => action('refresh') : null,
                            onCache: online ? () => action('cache') : null,
                          ),
                        ),
                        Positioned(
                          left: layout.inset,
                          right: layout.inset,
                          bottom: layout.verticalInset,
                          child: ReaderBottomToolbar(
                            page: total == 0 ? 0 : 12,
                            totalPages: total,
                            chapterTitle: total == 0 ? '' : '第一章 星落山河',
                            playing: playing,
                            controlBarVisible: controlVisible,
                            overlayVisible: overlayVisible,
                            onProgress: (_) => action('progress'),
                            onPrevious: () => action('previous'),
                            onNext: () => action('next'),
                            onDirectory: () => action('directory'),
                            onInfo: () => action('info'),
                            onSearch: () => action('search'),
                            onTts: () => action('tts'),
                            onControlBar: () => action('control'),
                            onOverlay: () => action('overlay'),
                            onSettings: () => action('settings'),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          top: size.height * .467 - layout.sideHeight / 2,
                          child: ReaderSideEntry(
                            onPressed: () => action('directory'),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    if (background == null) {
      await tester.runAsync(
        () => precacheImage(
          const AssetImage(
            'assets/themes/moon_hidden_sea/backgrounds/moon_lake.png',
          ),
          tester.element(find.byType(ReaderTopToolbar)),
        ),
      );
    }
    await tester.pumpAndSettle();
  }

  testWidgets('三个视口的紧凑贴边尺寸、关键状态和文字命中区', (tester) async {
    for (final size in [
      const Size(1440, 1024),
      const Size(1280, 800),
      const Size(960, 720),
    ]) {
      await pumpChrome(tester, size: size);
      final compact = size.width <= 1280;
      final top = tester.getRect(find.byType(ReaderTopToolbar));
      final bottom = tester.getRect(find.byType(ReaderBottomToolbar));
      expect(top.left, 0);
      expect(top.right, size.width);
      expect(top.top, 0);
      expect(top.height, compact ? 56 : 60);
      expect(bottom.height, compact ? 164 : 180);
      expect(size.height - bottom.bottom, 0);
      expect(find.text('12 / 324'), findsOneWidget);
      expect(find.text('共 324 页'), findsOneWidget);
      expect(find.text('控制条'), findsOneWidget);
      final buttons = find.descendant(
        of: find.byType(ReaderBottomToolbar),
        matching: find.byType(TextButton),
      );
      for (final element in buttons.evaluate()) {
        final rect = tester.getRect(find.byWidget(element.widget));
        expect(rect.left, greaterThanOrEqualTo(bottom.left));
        expect(rect.right, lessThanOrEqualTo(bottom.right));
        expect(rect.height, greaterThanOrEqualTo(40));
      }
      expect(tester.takeException(), isNull, reason: '$size 无布局溢出');
      await capture(tester, 'toolbar-${size.width.toInt()}-default');
    }
  });

  testWidgets('显式悬浮窗转发既有回调，更多快捷入口和键盘退出保留', (tester) async {
    final events = <String>[];
    await pumpChrome(tester, events: events);
    for (final label in [
      '返回书架',
      '刷新正文',
      '批量缓存',
      '添加书签',
      '上一章',
      '下一章',
      '目录',
      '详情',
      '搜索',
      '停止',
      '控制条',
      '悬浮窗',
      '设置',
    ]) {
      await tester.tap(find.byTooltip(label));
      await tester.pump();
    }
    expect(events, [
      'back',
      'refresh',
      'cache',
      'bookmark',
      'previous',
      'next',
      'directory',
      'info',
      'search',
      'tts',
      'control',
      'overlay',
      'settings',
    ]);
    await tester.drag(find.byType(Slider), const Offset(120, 0));
    expect(events, contains('progress'));
    expect(find.text('听书悬浮窗'), findsNothing);
    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    expect(find.text('听书悬浮窗'), findsOneWidget);
    expect(
      tester
          .renderObject<RenderParagraph>(find.text('听书悬浮窗'))
          .text
          .style
          ?.fontSize,
      18,
    );
    await capture(tester, 'toolbar-more');
    await tester.tap(find.text('听书悬浮窗'));
    await tester.pumpAndSettle();
    expect(events.last, 'overlay');
    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('听书悬浮窗'), findsNothing);
    expect(tester.takeException(), isNull);
    await pumpChrome(tester, events: events, overlayVisible: true);
    final overlayButton = tester.widget<TextButton>(
      find.descendant(
        of: find.byTooltip('悬浮窗'),
        matching: find.byType(TextButton),
      ),
    );
    expect(
      overlayButton.style!.backgroundColor!.resolve({}),
      ReaderChromeColors.selected,
    );
    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    expect(find.text('已开启'), findsOneWidget);
    await capture(tester, 'toolbar-more-selected');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  });

  testWidgets('本地与空态不出现在线操作，空态禁止章节和进度操作', (tester) async {
    await pumpChrome(tester, online: false, playing: false, total: 0);
    expect(find.byTooltip('刷新正文'), findsNothing);
    expect(find.byTooltip('批量缓存'), findsNothing);
    expect(find.text('0 / 0'), findsOneWidget);
    expect(find.text('朗读'), findsOneWidget);
    expect(find.text('悬浮窗'), findsOneWidget, reason: '未开始朗读时也可调用悬浮窗');
    expect(find.text('控制条'), findsNothing);
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    for (final label in ['上一章', '下一章']) {
      expect(
        tester
            .widget<TextButton>(
              find.descendant(
                of: find.byTooltip(label),
                matching: find.byType(TextButton),
              ),
            )
            .onPressed,
        isNull,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('深浅背景使用半透明承托与有界模糊，悬停和大字号有界回退', (tester) async {
    for (final dark in [false, true]) {
      await pumpChrome(
        tester,
        dark: dark,
        background: dark ? const Color(0xFF101C2E) : const Color(0xFFF4F6FA),
      );
      final surface = tester.widget<DecoratedBox>(
        find.byKey(const ValueKey('reader-top-toolbar-surface')),
      );
      final colors =
          ((surface.decoration as BoxDecoration).gradient as LinearGradient)
              .colors;
      expect(colors.every((color) => color.a > .1 && color.a < .35), isTrue);
      expect(find.byType(BackdropFilter), findsNWidgets(2));
      for (final filter in find.byType(BackdropFilter).evaluate()) {
        expect(
          find.ancestor(
            of: find.byWidget(filter.widget),
            matching: find.byType(ClipRect),
          ),
          findsWidgets,
        );
      }
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await mouse.moveTo(tester.getCenter(find.byTooltip('添加书签')));
      await tester.pump();
      await capture(
        tester,
        dark ? 'toolbar-dark-dense-hover' : 'toolbar-light-dense-hover',
      );
      await mouse.removePointer();
    }
    await pumpChrome(tester, size: const Size(640, 800), textScale: 1.25);
    expect(find.text('控制条'), findsOneWidget);
    final bottom = tester.getRect(find.byType(ReaderBottomToolbar));
    for (final label in ['控制条', '悬浮窗', '设置']) {
      final button = tester.getRect(find.byTooltip(label));
      expect(bottom.contains(button.topLeft), isTrue);
      expect(bottom.contains(button.bottomRight), isTrue);
    }
    for (final label in ['12 / 324', '共 324 页']) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
      expect(paragraph.didExceedMaxLines, isFalse);
      final painter = TextPainter(
        text: paragraph.text,
        textDirection: TextDirection.ltr,
        textScaler: const TextScaler.linear(1.25),
      )..layout();
      expect(paragraph.size.width, greaterThanOrEqualTo(painter.width - .01));
      painter.dispose();
    }
    expect(tester.takeException(), isNull);
    await capture(tester, 'toolbar-640-text125');
  });
}
