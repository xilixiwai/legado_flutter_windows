import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/lyrics_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('首次启动默认显示背景', () async {
    final loaded = await LyricsOverlayPreferences.loadTextStyle();
    expect(LyricsOverlayTextStyle.defaults.hideTextBackground, isFalse);
    expect(loaded.hideTextBackground, isFalse);
    expect(loaded.opacity, 0.62);
    expect(loaded.contentOpacity, 1.0);
    expect(loaded.backgroundOpacity, 0.62);
    expect(loaded.fontFamily, 'Microsoft YaHei UI');
  });

  test('旧整体透明度以外观默认值初始化独立背景透明度', () async {
    SharedPreferences.setMockInitialValues({'lyrics_overlay_font_size': 24.0});

    final loaded = await LyricsOverlayPreferences.loadTextStyle();

    expect(loaded.contentOpacity, 1.0);
    expect(loaded.backgroundOpacity, 0.62);
  });

  test('旧配置没有开关时保留背景及已有样式', () async {
    SharedPreferences.setMockInitialValues({
      'lyrics_overlay_content_opacity': 0.82,
      'lyrics_overlay_background_opacity': 0.58,
      'lyrics_overlay_font_size': 42.0,
      'lyrics_overlay_font_bold': true,
      'lyrics_overlay_text_align': 'right',
    });
    final style = await LyricsOverlayPreferences.loadTextStyle();
    expect(style.hideTextBackground, isFalse);
    expect(style.contentOpacity, 1.0);
    expect(style.backgroundOpacity, 0.58);
    expect(style.fontSize, 42);
    expect(style.isBold, isTrue);
    expect(style.textAlign, TextAlign.right);
  });

  for (final enabled in [true, false]) {
    test('隐藏文字背景 $enabled 保存后重新加载保持且不重置其他配置', () async {
      SharedPreferences.setMockInitialValues({
        'unrelated_setting': 'preserved',
      });
      final style = LyricsOverlayTextStyle.defaults.copyWith(
        contentOpacity: 0.82,
        backgroundOpacity: 0.58,
        fontSize: 42,
        lineHeight: 1.9,
        isBold: true,
        isItalic: true,
        textAlign: TextAlign.right,
        textColorMode: 3,
        alwaysOnTop: false,
      );
      await LyricsOverlayPreferences.saveTextStyle(
        style.copyWith(hideTextBackground: !enabled),
      );
      await LyricsOverlayPreferences.saveTextStyle(
        style.copyWith(hideTextBackground: enabled),
      );
      final prefs = await SharedPreferences.getInstance();
      // Recreate the preference cache from the persisted values, as on restart.
      final stored = {for (final key in prefs.getKeys()) key: prefs.get(key)!};
      SharedPreferences.setMockInitialValues(stored);
      final restored = await LyricsOverlayPreferences.loadTextStyle();
      expect(restored.hideTextBackground, enabled);
      expect(restored.contentOpacity, style.contentOpacity);
      expect(restored.backgroundOpacity, style.backgroundOpacity);
      expect(restored.fontSize, style.fontSize);
      expect(restored.lineHeight, style.lineHeight);
      expect(restored.isBold, style.isBold);
      expect(restored.isItalic, style.isItalic);
      expect(restored.textAlign, style.textAlign);
      expect(restored.textColorMode, style.textColorMode);
      expect(restored.alwaysOnTop, style.alwaysOnTop);
      expect(
        (await SharedPreferences.getInstance()).getString('unrelated_setting'),
        'preserved',
      );
      expect(restored.copyWith(fontSize: 24).hideTextBackground, enabled);
    });
  }

  test('悬浮窗字体样式可保存并恢复', () async {
    const expected = LyricsOverlayTextStyle(
      opacity: 0.70,
      contentOpacity: 0.82,
      backgroundOpacity: 0.58,
      fontSize: 42.0,
      fontFamily: 'Segoe UI',
      lineHeight: 1.9,
      isBold: true,
      isItalic: true,
      textAlign: TextAlign.left,
      textColorMode: 3,
      alwaysOnTop: false,
    );

    await LyricsOverlayPreferences.saveTextStyle(expected);
    final actual = await LyricsOverlayPreferences.loadTextStyle();

    expect(actual.opacity, expected.opacity);
    expect(actual.contentOpacity, expected.contentOpacity);
    expect(actual.backgroundOpacity, expected.backgroundOpacity);
    expect(actual.fontSize, expected.fontSize);
    expect(actual.fontFamily, expected.fontFamily);
    expect(actual.lineHeight, expected.lineHeight);
    expect(actual.isBold, isTrue);
    expect(actual.isItalic, isTrue);
    expect(actual.textAlign, TextAlign.left);
    expect(actual.textColorMode, 3);
    expect(actual.alwaysOnTop, isFalse);
  });

  test('旧版透明度只迁移背景而不降低正文透明度', () async {
    SharedPreferences.setMockInitialValues({'lyrics_overlay_opacity': 0.64});

    final actual = await LyricsOverlayPreferences.loadTextStyle();

    expect(actual.opacity, 0.64);
    expect(actual.contentOpacity, 1.0);
    expect(actual.backgroundOpacity, 0.64);
  });

  test('无效字体配置回退到默认字体', () async {
    SharedPreferences.setMockInitialValues({
      'lyrics_overlay_font_family': 'Missing Font',
    });

    final actual = await LyricsOverlayPreferences.loadTextStyle();

    expect(actual.fontFamily, 'Microsoft YaHei UI');
  });

  test('text color mode is clamped to supported presets', () async {
    SharedPreferences.setMockInitialValues({
      'lyrics_overlay_text_color_mode': 99,
    });

    final actual = await LyricsOverlayPreferences.loadTextStyle();

    expect(actual.textColorMode, 3);
  });

  test('background opacity supports fully transparent value', () async {
    SharedPreferences.setMockInitialValues({
      'lyrics_overlay_opacity': 0.8,
      'lyrics_overlay_content_opacity': 0.8,
      'lyrics_overlay_background_opacity': 0.0,
    });

    final actual = await LyricsOverlayPreferences.loadTextStyle();

    expect(actual.opacity, 0.0);
    expect(actual.contentOpacity, 1.0);
    expect(actual.backgroundOpacity, 0.0);
  });

  test('旧透明度别名更新只改变背景', () {
    const style = LyricsOverlayTextStyle(
      opacity: 0.7,
      contentOpacity: 0.8,
      backgroundOpacity: 0.6,
      fontSize: 16,
      lineHeight: 1.5,
      isBold: false,
      isItalic: false,
      textAlign: TextAlign.center,
      alwaysOnTop: true,
    );

    final updated = style.copyWith(opacity: 0.48);

    expect(updated.opacity, 0.48);
    expect(updated.contentOpacity, 1.0);
    expect(updated.backgroundOpacity, 0.48);
    expect(
      style.copyWith(opacity: 1, backgroundOpacity: 0).backgroundOpacity,
      0,
    );
  });

  test('旧版零背景配置保留完全透明且正文采用清晰默认值', () async {
    SharedPreferences.setMockInitialValues({'lyrics_overlay_opacity': 0.0});

    final actual = await LyricsOverlayPreferences.loadTextStyle();

    expect(actual.backgroundOpacity, 0);
    expect(actual.contentOpacity, 1.0);
    expect(actual.copyWith(contentOpacity: 0.7).backgroundOpacity, 0);
  });

  for (final background in [0.0, 0.01, 0.29, 0.62, 1.0]) {
    test('背景透明度 $background 保存与重载完全独立于正文', () async {
      final style = LyricsOverlayTextStyle.defaults.copyWith(
        contentOpacity: 0.86,
        backgroundOpacity: background,
      );
      await LyricsOverlayPreferences.saveTextStyle(style);
      final prefs = await SharedPreferences.getInstance();
      final stored = {for (final key in prefs.getKeys()) key: prefs.get(key)!};
      SharedPreferences.setMockInitialValues(stored);

      final restored = await LyricsOverlayPreferences.loadTextStyle();

      expect(restored.backgroundOpacity, background);
      expect(restored.opacity, background);
      expect(restored.contentOpacity, 1.0);
      expect(
        restored.copyWith(contentOpacity: 0.3).backgroundOpacity,
        background,
      );
      expect(restored.copyWith(contentOpacity: 0.3).contentOpacity, 1.0);
    });
  }

  test('旧正文低透明度偏好失效且下次保存规范为100%', () async {
    SharedPreferences.setMockInitialValues({
      'lyrics_overlay_content_opacity': 0.3,
      'lyrics_overlay_background_opacity': 0.0,
    });

    final restored = await LyricsOverlayPreferences.loadTextStyle();
    await LyricsOverlayPreferences.saveTextStyle(restored);
    final prefs = await SharedPreferences.getInstance();

    expect(restored.contentOpacity, 1.0);
    expect(prefs.getDouble('lyrics_overlay_content_opacity'), 1.0);
    expect(prefs.getDouble('lyrics_overlay_background_opacity'), 0.0);
  });
}
