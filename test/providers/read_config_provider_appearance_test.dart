import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/config/ui_appearance.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ReadConfigProvider.clearAppearancePreload();
  });
  tearDown(ReadConfigProvider.clearAppearancePreload);

  test('玻璃透明度独立保存、安全限幅、预载及恢复默认', () async {
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();
    final original = provider.globalConfig;
    await Future.wait([
      provider.setUiAppearance(panelOpacity: .38),
      provider.setUiAppearance(panelOpacity: .32),
    ]);
    expect(provider.uiAppearance.panelOpacity, .32);
    expect(provider.globalConfig, same(original));
    await ReadConfigProvider.preloadAppearance();
    final restored = ReadConfigProvider();
    addTearDown(restored.dispose);
    expect(restored.uiAppearance.panelOpacity, .32);
    await restored.load();
    await restored.setUiAppearance(panelOpacity: 1);
    expect(restored.uiAppearance.panelOpacity, UiAppearance.maxPanelOpacity);
    await restored.setUiAppearance(reset: true);
    final reloaded = ReadConfigProvider();
    addTearDown(reloaded.dispose);
    await reloaded.load();
    expect(reloaded.uiAppearance.toJson(), const UiAppearance().toJson());
  });

  test('损坏、非数字和越界透明度配置安全回退', () async {
    for (final raw in [
      'invalid',
      '[]',
      '{"panelOpacity":"bad","readerSoftness":99}',
    ]) {
      SharedPreferences.setMockInitialValues({'app_ui_appearance_v1': raw});
      final provider = ReadConfigProvider();
      await provider.load();
      expect(
        provider.uiAppearance.panelOpacity,
        UiAppearance.defaultPanelOpacity,
      );
      expect(
        provider.uiAppearance.toJson().containsKey('readerSoftness'),
        isFalse,
      );
      provider.dispose();
    }
  });

  test('应用外观始终为月隐山海', () async {
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);

    await provider.load();

    expect(provider.appVisualProfile, AppTheme.defaultProfile);
  });

  test('唯一应用主题 ID 会持久化并在重启后恢复', () async {
    final provider = ReadConfigProvider();
    await provider.load();

    await provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);

    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString('app_visual_profile'),
      AppVisualProfile.moonHiddenSea.name,
    );

    final restoredProvider = ReadConfigProvider();
    await restoredProvider.load();
    addTearDown(provider.dispose);
    addTearDown(restoredProvider.dispose);

    expect(restoredProvider.appVisualProfile, AppVisualProfile.moonHiddenSea);
  });

  test('无法识别的外观配置安全回退到默认方案', () async {
    SharedPreferences.setMockInitialValues({
      'app_visual_profile': 'removed-profile',
    });
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);

    await provider.load();

    expect(provider.appVisualProfile, AppTheme.defaultProfile);
  });

  test('历史主题 ID 在预载与完整读取时静默回退到月隐山海', () async {
    for (final legacyId in [
      'quietLibrary',
      'precisionLibrary',
      'modernEditorial',
      'liquid',
      'optical',
      'unknown-profile',
    ]) {
      SharedPreferences.setMockInitialValues({'app_visual_profile': legacyId});
      ReadConfigProvider.clearAppearancePreload();
      await ReadConfigProvider.preloadAppearance();
      expect(
        ReadConfigProvider.preloadedProfile,
        AppVisualProfile.moonHiddenSea,
      );

      final provider = ReadConfigProvider();
      await provider.load();
      expect(provider.appVisualProfile, AppVisualProfile.moonHiddenSea);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString('app_visual_profile'),
        AppVisualProfile.moonHiddenSea.name,
      );
      provider.dispose();
    }
  });

  test('旧主题对象传入兼容接口时仍只保存月隐山海ID', () async {
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();

    await provider.setAppVisualProfile(AppVisualProfile.liquid);

    final prefs = await SharedPreferences.getInstance();
    expect(provider.appVisualProfile, AppVisualProfile.moonHiddenSea);
    expect(
      prefs.getString('app_visual_profile'),
      AppVisualProfile.moonHiddenSea.name,
    );
  });

  test('切换外观主题不改变明暗模式、正文夜间与全局正文配置', () async {
    SharedPreferences.setMockInitialValues({
      'app_dark_mode': true,
      'night_mode': true,
      'config_font_size': 21.0,
      'config_background_color': 0xFFF6ECD5,
    });
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();

    final configBefore = provider.globalConfig;
    await provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);

    expect(provider.isAppDarkMode, isTrue, reason: '明暗模式与主题类型分离共享');
    expect(provider.isNightMode, isTrue, reason: '正文夜间开关不受主题切换影响');
    expect(
      identical(provider.globalConfig, configBefore),
      isTrue,
      reason: '正文配置对象不被主题切换重建',
    );
    expect(provider.globalConfig.fontSize, 21);
    expect(provider.globalConfig.backgroundColor, const Color(0xFFF6ECD5));
  });

  test('预载快照让构造器立即持有持久化外观，首帧不再按默认渲染', () async {
    SharedPreferences.setMockInitialValues({
      'app_visual_profile': 'optical',
      'app_dark_mode': true,
    });
    await ReadConfigProvider.preloadAppearance();

    // 未等待 load()：构造器即持有持久化外观与明暗。
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    expect(provider.appVisualProfile, AppVisualProfile.moonHiddenSea);
    expect(provider.isAppDarkMode, isTrue);

    // load() 之后仍以完整读取结果为准。
    await provider.load();
    expect(provider.appVisualProfile, AppVisualProfile.moonHiddenSea);
    expect(provider.isAppDarkMode, isTrue);
  });

  test('预载快照遇到无法识别的外观名回退默认方案', () async {
    SharedPreferences.setMockInitialValues({'app_visual_profile': 'ghost'});
    await ReadConfigProvider.preloadAppearance();

    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    expect(provider.appVisualProfile, AppTheme.defaultProfile);
  });

  test('未预载时构造器保持默认外观；预载静态暴露快照供等待页复用', () async {
    SharedPreferences.setMockInitialValues({'app_visual_profile': 'liquid'});
    final withoutPreload = ReadConfigProvider();
    addTearDown(withoutPreload.dispose);
    expect(withoutPreload.appVisualProfile, AppTheme.defaultProfile);

    await ReadConfigProvider.preloadAppearance();
    expect(ReadConfigProvider.preloadedProfile, AppVisualProfile.moonHiddenSea);
  });

  for (final legacyNight in [false, true]) {
    test('旧夜间偏好 $legacyNight 只读恢复；外壳切换不改变正文及单书配置', () async {
      SharedPreferences.setMockInitialValues({
        'night_mode': legacyNight,
        'config_background_color': 0xFFF6ECD5,
        'config_bg_image_path': 'paper.png',
        'config_font_size': 23.0,
        'config_line_height_source': 'user',
        'book_cfg_${'book-one'.hashCode.toRadixString(36)}_backgroundColor':
            0xFFDDEEDD,
      });
      final provider = ReadConfigProvider();
      addTearDown(provider.dispose);
      await provider.load();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('app_dark_mode'), isFalse);
      expect(provider.isAppDarkMode, legacyNight);
      final before = provider.globalConfig;
      final bookBefore = await provider.getBookConfig('book-one');
      await provider.setAppDarkMode(!legacyNight);
      expect(provider.globalConfig, same(before));
      expect(provider.isNightMode, legacyNight);
      expect(provider.globalConfig.backgroundColor, const Color(0xFFF6ECD5));
      expect(provider.globalConfig.backgroundImagePath, 'paper.png');
      expect(provider.globalConfig.fontSize, 23);
      final bookAfter = await provider.getBookConfig('book-one');
      expect(bookAfter.backgroundColor, bookBefore.backgroundColor);
      expect(bookAfter.showNightModeColors, legacyNight);
      final restored = ReadConfigProvider();
      addTearDown(restored.dispose);
      await restored.load();
      expect(restored.isAppDarkMode, !legacyNight);
      expect(restored.isNightMode, legacyNight);
      await restored.setNightMode(!legacyNight);
      expect(restored.isAppDarkMode, !legacyNight);
      expect(restored.globalConfig.backgroundImagePath, 'paper.png');
      expect(restored.globalConfig.backgroundColor, before.backgroundColor);
    });
  }

  test('正文先切换再重启也不会改变尚未显式保存的外壳模式', () async {
    SharedPreferences.setMockInitialValues({'night_mode': true});
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();
    await provider.setNightMode(false);
    final restored = ReadConfigProvider();
    addTearDown(restored.dispose);
    await restored.load();
    expect(restored.isAppDarkMode, isTrue);
    expect(restored.isNightMode, isFalse);
  });
}
