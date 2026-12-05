import 'dart:ui';

import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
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

/// 光汐 V1 共享视觉令牌；样板和正式可选主题使用同一份材质。
/// 文字只与环境合成，封面不参与信息区的颜色混合。
@immutable
class LiquidStudyColors extends ThemeExtension<LiquidStudyColors> {
  const LiquidStudyColors(this.dark);
  final bool dark;
  static LiquidStudyColors of(BuildContext context) =>
      LiquidStudyColors(Theme.of(context).brightness == Brightness.dark);
  Color tone(int light, int night) => Color(dark ? night : light);
  Color get ink => tone(0xFF14354A, 0xFFE8F5FB);
  Color get muted => tone(0xFF425E70, 0xFFB0CCD9);
  Color get accent => tone(0xFF086481, 0xFF87E3EE);
  Color get onAccent => tone(0xFFFFFFFF, 0xFF082B3A);
  Color get canvas => tone(0xFFC1D8E7, 0xFF0A1A29);
  Color get light => tone(0xFFF7FCFF, 0xFFB8F3FF);
  Color get depth => tone(0xFF3E789A, 0xFF020B15);
  Color get glassTop => tone(0xA6FFFFFF, 0xB330546B);
  Color get glassBottom => tone(0x35E9F7FF, 0x6034526C);
  Color get information => tone(0x70F1F8FC, 0x70253F56);
  Color get selected => tone(0xC9E6F7FF, 0xC01D5269);
  Color get rimLight => tone(0xF2FFFFFF, 0xA5CAEDFF);
  Color get rimShade => tone(0x28517B95, 0x2042B6D8);
  Color get shadow => tone(0x2A2A607E, 0x65000613);
  Color get well => tone(0x707DADC6, 0x5A061726);
  // Business forms sit inside lighter glass panels than the V1 bookshelf well.
  // Keep the approved bookshelf well intact and let these fields show the light.
  Color get businessFieldFill => tone(0x79F7FCFF, 0x5A061726);
  Color get track => tone(0x30638AA3, 0x354E91AD);

  @override
  LiquidStudyColors copyWith({bool? dark}) =>
      LiquidStudyColors(dark ?? this.dark);
  @override
  LiquidStudyColors lerp(covariant LiquidStudyColors? other, double t) =>
      other == null || t < .5 ? this : other;

  ThemeData get theme {
    final base = dark
        ? AppTheme.dark(profile: AppVisualProfile.liquid)
        : AppTheme.light(profile: AppVisualProfile.liquid);
    final scheme = base.colorScheme.copyWith(
      primary: accent,
      onPrimary: onAccent,
      onSurface: ink,
      onSurfaceVariant: muted,
      surface: tone(0xFFF0F7FB, 0xFF152C3E),
      surfaceContainer: tone(0xFFE7F2F8, 0xFF1B3549),
      outlineVariant: track,
    );
    return base.copyWith(
      colorScheme: scheme,
      extensions: <ThemeExtension<dynamic>>[
        this,
        AppTheme._layoutTokens(AppVisualProfile.optical),
      ],
      scaffoldBackgroundColor: Colors.transparent,
      textTheme: base.textTheme.apply(
        fontFamily: 'Segoe UI',
        fontFamilyFallback: const ['Microsoft YaHei UI'],
        bodyColor: ink,
        displayColor: ink,
      ),
      tooltipTheme: base.tooltipTheme.copyWith(
        waitDuration: const Duration(milliseconds: 700),
      ),
    );
  }
}

/// 可供候选界面复用的视觉配置。
///
/// [quietLibrary] 是已认可的「静水书房 B」方案，也是缺省与回退目标；
/// [liquid] 是独立的「流光 Liquid」主题，拥有自己的视觉规范。
enum AppVisualProfile {
  quietLibrary,
  precisionLibrary,
  modernEditorial,
  liquid,
  optical,
  moonHiddenSea,
}

extension AppVisualProfilePresentation on AppVisualProfile {
  String get displayName => switch (this) {
    AppVisualProfile.quietLibrary => '静水书房',
    AppVisualProfile.precisionLibrary => '紧凑工具',
    AppVisualProfile.modernEditorial => '编辑排版',
    AppVisualProfile.liquid => '流光 Liquid',
    AppVisualProfile.optical => '光汐',
    AppVisualProfile.moonHiddenSea => '月隐山海',
  };

