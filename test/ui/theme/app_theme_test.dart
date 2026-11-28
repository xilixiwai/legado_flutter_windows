import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';

void main() {
  test('各外观的原生标题栏颜色不透明且文字对比度充足', () {
    for (final profile in AppVisualProfile.values) {
      for (final dark in [false, true]) {
        final colors = AppTheme.windowFrameColors(profile, dark);
        expect(colors.caption.a, 1);
        expect(colors.text.a, 1);
        expect(colors.border, colors.caption);
        final a = colors.caption.computeLuminance();
        final b = colors.text.computeLuminance();
        final ratio = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
        expect(ratio, greaterThanOrEqualTo(4.5), reason: '$profile dark=$dark');
      }
    }
  });

  test('静水书房浅深色使用明确的语义颜色与共同密度', () {
    final theme = AppTheme.light();
    expect(theme.colorScheme.primary, const Color(0xFF2457D4));
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF1F0ED));
    expect(AppTheme.dark().scaffoldBackgroundColor, const Color(0xFF141319));
    expect(AppTheme.dark().colorScheme.onPrimary, const Color(0xFF142346));
    expect(theme.useMaterial3, isTrue);
  });

  test('主要文字、交互文字和焦点边界在两套主题中均可辨', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
    }

    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final c = theme.colorScheme;
      for (final bg in [
        theme.scaffoldBackgroundColor,
        c.surface,
        c.surfaceContainerHighest,
        c.secondaryContainer,
      ]) {
        expect(contrast(c.onSurface, bg), greaterThanOrEqualTo(4.5));
        expect(contrast(c.onSurfaceVariant, bg), greaterThanOrEqualTo(4.5));
        expect(contrast(c.primary, bg), greaterThanOrEqualTo(3));
      }
      expect(contrast(c.onPrimary, c.primary), greaterThanOrEqualTo(4.5));
      expect(contrast(c.outline, c.surface), greaterThanOrEqualTo(3));
      expect(theme.cardTheme.elevation, 0);
      expect(theme.dialogTheme.backgroundColor, c.surface);
    }
  });

  test('各候选配置均提供克制的布局令牌（Liquid 允许更圆的液态几何）', () {
    final maxCardRadius = {
      AppVisualProfile.quietLibrary: 8.0,
      AppVisualProfile.precisionLibrary: 8.0,
      AppVisualProfile.modernEditorial: 8.0,
      AppVisualProfile.liquid: 10.0,
      AppVisualProfile.optical: 18.0,
      AppVisualProfile.moonHiddenSea: 18.0,
    };
    for (final profile in AppVisualProfile.values) {
      final theme = AppTheme.light(profile: profile);
      final tokens = theme.extension<AppLayoutTokens>();

      expect(tokens, isNotNull);
      expect(
        tokens!.bookCardRadius,
        lessThanOrEqualTo(maxCardRadius[profile]!),
      );
      expect(
        tokens.controlRadius,
        lessThanOrEqualTo(
          profile == AppVisualProfile.optical ||
                  profile == AppVisualProfile.moonHiddenSea
              ? 14
              : 8,
        ),
      );
      expect(tokens.navigationWidth, greaterThan(0));
      expect(tokens.pagePadding, greaterThan(0));
    }
  });

  test('浅色与深色主题使用相同布局配置', () {
    const profile = AppVisualProfile.precisionLibrary;
    final light = AppTheme.light(profile: profile);
    final dark = AppTheme.dark(profile: profile);

    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    expect(
      light.extension<AppLayoutTokens>()!.navigationWidth,
      dark.extension<AppLayoutTokens>()!.navigationWidth,
    );
    expect(light.extension<AppLayoutTokens>()!.dense, isTrue);
  });

  test('月隐山海为独立主题，菜单与弹窗文字可读且不触发光汐布局', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
    }

    for (final dark in [false, true]) {
      final theme = dark
          ? AppTheme.dark(profile: AppVisualProfile.moonHiddenSea)
          : AppTheme.light(profile: AppVisualProfile.moonHiddenSea);
      final c = theme.extension<MoonThemeTokens>()!;
      expect(c.dark, dark);
      expect(theme.extension<LiquidStudyColors>(), isNull);
      expect(theme.extension<AppLiquidTokens>(), isNull);
      expect(theme.scaffoldBackgroundColor, Colors.transparent);
      expect(theme.dialogTheme.backgroundColor, c.surface);
      expect(theme.popupMenuTheme.color, c.surface);
      expect(theme.canvasColor, c.surface);
      expect(c.surface.a, 1);
      expect(contrast(c.ink, c.surface), greaterThanOrEqualTo(4.5));
      expect(contrast(c.muted, c.surface), greaterThanOrEqualTo(4.5));
      expect(contrast(c.onAccent, c.accent), greaterThanOrEqualTo(4.5));
      final filled = theme.filledButtonTheme.style!;
      expect(
        filled.backgroundColor!.resolve({WidgetState.disabled}),
        isNot(filled.backgroundColor!.resolve({})),
      );
      expect(
        theme.textButtonTheme.style!.overlayColor!.resolve({
          WidgetState.hovered,
        }),
        isNotNull,
      );
      expect(
        theme.inputDecorationTheme.focusedBorder!.borderSide.color,
        c.accent,
      );
    }
    expect(AppTheme.defaultProfile, AppVisualProfile.quietLibrary);
    expect(AppVisualProfile.moonHiddenSea.displayName, '月隐山海');
    expect(
      identical(
        AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
        AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
      ),
      isTrue,
    );
  });
}
