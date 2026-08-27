import 'dart:ui';

import 'package:flutter/material.dart';

/// 可供候选界面复用的视觉配置。
enum AppVisualProfile { quietLibrary, precisionLibrary, modernEditorial }

extension AppVisualProfilePresentation on AppVisualProfile {
  String get displayName => switch (this) {
    AppVisualProfile.quietLibrary => '安静书房',
    AppVisualProfile.precisionLibrary => '紧凑工具',
    AppVisualProfile.modernEditorial => '编辑排版',
  };

  String get description => switch (this) {
    AppVisualProfile.quietLibrary => '均衡留白和清晰层级，适合长时间使用',
    AppVisualProfile.precisionLibrary => '减少间距并提高信息密度，适合书源与规则管理',
    AppVisualProfile.modernEditorial => '更明确的内容层级和柔和强调色',
  };
}

/// 非业务布局令牌。页面可以读取这些值，但不得据此改变业务状态。
@immutable
class AppLayoutTokens extends ThemeExtension<AppLayoutTokens> {
  const AppLayoutTokens({
    required this.navigationWidth,
    required this.pagePadding,
    required this.bookGridGap,
    required this.bookCardRadius,
    required this.controlRadius,
    required this.dense,
  });

  final double navigationWidth;
  final double pagePadding;
  final double bookGridGap;
  final double bookCardRadius;
  final double controlRadius;
  final bool dense;

  @override
  AppLayoutTokens copyWith({
    double? navigationWidth,
    double? pagePadding,
    double? bookGridGap,
    double? bookCardRadius,
    double? controlRadius,
    bool? dense,
  }) {
    return AppLayoutTokens(
      navigationWidth: navigationWidth ?? this.navigationWidth,
      pagePadding: pagePadding ?? this.pagePadding,
      bookGridGap: bookGridGap ?? this.bookGridGap,
      bookCardRadius: bookCardRadius ?? this.bookCardRadius,
      controlRadius: controlRadius ?? this.controlRadius,
      dense: dense ?? this.dense,
    );
  }

  @override
  AppLayoutTokens lerp(covariant AppLayoutTokens? other, double t) {
    if (other == null) return this;
    return AppLayoutTokens(
      navigationWidth: lerpDouble(navigationWidth, other.navigationWidth, t)!,
      pagePadding: lerpDouble(pagePadding, other.pagePadding, t)!,
      bookGridGap: lerpDouble(bookGridGap, other.bookGridGap, t)!,
      bookCardRadius: lerpDouble(bookCardRadius, other.bookCardRadius, t)!,
      controlRadius: lerpDouble(controlRadius, other.controlRadius, t)!,
      dense: t < 0.5 ? dense : other.dense,
    );
  }
}

abstract final class AppTheme {
  static const double navigationRailBreakpoint = 960;
  static const double extendedNavigationRailBreakpoint = 1180;

  static const defaultProfile = AppVisualProfile.quietLibrary;

  static AppLayoutTokens layoutOf(BuildContext context) {
    return Theme.of(context).extension<AppLayoutTokens>() ??
        _layoutTokens(defaultProfile);
  }

  /// 每套外观的成品主题。`ColorScheme.fromSeed` 要跑一遍 Material 3 的
  /// 色调板推导，而 MaterialApp 每次重建都会取一次 light 和一次 dark；
  /// ReadConfigProvider 的任何通知（改字号、行距、夜间模式……）都会触发重建，
  /// 所以不缓存的话这份纯函数计算会被反复重做。
  ///
  /// 键只有 (profile, brightness)，输出不依赖任何运行时状态，缓存条目上限
  /// 是外观数 × 2，不会无限增长。
  static final Map<(AppVisualProfile, Brightness), ThemeData> _themeCache = {};

  static ThemeData light({AppVisualProfile profile = defaultProfile}) {
    return _cached(profile, Brightness.light);
  }

  static ThemeData dark({AppVisualProfile profile = defaultProfile}) {
    return _cached(profile, Brightness.dark);
  }

  static ThemeData _cached(AppVisualProfile profile, Brightness brightness) {
    return _themeCache[(profile, brightness)] ??= _build(brightness, profile);
  }

  static ThemeData _build(Brightness brightness, AppVisualProfile profile) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: profileSeedColor(profile),
      brightness: brightness,
    );

    return ThemeData(
      colorScheme: colorScheme,
      useMaterial3: true,
      extensions: <ThemeExtension<dynamic>>[_layoutTokens(profile)],
    );
  }

  static Color profileSeedColor(AppVisualProfile profile) {
    return switch (profile) {
      // 默认值保持现有主题输出，先建立底座再逐页评审视觉变化。
      AppVisualProfile.quietLibrary => Colors.blue,
      AppVisualProfile.precisionLibrary => const Color(0xFF28577A),
      AppVisualProfile.modernEditorial => const Color(0xFF6B455D),
    };
  }

  static AppLayoutTokens _layoutTokens(AppVisualProfile profile) {
    return switch (profile) {
      AppVisualProfile.quietLibrary => const AppLayoutTokens(
        navigationWidth: 148,
        pagePadding: 20,
        bookGridGap: 14,
        bookCardRadius: 6,
        controlRadius: 6,
        dense: false,
      ),
      AppVisualProfile.precisionLibrary => const AppLayoutTokens(
        navigationWidth: 58,
        pagePadding: 16,
        bookGridGap: 8,
        bookCardRadius: 4,
        controlRadius: 4,
        dense: true,
      ),
      AppVisualProfile.modernEditorial => const AppLayoutTokens(
        navigationWidth: 118,
        pagePadding: 24,
        bookGridGap: 18,
        bookCardRadius: 6,
        controlRadius: 6,
        dense: false,
      ),
    };
  }
}
