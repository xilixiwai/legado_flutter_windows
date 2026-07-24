import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

void main() {
  test('默认视觉配置保持现有蓝色主题输出', () {
    final theme = AppTheme.light();
    final previousScheme = ColorScheme.fromSeed(
      seedColor: Colors.blue,
      brightness: Brightness.light,
    );

    expect(theme.colorScheme.primary, previousScheme.primary);
    expect(theme.useMaterial3, isTrue);
  });

  test('三套候选配置均提供克制的布局令牌', () {
    for (final profile in AppVisualProfile.values) {
      final theme = AppTheme.light(profile: profile);
      final tokens = theme.extension<AppLayoutTokens>();

      expect(tokens, isNotNull);
      expect(tokens!.bookCardRadius, lessThanOrEqualTo(8));
      expect(tokens.controlRadius, lessThanOrEqualTo(8));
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
}
