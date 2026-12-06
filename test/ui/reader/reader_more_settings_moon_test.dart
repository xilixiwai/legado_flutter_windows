import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/reader/page_entities/page_flip_style.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _evidence = String.fromEnvironment('MOON_MORE_EVIDENCE');
const _renderKey = ValueKey('moon-more-render');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ReadConfigProvider provider;
  ReadConfig? preview;
  ReadConfig? saved;

  setUpAll(() async {
    if (_evidence.isEmpty) return;
    await Directory(_evidence).create(recursive: true);
    for (final (family, file) in [
      ('Segoe UI', 'segoeui.ttf'),
      ('Microsoft YaHei', 'msyh.ttc'),
      ('Microsoft YaHei UI', 'msyh.ttc'),
      ('Roboto', 'msyh.ttc'),
      ('KaiTi', 'simkai.ttf'),
    ]) {
      final bytes = await File('C:/Windows/Fonts/$file').readAsBytes();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final entry in manifest) {
      final loader = FontLoader(entry['family'] as String);
      for (final font in entry['fonts'] as List) {
        loader.addFont(rootBundle.load((font as Map)['asset'] as String));
      }
      await loader.load();
    }
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    provider = ReadConfigProvider();
    await provider.load();
    preview = null;
    saved = null;
  });

  tearDown(() => provider.dispose());

  Future<void> mount(
    WidgetTester tester, {
    ReadConfig config = const ReadConfig(),
    Size size = const Size(1440, 900),
    double scale = 1,
    bool dark = false,
    bool bright = false,
    bool scenic = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: RepaintBoundary(
          key: _renderKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: dark
                ? AppTheme.dark(profile: AppVisualProfile.moonHiddenSea)
                : AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: MoonSceneScope(needsTextBacking: bright, child: child!),
            ),
            home: Scaffold(
              backgroundColor: bright
                  ? const Color(0xFFF9FBFF)
                  : const Color(0xFF102238),
              body: Stack(
                fit: StackFit.expand,
                children: [
                  if (scenic)
                    Image.asset(
                      'assets/themes/moon_hidden_sea/backgrounds/moon_lake.png',
                      fit: BoxFit.cover,
                    ),
                  readerSettingsPanelForTest(
                    config: config,
                    onPreview: (value) => preview = value,
                    onSaved: (value) => saved = value,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (scenic) {
      for (var i = 0; i < 100; i++) {
        final loaded = find
            .byType(RawImage)
            .evaluate()
            .any((element) => (element.widget as RawImage).image != null);
        if (loaded) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }
  }

  Future<void> openMore(WidgetTester tester) async {
    await tester.tap(find.text('更多'));
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (_evidence.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_renderKey),
    );
    final image = (await tester.runAsync(
      () => boundary.toImage(pixelRatio: 1),
    ))!;
    final bytes = (await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    ))!;
    await tester.runAsync(
      () =>
          File('$_evidence/$name.png').writeAsBytes(bytes.buffer.asUint8List()),
    );
    image.dispose();
  }

  testWidgets(
    'Moon more controls preview and save the existing config fields',
    (tester) async {
      const initial = ReadConfig(
        fontSize: 20,
        rememberPosition: true,
        preloadCount: 3,
        progressDisplay: ProgressDisplay.pageNumber,
        flipStyle: PageFlipStyle.cover,
      );
      await mount(tester, config: initial);
      await openMore(tester);

      final remember = find.byKey(
        const ValueKey('reader-more-toggle-remember-position'),
      );
      expect(remember, findsOneWidget);
      await tester.tap(remember);
      await tester.pumpAndSettle();
      expect(preview!.rememberPosition, isFalse);

      final global = find.byKey(
        const ValueKey('reader-more-toggle-global-config'),
      );
      expect(provider.useGlobalConfig, isTrue);
      await tester.tap(global);
      await tester.pumpAndSettle();
      expect(provider.useGlobalConfig, isFalse);

      final preloadFinder = find.byKey(
        const ValueKey('reader-more-preload-slider'),
      );
      final slider = tester.widget<Slider>(preloadFinder);
      expect(slider.min, 0);
      expect(slider.max, 10);
      expect(slider.divisions, 10);
      slider.onChanged!(8);
      await tester.pump(const Duration(milliseconds: 180));
      expect(preview!.preloadCount, 8);

      final percentage = find.byKey(
        const ValueKey('reader-more-option-progress-percentage'),
      );
      await tester.ensureVisible(percentage);
      await tester.pumpAndSettle();
      expect(percentage.hitTestable(), findsOneWidget);
      await tester.tap(percentage);
      await tester.pumpAndSettle();
      expect(preview!.progressDisplay, ProgressDisplay.percentage);

      final scroll = find.byKey(
        const ValueKey('reader-more-option-flip-scroll'),
      );
      await tester.ensureVisible(scroll);
      await tester.pumpAndSettle();
      expect(scroll.hitTestable(), findsOneWidget);
      await tester.tap(scroll);
      await tester.pumpAndSettle();
      expect(preview!.flipStyle, PageFlipStyle.scroll);
      expect(preview!.fontSize, initial.fontSize);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(saved!.rememberPosition, isFalse);
      expect(saved!.preloadCount, 8);
      expect(saved!.progressDisplay, ProgressDisplay.percentage);
      expect(saved!.flipStyle, PageFlipStyle.scroll);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('progress and flip groups support arrow and Home/End selection', (
    tester,
  ) async {
    await mount(
      tester,
      config: const ReadConfig(flipStyle: PageFlipStyle.cover),
    );
    await openMore(tester);

    final pageChoice = find.byKey(
      const ValueKey('reader-more-option-progress-page-number'),
    );
    final pageInkWell = tester.widget<InkWell>(
      find.descendant(of: pageChoice, matching: find.byType(InkWell)),
    );
    pageInkWell.focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(preview!.progressDisplay, ProgressDisplay.percentage);

    final coverChoice = find.byKey(
      const ValueKey('reader-more-option-flip-cover'),
    );
    final coverInkWell = tester.widget<InkWell>(
      find.descendant(of: coverChoice, matching: find.byType(InkWell)),
    );
    coverInkWell.focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(preview!.flipStyle, PageFlipStyle.none);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'more layout fits narrow 150% text and leaves options reachable',
    (tester) async {
      await mount(
        tester,
        size: const Size(640, 800),
        scale: 1.5,
        config: const ReadConfig(flipStyle: PageFlipStyle.cover),
      );
      await openMore(tester);
      await tester.ensureVisible(
        find.byKey(const ValueKey('reader-more-option-flip-none')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('reader-more-preload-slider')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'more options adapt their foreground for bright and dark scenes',
    (tester) async {
      await mount(tester, bright: true);
      await openMore(tester);
      expect(
        tester.widget<Text>(find.text('百分比')).style!.color,
        const Color(0xFF19365D),
      );

      await mount(tester, dark: true);
      await openMore(tester);
      expect(tester.widget<Text>(find.text('百分比')).style!.color, Colors.white);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('captures Flutter more tab at approved responsive widths', (
    tester,
  ) async {
    const config = ReadConfig(flipStyle: PageFlipStyle.cover);
    await mount(tester, config: config, scenic: true);
    await openMore(tester);
    await capture(tester, 'more-flutter-1440-100');

    for (final (size, scale, name) in [
      (const Size(1280, 800), 1.0, 'more-flutter-1280-100'),
      (const Size(960, 720), 1.25, 'more-flutter-960-125'),
      (const Size(640, 800), 1.5, 'more-flutter-640-150'),
    ]) {
      await mount(
        tester,
        config: config,
        scenic: true,
        size: size,
        scale: scale,
      );
      await openMore(tester);
      await capture(tester, name);
      expect(tester.takeException(), isNull);
    }
  });
}
