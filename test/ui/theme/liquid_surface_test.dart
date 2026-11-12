import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

void main() {
  test('Liquid 主题注入玻璃表面令牌，参数与已验收样板一致', () {
    final light = AppTheme.light(profile: AppVisualProfile.liquid);
    final dark = AppTheme.dark(profile: AppVisualProfile.liquid);
    final tokens = light.extension<AppLiquidTokens>();
    expect(tokens, isNotNull);
    final darkTokens = dark.extension<AppLiquidTokens>();
    expect(darkTokens, isNotNull);

    // 半透明玻璃面：浅色白 40%，深色深水玻璃 #16323E 58%。
    expect(tokens!.cardFill, Colors.white.withValues(alpha: .40));
    expect(tokens.cardFill.a, lessThan(1));
    expect(
      darkTokens!.cardFill,
      const Color(0xFF16323E).withValues(alpha: .58),
    );
    // 悬停原位增强、选中主题色 tint。
    expect(tokens.cardHoverFill, Colors.white.withValues(alpha: .58));
    expect(
      darkTokens.cardHoverFill,
      const Color(0xFF1A4150).withValues(alpha: .66),
    );
    expect(
      tokens.cardSelectedTint,
      const Color(0xFF0B6E8F).withValues(alpha: .17),
    );
    expect(
      darkTokens.cardSelectedTint,
      const Color(0xFF62C9DE).withValues(alpha: .20),
    );
    // 受光膜与三向棱边、底部内影。
    expect(tokens.cardTopHighlight, Colors.white.withValues(alpha: .26));
    expect(darkTokens.cardTopHighlight, Colors.white.withValues(alpha: .10));
    expect(tokens.cardTopEdgeLine, Colors.white.withValues(alpha: .90));
    expect(
      darkTokens.cardTopEdgeLine,
      const Color(0xFFB9E5F0).withValues(alpha: .32),
    );
    expect(tokens.cardLeftEdge, Colors.white.withValues(alpha: .28));
    expect(
      tokens.cardRightEdge,
      const Color(0xFF3F6275).withValues(alpha: .18),
    );
    expect(tokens.cardBottomInnerShadow, Colors.black.withValues(alpha: .07));
    expect(
      darkTokens.cardBottomInnerShadow,
      Colors.black.withValues(alpha: .30),
    );
    // 双层阴影：常态与悬停各一组，悬停略抬升。
    expect(tokens.cardShadows.length, 2);
    expect(tokens.cardShadowsHover.length, 2);
    expect(
      tokens.cardShadowsHover.first.blurRadius,
      greaterThan(tokens.cardShadows.first.blurRadius),
    );
    expect(
      tokens.cardShadowsHover.last.blurRadius,
      greaterThan(tokens.cardShadows.last.blurRadius),
    );
  });

  test('Liquid 搜索水凹与筛选药丸令牌，参数与已验收样板一致', () {
    final light = AppTheme.light(profile: AppVisualProfile.liquid);
    final dark = AppTheme.dark(profile: AppVisualProfile.liquid);
    final tokens = light.extension<AppLiquidTokens>()!;
    final darkTokens = dark.extension<AppLiquidTokens>()!;

    expect(tokens.searchWellFill, const Color(0xFF7FA2B3).withValues(alpha: .16));
    expect(
      darkTokens.searchWellFill,
      const Color(0xFF07161E).withValues(alpha: .55),
    );
    expect(
      tokens.searchWellBorder,
      const Color(0xFF62879B).withValues(alpha: .35),
    );
    expect(tokens.searchWellLip, Colors.white.withValues(alpha: .60));
    expect(
      darkTokens.searchWellLip,
      const Color(0xFF62C9DE).withValues(alpha: .16),
    );
    expect(tokens.searchWellInnerShadow, Colors.black.withValues(alpha: .10));
    expect(tokens.searchHint, const Color(0xFF3E5866));
    expect(darkTokens.searchHint, const Color(0xFF7E99A8));

    expect(tokens.chipIdleFill, Colors.white.withValues(alpha: .30));
    expect(
      darkTokens.chipIdleFill,
      const Color(0xFF12303C).withValues(alpha: .50),
    );
    expect(
      tokens.chipIdleBorder,
      const Color(0xFF62879B).withValues(alpha: .38),
    );
    expect(tokens.chipSelectedFill, Colors.white.withValues(alpha: .82));
    expect(
      darkTokens.chipSelectedFill,
      const Color(0xFF17414F).withValues(alpha: .90),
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
