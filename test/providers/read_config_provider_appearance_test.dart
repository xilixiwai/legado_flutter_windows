import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('应用外观默认使用安静书房', () async {
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);

    await provider.load();

    expect(provider.appVisualProfile, AppTheme.defaultProfile);
  });

  test('应用外观选择会持久化并在重启后恢复', () async {
    final provider = ReadConfigProvider();
    await provider.load();

    await provider.setAppVisualProfile(AppVisualProfile.precisionLibrary);

    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString('app_visual_profile'),
      AppVisualProfile.precisionLibrary.name,
    );

    final restoredProvider = ReadConfigProvider();
    await restoredProvider.load();
    addTearDown(provider.dispose);
    addTearDown(restoredProvider.dispose);

    expect(
      restoredProvider.appVisualProfile,
      AppVisualProfile.precisionLibrary,
    );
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
