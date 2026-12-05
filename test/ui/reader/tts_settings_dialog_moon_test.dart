import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/config/app_constants.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/tts_control_bar.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _directory = String.fromEnvironment('MOON_TTS_SETTINGS_EVIDENCE');
const _render = ValueKey('tts-settings-test-render');
const _surface = ValueKey('reader-tts-settings-surface');

/// 仅驱动展示层；所有设置记录回调，不启动语音、网络或个人偏好写入。
class _SettingsTts extends TtsProvider {
  _SettingsTts(super.database) {
    chosen = voices.first;
  }
  final events = <String>[];
  final voices = [
    for (final name in ['Huihui', 'Yaoyao', 'Kangkang'])
      <String, dynamic>{'name': 'Microsoft $name', 'locale': 'zh-CN'},
  ];
  final engines = ['Edge TTS - 晓晓（女）', 'Edge TTS - 云希（男）', 'Edge TTS - 云扬（男）'];
  Map<String, dynamic>? chosen;
  TtsEngineMode engine = TtsEngineMode.local;
  String? online;
  double rate = .7, tone = 1.2, loudness = .8;
  @override
  TtsState get state => TtsState.paused;
  @override
  bool get isPaused => true;
  @override
  bool get isPlaying => false;
  @override
  bool get isPreparing => false;
  @override
  List<String> get sentences => List.filled(86, '朗读测试句。');
  @override
  int get currentSentenceIndex => 11;
  @override
  double get speechRate => rate;
  @override
  double get pitch => tone;
  @override
  double get volume => loudness;
  @override
  List<Map<String, dynamic>> get availableVoices => voices;
  @override
  Map<String, dynamic>? get selectedVoice => chosen;
  @override
  TtsEngineMode get engineMode => engine;
  @override
  String? get currentOnlineEngine => online;
  @override
  List<String> getAvailableOnlineEngines() => List.of(engines);
  @override
  Future<void> setSpeechRate(double value) async {
    events.add('rate:$value');
    rate = value;
    notifyListeners();
  }

  @override
  Future<void> setPitch(double value) async {
    events.add('pitch:$value');
    tone = value;
    notifyListeners();
  }

  @override
  Future<void> setVolume(double value) async {
    events.add('volume:$value');
    loudness = value;
    notifyListeners();
  }

  @override
  Future<void> setVoice(Map<String, dynamic>? value) async {
    if (value == null) return;
    events.add('voice:${value['name']}');
    chosen = value;
    notifyListeners();
  }

  @override
  Future<void> setEngineMode(TtsEngineMode value, {String? engineName}) async {
    events.add('engine:${value.name}:$engineName');
    engine = value;
    if (value == TtsEngineMode.online) online = engineName;
    notifyListeners();
  }

