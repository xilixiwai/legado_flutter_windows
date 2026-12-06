import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

// ignore: depend_on_referenced_packages
import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/settings/app_background_settings.dart';
import 'package:legado_windows/ui/theme/app_background.dart';
import 'package:legado_windows/ui/theme/app_background_config.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

final class _PickedImage extends PlatformFile {
  _PickedImage(this.file);
  final File file;
  @override
  String get name => file.uri.pathSegments.last;
  @override
  Uri get uri => file.uri;
  @override
  XFile get xFile => XFile(file.path);
  @override
  Future<int> length() => file.length();
  @override
  Future<Uint8List> readAsBytes() => file.readAsBytes();
  @override
  Stream<Uint8List> readAsByteStream() =>
      file.openRead().map(Uint8List.fromList);
}

class _ImagePicker extends FilePickerPlatform {
  _ImagePicker(this.file);
  final File file;
  var cancel = false;
  var calls = 0;
  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    calls++;
    expect(type, FileType.custom);
    expect(allowedExtensions, contains('png'));
    return cancel ? null : _PickedImage(file);
  }
}

class _FailOnceAppearanceStore extends InMemorySharedPreferencesStore {
  _FailOnceAppearanceStore() : super.withData({});

  bool _fail = true;

  @override
  Future<bool> setValue(String valueType, String key, Object value) {
    if (key == 'flutter.app_background_preferences_v1' && _fail) {
      _fail = false;
      return Future.value(false);
    }
    return super.setValue(valueType, key, value);
  }
}

class _StateProbe extends StatefulWidget {
  const _StateProbe();

  @override
  State<_StateProbe> createState() => _StateProbeState();
}

