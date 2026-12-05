import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/tts_control_bar.dart';
import 'package:legado_windows/ui/reader/widgets/reader_chrome.dart';
import 'package:legado_windows/ui/theme/app_icons.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _directory = String.fromEnvironment('MOON_READER_RENDER_EVIDENCE');
const _renderKey = ValueKey('moon-tts-controls-render');
const _surfaceKey = ValueKey('reader-tts-surface');
const _progressKey = ValueKey('reader-tts-progress');

/// Drives public presentation state without an engine, network or real data.
class _PresentationTts extends TtsProvider {
  _PresentationTts(super.database);
  TtsState mode = TtsState.paused;
  bool preparing = false;
  int index = 11, count = 86;
  final events = <String>[];
  @override
  TtsState get state => mode;
  @override
  bool get isPreparing => preparing;
  @override
  bool get isPaused => mode == TtsState.paused;
  @override
  bool get isPlaying => mode == TtsState.playing;
  @override
  List<String> get sentences => List.filled(count, '朗读测试句。');
  @override
  int get currentSentenceIndex => index;
  @override
  Future<void> resume() async {
    events.add('resume');
    mode = TtsState.playing;
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    events.add('pause');
    mode = TtsState.paused;
    notifyListeners();
  }

  @override
  void cancelOrStop({required bool isPreparing}) {
    events.add(isPreparing ? 'cancel' : 'stop');
    mode = TtsState.stopped;
    notifyListeners();
  }

  @override
  Future<void> skipPrevious() async {
    events.add('previous');
    index = (index - 1).clamp(0, count - 1);
    notifyListeners();
  }

