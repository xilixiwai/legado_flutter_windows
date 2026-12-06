import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/theme/app_background.dart';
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
      expect(theme.popupMenuTheme.color, colors.menuSurface);
      expect(theme.canvasColor, colors.menuSurface);
      expect(colors.menuSurface, const Color(0xD1233959));
      expect(colors.menuSurface, isNot(colors.surface));
      expect(layout.navigationWidth, greaterThan(0));
      expect(layout.pagePadding, greaterThan(0));
      expect(layout.dense, isFalse);
      expect(theme.extension<MoonThemeTokens>(), isNotNull);

      double contrast(Color a, Color b) {
        final x = a.computeLuminance(), y = b.computeLuminance();
        return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
      }

      for (final background in AppBackgroundImage.fallbackGradient.colors) {
        final surface = Color.alphaBlend(colors.surface, background);
        expect(
          contrast(Color.alphaBlend(colors.ink, surface), surface),
          greaterThanOrEqualTo(4.5),
          reason: 'dark=$dark actual fallback=$background 主文字',
        );
        expect(
          contrast(Color.alphaBlend(colors.muted, surface), surface),
          greaterThanOrEqualTo(4.5),
          reason: 'dark=$dark actual fallback=$background 次文字',
        );
      }
      for (final background in [Colors.black, Colors.white]) {
        final menuSurface = Color.alphaBlend(colors.menuSurface, background);
        expect(
          contrast(
            Color.alphaBlend(MoonReaderSettingsColors.menuInk, menuSurface),
            menuSurface,
          ),
          greaterThanOrEqualTo(4.5),
          reason: 'dark=$dark expanded menu over $background',
        );
      }
      expect(
        contrast(colors.onAccent, colors.accent),
        greaterThanOrEqualTo(4.5),
      );
    }
    expect(identical(AppTheme.light(), AppTheme.light()), isTrue);
    expect(identical(AppTheme.dark(), AppTheme.dark()), isTrue);
  });
}
