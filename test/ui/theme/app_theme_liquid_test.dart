import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

void main() {
  test('Liquid 流光浅深色使用独立的水色语义颜色', () {
    final light = AppTheme.light(profile: AppVisualProfile.liquid);
    final dark = AppTheme.dark(profile: AppVisualProfile.liquid);

    // 浅色为清凉水色，深色为深水夜色；均与静水书房 B 的暖灰/灰紫不同。
    expect(light.scaffoldBackgroundColor, const Color(0xFFE4EBEF));
    expect(light.colorScheme.primary, const Color(0xFF0B6E8F));
    expect(light.colorScheme.onPrimary, const Color(0xFFFFFFFF));
    expect(dark.scaffoldBackgroundColor, const Color(0xFF0D1519));
    expect(dark.colorScheme.primary, const Color(0xFF62C9DE));
    expect(dark.colorScheme.onPrimary, const Color(0xFF062630));

    // 与静水书房 B 可区分：画布、主色、表面均不同。
    final quietLight = AppTheme.light();
    expect(
      light.scaffoldBackgroundColor,
      isNot(quietLight.scaffoldBackgroundColor),
    );
    expect(light.colorScheme.primary, isNot(quietLight.colorScheme.primary));
    expect(light.colorScheme.surface, isNot(quietLight.colorScheme.surface));
    expect(light.useMaterial3, isTrue);
    expect(dark.useMaterial3, isTrue);
  });

  test('Liquid 文字与交互边界在浅深两态的画布、表面与选中底上均可辨', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
    }

    for (final theme in [
      AppTheme.light(profile: AppVisualProfile.liquid),
      AppTheme.dark(profile: AppVisualProfile.liquid),
    ]) {
      final c = theme.colorScheme;
      for (final bg in [
        theme.scaffoldBackgroundColor,
        c.surface,
        c.surfaceContainerHigh,
        c.primaryContainer,
      ]) {
        expect(
          contrast(c.onSurface, bg),
          greaterThanOrEqualTo(4.5),
          reason: 'onSurface vs $bg',
        );
        expect(
          contrast(c.onSurfaceVariant, bg),
          greaterThanOrEqualTo(4.5),
          reason: 'onSurfaceVariant vs $bg',
        );
        expect(
          contrast(c.primary, bg),
          greaterThanOrEqualTo(3),
          reason: 'primary vs $bg',
        );
      }
      expect(contrast(c.onPrimary, c.primary), greaterThanOrEqualTo(4.5));
      expect(
        contrast(c.onPrimaryContainer, c.primaryContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(contrast(c.outline, c.surface), greaterThanOrEqualTo(3));
      expect(contrast(c.onError, c.error), greaterThanOrEqualTo(4.5));
      expect(
        contrast(c.onErrorContainer, c.errorContainer),
        greaterThanOrEqualTo(4.5),
      );
      // 组件主题沿用统一材质：对话框与输入框为不透明文字承载面。
      expect(theme.cardTheme.elevation, 0);
      expect(theme.dialogTheme.backgroundColor, c.surface);
      expect(theme.inputDecorationTheme.filled, isTrue);
    }
  });

  test('Liquid 布局令牌保持信息密度，圆角为独立液态几何', () {
    final light = AppTheme.light(profile: AppVisualProfile.liquid);
    final dark = AppTheme.dark(profile: AppVisualProfile.liquid);
    final tokens = light.extension<AppLayoutTokens>();
    expect(tokens, isNotNull);
    expect(tokens!.bookCardRadius, 10);
    expect(tokens.controlRadius, 8);
    expect(tokens.bookGridGap, 14);
    expect(tokens.navigationWidth, 148);
    expect(tokens.pagePadding, 20);
    expect(tokens.dense, isFalse);
    expect(
      dark.extension<AppLayoutTokens>()!.bookCardRadius,
      tokens.bookCardRadius,
    );
    expect(dark.extension<AppLayoutTokens>()!.dense, tokens.dense);
  });

  test('Liquid 主题缓存按（外观，明暗）复用，且不影响其他外观', () {
    final first = AppTheme.light(profile: AppVisualProfile.liquid);
    final second = AppTheme.light(profile: AppVisualProfile.liquid);
    expect(identical(first, second), isTrue);
    final dark = AppTheme.dark(profile: AppVisualProfile.liquid);
    expect(
      identical(dark, AppTheme.dark(profile: AppVisualProfile.liquid)),
      isTrue,
    );

    // 静水书房 B 的既有钉值不受 Liquid 新增影响。
    final quiet = AppTheme.light();
    expect(quiet.scaffoldBackgroundColor, const Color(0xFFF1F0ED));
    expect(quiet.colorScheme.primary, const Color(0xFF2457D4));
    final darkQuiet = AppTheme.dark();
    expect(darkQuiet.scaffoldBackgroundColor, const Color(0xFF141319));
  });

  test('应用外观设置项展示 Liquid 名称与描述', () {
    expect(AppVisualProfile.liquid.displayName, '流光 Liquid');
    expect(AppVisualProfile.liquid.description, isNotEmpty);
    expect(AppVisualProfile.values.length, 6);
  });
}