  void changed() => notifyListeners();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase database;
  late _SettingsTts tts;
  setUpAll(() async {
    if (_directory.isEmpty) return;
    for (final (family, file) in [
      ('Segoe UI', 'segoeui.ttf'),
      ('Microsoft YaHei', 'msyh.ttc'),
      ('Microsoft YaHei UI', 'msyh.ttc'),
    ]) {
      final data = await File('C:/Windows/Fonts/$file').readAsBytes();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(data)))).load();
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
    tts = _SettingsTts(database);
    await tts.initialization;
  });
  tearDown(() async {
    tts.dispose();
    await database.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
  });

  Finder key(String suffix) =>
      find.byKey(ValueKey('reader-tts-settings-$suffix'));
  Finder settingsButton() => find.descendant(
    of: find.byTooltip('设置'),
    matching: find.byType(TextButton),
  );
  Future<void> pumpSettings(
    WidgetTester tester, {
    Size size = const Size(1440, 1024),
    double scale = 1,
    double dpr = 1,
    bool dark = false,
    bool moon = true,
    bool scene = false,
    double panelOpacity = .74,
  }) async {
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.devicePixelRatio = dpr;
    tester.view.physicalSize = size * dpr;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<TtsProvider>.value(
        value: tts,
        child: RepaintBoundary(
          key: _render,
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
              child: MoonSceneScope(
                needsTextBacking: false,
                panelOpacity: panelOpacity,
                child: child!,
              ),
            ),
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: [
                  if (scene)
                    Image.asset(
                      'assets/themes/moon_hidden_sea/backgrounds/moon_lake.png',
                      fit: BoxFit.cover,
                    )
                  else ...[
                    ColoredBox(
                      color: dark
                          ? const Color(0xff111824)
                          : const Color(0xfffbfcff),
                    ),
                    Text(
                      List.filled(
                        100,
                        'const chapter = { title: "山海之间", content: "月光穿过云层，故事仍在继续。" };\nfunction renderReader() { return chapter.content + " 朗读设置 0123456789"; }',
                      ).join('\n'),
                      style: TextStyle(
                        fontFamily: 'Microsoft YaHei',
                        fontSize: 18,
                        height: 1.65,
                        color: dark ? Colors.white : Colors.black,
                      ),
                    ),
                  ],
                  Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      height: 56,
                      color: ReaderChromeColors.top,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: const Text(
                        'Legado',
                        style: TextStyle(color: Colors.white, fontSize: 20),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 28,
                    right: 28,
                    bottom: 18,
                    child: TtsControlBar(onHide: () {}),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (scene) {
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
    await tester.tap(moon ? settingsButton() : find.byTooltip('设置'));
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (_directory.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_render),
    );
    final image = (await tester.runAsync(
      () => boundary.toImage(pixelRatio: 1),
    ))!;
    final data = (await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    ))!;
    await tester.runAsync(() async {
      await Directory(_directory).create(recursive: true);
      await File(
        '$_directory/$name.png',
      ).writeAsBytes(data.buffer.asUint8List());
    });
    image.dispose();
  }

  void bounded(WidgetTester tester, Size size) {
    final rect = tester.getRect(find.byKey(_surface));
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(size.width));
    expect(rect.top, greaterThanOrEqualTo(56));
    expect(rect.bottom, lessThanOrEqualTo(size.height));
    expect(rect.width, lessThanOrEqualTo(660));
    expect(rect.height, lessThanOrEqualTo(440));
    final bar = tester.getRect(
      find.byKey(const ValueKey('reader-tts-surface')),
    );
    expect(rect.bottom, lessThanOrEqualTo(bar.top - 12));
    expect(
      tester.getRect(find.text('朗读设置')).right,
      lessThan(tester.getRect(key('close')).left),
    );
    expect(tester.takeException(), isNull);
  }

  testWidgets('紧凑桌面几何、有界玻璃材质、文字与三项滑块范围', (tester) async {
    await pumpSettings(tester, scene: true);
    bounded(tester, const Size(1440, 1024));
    expect(tester.getSize(find.byKey(_surface)).width, 660);
    final surface =
        tester.widget<Container>(find.byKey(_surface)).decoration!
            as BoxDecoration;
    expect(
      surface.gradient,
      MoonReaderSettingsColors.of(
        tester.element(find.byKey(_surface)),
      ).gradient,
    );
    expect(surface.borderRadius, BorderRadius.circular(24));
    expect((surface.border! as Border).top.width, 1);
    expect(tester.widget<Text>(find.text('朗读设置')).style!.fontSize, 19);
    expect(tester.widget<Text>(find.text('语速')).style!.fontSize, 15);
    expect(find.text('0.70'), findsOneWidget);
    expect(find.text('1.20'), findsOneWidget);
    expect(find.text('0.80'), findsOneWidget);
    for (final (label, min, max) in [
      ('语速', 0.0, 1.0),
      ('音调', .5, 2.0),
      ('音量', 0.0, 1.0),
    ]) {
      final slider = tester.widget<Slider>(key(label));
      expect(slider.min, min);
      expect(slider.max, max);
      expect(slider.divisions, 20);
    }
    final frost = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(BackdropFilter),
    );
    expect(frost, findsOneWidget);
    expect(
      find.ancestor(of: frost, matching: find.byType(ClipRRect)),
      findsWidgets,
    );
    expect(tts.events, isEmpty);
    await capture(tester, 'settings-system-1440');
  });

  testWidgets('朗读设置沿用全局玻璃透明度，不另存独立透明度', (tester) async {
    final surfaces = <List<Color>>[];
    for (final opacity in [.56, .84]) {
      await pumpSettings(tester, panelOpacity: opacity);
      final surface =
          tester.widget<Container>(find.byKey(_surface)).decoration!
              as BoxDecoration;
      surfaces.add((surface.gradient! as LinearGradient).colors);
      expect(
        surfaces.last,
        MoonReaderSettingsColors(
          lightScene: false,
          panelOpacity: opacity,
        ).surface,
      );
    }
    expect(surfaces.first.first.a, lessThan(surfaces.last.first.a));
    expect(tts.events, isEmpty);
  });

  testWidgets('紧凑窄窗与125／150%文字可滚动且无溢出', (tester) async {
    for (final (size, scale, dark, name) in [
      (const Size(1280, 800), 1.0, false, 'settings-light-1280'),
      (const Size(960, 720), 1.0, true, 'settings-dark-960'),
      (const Size(640, 800), 1.25, false, 'settings-light-640-text125'),
      (const Size(640, 800), 1.5, true, 'settings-dark-640-text150'),
    ]) {
      await pumpSettings(
        tester,
        size: size,
        scale: scale,
        dark: dark,
        dpr: 1.5,
      );
      bounded(tester, size);
      expect(
        tester.getSize(find.byKey(_surface)).width,
        (size.width * .82).clamp(0, ReaderTtsSettingsLayout.maxWidth),
      );
      expect(
        MediaQuery.textScalerOf(tester.element(find.text('语速'))).scale(18),
        18 * scale,
      );
      await capture(tester, name);
      await tester.ensureVisible(key('voices'));
      await tester.scrollUntilVisible(
        key('voice-2'),
        60,
        scrollable: find.descendant(
          of: key('voices'),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.ensureVisible(key('voice-2'));
      await tester.pumpAndSettle();
      await tester.tap(key('voice-2'));
      await tester.pumpAndSettle();
      expect(find.text('当前选择：Microsoft Kangkang'), findsOneWidget);
      expect(tester.takeException(), isNull);
      tts.chosen = tts.voices.first;
    }
  });

  testWidgets('滑块输入直连既有参数回调，不改变播放位置', (tester) async {
    await pumpSettings(tester);
    final rect = tester.getRect(key('语速'));
    await tester.tapAt(Offset(rect.left + rect.width * .85, rect.center.dy));
    await tester.pump();
    expect(tts.rate, closeTo(.85, .051));
    tester.widget<Slider>(key('音调')).onChanged!(1.4);
    tester.widget<Slider>(key('音量')).onChanged!(.3);
    await tester.pump();
    expect(tts.events.any((e) => e.startsWith('rate:')), isTrue);
    expect(tts.events, containsAll(['pitch:1.4', 'volume:0.3']));
    expect(find.text('1.40'), findsOneWidget);
    expect(find.text('0.30'), findsOneWidget);
    expect(tts.state, TtsState.paused);
    expect(tts.currentSentenceIndex, 11);
    final slider = tester.widget<Slider>(key('语速'));
    slider.focusNode!.requestFocus();
    await tester.pump();
    final focus =
        tester.widget<DecoratedBox>(key('focus-语速')).decoration
            as BoxDecoration;
    expect(
      (focus.border! as Border).top.color,
      ReaderChromeColors.selectedEdge,
    );
    final previousRate = tts.rate;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(tts.rate, lessThan(previousRate));
  });

  testWidgets('系统语音选中、当前选择、方向键、悬停及关闭', (tester) async {
    await pumpSettings(tester);
    await tester.ensureVisible(key('voices'));
    await tester.tap(key('voice-1'));
    await tester.pumpAndSettle();
    expect(find.text('当前选择：Microsoft Yaoyao'), findsOneWidget);
    final button = tester.widget<TextButton>(key('voice-1'));
    button.focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(tts.chosen!['name'], 'Microsoft Kangkang');
    expect(find.text('当前选择：Microsoft Kangkang'), findsOneWidget);
    await tester.ensureVisible(key('voice-0'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(key('voice-0')));
    await tester.pumpAndSettle();
    await capture(tester, 'settings-voice-hover');
    await mouse.removePointer();
    final events = List<String>.of(tts.events);
    await tester.tap(key('close'));
    await tester.pumpAndSettle();
    expect(find.byKey(_surface), findsNothing);
    expect(tts.events, events);
    expect(tts.state, TtsState.paused);
  });

  testWidgets('在线切换、深色展开菜单、引擎选择与Esc分层关闭', (tester) async {
    await pumpSettings(tester, size: const Size(1280, 800));
    await tester.tap(key('mode-online'));
    await tester.pumpAndSettle();
    expect(tts.engineMode, TtsEngineMode.online);
    expect(tts.online, tts.engines.first);
    await tester.ensureVisible(key('online-menu'));
    await tester.tap(key('online-menu'));
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNWidgets(3));
    expect(
      tester.getRect(find.byType(MenuItemButton).first).top,
      greaterThanOrEqualTo(tester.getRect(key('online-menu')).bottom + 3),
    );
    expect(
      tester.getRect(find.byType(MenuItemButton).last).bottom,
      lessThanOrEqualTo(tester.getRect(key('footer')).top + 1),
    );
    final anchor = tester.widget<MenuAnchor>(find.byType(MenuAnchor));
    expect(
      anchor.style!.backgroundColor!.resolve({}),
      ReaderChromeColors.ttsSettingsMenu,
    );
    expect(anchor.style!.elevation!.resolve({}), 0);
    await capture(tester, 'settings-online-expanded-light-1280');
    await tester.ensureVisible(key('engine-${tts.engines[1]}'));
    await tester.tap(key('engine-${tts.engines[1]}'));
    await tester.pumpAndSettle();
    expect(tts.online, tts.engines[1]);
    expect(find.text('当前选择：${tts.engines[1]}'), findsOneWidget);
    await tester.tap(key('online-menu'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNothing);
    expect(find.byKey(_surface), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(_surface), findsNothing);
  });

  testWidgets('未配置提示保留原文与系统模式，确认和Esc只关闭当前层', (tester) async {
    tts.engines.clear();
    await pumpSettings(tester);
    await tester.tap(key('mode-online'));
    await tester.pumpAndSettle();
    expect(find.text('引擎未配置'), findsOneWidget);
    expect(tester.getSize(key('unconfigured')).width, 440);
    expect(find.text('请先在“朗读设置”中添加在线引擎'), findsOneWidget);
    expect(tts.engineMode, TtsEngineMode.local);
    expect(tts.events, isEmpty);
    await capture(tester, 'settings-unconfigured');
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    expect(find.text('引擎未配置'), findsNothing);
    expect(find.byKey(_surface), findsOneWidget);
    await tester.tap(key('mode-online'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(_surface), findsOneWidget);
  });

  testWidgets('语音加载空态及异步首次选择不覆盖用户选择', (tester) async {
    final voices = List<Map<String, dynamic>>.of(tts.voices);
    tts.voices.clear();
    tts.chosen = null;
    await pumpSettings(tester, size: const Size(960, 720), dark: true);
    expect(key('加载中...'), findsOneWidget);
    expect(find.byType(Slider), findsNWidgets(3));
    await capture(tester, 'settings-system-loading-dark-960');
    tts.voices.addAll(voices);
    tts.changed();
    await tester.pumpAndSettle();
    expect(tts.chosen, voices.first);
    expect(tts.events.where((e) => e.startsWith('voice:')), hasLength(1));
    await tester.ensureVisible(key('voices'));
    await tester.tap(key('voice-1'));
    await tester.pumpAndSettle();
    tts.changed();
    await tester.pumpAndSettle();
    expect(tts.chosen, voices[1]);
  });

  testWidgets('在线空态、长语音／引擎名称和窄窗菜单保持可操作', (tester) async {
    tts.engine = TtsEngineMode.online;
    tts.engines.clear();
    await pumpSettings(tester, size: const Size(640, 800), scale: 1.25);
    expect(key('无可用引擎'), findsOneWidget);
    expect(find.text('无可用引擎'), findsNWidgets(2));
    await capture(tester, 'settings-online-empty-640-text125');
    tts.engines.add('用户配置的在线朗读引擎 · 中文长名称和 Windows Desktop 配置');
    tts.online = tts.engines.first;
    tts.changed();
    await tester.pumpAndSettle();
    await tester.ensureVisible(key('online-menu'));
    await tester.tap(key('online-menu'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.byType(MenuItemButton).first).top,
      greaterThanOrEqualTo(tester.getRect(key('online-menu')).bottom + 3),
    );
    await capture(tester, 'settings-online-long-640-text125');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.ensureVisible(key('mode-local'));
    await tester.tap(key('mode-local'));
    await tester.pumpAndSettle();
    tts.voices[0] = {
      'name': 'Microsoft 用户安装的中文语音名称 · Windows Desktop 语音设置',
      'locale': 'zh-Hans-CN',
    };
    tts.chosen = tts.voices.first;
    tts.changed();
    await tester.pumpAndSettle();
    bounded(tester, const Size(640, 800));
    expect(find.text('zh-Hans-CN'), findsOneWidget);
  });

  testWidgets('外部点击关闭Moon弹层，独立Material嵌入使用底部设置', (tester) async {
    await pumpSettings(tester);
    await tester.tapAt(const Offset(8, 400));
    await tester.pumpAndSettle();
    expect(find.byKey(_surface), findsNothing);
    expect(tts.events, isEmpty);
    await pumpSettings(tester, moon: false);
    expect(find.byKey(_surface), findsNothing);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('朗读设置'), findsOneWidget);
    expect(find.byType(Slider), findsNWidgets(3));
    expect(find.byType(DropdownButton<TtsEngineMode>), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
