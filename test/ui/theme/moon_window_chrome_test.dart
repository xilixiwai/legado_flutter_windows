import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_window_chrome.dart';
import 'package:legado_windows/ui/theme/native_window_theme.dart';
import 'package:window_manager/window_manager.dart';
import 'package:legado_windows/ui/theme/moon_reader_window_scope.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/config/ui_appearance.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Register the singleton's inbound handler outside any test's FakeAsync zone.
  // Later tests must not dispatch async window events into a finished test zone.
  final manager = WindowManager.instance;
  const channel = MethodChannel('window_manager');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late bool maximized, fullScreen;

  setUp(() {
    calls = [];
    maximized = fullScreen = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'isMaximized':
          return maximized;
        case 'isFullScreen':
          return fullScreen;
        case 'maximize':
          maximized = true;
        case 'unmaximize':
          maximized = false;
      }
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('透明度边界保持菜单白字与默认日间纸面黑字可读', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
    }

    for (final opacity in [
      UiAppearance.minPanelOpacity,
      UiAppearance.defaultPanelOpacity,
      UiAppearance.maxPanelOpacity,
    ]) {
      final tokens = MoonThemeTokens(dark: false, panelOpacity: opacity);
      for (final color in [
        tokens.menuSurface,
        tokens.menuMaterial(MoonReaderSettingsColors.menuBottom),
      ]) {
        expect(
          contrast(Colors.white, Color.alphaBlend(color, Colors.white)),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
    const config = ReadConfig(
      backgroundColor: Colors.transparent,
      backgroundImagePath: 'asset:moon.png',
      useThemeBackground: true,
    );
    for (final clarity in [.25, 1.0]) {
      final display = moonReaderDisplayConfig(
        config.copyWith(backgroundImageOpacity: clarity),
      );
      final paper = Color.alphaBlend(
        Colors.black.withValues(alpha: display.backgroundImageOpacity),
        display.backgroundColor,
      );
      expect(
        contrast(display.effectiveTextColor, paper),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  test('默认日间使用洁净纸面，夜间透共享场景，主动选图保留', () {
    const source = ReadConfig(
      backgroundImagePath:
          'assets/themes/moon_hidden_sea/backgrounds/moon_lake.png',
      backgroundColor: Colors.transparent,
    );
    final display = moonReaderDisplayConfig(source);
    expect(display.backgroundColor, const Color(0xFFF7FAFC));
    expect(display.backgroundImageOpacity, 0);
    expect(display.backgroundImagePath, isNull);
    final darkest = Color.alphaBlend(
      Colors.black.withValues(alpha: display.backgroundImageOpacity),
      display.backgroundColor,
    );
    expect(darkest.computeLuminance(), greaterThan(.5));
    expect(source.backgroundColor, Colors.transparent);
    final night = source.copyWith(showNightModeColors: true);
    final nightDisplay = moonReaderDisplayConfig(night);
    expect(nightDisplay.useAppBackground, isTrue);
    expect(nightDisplay.showNightModeColors, isFalse);
    expect(nightDisplay.backgroundColor.a, closeTo(.1008, .005));
    expect(nightDisplay.effectiveTextColor, night.effectiveTextColor);
    final selected = source.copyWith(
      useThemeBackground: false,
      backgroundImageOpacity: .6,
    );
    final selectedDisplay = moonReaderDisplayConfig(selected);
    expect(selectedDisplay.useAppBackground, isTrue);
    expect(selectedDisplay.backgroundImagePath, isNull);
    expect(selectedDisplay.backgroundColor.a, closeTo(.064, .001));
    for (final origin in <bool?>[null, false, true]) {
      final legacy = source.copyWith(
        useThemeBackground: origin,
        backgroundImageOpacity: .25,
        showNightModeColors: true,
      );
      final clearNight = moonReaderDisplayConfig(legacy);
      expect(legacy.effectiveBackgroundImageOpacity, .25);
      expect(clearNight.useAppBackground, isTrue);
      expect(clearNight.backgroundImagePath, isNull);
      expect(clearNight.backgroundColor.a, closeTo(.18, .005));
      expect(clearNight.backgroundColor.computeLuminance(), 0);
      expect(clearNight.effectiveTextColor, legacy.effectiveTextColor);
    }
    final custom = source.copyWith(backgroundColor: Colors.amber);
    expect(moonReaderDisplayConfig(custom), same(custom));
    final customNight = source.copyWith(
      backgroundImagePath: 'D:/books/custom.png',
      backgroundImageOpacity: .25,
      showNightModeColors: true,
      useThemeBackground: false,
    );
    final customNightDisplay = moonReaderDisplayConfig(customNight);
    expect(customNightDisplay.effectiveBackgroundImageOpacity, .25);
    expect(
      customNightDisplay.effectiveTextColor,
      customNight.effectiveTextColor,
    );
  });

  testWidgets('阅读标题栏透明且文本无装饰，返回恢复玻璃并保留正文State', (tester) async {
    final showReader = ValueNotifier(true);
    addTearDown(showReader.dispose);
    final pageKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
        builder: (_, child) => MoonWindowChrome(enabled: true, child: child!),
        home: ValueListenableBuilder(
          valueListenable: showReader,
          builder: (_, reader, _) => MoonReaderWindowBinding(
            style: reader ? (ink: Colors.black, rawScene: true) : null,
            child: TextField(key: pageKey),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const ValueKey('moon-window-caption'))).height,
      52,
    );
    final surface = tester.widget<Material>(
      find.byKey(const ValueKey('moon-reader-caption-surface')),
    );
    expect(surface.type, MaterialType.transparency);
    final title = tester.widget<Text>(find.text('Legado 阅读'));
    expect(title.style!.inherit, isFalse);
    expect(title.style!.decoration, TextDecoration.none);
    expect(find.byType(MoonGlassPanel), findsNothing);
    final state = tester.state(find.byKey(pageKey));
    showReader.value = false;
    await tester.pumpAndSettle();
    expect(find.byType(MoonGlassPanel), findsOneWidget);
    expect(tester.state(find.byKey(pageKey)), same(state));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  Future<void> event(WidgetTester tester, String name) async {
    expect(manager.hasListeners, isTrue);
    // Invoke the real inbound method handler in this test's zone; ChannelBuffers
    // otherwise restores the zone where the singleton registered its handler.
    final reply = messenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('onEvent', {'eventName': name}),
      ),
      (_) {},
    );
    await tester.pump();
    await reply;
    await tester.pump();
  }

  Widget app(
    ValueNotifier<AppVisualProfile> profile,
    GlobalKey<NavigatorState> key,
  ) => ValueListenableBuilder(
    valueListenable: profile,
    builder: (context, value, _) => NativeWindowTheme(
      profile: value,
      dark: false,
      child: MaterialApp(
        navigatorKey: key,
        theme: AppTheme.light(profile: value),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(1.25)),
          child: MoonWindowChrome(
            enabled: value == AppVisualProfile.moonHiddenSea,
            child: child!,
          ),
        ),
        home: const Scaffold(body: TextField(key: ValueKey('stateful-field'))),
      ),
    ),
  );

  testWidgets(
    'caption performs real platform commands; only blank region drags',
    (tester) async {
      final profile = ValueNotifier(AppVisualProfile.moonHiddenSea);
      addTearDown(profile.dispose);
      await tester.pumpWidget(app(profile, GlobalKey<NavigatorState>()));
      await tester.pumpAndSettle();
      calls.clear();
      await tester.tap(find.byTooltip('最小化'));
      await tester.pump();
      expect(calls.map((c) => c.method), ['minimize']);
      calls.clear();
      await tester.tap(find.byTooltip('最大化'));
      await tester.pump();
      expect(calls.map((c) => c.method), ['isMaximized', 'maximize']);
      await event(tester, 'maximize');
      expect(find.byTooltip('还原窗口'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('moon-window-caption'))),
        Offset.zero,
      );
      await tester.tap(find.byTooltip('还原窗口'));
      await event(tester, 'unmaximize');
      final drag = find.byKey(const ValueKey('moon-window-drag'));
      await tester.drag(drag, const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(calls.map((c) => c.method), contains('startDragging'));
      calls.clear();
      await tester.tap(drag);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(drag);
      await tester.pumpAndSettle();
      expect(calls.map((c) => c.method), ['isMaximized', 'maximize']);
      calls.clear();
      await tester.tap(find.byTooltip('关闭窗口'));
      await tester.pump();
      expect(calls.map((c) => c.method), ['close']);
      expect(calls.any((c) => c.method == 'destroy'), isFalse);
      calls.clear();
      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), '输入不会拖动窗口');
      await tester.pumpAndSettle();
      expect(calls.any((c) => c.method == 'startDragging'), isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'ordinary moon edges resize without capturing the content or system states',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 600);
      addTearDown(tester.view.reset);
      final profile = ValueNotifier(AppVisualProfile.moonHiddenSea);
      addTearDown(profile.dispose);
      await tester.pumpWidget(app(profile, GlobalKey<NavigatorState>()));
      await tester.pumpAndSettle();
      for (final (point, edge) in [
        (const Offset(400, 3), 'top'),
        (const Offset(3, 300), 'left'),
        (const Offset(797, 300), 'right'),
        (const Offset(400, 597), 'bottom'),
        // Inside both the 24px round region and the corner resize target.
        (const Offset(12, 12), 'topLeft'),
        (const Offset(788, 12), 'topRight'),
        (const Offset(12, 588), 'bottomLeft'),
        (const Offset(788, 588), 'bottomRight'),
      ]) {
        calls.clear();
        await tester.dragFrom(point, const Offset(24, 24));
        await tester.pumpAndSettle();
        final resize = calls.where((call) => call.method == 'startResizing');
        expect(resize, hasLength(1), reason: edge);
        expect(resize.single.arguments['resizeEdge'], edge);
      }
      calls.clear();
      await tester.drag(find.byType(TextField), const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(calls.any((call) => call.method == 'startResizing'), isFalse);
      maximized = true;
      await event(tester, 'maximize');
      calls.clear();
      await tester.dragFrom(const Offset(3, 300), const Offset(24, 0));
      expect(calls.any((call) => call.method == 'startResizing'), isFalse);
      fullScreen = true;
      await event(tester, 'enter-full-screen');
      calls.clear();
      await tester.dragFrom(const Offset(3, 300), const Offset(24, 0));
      expect(calls.any((call) => call.method == 'startResizing'), isFalse);
      maximized = fullScreen = false;
      await event(tester, 'leave-full-screen');
      profile.value = AppVisualProfile.quietLibrary;
      await tester.pumpAndSettle();
      calls.clear();
      await tester.dragFrom(const Offset(3, 300), const Offset(24, 0));
      expect(calls.any((call) => call.method == 'startResizing'), isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'routes and text state survive fullscreen and profile changes at 640/125%',
    (tester) async {
      tester.view.physicalSize = const Size(640, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final profile = ValueNotifier(AppVisualProfile.moonHiddenSea);
      addTearDown(profile.dispose);
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(app(profile, key));
      await tester.pumpAndSettle();
      final fieldState = tester.state(find.byType(TextField));
      await tester.enterText(find.byType(TextField), '保留页面状态');
      final pushed = key.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('设置/统计等覆盖路由')),
        ),
      );
      await tester.pumpAndSettle();
      for (final tooltip in ['最小化', '最大化', '关闭窗口']) {
        expect(find.byTooltip(tooltip), findsOneWidget);
        expect(
          tester.getRect(find.byTooltip(tooltip)).right,
          lessThanOrEqualTo(640),
        );
      }
      fullScreen = true;
      await event(tester, 'enter-full-screen');
      expect(find.byTooltip('关闭窗口'), findsNothing);
      profile.value = AppVisualProfile.quietLibrary;
      await tester.pumpAndSettle();
      fullScreen = false;
      await event(tester, 'leave-full-screen');
      for (var attempt = 0; attempt < 8; attempt++) {
        await tester.pump(const Duration(milliseconds: 20));
        if (calls.any(
          (c) =>
              c.method == 'setTitleBarStyle' &&
              c.arguments['titleBarStyle'] == 'normal',
        )) {
          break;
        }
      }
      expect(
        calls
            .where((c) => c.method == 'setTitleBarStyle')
            .last
            .arguments['titleBarStyle'],
        'normal',
        reason: calls
            .map((call) => '${call.method}:${call.arguments}')
            .join(', '),
      );
      expect(find.text('设置/统计等覆盖路由'), findsOneWidget);
      profile.value = AppVisualProfile.moonHiddenSea;
      await tester.pumpAndSettle();
      expect(find.byTooltip('关闭窗口'), findsOneWidget);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      await pushed;
      expect(tester.state(find.byType(TextField)), same(fieldState));
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text ??
            tester
                .widget<EditableText>(find.byType(EditableText))
                .controller
                .text,
        '保留页面状态',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('caption close supports keyboard focus', (tester) async {
    final profile = ValueNotifier(AppVisualProfile.moonHiddenSea);
    addTearDown(profile.dispose);
    await tester.pumpWidget(app(profile, GlobalKey<NavigatorState>()));
    await tester.pumpAndSettle();
    final close = tester.widget<IconButton>(
      find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == '关闭窗口',
      ),
    );
    close.focusNode!.requestFocus();
    await tester.pump();
    calls.clear();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls.map((c) => c.method), contains('close'));
    for (final hideWithFullscreen in [true, false]) {
      close.focusNode!.requestFocus();
      await tester.pump();
      expect(close.focusNode!.hasFocus, isTrue);
      if (hideWithFullscreen) {
        fullScreen = true;
        await event(tester, 'enter-full-screen');
      } else {
        profile.value = AppVisualProfile.quietLibrary;
      }
      await tester.pumpAndSettle();
      expect(close.focusNode!.hasFocus, isFalse);
      calls.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(calls.any((c) => c.method == 'close'), isFalse);
      if (hideWithFullscreen) {
        fullScreen = false;
        await event(tester, 'leave-full-screen');
        await tester.pumpAndSettle();
      }
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('metrics recover missing native fullscreen events without loops', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final profile = ValueNotifier(AppVisualProfile.moonHiddenSea);
    addTearDown(profile.dispose);
    await tester.pumpWidget(app(profile, GlobalKey<NavigatorState>()));
    await tester.pumpAndSettle();
    IconButton close() => tester.widget<IconButton>(
      find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == '关闭窗口',
        skipOffstage: false,
      ),
    );
    close().focusNode!.requestFocus();
    await tester.pump();
    expect(close().focusNode!.hasFocus, isTrue);
    calls.clear();

    // Windows may resize to fullscreen without emitting enter/leave events.
    fullScreen = true;
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(find.byTooltip('关闭窗口'), findsNothing);
    expect(close().focusNode!.canRequestFocus, isFalse);
    expect(close().focusNode!.hasFocus, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls.any((c) => c.method == 'close'), isFalse);

    profile.value = AppVisualProfile.quietLibrary;
    await tester.pumpAndSettle();
    expect(calls.any((c) => c.method == 'setTitleBarStyle'), isFalse);
    fullScreen = false;
    tester.view.physicalSize = const Size(800, 720);
    await tester.pumpAndSettle();
    expect(
      calls
          .where((c) => c.method == 'setTitleBarStyle')
          .map((c) => c.arguments['titleBarStyle']),
      ['normal'],
    );
    // A title-style write can itself generate metrics. It must not write again.
    tester.view.physicalSize = const Size(800, 721);
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.method == 'setTitleBarStyle'), hasLength(1));
    profile.value = AppVisualProfile.moonHiddenSea;
    await tester.pumpAndSettle();
    expect(close().focusNode!.canRequestFocus, isTrue);
    expect(find.byTooltip('关闭窗口'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
