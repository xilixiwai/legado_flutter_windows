import 'dart:ui';

import 'package:flutter/material.dart';
import '../../config/ui_appearance.dart';
import 'moon_theme.dart';

/// 用户目录参考图的局部银蓝材质，仅用于阅读器的目录/书签/搜索浮层。
/// 表面透出共享场景，前景按场景适配，不改变其他 Moon 页面的材质。
@immutable
class MoonReaderDrawerColors {
  const MoonReaderDrawerColors({
    required this.dark,
    this.darkInk = false,
    this.panelOpacity = UiAppearance.defaultPanelOpacity,
  });
  final bool dark;
  final bool darkInk;
  final double panelOpacity;
  Color _tone(int light, int night) => Color(dark ? night : light);

  // 只用于目录面板的局部底托，禁止用于正文或整页遮罩。
  List<Color> get _surface => MoonReaderSettingsColors(
    lightScene: darkInk,
    panelOpacity: panelOpacity,
  ).surface;
  Color get top => _surface.first;
  Color get bottom => _surface.last;
  static const double blurSigma = MoonReaderToolbarColors.blurSigma;
  Color get ink => darkInk ? const Color(0xFF19365D) : const Color(0xFFF8FAFF);
  Color get muted =>
      darkInk ? const Color(0xFF29496F) : const Color(0xFFF2F6FF);
  Color get edge => _tone(0xA1DCE8FF, 0x7CAFC8EC);
  Color get line => const Color(0x38D4E3FC);
  Color get selected => const Color(0x623C609B);
  Color get pillTop => const Color(0x704367A5);
  Color get pillBottom => const Color(0x52416399);
  Color get field => const Color(0x246F9CDA);
  Color get marker =>
      darkInk ? const Color(0xFF436FC5) : _tone(0xFFAAC8FF, 0xFF9ABBF5);
  Color get glow => const Color(0x59588FF7);
  Color get shadow => const Color(0x52132A4C);
  Color get highlightBackground => const Color(0xFFFFED9A);
  Color get highlightInk => const Color(0xFF28334B);
}

/// Moon阅读控件的MHS-GLASS-1材质；前景由所在场景单独解析。
abstract final class ReaderChromeColors {
  static const top = Color(0x425B7CB1);
  static const bottom = Color(0x245775A6);
  static const ink = Color(0xFFFFFFFF);
  static const muted = Color(0xFFD9E3F3);
  static const edge = MoonReaderSettingsColors.menuEdge;
  static const pillEdge = Color(0x40DBE8FF);
  static const pill = MoonReaderSettingsColors.idle;
  static const hover = MoonReaderSettingsColors.hover;
  static const pressed = MoonReaderSettingsColors.selectedHover;
  static const selected = MoonReaderSettingsColors.selected;
  static const selectedEdge = Color(0xFFB3C9FF);
  static const switchOn = Color(0xFF547DEC);
  static const switchOff = Color(0xFF47618C);
  static const menu = MoonReaderSettingsColors.menuSurface;
  static const disabledInk = Color(0xFFC0CDE1);
  static const disabled = Color(0x66142641);
  static const ttsDisabledEdge = Color(0x24DBE8FF);
  static const ttsPreparingInk = Color(0xFFE0E9FF);
  static const track = Color(0x4DC4D6FB);
  static const progress = Color(0xFFA7C2FF);
  static const thumbRing = Color(0xFF85A6FF);
  // 仅朗读设置使用的补充色；不改变既有工具栏／目录材质。
  static const ttsSettingsMuted = Color(0xFFDCE7FA);
  static const ttsSettingsLine = Color(0x3DDBE8FF);
  static const ttsSettingsWell = Color(0x3D142641);
  static const ttsSettingsMenu = MoonReaderSettingsColors.menuSurface;
  static const ttsSettingsMenuHover = MoonReaderSettingsColors.hover;
  static const ttsSettingsBarrier = Color(0x290A1426);
  static const ttsSettingsAlertBarrier = ttsSettingsBarrier;
  static const bookTop = Color(0xFF7898EE);
  static const bookBottom = Color(0xFF4467C5);
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [top, bottom],
  );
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

/// Only Moon Hidden Sea is selectable. The deprecated constants allow older
/// callers to compile while the preference reader silently rejects their IDs.
@immutable
final class AppVisualProfile {
  const AppVisualProfile._(this.name);

  final String name;

  static const moonHiddenSea = AppVisualProfile._('moonHiddenSea');
  @Deprecated('This profile was removed; use moonHiddenSea.')
  static const quietLibrary = AppVisualProfile._('quietLibrary');
  @Deprecated('This profile was removed; use moonHiddenSea.')
  static const precisionLibrary = AppVisualProfile._('precisionLibrary');
  @Deprecated('This profile was removed; use moonHiddenSea.')
  static const modernEditorial = AppVisualProfile._('modernEditorial');
  @Deprecated('This profile was removed; use moonHiddenSea.')
  static const liquid = AppVisualProfile._('liquid');
  @Deprecated('This profile was removed; use moonHiddenSea.')
  static const optical = AppVisualProfile._('optical');

  static const values = [moonHiddenSea];

  String get displayName => '月隐山海';
  String get description => '东方山海与银蓝玻璃；应用主题唯一，明暗可独立切换';
}

abstract final class AppTheme {
  static const defaultProfile = AppVisualProfile.moonHiddenSea;
  static const double navigationRailBreakpoint = 960;
  static const double extendedNavigationRailBreakpoint = 1180;

  static const Color flatCardHoverLight = Color(0xFFEAE7F0);
  static const Color flatCardHoverDark = Color(0xFF302D3A);

  static final Map<Brightness, ThemeData> _themeCache = {};

  static ThemeData light({AppVisualProfile profile = defaultProfile}) {
    // Keep the legacy argument for source compatibility; the app has one theme.
    return _cached(Brightness.light);
  }

  static ThemeData dark({AppVisualProfile profile = defaultProfile}) {
    // Keep the legacy argument for source compatibility; the app has one theme.
    return _cached(Brightness.dark);
  }

  static ThemeData _cached(Brightness brightness) {
    return _themeCache[brightness] ??= _build(brightness);
  }

  static ThemeData _build(Brightness brightness) {
    final theme = buildMoonTheme(brightness);
    return theme.copyWith(
      extensions: <ThemeExtension<dynamic>>[
        theme.extension<MoonThemeTokens>()!,
        _layoutTokens,
      ],
    );
  }

  static ({Color caption, Color text, Color border}) windowFrameColors(
    bool dark,
  ) {
    final theme = dark ? AppTheme.dark() : light();
    final caption = Color(dark ? 0xFF182C47 : 0xFF304C70);
    return (
      caption: caption,
      text: theme.colorScheme.onSurface,
      border: caption,
    );
  }

  static AppLayoutTokens layoutOf(BuildContext context) =>
      Theme.of(context).extension<AppLayoutTokens>() ?? _layoutTokens;

  static const AppLayoutTokens _layoutTokens = AppLayoutTokens(
    navigationWidth: MoonThemeTokens.navigationWidth,
    pagePadding: 24,
    bookGridGap: 24,
    bookCardRadius: MoonThemeTokens.panelRadius,
    controlRadius: MoonThemeTokens.controlRadius,
    dense: false,
  );
}