  String get description => switch (this) {
    AppVisualProfile.quietLibrary => '均衡留白和清晰层级，适合长时间使用',
    AppVisualProfile.precisionLibrary => '减少间距并提高信息密度，适合书源与规则管理',
    AppVisualProfile.modernEditorial => '更明确的内容层级和柔和强调色',
    AppVisualProfile.liquid => '清凉水色与层叠玻璃表面，柔和液态质感，保持信息密度',
    AppVisualProfile.optical => 'V1 水光背景、悬浮导航与独立玻璃书卡',
    AppVisualProfile.moonHiddenSea => '东方山海与银蓝玻璃；切入时带入同图阅读背景，之后可独立调整',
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

/// Liquid 专属表面材质令牌：半透明玻璃面、受光高光、边缘亮暗对与阴影。
/// 只有 Liquid 主题会注入；静水书房 B 等外观取不到（null），走原有不透明平面。
class AppLiquidTokens extends ThemeExtension<AppLiquidTokens> {
  const AppLiquidTokens({
    required this.cardFill,
    required this.cardHoverFill,
    required this.cardSelectedTint,
    required this.cardTopHighlight,
    required this.cardTopEdgeLine,
    required this.cardEdge,
    required this.cardLeftEdge,
    required this.cardRightEdge,
    required this.cardBottomInnerShadow,
    required this.searchWellFill,
    required this.searchWellBorder,
    required this.searchWellLip,
    required this.searchWellInnerShadow,
    required this.searchHint,
    required this.chipIdleFill,
    required this.chipIdleBorder,
    required this.chipSelectedFill,
    required this.barFill,
    required this.barTopEdge,
    required this.cardShadows,
    required this.cardShadowsHover,
  });

  final Color cardFill;
  final Color cardHoverFill;
  final Color cardSelectedTint;
  final Color cardTopHighlight;
  final Color cardTopEdgeLine;
  final Color cardEdge;
  final Color cardLeftEdge;
  final Color cardRightEdge;
  final Color cardBottomInnerShadow;
  final Color searchWellFill;
  final Color searchWellBorder;
  final Color searchWellLip;
  final Color searchWellInnerShadow;
  final Color searchHint;
  final Color chipIdleFill;
  final Color chipIdleBorder;
  final Color chipSelectedFill;
  final Color barFill;
  final Color barTopEdge;
  final List<BoxShadow> cardShadows;
  final List<BoxShadow> cardShadowsHover;

  @override
  AppLiquidTokens copyWith({
    Color? cardFill,
    Color? cardHoverFill,
    Color? cardSelectedTint,
    Color? cardTopHighlight,
    Color? cardTopEdgeLine,
    Color? cardEdge,
    Color? cardLeftEdge,
    Color? cardRightEdge,
    Color? cardBottomInnerShadow,
    Color? searchWellFill,
    Color? searchWellBorder,
    Color? searchWellLip,
    Color? searchWellInnerShadow,
    Color? searchHint,
    Color? chipIdleFill,
    Color? chipIdleBorder,
    Color? chipSelectedFill,
    Color? barFill,
    Color? barTopEdge,
    List<BoxShadow>? cardShadows,
    List<BoxShadow>? cardShadowsHover,
  }) {
    return AppLiquidTokens(
      cardFill: cardFill ?? this.cardFill,
      cardHoverFill: cardHoverFill ?? this.cardHoverFill,
      cardSelectedTint: cardSelectedTint ?? this.cardSelectedTint,
      cardTopHighlight: cardTopHighlight ?? this.cardTopHighlight,
      cardTopEdgeLine: cardTopEdgeLine ?? this.cardTopEdgeLine,
      cardEdge: cardEdge ?? this.cardEdge,
      cardLeftEdge: cardLeftEdge ?? this.cardLeftEdge,
      cardRightEdge: cardRightEdge ?? this.cardRightEdge,
      cardBottomInnerShadow:
          cardBottomInnerShadow ?? this.cardBottomInnerShadow,
      searchWellFill: searchWellFill ?? this.searchWellFill,
      searchWellBorder: searchWellBorder ?? this.searchWellBorder,
      searchWellLip: searchWellLip ?? this.searchWellLip,
      searchWellInnerShadow:
          searchWellInnerShadow ?? this.searchWellInnerShadow,
      searchHint: searchHint ?? this.searchHint,
      chipIdleFill: chipIdleFill ?? this.chipIdleFill,
      chipIdleBorder: chipIdleBorder ?? this.chipIdleBorder,
      chipSelectedFill: chipSelectedFill ?? this.chipSelectedFill,
      barFill: barFill ?? this.barFill,
      barTopEdge: barTopEdge ?? this.barTopEdge,
      cardShadows: cardShadows ?? this.cardShadows,
      cardShadowsHover: cardShadowsHover ?? this.cardShadowsHover,
    );
  }

  @override
  AppLiquidTokens lerp(covariant AppLiquidTokens? other, double t) {
    if (other == null) return this;
    Color cl(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppLiquidTokens(
      cardFill: cl(cardFill, other.cardFill),
      cardHoverFill: cl(cardHoverFill, other.cardHoverFill),
      cardSelectedTint: cl(cardSelectedTint, other.cardSelectedTint),
      cardTopHighlight: cl(cardTopHighlight, other.cardTopHighlight),
      cardTopEdgeLine: cl(cardTopEdgeLine, other.cardTopEdgeLine),
      cardEdge: cl(cardEdge, other.cardEdge),
      cardLeftEdge: cl(cardLeftEdge, other.cardLeftEdge),
      cardRightEdge: cl(cardRightEdge, other.cardRightEdge),
      cardBottomInnerShadow: cl(
        cardBottomInnerShadow,
        other.cardBottomInnerShadow,
      ),
      searchWellFill: cl(searchWellFill, other.searchWellFill),
      searchWellBorder: cl(searchWellBorder, other.searchWellBorder),
      searchWellLip: cl(searchWellLip, other.searchWellLip),
      searchWellInnerShadow: cl(
        searchWellInnerShadow,
        other.searchWellInnerShadow,
      ),
      searchHint: cl(searchHint, other.searchHint),
      chipIdleFill: cl(chipIdleFill, other.chipIdleFill),
      chipIdleBorder: cl(chipIdleBorder, other.chipIdleBorder),
      chipSelectedFill: cl(chipSelectedFill, other.chipSelectedFill),
      barFill: cl(barFill, other.barFill),
      barTopEdge: cl(barTopEdge, other.barTopEdge),
      cardShadows: t < 0.5 ? cardShadows : other.cardShadows,
      cardShadowsHover: t < 0.5 ? cardShadowsHover : other.cardShadowsHover,
    );
  }
}

abstract final class AppTheme {
  /// Solid native frame colors complement the shell's static background.
  /// DWM owns caption buttons and interaction; it cannot render Flutter glass.
  static ({Color caption, Color text, Color border}) windowFrameColors(
    AppVisualProfile profile,
    bool dark,
  ) {
    final theme = dark
        ? AppTheme.dark(profile: profile)
        : light(profile: profile);
    final caption = switch (profile) {
      AppVisualProfile.optical => Color(dark ? 0xFF172E42 : 0xFFDAE9F2),
      AppVisualProfile.liquid => Color(dark ? 0xFF0B141A : 0xFFE6F1F5),
      AppVisualProfile.moonHiddenSea => Color(dark ? 0xFF182C47 : 0xFF304C70),
      _ => theme.scaffoldBackgroundColor,
    };
    return (
      caption: caption,
      text: theme.colorScheme.onSurface,
      border: caption,
    );
  }

  static const double navigationRailBreakpoint = 960;
  static const double extendedNavigationRailBreakpoint = 1180;

  static const defaultProfile = AppVisualProfile.quietLibrary;

  /// 静水书房平面书卡的整卡悬停填充。原实现取 ThemeData.hoverColor，
  /// 但该值已对齐 M3 半透明状态层（onSurface 4%），半透明会让底色透过
  /// 卡面；书卡仍是平面不透明设计，故显式保留原不透明悬停色。
  static const Color flatCardHoverLight = Color(0xFFEAE7F0);
  static const Color flatCardHoverDark = Color(0xFF302D3A);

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
    if (profile == AppVisualProfile.moonHiddenSea) {
      final theme = buildMoonTheme(brightness);
      return theme.copyWith(
        extensions: <ThemeExtension<dynamic>>[
          theme.extension<MoonThemeTokens>()!,
          _layoutTokens(profile),
        ],
      );
    }
    if (profile == AppVisualProfile.optical) {
      final c = LiquidStudyColors(brightness == Brightness.dark);
      // Routed pages keep a solid canvas; only MainPage exposes the V1 light field.
      return c.theme.copyWith(
        scaffoldBackgroundColor: c.tone(0xFFF0F7FB, 0xFF152C3E),
      );
    }
    if (profile == AppVisualProfile.quietLibrary) {
      return _quietLibrary(brightness, profile);
    }
    if (profile == AppVisualProfile.liquid) {
      return _liquid(brightness, profile);
    }
    final colorScheme = ColorScheme.fromSeed(
      seedColor: profileSeedColor(profile),
      brightness: brightness,
    );

    final base = ThemeData(colorScheme: colorScheme, useMaterial3: true);
    return base.copyWith(
      navigationRailTheme: NavigationRailThemeData(
        selectedLabelTextStyle: base.textTheme.labelMedium!.copyWith(
          color: colorScheme.onSecondaryContainer,
        ),
        unselectedLabelTextStyle: base.textTheme.labelMedium!.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[_layoutTokens(profile)],
    );
  }

  /// B 方案的实色表面；正文 Painter 仍只读取 ReadConfig。
  static ThemeData _quietLibrary(
    Brightness brightness,
    AppVisualProfile profile,
  ) {
    final dark = brightness == Brightness.dark;
    Color tone(int light, int night) => Color(dark ? night : light);
    final canvas = tone(0xFFF1F0ED, 0xFF141319);
    final navigation = tone(0xFFEAE8E4, 0xFF19171F);
    final surface = tone(0xFFFCFBF9, 0xFF211F28);
    final raised = tone(0xFFF4F2F8, 0xFF2A2733);
    final primary = tone(0xFF2457D4, 0xFF9BB6FF);
    final text = tone(0xFF24212B, 0xFFE8E5EC);
    final muted = tone(0xFF655E6C, 0xFFB5AFBE);
    final outline = tone(0xFF827B8B, 0xFF8D849D);
    final divider = tone(0xFFD9D7D1, 0xFF413B4B);
    final selected = tone(0xFFE3EAFF, 0xFF283554);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: brightness,
        ).copyWith(
          primary: primary,
          onPrimary: tone(0xFFFFFFFF, 0xFF142346),
          primaryContainer: selected,
          onPrimaryContainer: primary,
          secondary: primary,
          onSecondary: tone(0xFFFFFFFF, 0xFF142346),
          secondaryContainer: selected,
          onSecondaryContainer: primary,
          tertiary: muted,
          onTertiary: surface,
          tertiaryContainer: raised,
          onTertiaryContainer: text,
          surface: surface,
          onSurface: text,
          onSurfaceVariant: muted,
          surfaceDim: canvas,
          surfaceBright: surface,
          surfaceContainerLowest: canvas,
          surfaceContainerLow: navigation,
          surfaceContainer: surface,
          surfaceContainerHigh: raised,
          surfaceContainerHighest: raised,
          outline: outline,
          outlineVariant: divider,
          error: tone(0xFFAD3540, 0xFFFFB1B8),
          onError: tone(0xFFFFFFFF, 0xFF46272F),
          errorContainer: tone(0xFFFBE9EB, 0xFF46272F),
          onErrorContainer: tone(0xFFAD3540, 0xFFFFB1B8),
          inverseSurface: text,
          onInverseSurface: surface,
          surfaceTint: Colors.transparent,
        );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
    );
    final menuShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      side: BorderSide(color: divider),
    );
    Color enabledColor(Set<WidgetState> states, Color color) =>
        states.contains(WidgetState.disabled)
        ? color.withValues(alpha: .6)
        : color;
    WidgetStateProperty<Color?> ink({bool filled = false}) =>
        WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return Colors.transparent;
          if (states.contains(WidgetState.pressed)) {
            return filled
                ? scheme.onPrimary.withValues(alpha: .14)
                : scheme.onSurface.withValues(alpha: .10);
          }
          if (states.contains(WidgetState.hovered)) {
            return filled
                ? scheme.onPrimary.withValues(alpha: .08)
                : scheme.onSurface.withValues(alpha: .08);
          }
          if (states.contains(WidgetState.focused)) {
            return filled
                ? scheme.onPrimary.withValues(alpha: .14)
                : scheme.onSurface.withValues(alpha: .10);
          }
          return null;
        });
    final focusSide = WidgetStateProperty.resolveWith<BorderSide?>(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(color: primary, width: 2)
          : const BorderSide(color: Colors.transparent, width: 2),
    );
    final button = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(34, 34)),
      shape: WidgetStatePropertyAll(controlShape),
      side: focusSide,
      textStyle: WidgetStatePropertyAll(
        base.textTheme.bodyMedium!.copyWith(
          fontSize: AppFontSize.body,
          fontWeight: FontWeight.w600,
        ),
      ),
      overlayColor: ink(),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? muted.withValues(alpha: .6)
            : primary,
      ),
    );
    final filledButton = button.copyWith(
      overlayColor: ink(filled: true),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? muted.withValues(alpha: .6)
            : scheme.onPrimary,
      ),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? raised : primary,
      ),
    );
    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: color, width: width),
        );
    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      canvasColor: surface,
      // M3 标准半透明状态层：悬停 4%、按下高亮/焦点 12%（对齐 vanilla 默认）。
      hoverColor: scheme.onSurface.withValues(alpha: .04),
      highlightColor: scheme.onSurface.withValues(alpha: .12),
      focusColor: scheme.onSurface.withValues(alpha: .12),
      disabledColor: muted.withValues(alpha: .6),
      dividerColor: divider,
      textTheme: base.textTheme.copyWith(
        titleLarge: base.textTheme.titleLarge!.copyWith(
          fontSize: AppFontSize.pageTitle,
          height: 1.4,
          fontWeight: FontWeight.w600,
          color: text,
        ),
        titleMedium: base.textTheme.titleMedium!.copyWith(
          fontSize: AppFontSize.body,
          fontWeight: FontWeight.w600,
          color: text,
        ),
        bodyMedium: base.textTheme.bodyMedium!.copyWith(
          fontSize: AppFontSize.body,
          color: text,
        ),
        bodySmall: base.textTheme.bodySmall!.copyWith(
          fontSize: AppFontSize.small,
          color: muted,
        ),
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: canvas,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: base.textTheme.bodyMedium!.copyWith(
          fontSize: AppFontSize.pageTitle,
          fontWeight: FontWeight.w600,
          color: text,
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: navigation,
        elevation: 0,
        useIndicator: true,
        indicatorColor: selected,
        indicatorShape: menuShape,
        selectedIconTheme: IconThemeData(color: primary, size: 24),
        unselectedIconTheme: IconThemeData(color: muted, size: 24),
        selectedLabelTextStyle: base.textTheme.bodyMedium!.copyWith(
          color: primary,
          fontSize: AppFontSize.body,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelTextStyle: base.textTheme.bodyMedium!.copyWith(
          color: muted,
          fontSize: AppFontSize.body,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navigation,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        indicatorColor: selected,
        indicatorShape: menuShape,
        overlayColor: ink(),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? primary : muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => base.textTheme.bodyMedium!.copyWith(
            color: s.contains(WidgetState.selected) ? primary : muted,
            fontSize: AppFontSize.small,
          ),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: controlShape.copyWith(side: BorderSide(color: divider)),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        hintStyle: base.textTheme.bodyMedium!.copyWith(color: muted),
        border: inputBorder(outline),
        enabledBorder: inputBorder(outline),
        disabledBorder: inputBorder(outline.withValues(alpha: .6)),
        focusedBorder: inputBorder(primary, 2),
        errorBorder: inputBorder(scheme.error),
        focusedErrorBorder: inputBorder(scheme.error, 2),
      ),
      textButtonTheme: TextButtonThemeData(style: button),
      filledButtonTheme: FilledButtonThemeData(style: filledButton),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: filledButton.copyWith(
          elevation: const WidgetStatePropertyAll(0),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: button.copyWith(
          side: WidgetStateProperty.resolveWith(
            (s) => BorderSide(
              color: s.contains(WidgetState.focused) ? primary : outline,
              width: s.contains(WidgetState.focused) ? 2 : 1,
            ),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(34, 34)),
          shape: WidgetStatePropertyAll(controlShape),
          side: focusSide,
          overlayColor: ink(),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled)
                ? muted.withValues(alpha: .6)
                : text,
          ),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
        side: WidgetStateBorderSide.resolveWith(
          (s) => BorderSide(color: enabledColor(s, outline)),
        ),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? enabledColor(s, primary)
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(scheme.onPrimary),
        overlayColor: ink(),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => enabledColor(
            s,
            s.contains(WidgetState.selected) ? scheme.onPrimary : outline,
          ),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => enabledColor(
            s,
            s.contains(WidgetState.selected) ? primary : raised,
          ),
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => enabledColor(
            s,
            s.contains(WidgetState.selected) ? primary : outline,
          ),
        ),
        overlayColor: ink(),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => enabledColor(
            s,
            s.contains(WidgetState.selected) ? primary : outline,
          ),
        ),
        overlayColor: ink(),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: surface,
        selectedColor: selected,
        secondarySelectedColor: selected,
        side: BorderSide(color: divider),
        shape: controlShape,
        showCheckmark: false,
      ),
      listTileTheme: ListTileThemeData(
        textColor: text,
        iconColor: muted,
        selectedColor: primary,
        selectedTileColor: selected,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: Colors.black.withValues(alpha: dark ? .33 : .125),
        barrierColor: tone(
          0xFF141319,
          0xFF060609,
        ).withValues(alpha: dark ? .6 : .4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: divider),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.lg),
          ),
          side: BorderSide(color: divider),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: menuShape,
        elevation: 8,
        textStyle: base.textTheme.bodyMedium!.copyWith(
          color: text,
          fontSize: AppFontSize.body,
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(menuShape),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(8),
        radius: const Radius.circular(4),
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.dragged) ? primary : outline,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: text,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        textStyle: base.textTheme.bodyMedium!.copyWith(
          color: surface,
          fontSize: AppFontSize.small,
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[_layoutTokens(profile)],
    );
  }

  /// Liquid「流光」主题：独立于静水书房 B 的水色视觉。
  ///
  /// 设计语言：清凉水色层叠表面（水底 canvas → 玻璃导航 → 磨砂内容面 →
  /// 抬升 raised），水青色主操作，更高的液态圆角；导航、卡片、输入、
  /// 按钮、弹窗与菜单共用同一套材质。所有文字承载面保持不透明，
  /// 不使用 BackdropFilter 模糊或持续动画，保证密集列表可读与绘制成本可控。
  /// 正文 Painter 仍只读取 ReadConfig，不受本主题影响。
  static ThemeData _liquid(Brightness brightness, AppVisualProfile profile) {
    final dark = brightness == Brightness.dark;
    Color tone(int light, int night) => Color(dark ? night : light);
    final canvas = tone(0xFFE4EBEF, 0xFF0D1519);
    final navigation = tone(0xFFEBF1F4, 0xFF122028);
    final surface = tone(0xFFF5F9FB, 0xFF17242B);
    final raised = tone(0xFFE9F1F5, 0xFF1F2F37);
    final primary = tone(0xFF0B6E8F, 0xFF62C9DE);
    final text = tone(0xFF14262F, 0xFFDCE8ED);
    final muted = tone(0xFF4E6573, 0xFF9FB4BF);
    final outline = tone(0xFF52697A, 0xFF7E97A6);
    final divider = tone(0xFFC9D9E0, 0xFF2C404B);
    final selected = tone(0xFFD6EBF2, 0xFF103A46);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: brightness,
        ).copyWith(
          primary: primary,
          onPrimary: tone(0xFFFFFFFF, 0xFF062630),
          primaryContainer: selected,
          onPrimaryContainer: tone(0xFF0A4E66, 0xFFA9DFEC),
          secondary: primary,
          onSecondary: tone(0xFFFFFFFF, 0xFF062630),
          secondaryContainer: selected,
          onSecondaryContainer: tone(0xFF0A4E66, 0xFFA9DFEC),
          tertiary: muted,
          onTertiary: surface,
          tertiaryContainer: raised,
          onTertiaryContainer: text,
          surface: surface,
          onSurface: text,
          onSurfaceVariant: muted,
          surfaceDim: canvas,
          surfaceBright: surface,
          surfaceContainerLowest: canvas,
          surfaceContainerLow: navigation,
          surfaceContainer: surface,
          surfaceContainerHigh: raised,
          surfaceContainerHighest: raised,
          outline: outline,
          outlineVariant: divider,
          error: tone(0xFFB3413F, 0xFFF5A29C),
          onError: tone(0xFFFFFFFF, 0xFF4A1F1D),
          errorContainer: tone(0xFFFAE7E6, 0xFF54221F),
          onErrorContainer: tone(0xFF8C2F2D, 0xFFF5A29C),
          inverseSurface: text,
          onInverseSurface: surface,
          surfaceTint: Colors.transparent,
        );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
    );
    final menuShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: divider),
    );
    Color enabledColor(Set<WidgetState> states, Color color) =>
        states.contains(WidgetState.disabled)
        ? color.withValues(alpha: .6)
        : color;
    WidgetStateProperty<Color?> ink({bool filled = false}) =>
        WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return Colors.transparent;
          if (states.contains(WidgetState.pressed)) {
            return filled
                ? scheme.onPrimary.withValues(alpha: .14)
                : scheme.onSurface.withValues(alpha: .10);
          }
          if (states.contains(WidgetState.hovered)) {
            return filled
                ? scheme.onPrimary.withValues(alpha: .08)
                : scheme.onSurface.withValues(alpha: .08);
          }
          if (states.contains(WidgetState.focused)) {
            return filled
                ? scheme.onPrimary.withValues(alpha: .14)
                : scheme.onSurface.withValues(alpha: .10);
          }
          return null;
        });
    final focusSide = WidgetStateProperty.resolveWith<BorderSide?>(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(color: primary, width: 2)
          : const BorderSide(color: Colors.transparent, width: 2),
    );
    final button = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(34, 34)),
      shape: WidgetStatePropertyAll(controlShape),
      side: focusSide,
      textStyle: WidgetStatePropertyAll(
        base.textTheme.bodyMedium!.copyWith(
          fontSize: AppFontSize.body,
          fontWeight: FontWeight.w600,
        ),
      ),
      overlayColor: ink(),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? muted.withValues(alpha: .6)
            : primary,
      ),
    );
    final filledButton = button.copyWith(
      overlayColor: ink(filled: true),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? muted.withValues(alpha: .6)
            : scheme.onPrimary,
      ),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? raised : primary,
      ),
    );
    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: color, width: width),
        );
    // Liquid 表面材质（「浮光玻璃」样板已验收参数，1.0.96 第一批）：
    // 半透明玻璃面 + 全卡受光膜 + 三向棱边 + 底部内影 + 双层阴影；
    // 叠加在结构化水光背景（LiquidBackdropPainter）上产生透光层次。
    final liquidTokens = AppLiquidTokens(
      cardFill: dark
          ? const Color(0xFF16323E).withValues(alpha: .58)
          : Colors.white.withValues(alpha: .40),
      cardHoverFill: dark
          ? const Color(0xFF1A4150).withValues(alpha: .66)
          : Colors.white.withValues(alpha: .58),
      cardSelectedTint: primary.withValues(alpha: dark ? .20 : .17),
      cardTopHighlight: Colors.white.withValues(alpha: dark ? .10 : .26),
      cardTopEdgeLine: dark
          ? const Color(0xFFB9E5F0).withValues(alpha: .32)
          : Colors.white.withValues(alpha: .90),
      cardEdge: dark
          ? const Color(0xFF43707F).withValues(alpha: .55)
          : const Color(0xFF62879B).withValues(alpha: .45),
      cardLeftEdge: dark
          ? const Color(0xFF8FC9DB).withValues(alpha: .12)
          : Colors.white.withValues(alpha: .28),
      cardRightEdge: dark
          ? Colors.black.withValues(alpha: .22)
          : const Color(0xFF3F6275).withValues(alpha: .18),
      cardBottomInnerShadow: Colors.black.withValues(alpha: dark ? .30 : .07),
      searchWellFill: dark
          ? const Color(0xFF07161E).withValues(alpha: .55)
          : const Color(0xFF7FA2B3).withValues(alpha: .16),
      searchWellBorder: dark
          ? const Color(0xFF2C4E5E).withValues(alpha: .55)
          : const Color(0xFF62879B).withValues(alpha: .35),
      searchWellLip: dark
          ? primary.withValues(alpha: .16)
          : Colors.white.withValues(alpha: .60),
      searchWellInnerShadow: Colors.black.withValues(alpha: dark ? .30 : .10),
      searchHint: dark ? const Color(0xFF7E99A8) : const Color(0xFF3E5866),
      chipIdleFill: dark
          ? const Color(0xFF12303C).withValues(alpha: .50)
          : Colors.white.withValues(alpha: .30),
      chipIdleBorder: dark
          ? const Color(0xFF3E6577).withValues(alpha: .50)
          : const Color(0xFF62879B).withValues(alpha: .38),
      chipSelectedFill: dark
          ? const Color(0xFF17414F).withValues(alpha: .90)
          : Colors.white.withValues(alpha: .82),
      barFill: dark
          ? const Color(0xFF0F1B22).withValues(alpha: .62)
          : Colors.white.withValues(alpha: .52),
      barTopEdge: Colors.white.withValues(alpha: dark ? .16 : .75),
      cardShadows: [
        BoxShadow(
          color: Colors.black.withValues(alpha: dark ? .30 : .07),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: dark ? .45 : .13),
          blurRadius: 22,
          offset: const Offset(0, 7),
        ),
      ],
      cardShadowsHover: [
        BoxShadow(
          color: Colors.black.withValues(alpha: dark ? .30 : .07),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: dark ? .45 : .13),
          blurRadius: 26,
          offset: const Offset(0, 9),
        ),
      ],
    );
    // 导航悬停洗色：半透明 primary，悬停不再以不透明胶囊盖住选中指示器。
    final navWash = WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.pressed)) {
        return primary.withValues(alpha: .16);
      }
      if (states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.focused)) {
        return primary.withValues(alpha: .08);
      }
      return Colors.transparent;
    });
    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      canvasColor: surface,
      // M3 标准半透明状态层：悬停 4%、按下高亮/焦点 12%（对齐 vanilla 默认）。
      hoverColor: scheme.onSurface.withValues(alpha: .04),
      highlightColor: scheme.onSurface.withValues(alpha: .12),
      focusColor: scheme.onSurface.withValues(alpha: .12),
      disabledColor: muted.withValues(alpha: .6),
      dividerColor: divider,
      textTheme: base.textTheme.copyWith(
        titleLarge: base.textTheme.titleLarge!.copyWith(
          fontSize: AppFontSize.pageTitle,
          height: 1.4,
          fontWeight: FontWeight.w600,
          color: text,
        ),
        titleMedium: base.textTheme.titleMedium!.copyWith(
          fontSize: AppFontSize.body,
          fontWeight: FontWeight.w600,
          color: text,
        ),
        bodyMedium: base.textTheme.bodyMedium!.copyWith(
          fontSize: AppFontSize.body,
          color: text,
        ),
        bodySmall: base.textTheme.bodySmall!.copyWith(
          fontSize: AppFontSize.small,
          color: muted,
        ),
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: canvas,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: base.textTheme.bodyMedium!.copyWith(
          fontSize: AppFontSize.pageTitle,
          fontWeight: FontWeight.w600,
          color: text,
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: liquidTokens.barFill,
        elevation: 0,
        useIndicator: true,
        indicatorColor: selected,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        selectedIconTheme: IconThemeData(color: primary, size: 24),
        unselectedIconTheme: IconThemeData(color: muted, size: 24),
        selectedLabelTextStyle: base.textTheme.bodyMedium!.copyWith(
          color: primary,
          fontSize: AppFontSize.body,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelTextStyle: base.textTheme.bodyMedium!.copyWith(
          color: muted,
          fontSize: AppFontSize.body,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: liquidTokens.barFill,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        indicatorColor: selected,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        overlayColor: navWash,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? primary : muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => base.textTheme.bodyMedium!.copyWith(
            color: s.contains(WidgetState.selected) ? primary : muted,
            fontSize: AppFontSize.small,
          ),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            _layoutTokens(profile).bookCardRadius,
          ),
          side: BorderSide(color: divider),
        ),
        margin: const EdgeInsets.all(4),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        hintStyle: base.textTheme.bodyMedium!.copyWith(color: muted),
        border: inputBorder(outline),
        enabledBorder: inputBorder(outline),
        disabledBorder: inputBorder(outline.withValues(alpha: .6)),
        focusedBorder: inputBorder(primary, 2),
        errorBorder: inputBorder(scheme.error),
        focusedErrorBorder: inputBorder(scheme.error, 2),
      ),
      textButtonTheme: TextButtonThemeData(style: button),
      filledButtonTheme: FilledButtonThemeData(style: filledButton),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: filledButton.copyWith(
          elevation: const WidgetStatePropertyAll(0),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: button.copyWith(
          side: WidgetStateProperty.resolveWith(
            (s) => BorderSide(
              color: s.contains(WidgetState.focused) ? primary : outline,
              width: s.contains(WidgetState.focused) ? 2 : 1,
            ),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(34, 34)),
          shape: WidgetStatePropertyAll(controlShape),
          side: focusSide,
          overlayColor: ink(),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled)
                ? muted.withValues(alpha: .6)
                : text,
          ),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
        side: WidgetStateBorderSide.resolveWith(
          (s) => BorderSide(color: enabledColor(s, outline)),
        ),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? enabledColor(s, primary)
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(scheme.onPrimary),
        overlayColor: ink(),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => enabledColor(
            s,
            s.contains(WidgetState.selected) ? scheme.onPrimary : outline,
          ),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => enabledColor(
            s,
            s.contains(WidgetState.selected) ? primary : raised,
          ),
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => enabledColor(
            s,
            s.contains(WidgetState.selected) ? primary : outline,
          ),
        ),
        overlayColor: ink(),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => enabledColor(
            s,
            s.contains(WidgetState.selected) ? primary : outline,
          ),
        ),
        overlayColor: ink(),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: surface,
        selectedColor: selected,
        secondarySelectedColor: selected,
        side: BorderSide(color: divider),
        shape: controlShape,
        showCheckmark: false,
      ),
      listTileTheme: ListTileThemeData(
        textColor: text,
        iconColor: muted,
        selectedColor: primary,
        selectedTileColor: selected,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shadowColor: Colors.black.withValues(alpha: dark ? .36 : .14),
        barrierColor: tone(
          0xFF101C22,
          0xFF010509,
        ).withValues(alpha: dark ? .62 : .42),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: divider),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
          side: BorderSide(color: divider),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: menuShape,
        elevation: 10,
        textStyle: base.textTheme.bodyMedium!.copyWith(
          color: text,
          fontSize: AppFontSize.body,
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(menuShape),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(8),
        radius: const Radius.circular(4),
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.dragged) ? primary : outline,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: text,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: base.textTheme.bodyMedium!.copyWith(
          color: surface,
          fontSize: AppFontSize.small,
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[
        _layoutTokens(profile),
        liquidTokens,
      ],
    );
  }

  static Color profileSeedColor(AppVisualProfile profile) {
    return switch (profile) {
      AppVisualProfile.quietLibrary => const Color(0xFF2457D4),
      AppVisualProfile.precisionLibrary => const Color(0xFF28577A),
      AppVisualProfile.modernEditorial => const Color(0xFF6B455D),
      AppVisualProfile.liquid => const Color(0xFF0B6E8F),
      AppVisualProfile.optical => const Color(0xFF086481),
      AppVisualProfile.moonHiddenSea => const Color(0xFF789FD9),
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
      AppVisualProfile.optical => const AppLayoutTokens(
        navigationWidth: LiquidStudyLayout.navigationWidth,
        pagePadding: LiquidStudyLayout.outerInset,
        bookGridGap: LiquidStudyLayout.cardGap,
        bookCardRadius: LiquidStudyLayout.cardRadius,
        controlRadius: LiquidStudyLayout.controlRadius,
        dense: false,
      ),
      AppVisualProfile.liquid => const AppLayoutTokens(
        navigationWidth: 148,
        pagePadding: 20,
        bookGridGap: 14,
        bookCardRadius: 10,
        controlRadius: 8,
        dense: false,
      ),
      AppVisualProfile.moonHiddenSea => const AppLayoutTokens(
        navigationWidth: MoonThemeTokens.navigationWidth,
        pagePadding: 24,
        bookGridGap: 24,
        bookCardRadius: MoonThemeTokens.panelRadius,
        controlRadius: MoonThemeTokens.controlRadius,
        dense: false,
      ),
    };
  }
}
