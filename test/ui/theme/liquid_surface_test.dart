import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

void main() {
  test('Liquid 主题注入玻璃表面令牌，参数与已验收样板一致', () {
    final light = AppTheme.light(profile: AppVisualProfile.liquid);
    final dark = AppTheme.dark(profile: AppVisualProfile.liquid);
    final tokens = light.extension<AppLiquidTokens>();
    expect(tokens, isNotNull);
    expect(dark.extension<AppLiquidTokens>(), isNotNull);

    // 半透明玻璃面：浅色白 56%、深色白 7%。
    expect(tokens!.cardFill, Colors.white.withValues(alpha: .56));
    expect(tokens.cardFill.a, lessThan(1));
    expect(dark.extension<AppLiquidTokens>()!.cardFill,
        Colors.white.withValues(alpha: .07));
    // 悬停原位增强、选中主题色 tint。
    expect(tokens.cardHoverFill, Colors.white.withValues(alpha: .68));
    expect(
      tokens.cardSelectedTint,
      const Color(0xFF0B6E8F).withValues(alpha: .14),
    );
    // 柔和阴影：常态与悬停各一组。
    expect(tokens.cardShadows, isNotEmpty);
    expect(tokens.cardShadowsHover, isNotEmpty);
    expect(
      tokens.cardShadowsHover.first.blurRadius,
      greaterThan(tokens.cardShadows.first.blurRadius),
    );
  });

  test('Liquid 导航悬停为半透明洗色，指示器胶囊无边框', () {
    for (final theme in [
      AppTheme.light(profile: AppVisualProfile.liquid),
      AppTheme.dark(profile: AppVisualProfile.liquid),
    ]) {
      final primary = theme.colorScheme.primary;
      final overlay = theme.navigationBarTheme.overlayColor;
      expect(overlay, isNotNull);
      expect(overlay!.resolve(const {}), Colors.transparent);
      expect(
        overlay.resolve(const {WidgetState.hovered}),
        primary.withValues(alpha: .08),
      );
      expect(
        overlay.resolve(const {WidgetState.pressed}),
        primary.withValues(alpha: .16),
      );

      final barShape =
          theme.navigationBarTheme.indicatorShape! as RoundedRectangleBorder;
      expect(barShape.side, BorderSide.none);
      expect(barShape.borderRadius, BorderRadius.circular(10));
      final railShape =
          theme.navigationRailTheme.indicatorShape! as RoundedRectangleBorder;
      expect(railShape.side, BorderSide.none);

      // 底栏/侧栏为半透明玻璃面。
      expect(theme.navigationBarTheme.backgroundColor!.a, lessThan(1));
      expect(theme.navigationRailTheme.backgroundColor!.a, lessThan(1));
    }
  });

  test('静水书房 B 不携带玻璃令牌，悬停与 Liquid 一致为半透明状态层', () {
    final quiet = AppTheme.light();
    expect(quiet.extension<AppLiquidTokens>(), isNull);
    final quietDark = AppTheme.dark();
    expect(quietDark.extension<AppLiquidTokens>(), isNull);

    // B 的导航悬停与通用控件一致：onSurface 8% 半透明洗色。
    final quietOverlay = quiet.navigationBarTheme.overlayColor;
    expect(quietOverlay, isNotNull);
    expect(
      quietOverlay!.resolve(const {WidgetState.hovered}),
      quiet.colorScheme.onSurface.withValues(alpha: .08),
    );
  });
}