  @override
  Future<void> skipNext() async {
    events.add('next');
    index = (index + 1).clamp(0, count - 1);
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase database;
  late _PresentationTts tts;
  var hidden = 0;
  setUpAll(() async {
    if (_directory.isEmpty) return;
    for (final (family, path) in [
      ('Segoe UI', 'segoeui.ttf'),
      ('Microsoft YaHei UI', 'msyh.ttc'),
      ('Microsoft YaHei', 'msyh.ttc'),
    ]) {
      final bytes = await File('C:/Windows/Fonts/$path').readAsBytes();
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
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (call) async =>
              call.method == 'getLanguages' || call.method == 'getVoices'
              ? []
              : 1,
        );
    database = AppDatabase.forTesting(NativeDatabase.memory());
    tts = _PresentationTts(database);
    await tts.initialization;
    hidden = 0;
  });
  tearDown(() async {
    tts.dispose();
    await database.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
  });

  Future<void> capture(WidgetTester tester, String name) async {
    if (_directory.isEmpty) return;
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
      await Directory(_directory).create(recursive: true);
      await File(
        '$_directory/$name.png',
      ).writeAsBytes(png.buffer.asUint8List());
    });
    image.dispose();
  }

  Finder button(String label) => find.descendant(
    of: find.byTooltip(label),
    matching: find.byType(TextButton),
  );

  Future<void> pumpBar(
    WidgetTester tester, {
    Size size = const Size(1440, 1024),
    bool moon = true,
    bool dark = false,
    bool menu = false,
    double scale = 1,
    double dpr = 1,
    Color? background,
  }) async {
    tester.view.devicePixelRatio = dpr;
    tester.view.physicalSize = size * dpr;
    addTearDown(tester.view.reset);
    var visible = true;
    await tester.pumpWidget(
      ChangeNotifierProvider<TtsProvider>.value(
        value: tts,
        child: RepaintBoundary(
          key: _renderKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: moon
                ? (dark ? AppTheme.dark() : AppTheme.light())
                : ThemeData(
                    brightness: dark ? Brightness.dark : Brightness.light,
                  ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(scale),
              ),
              child: Builder(
                builder: (context) {
                  final layout = readerChromeLayout(context);
                  return Scaffold(
                    body: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (background == null)
                          Image.asset(
                            'assets/themes/moon_hidden_sea/backgrounds/moon_lake.png',
                            fit: BoxFit.cover,
                          )
                        else ...[
                          ColoredBox(color: background),
                          Text(
                            List.filled(
                              180,
                              'ChapterContent / 正文缓存 · window_state = active; 0123456789 ABCdef <> {} [] ; ',
                            ).join('\n'),
                            style: TextStyle(
                              color: dark ? Colors.white : Colors.black,
                              fontSize: 16,
                              height: 1.65,
                            ),
                          ),
                        ],
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: moon && !menu
                              ? (layout.compact ? 24 : 40)
                              : 0,
                          child: StatefulBuilder(
                            builder: (context, setHostState) => Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (visible)
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: moon
                                          ? (layout.compact ? 20 : 24)
                                          : 0,
                                    ),
                                    child: TtsControlBar(
                                      onHide: () {
                                        hidden++;
                                        setHostState(() => visible = false);
                                      },
                                    ),
                                  ),
                                if (menu) ...[
                                  if (visible && moon)
                                    SizedBox(height: layout.compact ? 10 : 12),
                                  ReaderBottomToolbar(
                                    page: 12,
                                    totalPages: 324,
                                    chapterTitle: '第一章 星落山河',
                                    playing: true,
                                    controlBarVisible: visible,
                                    overlayVisible: false,
                                    onProgress: (_) {},
                                    onPrevious: () {},
                                    onNext: () {},
                                    onDirectory: () {},
                                    onInfo: () {},
                                    onSearch: () {},
                                    onTts: () {},
                                    onControlBar: () {},
                                    onOverlay: () {},
                                    onSettings: () {},
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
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
          tester.element(find.byType(TtsControlBar)),
        ),
      );
    }
    await tester.pumpAndSettle();
  }

  testWidgets('批准三档尺寸、两行结构、实底材质与只读进度', (tester) async {
    tts.mode = TtsState.playing;
    for (final size in [
      const Size(1440, 1024),
      const Size(1280, 800),
      const Size(960, 720),
    ]) {
      await pumpBar(tester, size: size);
      final compact = size.width <= 1280;
      final rect = tester.getRect(find.byKey(_surfaceKey));
      expect(rect.height, compact ? 148 : 164);
      expect(rect.left, compact ? 20 : 24);
      expect(size.height - rect.bottom, compact ? 24 : 40);
      final decoration =
          tester.widget<DecoratedBox>(find.byKey(_surfaceKey)).decoration
              as BoxDecoration;
      expect((decoration.gradient as LinearGradient).colors, [
        ReaderChromeColors.top,
        ReaderChromeColors.bottom,
      ]);
      expect(decoration.borderRadius, BorderRadius.circular(24));
      expect((decoration.border as Border).top.width, 1);
      expect(find.text('朗读 12/86'), findsOneWidget);
      expect(find.text('当前句：12 / 86'), findsOneWidget);
      expect(find.byType(Slider), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        find.descendant(
          of: find.byType(TtsControlBar),
          matching: find.byType(TextButton),
        ),
        findsNWidgets(6),
      );
      final track = tester.getRect(find.byKey(_progressKey));
      final thumb = tester.getRect(
        find.byKey(const ValueKey('reader-tts-progress-thumb')),
      );
      expect(thumb.size, const Size(28, 28));
      expect(thumb.center.dx, closeTo(track.left + track.width * 12 / 86, .01));
      final action = tester.getRect(button('上一句'));
      expect(action.height, size.width == 960 ? 50 : (compact ? 52 : 60));
      expect(action.top, greaterThan(track.bottom));
      await capture(tester, 'tts-${size.width.toInt()}-playing');
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.byKey(_progressKey));
    await tester.drag(find.byKey(_progressKey), const Offset(180, 0));
    await tester.pump();
    expect(tts.index, 11);
    expect(tts.events, isEmpty, reason: '进度只读，不能引入 seek');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('上一句暂停继续下一句停止接线并刷新句数', (tester) async {
    tts.mode = TtsState.playing;
    await pumpBar(tester);
    await tester.tap(button('上一句'));
    await tester.pump();
    expect(find.text('朗读 11/86'), findsOneWidget);
    await tester.tap(button('下一句'));
    await tester.pump();
    expect(find.text('当前句：12 / 86'), findsOneWidget);
    await tester.tap(button('暂停'));
    await tester.pump();
    expect(find.byIcon(AppIcons.play), findsOneWidget);
    await tester.tap(button('继续朗读'));
    await tester.pump();
    expect(find.byIcon(AppIcons.readerPause), findsOneWidget);
    await tester.tap(button('停止'));
    await tester.pump();
    expect(find.byKey(_surfaceKey), findsNothing);
    expect(tts.events, ['previous', 'next', 'pause', 'resume', 'stop']);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('合成中禁用导航播放设置、取消可用且无虚假进度', (tester) async {
    tts
      ..mode = TtsState.playing
      ..preparing = true
      ..count = 0
      ..index = -1;
    await pumpBar(
      tester,
      size: const Size(1280, 800),
      background: Colors.white,
    );
    expect(find.text('合成中 0/0'), findsOneWidget);
    expect(find.text('当前句：0 / 0'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('reader-tts-progress-thumb')),
      findsNothing,
    );
    for (final label in ['上一句', '暂停', '下一句', '设置']) {
      expect(tester.widget<TextButton>(button(label)).onPressed, isNull);
      await tester.tap(button(label));
    }
    expect(tts.events, isEmpty);
    expect(tester.widget<TextButton>(button('隐藏控制条')).onPressed, isNotNull);
    await capture(tester, 'tts-preparing-light-1280');
    await tester.tap(button('取消合成'));
    await tester.pump();
    expect(tts.events, ['cancel']);
    expect(find.byKey(_surfaceKey), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('隐藏只关闭面板，播放及合成均不被停止', (tester) async {
    for (final preparing in [false, true]) {
      tts
        ..mode = TtsState.playing
        ..preparing = preparing;
      await pumpBar(tester);
      await tester.tap(button('隐藏控制条'));
      await tester.pump();
      expect(find.byType(TtsControlBar), findsNothing);
      expect(tts.isPlaying, isTrue);
      expect(tts.events, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    }
    expect(hidden, 2);
  });

  testWidgets('设置打开Moon朗读设置并保留三项参数', (tester) async {
    await pumpBar(tester);
    await tester.tap(button('设置'));
    await tester.pumpAndSettle();
    expect(find.text('朗读设置'), findsOneWidget);
    for (final label in ['语速', '音调', '音量']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byType(Slider), findsNWidgets(3));
    expect(tts.events, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('朗读设置与共显底栏保持间距，缩放和改窗后仍在控制条上方', (tester) async {
    for (final (size, scale) in [
      (const Size(1280, 800), 1.0),
      (const Size(960, 720), 1.0),
      (const Size(640, 800), 1.5),
    ]) {
      await pumpBar(tester, size: size, scale: scale, menu: true);
      await tester.tap(button('设置').first);
      await tester.pumpAndSettle();
      void separated() {
        final panel = tester.getRect(
          find.byKey(const ValueKey('reader-tts-settings-surface')),
        );
        final bar = tester.getRect(find.byKey(_surfaceKey));
        expect(panel.width, lessThanOrEqualTo(660));
        expect(panel.height, lessThanOrEqualTo(440));
        expect(panel.bottom, lessThanOrEqualTo(bar.top - 12));
        expect(tester.takeException(), isNull);
      }

      separated();
      tester.view.physicalSize = Size(size.width, size.height + 80);
      await tester.pumpAndSettle();
      separated();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('停止和无句子的活动空态不留下空面板', (tester) async {
    for (final mode in [TtsState.stopped, TtsState.playing]) {
      tts
        ..mode = mode
        ..count = 0;
      await pumpBar(tester, background: Colors.white);
      expect(find.byKey(_surfaceKey), findsNothing);
      expect(find.byType(TextButton), findsNothing);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('深浅密集文字、菜单共显与640窗125%保持有界和原字号缩放', (tester) async {
    for (final (size, scale, dark) in [
      (const Size(960, 720), 1.0, false),
      (const Size(640, 800), 1.25, true),
    ]) {
      await pumpBar(
        tester,
        size: size,
        scale: scale,
        dpr: 1.5,
        dark: dark,
        menu: true,
        background: dark ? const Color(0xFF101620) : Colors.white,
      );
      final bar = tester.getRect(find.byKey(_surfaceKey));
      final menu = tester.getRect(find.byType(ReaderBottomToolbar));
      expect(menu.top - bar.bottom, 10);
      final actions = find.descendant(
        of: find.byType(TtsControlBar),
        matching: find.byType(TextButton),
      );
      final bounds = [
        for (final element in actions.evaluate())
          tester.getRect(find.byWidget(element.widget)),
      ];
      for (final rect in bounds) {
        expect(bar.contains(rect.topLeft), isTrue);
        expect(bar.contains(rect.bottomRight), isTrue);
      }
      for (var i = 0; i < bounds.length; i++) {
        for (var j = i + 1; j < bounds.length; j++) {
          expect(bounds[i].overlaps(bounds[j]), isFalse);
        }
      }
      final labels = find.descendant(
        of: find.byType(TtsControlBar),
        matching: find.byType(Text),
      );
      for (final element in labels.evaluate()) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.byWidget(element.widget),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(paragraph.textScaler.scale(1), scale);
      }
      if (size.width == 640) {
        expect(bar.height, 216);
        expect(bounds[0].top, bounds[2].top);
        expect(bounds[3].top, greaterThan(bounds[0].bottom));
      }
      await capture(
        tester,
        dark ? 'tts-dark-menu-640-text125' : 'tts-paused-menu-960',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('悬停按下及键盘焦点样式可见，Tab与Enter可用', (tester) async {
    await pumpBar(tester, background: Colors.white);
    final action = button('上一句');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(action));
    await tester.pump();
    final style = tester.widget<TextButton>(action).style!;
    expect(
      style.backgroundColor!.resolve({WidgetState.hovered}),
      ReaderChromeColors.hover,
    );
    expect(
      style.backgroundColor!.resolve({WidgetState.pressed}),
      ReaderChromeColors.pressed,
    );
    expect(
      style.backgroundColor!.resolve({WidgetState.focused}),
      ReaderChromeColors.hover,
    );
    await capture(tester, 'tts-hover-light-1440');
    await mouse.removePointer();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(tts.events, ['previous']);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('独立Material嵌入保留原进度与按钮行为', (tester) async {
    for (final dark in [false, true]) {
      tts.mode = TtsState.paused;
      await pumpBar(
        tester,
        size: const Size(640, 720),
        moon: false,
        dark: dark,
        scale: 1.25,
        dpr: 1.5,
        background: Colors.white,
      );
      expect(find.byKey(_surfaceKey), findsNothing);
      final progress = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(progress.value, 12 / 86);
      expect(progress.valueColor?.value, Colors.blue);
      expect(progress.backgroundColor, Colors.white24);
      final surface = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(TtsControlBar),
              matching: find.byType(Container),
            )
            .first,
      );
      expect((surface.decoration as BoxDecoration).color, Colors.black87);
      await tester.tap(find.byTooltip('上一句'));
      await tester.tap(find.byTooltip('下一句'));
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump();
      await tester.tap(find.byTooltip('停止'));
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
    expect(tts.events, [
      'previous',
      'next',
      'resume',
      'stop',
      'previous',
      'next',
      'resume',
      'stop',
    ]);
  });
}
