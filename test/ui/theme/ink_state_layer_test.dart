import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';

/// 仅验证当前应用主题，防止控件状态层重新变成不透明遮挡。
void main() {
  for (final dark in [false, true]) {
    group(dark ? 'moon-dark' : 'moon-light', () {
      final theme = dark ? AppTheme.dark() : AppTheme.light();
      final tokens = theme.extension<MoonThemeTokens>()!;
      test('全局悬停焦点高亮保持半透明', () {
        expect(theme.hoverColor, tokens.hover);
        expect(theme.focusColor, tokens.accent.withValues(alpha: .20));
        expect(theme.highlightColor, tokens.accent.withValues(alpha: .18));
        for (final color in [
          theme.hoverColor,
          theme.focusColor,
          theme.highlightColor,
        ]) {
          expect(color.a, lessThan(1));
        }
      });
      test('开关勾选单选与按钮使用当前主题状态层', () {
        final properties = [
          theme.switchTheme.overlayColor,
          theme.checkboxTheme.overlayColor,
          theme.radioTheme.overlayColor,
          theme.iconButtonTheme.style?.overlayColor,
          theme.textButtonTheme.style?.overlayColor,
          theme.outlinedButtonTheme.style?.overlayColor,
        ];
        for (final property in properties) {
          expect(property, isNotNull);
          expect(property!.resolve({WidgetState.hovered}), tokens.hover);
          for (final state in [WidgetState.pressed, WidgetState.focused]) {
            final overlay = property.resolve({state});
            expect(overlay, tokens.accent.withValues(alpha: .20));
            expect(overlay!.a, lessThan(1));
          }
          expect(property.resolve({}), isNull);
        }
      });
    });
  }
}
