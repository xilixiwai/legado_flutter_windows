import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/lyrics_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('悬浮窗字体样式可保存并恢复', () async {
    const expected = LyricsOverlayTextStyle(
      opacity: 0.70,
      contentOpacity: 0.82,
      backgroundOpacity: 0.58,
      fontSize: 42.0,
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
    expect(actual.lineHeight, expected.lineHeight);
    expect(actual.isBold, isTrue);
    expect(actual.isItalic, isTrue);
    expect(actual.textAlign, TextAlign.left);
    expect(actual.textColorMode, 3);
    expect(actual.alwaysOnTop, isFalse);
  });

  test('旧版整体透明度会迁移为相同的内容和背景透明度', () async {
    SharedPreferences.setMockInitialValues({'lyrics_overlay_opacity': 0.64});

    final actual = await LyricsOverlayPreferences.loadTextStyle();

    expect(actual.opacity, 0.64);
    expect(actual.contentOpacity, 0.64);
    expect(actual.backgroundOpacity, 0.64);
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

    expect(actual.opacity, 0.4);
    expect(actual.contentOpacity, 0.8);
    expect(actual.backgroundOpacity, 0.0);
  });

  test('整体透明度更新会重新联动内容和背景', () {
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

    final linked = style.copyWith(opacity: 0.48);

    expect(linked.opacity, 0.48);
    expect(linked.contentOpacity, 0.48);
    expect(linked.backgroundOpacity, 0.48);
  });
}
