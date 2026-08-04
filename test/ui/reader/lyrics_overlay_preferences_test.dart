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
      opacity: 0.76,
      fontSize: 42.0,
      lineHeight: 1.9,
      isBold: true,
      isItalic: true,
      textAlign: TextAlign.left,
      alwaysOnTop: false,
    );

    await LyricsOverlayPreferences.saveTextStyle(expected);
    final actual = await LyricsOverlayPreferences.loadTextStyle();

    expect(actual.opacity, expected.opacity);
    expect(actual.fontSize, expected.fontSize);
    expect(actual.lineHeight, expected.lineHeight);
    expect(actual.isBold, isTrue);
    expect(actual.isItalic, isTrue);
    expect(actual.textAlign, TextAlign.left);
    expect(actual.alwaysOnTop, isFalse);
  });

  test('悬浮窗窗口尺寸会限制在安全范围内', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('lyrics_overlay_frame_left', 30000);
    await prefs.setDouble('lyrics_overlay_frame_top', -30000);
    await prefs.setDouble('lyrics_overlay_frame_width', 100);
    await prefs.setDouble('lyrics_overlay_frame_height', 2000);

    final frame = await LyricsOverlayPreferences.loadFrame();

    expect(frame.left, 10000);
    expect(frame.top, -10000);
    expect(frame.width, 320);
    expect(frame.height, 720);
  });
}