class _StateProbeState extends State<_StateProbe> {
  @override
  Widget build(BuildContext context) => const Text('保留页面状态');
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ReadConfigProvider.clearAppearancePreload();
  });
  tearDown(ReadConfigProvider.clearAppearancePreload);

  testWidgets('背景保存失败显示提示且同一控件可以重试', (tester) async {
    SharedPreferencesStorePlatform.instance = _FailOnceAppearanceStore();
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await tester.runAsync(provider.load);
    final before = provider.appBackground;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(home: const AppBackgroundSettingsPage()),
      ),
    );
    await tester.pumpAndSettle();
    final fit = find.text('拉伸适应');
    await tester.scrollUntilVisible(fit.hitTestable(), 250);
    await tester.tap(fit);
    await tester.pumpAndSettle();
    expect(find.text('背景设置未能保存，请重试'), findsOneWidget);
    expect(provider.appBackground, before);
    await tester.tap(fit);
    await tester.pumpAndSettle();
    expect(provider.appBackground.fit, AppBackgroundFit.fill);
    expect(find.text('使用月隐山海'), findsNothing);
    expect(provider.appVisualProfile, AppVisualProfile.moonHiddenSea);
    expect(tester.takeException(), isNull);
  });

  testWidgets('调整背景和明暗时保留页面State与共享场景', (tester) async {
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await tester.runAsync(provider.load);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          builder: (_, child) => AppThemeBackdrop(child: child!),
          home: const Scaffold(body: _StateProbe()),
        ),
      ),
    );
    final state = tester.state(find.byType(_StateProbe));
    expect(find.byType(AppBackgroundImage), findsOneWidget);

    await provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(_StateProbe)), same(state));
    expect(find.byType(AppBackgroundImage), findsOneWidget);
    await provider.setAppBackground(provider.appBackground.copyWith(dim: .4));
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(_StateProbe)), same(state));
    await provider.setAppDarkMode(true);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(_StateProbe)), same(state));
    expect(find.byType(AppBackgroundImage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('自选文件不存在时回退默认内置图片，损坏默认资源仍保留渐变', (tester) async {
    const catalog = AppBackgroundCatalog(
      backgrounds: [
        AppThemeBackground(
          id: 'unavailable',
          name: '缺失资源',
          asset: 'assets/themes/not-found.png',
          width: 16,
          height: 9,
        ),
      ],
      defaults: AppBackgroundConfig(backgroundId: 'unavailable'),
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 400,
          height: 225,
          child: AppBackgroundImage(
            catalog: catalog,
            config: AppBackgroundConfig(
              backgroundId: 'unavailable',
              userImagePath: 'does-not-exist-background.png',
            ),
            showFallbackNotice: true,
          ),
        ),
      ),
    );
    for (
      var attempt = 0;
      attempt < 100 && find.text('图片不可用，显示默认背景').evaluate().isEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    expect(find.text('图片不可用，显示默认背景'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).gradient ==
                AppBackgroundImage.fallbackGradient,
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('背景设置真实控件保存显示模式与还原，保持正文配置', (tester) async {
    SharedPreferences.setMockInitialValues({
      'app_visual_profile': 'moonHiddenSea',
      'config_bg_image_path': 'reader-paper.png',
    });
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await tester.runAsync(provider.load);
    final reader = provider.globalConfig;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
          home: const AppBackgroundSettingsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('app-background-moon_lake')),
      findsOneWidget,
    );
    expect(find.text('选择本地图片'), findsOneWidget);
    final contain = find.text('完整显示');
    await tester.scrollUntilVisible(contain.hitTestable(), 250);
    await tester.tap(contain);
    await tester.pumpAndSettle();
    expect(provider.appBackground.fit, AppBackgroundFit.contain);
    expect(find.text('完整保留图片，不裁切；窗口比例不同时会留边。'), findsOneWidget);
    ReadConfigProvider.clearAppearancePreload();
    final reloaded = ReadConfigProvider();
    addTearDown(reloaded.dispose);
    await tester.runAsync(reloaded.load);
    expect(reloaded.appBackground, provider.appBackground);
    expect(reloaded.globalConfig.backgroundImagePath, 'reader-paper.png');
    await tester.tap(find.text('铺满裁切'));
    await tester.pumpAndSettle();
    expect(provider.appBackground.fit, AppBackgroundFit.cover);
    expect(find.text('等比铺满窗口，不留边；超出边缘的画面会被裁切。'), findsOneWidget);
    await tester.tap(find.text('拉伸适应'));
    await tester.pumpAndSettle();
    expect(find.text('填满窗口，不留边；图片可能被拉伸变形。'), findsOneWidget);
    final restore = find.text('恢复默认背景设置');
    await tester.scrollUntilVisible(restore.hitTestable(), 250);
    await tester.tap(restore);
    await tester.pumpAndSettle();
    expect(provider.appBackground, provider.appBackgroundCatalog.defaults);
    expect(provider.globalConfig, same(reader));
    expect(provider.globalConfig.backgroundImagePath, 'reader-paper.png');
    expect(tester.takeException(), isNull);
  });

  testWidgets('有效自选图片显示、取消选择和明暗控件保持独立配置与可读性', (tester) async {
    final directory = Directory.systemTemp.createTempSync('moon-background-');
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        // Windows may retain a decoding handle until the image future drains.
        for (var attempt = 0; ; attempt++) {
          try {
            await directory.delete(recursive: true);
            break;
          } on PathAccessException {
            if (attempt == 20) rethrow;
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
        }
      });
    });
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.white, BlendMode.src);
    final picture = recorder.endRecording();
    final image = (await tester.runAsync(() => picture.toImage(16, 16)))!;
    final png = await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    );
    final file = File.fromUri(directory.uri.resolve('bright.png'))
      ..writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
    picture.dispose();
    final previousPicker = FilePickerPlatform.instance;
    final picker = _ImagePicker(file);
    FilePickerPlatform.instance = picker;
    addTearDown(() => FilePickerPlatform.instance = previousPicker);
    SharedPreferences.setMockInitialValues({
      'app_visual_profile': 'moonHiddenSea',
    });
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await tester.runAsync(provider.load);
    final reader = provider.globalConfig;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 1000);
    addTearDown(tester.view.reset);
    const render = ValueKey('background-settings-render');
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: RepaintBoundary(
          key: render,
          child: MaterialApp(
            theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
            builder: (context, child) {
              final appearance = context.watch<ReadConfigProvider>();
              return MoonSceneScope(
                needsTextBacking:
                    appearance.appBackground.userImagePath != null ||
                    appearance.appBackground.dim < 0,
                panelOpacity: appearance.uiAppearance.panelOpacity,
                child: AppThemeBackdrop(child: child!),
              );
            },
            home: const AppBackgroundSettingsPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('选择本地图片'));
    await tester.tap(find.text('选择本地图片'));
    for (
      var i = 0;
      i < 100 && provider.appBackground.userImagePath != file.path;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    expect(provider.appBackground.userImagePath, file.path);
    final chosen = provider.appBackground;
    final saved = (await SharedPreferences.getInstance()).getString(
      'app_background_preferences_v1',
    );
    picker.cancel = true;
    await tester.tap(find.text('选择本地图片'));
    await tester.pumpAndSettle();
    expect(picker.calls, 2);
    expect(provider.appBackground, chosen);
    expect(
      (await SharedPreferences.getInstance()).getString(
        'app_background_preferences_v1',
      ),
      saved,
    );
    await provider.setAppBackground(chosen.copyWith(dim: -.2));
    await tester.pumpAndSettle();
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pump();
    final preview = find.byKey(const ValueKey('app-background-preview'));
    final chosenImages = find.descendant(
      of: find.byWidgetPredicate(
        (widget) =>
            widget is AppBackgroundImage &&
            widget.config.userImagePath == file.path,
      ),
      matching: find.byType(RawImage),
    );
    bool chosenImagesDecoded() {
      final images = tester.widgetList<RawImage>(chosenImages).toList();
      // gaplessPlayback can temporarily retain the previous built-in image.
      // Wait for our 16x16 fixture in both the scene and preview, not merely a
      // non-null frame from whichever image happened to decode first.
      return images.length == 2 &&
          images.every(
            (widget) => widget.image?.width == 16 && widget.image?.height == 16,
          );
    }

    for (var i = 0; i < 100 && !chosenImagesDecoded(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    expect(chosenImagesDecoded(), isTrue);
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(render),
    );
    final rendered = (await tester.runAsync(
      () => boundary.toImage(pixelRatio: 1),
    ))!;
    final pixels = (await tester.runAsync(
      () => rendered.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    Color pixel(Offset point) {
      final offset = (point.dy.floor() * rendered.width + point.dx.floor()) * 4;
      return Color.fromARGB(
        255,
        pixels.getUint8(offset),
        pixels.getUint8(offset + 1),
        pixels.getUint8(offset + 2),
      );
    }

    for (final label in ['应用背景', '让山海成为统一的阅读风景']) {
      final text = find.text(label);
      final paragraph = tester.renderObject<RenderParagraph>(text);
      final foreground = paragraph.text.style!.color!;
      final background = pixel(
        tester.getRect(text).centerLeft - const Offset(2, 0),
      );
      final foregroundLuminance = foreground.computeLuminance();
      final backgroundLuminance = background.computeLuminance();
      expect(
        ((foregroundLuminance > backgroundLuminance
                    ? foregroundLuminance
                    : backgroundLuminance) +
                .05) /
            ((foregroundLuminance < backgroundLuminance
                    ? foregroundLuminance
                    : backgroundLuminance) +
                .05),
        greaterThanOrEqualTo(4.5),
        reason: label,
      );
    }
    expect(
      pixel(tester.getCenter(preview)).computeLuminance(),
      greaterThan(.8),
      reason: 'The preview must keep the selected image and brightness.',
    );
    rendered.dispose();
    final dim = find.byKey(const ValueKey('app-background-dim'));
    await tester.scrollUntilVisible(dim.hitTestable(), 250);
    await tester.tapAt(tester.getRect(dim).centerRight - const Offset(30, 0));
    await tester.pumpAndSettle();
    expect(provider.appBackground.dim, greaterThan(.4));
    expect(provider.appBackground.userImagePath, file.path);
    expect(provider.globalConfig, same(reader));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
