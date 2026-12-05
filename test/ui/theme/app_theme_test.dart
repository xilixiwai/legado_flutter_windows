import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';

void main() {
  test('月隐山海是应用唯一主题', () {
    expect(AppVisualProfile.values, [AppVisualProfile.moonHiddenSea]);
    expect(AppTheme.defaultProfile, AppVisualProfile.moonHiddenSea);
    expect(AppVisualProfile.moonHiddenSea.displayName, '月隐山海');
  });

  test('原生标题栏颜色不透明且文字对比度充足', () {
    for (final dark in [false, true]) {
      final colors = AppTheme.windowFrameColors(dark);
      expect(colors.caption.a, 1);
      expect(colors.text.a, 1);
      expect(colors.border, colors.caption);
      final a = colors.caption.computeLuminance();
      final b = colors.text.computeLuminance();
      final ratio = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
      expect(ratio, greaterThanOrEqualTo(4.5), reason: 'dark=$dark');
    }
  });

  test('月隐山海浅深主题沿用同一布局骨架与可读表面', () {
    for (final dark in [false, true]) {
      final theme = dark ? AppTheme.dark() : AppTheme.light();
      final colors = theme.extension<MoonThemeTokens>()!;
      final layout = theme.extension<AppLayoutTokens>()!;

      expect(colors.dark, dark);
      expect(theme.useMaterial3, isTrue);
      expect(theme.scaffoldBackgroundColor, Colors.transparent);
      expect(theme.dialogTheme.backgroundColor, colors.surface);
      expect(theme.popupMenuTheme.color, colors.surface);
      expect(layout.navigationWidth, greaterThan(0));
      expect(layout.pagePadding, greaterThan(0));
      expect(layout.dense, isFalse);
      expect(theme.extension<MoonThemeTokens>(), isNotNull);

      double contrast(Color a, Color b) {
        final x = a.computeLuminance(), y = b.computeLuminance();
        return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
      }

      expect(contrast(colors.ink, colors.surface), greaterThanOrEqualTo(4.5));
      expect(contrast(colors.muted, colors.surface), greaterThanOrEqualTo(4.5));
      expect(
        contrast(colors.onAccent, colors.accent),
        greaterThanOrEqualTo(4.5),
      );
    }
    expect(identical(AppTheme.light(), AppTheme.light()), isTrue);
    expect(identical(AppTheme.dark(), AppTheme.dark()), isTrue);
  });
}
