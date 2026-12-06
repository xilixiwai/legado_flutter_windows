import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/app_icons.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _evidence = String.fromEnvironment('MOON_THEME_EVIDENCE');
const _render = ValueKey('theme-settings-render');
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ReadConfigProvider provider;
  ReadConfig? preview, saved;
  setUpAll(() async {
    if (_evidence.isEmpty) return;
    for (final (name, file) in [
      ('Segoe UI', 'segoeui.ttf'),
      ('Microsoft YaHei', 'msyh.ttc'),
      ('Microsoft YaHei UI', 'msyh.ttc'),
      ('Roboto', 'msyh.ttc'),
      ('KaiTi', 'simkai.ttf'),
    ]) {
      final bytes = await File('C:/Windows/Fonts/$file').readAsBytes();
      await (FontLoader(
        name,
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
    await Directory(_evidence).create(recursive: true);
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
    ReadConfig? config,
    Size size = const Size(1440, 900),
    double scale = 1,
    bool bright = false,
    bool dark = false,
    bool scenic = false,
    AppVisualProfile profile = AppVisualProfile.moonHiddenSea,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: RepaintBoundary(
          key: _render,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: dark
                ? AppTheme.dark(profile: profile)
                : AppTheme.light(profile: profile),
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
                    config: config ?? const ReadConfig(),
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
    if (config?.backgroundImagePath != null) {
      for (var i = 0; i < 100; i++) {
        final loaded = find
            .byType(RawImage)
            .evaluate()
            .any((e) => (e.widget as RawImage).image != null);
        if (loaded ||
            find.byIcon(AppIcons.readerImageFailure).evaluate().isNotEmpty) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (_evidence.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_render),
    );
    final image = (await tester.runAsync(
      () => boundary.toImage(pixelRatio: 1),
    ))!;
    final png = (await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    ))!;
    await tester.runAsync(
      () => File('$_evidence/$name.png').writeAsBytes(png.buffer.asUint8List()),
    );
    image.dispose();
  }

  Future<void> select(WidgetTester tester, String key) async {
    final item = find.byKey(ValueKey(key));
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'real presets update full typography and retain saving semantics',
    (tester) async {
      await mount(
        tester,
        config: const ReadConfig(
          backgroundImagePath:
              'assets/themes/moon_hidden_sea/backgrounds/moon_lake.png',
          backgroundColor: Colors.transparent,
          backgroundImageOpacity: 1,
        ),
      );
      for (final preset in ReadThemePreset.presets) {
        await select(tester, 'moon-reader-preset-${preset.id}');
        expect(preview!.backgroundColor, preset.backgroundColor);
        expect(preview!.textColor, preset.textColor);
        expect(preview!.fontSize, preset.fontSize);
        expect(preview!.lineHeight, preset.lineHeight);
        expect(preview!.indentSource, ParagraphStyleSource.user);
        expect(preview!.fontBold, preset.fontBold);
        expect(preview!.backgroundImageOpacity, .58);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(
        saved!.backgroundColor,
        ReadThemePreset.presets.last.backgroundColor,
      );
    },
  );
  testWidgets(
    'image mode preserves opacity bounds, immediate percentage and hidden row',
    (tester) async {
      await mount(
        tester,
        config: const ReadConfig(
          backgroundImagePath: 'missing.png',
          backgroundColor: Colors.transparent,
          backgroundImageOpacity: 1,
        ),
      );
      var slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.max, 1);
      await tester.enterText(
        find.byKey(const ValueKey('backgroundImageOpacityInput')),
        '70',
      );
      await tester.pump();
      expect(preview!.backgroundImageOpacity, .70);
      await select(tester, 'moon-reader-color-米黄');
      expect(preview!.backgroundImageOpacity, .58);
      slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.max, 1);
      await tester.enterText(
        find.byKey(const ValueKey('backgroundImageOpacityInput')),
        '99',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(preview!.backgroundImageOpacity, .99);
      await select(tester, 'moon-reader-color-无色');
      expect(preview!.backgroundImageOpacity, 1);
      await select(tester, 'moon-reader-color-深色');
      expect(preview!.backgroundImageOpacity, .58);
      await select(tester, 'moon-reader-image-none');
      expect(preview!.backgroundImagePath, isNull);
      expect(find.byType(Slider), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('keyboard crosses preset overflow and selects Home and End', (
    tester,
  ) async {
    await mount(tester);
    final first = find.byKey(const ValueKey('moon-reader-preset-paper'));
    Focus.of(
      tester.element(
        find.descendant(of: first, matching: find.byType(InkWell)),
      ),
    ).requestFocus();
    // InkWell owns its focus node; request it through the production widget.
    tester
        .widget<InkWell>(
          find.descendant(of: first, matching: find.byType(InkWell)),
        )
        .focusNode!
        .requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(
      preview!.backgroundColor,
      ReadThemePreset.presets.last.backgroundColor,
    );
    expect(
      find.byKey(const ValueKey('moon-reader-preset-night')).hitTestable(),
      findsOneWidget,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(
      preview!.backgroundColor,
      ReadThemePreset.presets.first.backgroundColor,
    );
  });
  for (final (size, scale, bright) in [
    (const Size(1440, 900), 1.0, false),
    (const Size(960, 720), 1.25, false),
    (const Size(640, 800), 1.5, true),
  ]) {
    testWidgets('missing image stays saved but hidden at ${size.width}/$scale', (
      tester,
    ) async {
      final directory = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('legado-reader-missing-'),
      ))!;
      addTearDown(directory.delete);
      final path = '${directory.path}/missing.png';
      expect(File(path).existsSync(), isFalse);
      await provider.addBackgroundImagePreset(path);
      final preferences = await SharedPreferences.getInstance();
      final before = preferences.getStringList('config_bg_image_presets');
      expect(before, [path]);
      await mount(
        tester,
        size: size,
        scale: scale,
        bright: bright,
        config: ReadConfig(backgroundImagePath: path),
      );
      expect(find.byKey(ValueKey('moon-reader-image-$path')), findsNothing);
      expect(find.byIcon(LucideIcons.imageOff), findsNothing);
      expect(find.text('图片加载失败'), findsNothing);
      expect(provider.backgroundImagePresets, contains(path));
      expect(preferences.getStringList('config_bg_image_presets'), before);
      final panel = tester.getRect(
        find.byKey(const ValueKey('moon-reader-settings-panel')),
      );
      expect(panel.left, greaterThanOrEqualTo(16));
      expect(panel.right, lessThanOrEqualTo(size.width - 16));
      expect(panel.bottom, lessThan(size.height));
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
      await capture(
        tester,
        'theme-missing-${size.width.round()}-${(scale * 100).round()}-top',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('backgroundImageOpacityInput')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('backgroundImageOpacityInput')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await capture(
        tester,
        'theme-missing-${size.width.round()}-${(scale * 100).round()}-opacity',
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(saved!.backgroundImagePath, path);
      expect(preferences.getStringList('config_bg_image_presets'), before);
    });
    testWidgets('corrupt image has one failure at ${size.width}/$scale', (
      tester,
    ) async {
      final directory = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('legado-reader-corrupt-'),
      ))!;
      final image = File('${directory.path}/corrupt.png');
      await tester.runAsync(() => image.writeAsString('not a valid image'));
      addTearDown(() async {
        await image.delete();
        await directory.delete();
      });
      expect(image.existsSync(), isTrue);
      await mount(
        tester,
        size: size,
        scale: scale,
        bright: bright,
        config: ReadConfig(backgroundImagePath: image.path),
      );
      expect(
        find.byKey(ValueKey('moon-reader-image-${image.path}')),
        findsOneWidget,
      );
      expect(find.byIcon(LucideIcons.imageOff), findsOneWidget);
      expect(find.text('图片加载失败'), findsOneWidget);
      final panel = tester.getRect(
        find.byKey(const ValueKey('moon-reader-settings-panel')),
      );
      expect(panel.left, greaterThanOrEqualTo(16));
      expect(panel.right, lessThanOrEqualTo(size.width - 16));
      expect(panel.bottom, lessThan(size.height));
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
      await capture(
        tester,
        'theme-corrupt-${size.width.round()}-${(scale * 100).round()}-top',
      );
      final opacity = find.byKey(const ValueKey('backgroundImageOpacityInput'));
      await tester.ensureVisible(opacity);
      await tester.pumpAndSettle();
      expect(opacity.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(
        tester,
        'theme-corrupt-${size.width.round()}-${(scale * 100).round()}-opacity',
      );
    });
  }
  testWidgets(
    'empty images keeps real add and no image without extra library',
    (tester) async {
      await mount(tester, size: const Size(640, 800), scale: 1.5, bright: true);
      expect(find.text('可保存多个图片预设'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      await tester.ensureVisible(
        find.byKey(const ValueKey('moon-reader-image-add')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('moon-reader-image-add')).hitTestable(),
        findsOneWidget,
      );
      expect(find.byType(Slider), findsNothing);
      expect(tester.takeException(), isNull);
      await capture(tester, 'theme-empty-640-150');
    },
  );
  testWidgets('Moon typography keeps provenance independent and saves input', (
    tester,
  ) async {
    await mount(
      tester,
      scenic: true,
      config: const ReadConfig(
        indentSource: ParagraphStyleSource.user,
        lineHeightSource: ParagraphStyleSource.automatic,
        paragraphSpacingSource: ParagraphStyleSource.legacyUnknown,
        fontSize: 16,
        lineHeight: 1.6,
        paragraphSpacing: .8,
        pagePaddingHorizontal: 48,
        pagePaddingVertical: 32,
      ),
    );
    await tester.tap(find.text('排版'));
    await tester.pumpAndSettle();
    await capture(tester, 'typography-default-1440');

    expect(
      tester
          .widget<Slider>(
            find.byKey(const ValueKey('reader-typography-control-font-size')),
          )
          .value,
      16,
    );
    expect(
      tester
          .widget<Slider>(
            find.byKey(
              const ValueKey('reader-typography-control-horizontal-padding'),
            ),
          )
          .value,
      48,
    );
    expect(
      tester
          .widget<Slider>(
            find.byKey(
              const ValueKey('reader-typography-control-vertical-padding'),
            ),
          )
          .value,
      32,
    );

    final spacingSource = find.byKey(
      const ValueKey('paragraph-source-spacing'),
    );
    expect(
      tester.widget<DropdownButton<ParagraphStyleSource>>(spacingSource).value,
      isNull,
    );
    expect(find.text('分别设置'), findsOneWidget);
    await tester.ensureVisible(spacingSource);
    await tester.pumpAndSettle();
    expect(spacingSource.hitTestable(), findsOneWidget);
    await tester.tap(spacingSource);
    await tester.pumpAndSettle();
    await tester.tap(find.text('使用原书段落样式').last);
    await tester.pumpAndSettle();
    expect(preview!.lineHeightSource, ParagraphStyleSource.automatic);
    expect(preview!.paragraphSpacingSource, ParagraphStyleSource.automatic);
    expect(preview!.indentSource, ParagraphStyleSource.user);

    final lineHeight = find.byKey(
      const ValueKey('reader-typography-control-line-height'),
    );
    await Scrollable.ensureVisible(tester.element(lineHeight), alignment: .5);
    await tester.pumpAndSettle();
    expect(lineHeight.hitTestable(), findsOneWidget);
    await tester.drag(lineHeight, const Offset(55, 0));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(preview!.lineHeightSource, ParagraphStyleSource.user);
    expect(preview!.paragraphSpacingSource, ParagraphStyleSource.automatic);

    final justify = find.byKey(
      const ValueKey('reader-typography-control-justify'),
    );
    await Scrollable.ensureVisible(tester.element(justify), alignment: .5);
    await tester.pumpAndSettle();
    expect(justify.hitTestable(), findsOneWidget);
    await tester.tap(justify);
    await tester.pumpAndSettle();
    expect(preview!.enableJustify, isFalse);
    await tester.ensureVisible(
      find.byKey(const ValueKey('reader-typography-switch-italic')),
    );
    await tester.pumpAndSettle();
    await capture(tester, 'typography-source-expanded-1440');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(saved!.lineHeightSource, ParagraphStyleSource.user);
    expect(saved!.paragraphSpacingSource, ParagraphStyleSource.automatic);
    expect(saved!.indentSource, ParagraphStyleSource.user);
    expect(saved!.lineHeight, isNot(1.6));
    expect(saved!.enableJustify, isFalse);
  });

  testWidgets('Moon typography wraps for narrow high-scale windows', (
    tester,
  ) async {
    await mount(
      tester,
      size: const Size(640, 800),
      scale: 1.5,
      bright: true,
      config: const ReadConfig(
        lineHeightSource: ParagraphStyleSource.user,
        paragraphSpacingSource: ParagraphStyleSource.user,
      ),
    );
    await tester.tap(find.text('排版'));
    await tester.pumpAndSettle();
    expect(
      find
          .byKey(const ValueKey('reader-typography-control-font-size'))
          .hitTestable(),
      findsOneWidget,
    );
    await capture(tester, 'typography-narrow-top-640-150');
    await tester.ensureVisible(
      find.byKey(const ValueKey('paragraph-source-spacing')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('paragraph-source-spacing')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await capture(tester, 'typography-narrow-640-150');
  });

  testWidgets('Moon typography keeps readable controls in dark appearance', (
    tester,
  ) async {
    await mount(tester, dark: true);
    await tester.tap(find.text('排版'));
    await tester.pumpAndSettle();
    final colors = MoonReaderSettingsColors.of(tester.element(find.text('字号')));
    expect(colors.ink, Colors.white);
    expect(colors.progress, const Color(0xFFA7C2FF));
    expect(
      tester
          .widget<Slider>(
            find.byKey(const ValueKey('reader-typography-control-font-size')),
          )
          .value,
      const ReadConfig().fontSize,
    );
    expect(tester.takeException(), isNull);
    await capture(tester, 'typography-dark-1440');
  });

  testWidgets('legacy typography and more tabs remain operable', (
    tester,
  ) async {
    await mount(tester);
    await tester.tap(find.text('排版'));
    await tester.pumpAndSettle();
    expect(find.text('字号'), findsOneWidget);
    await tester.tap(find.text('更多'));
    await tester.pumpAndSettle();
    expect(find.text('使用全局配置'), findsOneWidget);
    expect(find.text('翻页动画'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final profile in AppVisualProfile.values.where(
    (p) => p != AppVisualProfile.moonHiddenSea,
  )) {
    testWidgets('other profile keeps legacy settings: ${profile.name}', (
      tester,
    ) async {
      await mount(tester, profile: profile);
      expect(
        find.byKey(const ValueKey('moon-reader-settings-panel')),
        findsNothing,
      );
      expect(find.byType(TabBarView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
