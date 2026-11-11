import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

/// 通用控件悬停遮挡修复的钉值验证：
/// ink() 非 filled 状态层与 ThemeData 三色全部为 M3 标准半透明
/// （悬停 8%、按下/焦点 10%、hoverColor 4%、focus/highlight 12%），
/// 四套主题（静水书房/Liquid × 浅/深）一致，不再有不透明墨水。
void main() {
  final themes = {
    'quiet-light': AppTheme.light(),
    'quiet-dark': AppTheme.dark(),
    'liquid-light': AppTheme.light(profile: AppVisualProfile.liquid),
    'liquid-dark': AppTheme.dark(profile: AppVisualProfile.liquid),
  };

  for (final entry in themes.entries) {
    group(entry.key, () {
      final theme = entry.value;
      final onSurface = theme.colorScheme.onSurface;

      test('ThemeData 悬停/焦点/高亮为半透明状态层', () {
        expect(theme.hoverColor, onSurface.withValues(alpha: .04));
        expect(theme.focusColor, onSurface.withValues(alpha: .12));
        expect(theme.highlightColor, onSurface.withValues(alpha: .12));
        expect(theme.hoverColor.a, lessThan(1));
        expect(theme.focusColor.a, lessThan(1));
        expect(theme.highlightColor.a, lessThan(1));
      });

      test('Switch/Checkbox/Radio 悬停与按下为半透明反应盘', () {
        for (final property in [
          theme.switchTheme.overlayColor,
          theme.checkboxTheme.overlayColor,
          theme.radioTheme.overlayColor,
        ]) {
          expect(property, isNotNull);
          expect(
            property!.resolve(const {WidgetState.hovered}),
            onSurface.withValues(alpha: .08),
          );
          expect(
            property.resolve(const {WidgetState.pressed}),
            onSurface.withValues(alpha: .10),
          );
          expect(
            property.resolve(const {WidgetState.focused}),
            onSurface.withValues(alpha: .10),
          );
          // 无状态时回退 SDK 默认（不再强制给出不透明墨水）。
          expect(property.resolve(const {}), isNull);
        }
      });

      test('按钮与 IconButton 悬停/按下为半透明洗色', () {
        for (final style in [
          theme.iconButtonTheme.style,
          theme.textButtonTheme.style,
          theme.outlinedButtonTheme.style,
        ]) {
          expect(style?.overlayColor, isNotNull);
          final hovered = style!.overlayColor!.resolve(
            const {WidgetState.hovered},
          );
          expect(hovered, onSurface.withValues(alpha: .08));
          final pressed = style.overlayColor!.resolve(
            const {WidgetState.pressed},
          );
          expect(pressed, onSurface.withValues(alpha: .10));
          expect(hovered!.a, lessThan(1));
        }
      });
    });
  }

  test('静水书房平面书卡悬停保留原不透明填充', () {
    // ThemeData.hoverColor 半透明化后，平面卡改用显式常量，颜色不变。
    expect(AppTheme.flatCardHoverLight, const Color(0xFFEAE7F0));
    expect(AppTheme.flatCardHoverDark, const Color(0xFF302D3A));
    expect(AppTheme.flatCardHoverLight.a, 1.0);
    expect(AppTheme.flatCardHoverDark.a, 1.0);
  });
}
