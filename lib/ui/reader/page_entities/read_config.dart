import 'dart:ui';
import '../../../config/app_constants.dart';
import 'page_flip_style.dart';

enum ProgressDisplay { pageNumber, percentage }

/// Missing provenance is deliberately not inferred from a saved numeric value.
enum ParagraphStyleSource {
  automatic,
  user,
  legacyUnknown;

  static ParagraphStyleSource parse(String? value) => values.firstWhere(
    (source) => source.name == value,
    orElse: () => legacyUnknown,
  );
}

const Object _readConfigUnset = Object();

class ReadConfig {
  final ParagraphStyleSource indentSource;
  final ParagraphStyleSource lineHeightSource;
  final ParagraphStyleSource paragraphSpacingSource;
  final double fontSize;
  final double lineHeight;
  final double paragraphSpacing;
  final double letterSpacing;
  final String fontFamily;
  final Color textColor;
  final Color backgroundColor;
  final double pagePaddingHorizontal;
  final double pagePaddingVertical;
  final bool enableJustify;
  final bool enableIndent;
  final bool rememberPosition;
  final bool showNightModeColors;
  final String? backgroundImagePath;
  final double backgroundImageOpacity;

  /// null preserves legacy choices; false records an explicit background edit.
  final bool? useThemeBackground;

  /// Render-only: the full-window scene supplies the paper instead of a page.
  final bool useAppBackground;
  final PageFlipStyle flipStyle;
  final ProgressDisplay progressDisplay;
  final bool enableTextStyles;
  final bool fontBold;
  final bool fontItalic;
  final int preloadCount;

  const ReadConfig({
    this.indentSource = ParagraphStyleSource.legacyUnknown,
    this.lineHeightSource = ParagraphStyleSource.legacyUnknown,
    this.paragraphSpacingSource = ParagraphStyleSource.legacyUnknown,
    this.fontSize = ReaderDefaults.fontSize,
    this.lineHeight = ReaderDefaults.lineHeight,
    this.paragraphSpacing = ReaderDefaults.paragraphSpacing,
    this.letterSpacing = ReaderDefaults.letterSpacing,
    this.fontFamily = '',
    this.textColor = ReaderColors.defaultText,
    this.backgroundColor = ReaderColors.beige,
    this.pagePaddingHorizontal = ReaderDefaults.pagePaddingH,
    this.pagePaddingVertical = ReaderDefaults.pagePaddingV,
    this.enableJustify = true,
    this.enableIndent = true,
    this.rememberPosition = true,
    this.showNightModeColors = false,
    this.backgroundImagePath,
    this.backgroundImageOpacity = ReaderDefaults.backgroundImageOpacity,
    this.useThemeBackground,
    this.useAppBackground = false,
    this.flipStyle = PageFlipStyle.none,
    this.progressDisplay = ProgressDisplay.pageNumber,
    this.enableTextStyles = true,
    this.fontBold = false,
    this.fontItalic = false,
    this.preloadCount = ReaderDefaults.preloadCount,
  });

  Color get effectiveBackgroundColor =>
      showNightModeColors ? ReaderColors.nightBg : backgroundColor;
  Color get effectiveTextColor =>
      showNightModeColors ? ReaderColors.nightText : textColor;

  double get effectiveBackgroundImageOpacity => backgroundImageOpacity.clamp(
    backgroundImagePath == null ? 0.0 : .25,
    ReaderDefaults.backgroundImageMaxOpacity,
  );

  double get actualLineHeight => fontSize * lineHeight;

  ReadConfig copyWith({
    ParagraphStyleSource? indentSource,
    ParagraphStyleSource? lineHeightSource,
    ParagraphStyleSource? paragraphSpacingSource,
    double? fontSize,
    double? lineHeight,
    double? paragraphSpacing,
    double? letterSpacing,
    String? fontFamily,
    Color? textColor,
    Color? backgroundColor,
    double? pagePaddingHorizontal,
    double? pagePaddingVertical,
    bool? enableJustify,
    bool? enableIndent,
    bool? rememberPosition,
    bool? showNightModeColors,
    Object? backgroundImagePath = _readConfigUnset,
    double? backgroundImageOpacity,
    bool? useThemeBackground,
    bool? useAppBackground,
    PageFlipStyle? flipStyle,
    ProgressDisplay? progressDisplay,
    bool? enableTextStyles,
    bool? fontBold,
    bool? fontItalic,
    int? preloadCount,
  }) {
    return ReadConfig(
      indentSource: indentSource ?? this.indentSource,
      lineHeightSource: lineHeightSource ?? this.lineHeightSource,
      paragraphSpacingSource:
          paragraphSpacingSource ?? this.paragraphSpacingSource,
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      fontFamily: fontFamily ?? this.fontFamily,
      textColor: textColor ?? this.textColor,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      pagePaddingHorizontal:
          pagePaddingHorizontal ?? this.pagePaddingHorizontal,
      pagePaddingVertical: pagePaddingVertical ?? this.pagePaddingVertical,
      enableJustify: enableJustify ?? this.enableJustify,
      enableIndent: enableIndent ?? this.enableIndent,
      rememberPosition: rememberPosition ?? this.rememberPosition,
      showNightModeColors: showNightModeColors ?? this.showNightModeColors,
      backgroundImagePath: identical(backgroundImagePath, _readConfigUnset)
          ? this.backgroundImagePath
          : backgroundImagePath as String?,
      backgroundImageOpacity:
          backgroundImageOpacity ?? this.backgroundImageOpacity,
      useThemeBackground: useThemeBackground ?? this.useThemeBackground,
      useAppBackground: useAppBackground ?? this.useAppBackground,
      flipStyle: flipStyle ?? this.flipStyle,
      progressDisplay: progressDisplay ?? this.progressDisplay,
      enableTextStyles: enableTextStyles ?? this.enableTextStyles,
      fontBold: fontBold ?? this.fontBold,
      fontItalic: fontItalic ?? this.fontItalic,
      preloadCount: preloadCount ?? this.preloadCount,
    );
  }
}

class ReadThemePreset {
  final String id;
  final String name;
  final String description;
  final Color backgroundColor;
  final Color textColor;
  final double fontSize;
  final double lineHeight;
  final double paragraphSpacing;
  final double letterSpacing;
  final double pagePaddingHorizontal;
  final double pagePaddingVertical;
  final bool fontBold;

  const ReadThemePreset({
    required this.id,
    required this.name,
    required this.description,
    required this.backgroundColor,
    required this.textColor,
    required this.fontSize,
    required this.lineHeight,
    required this.paragraphSpacing,
    required this.letterSpacing,
    required this.pagePaddingHorizontal,
    required this.pagePaddingVertical,
    this.fontBold = false,
  });

  ReadConfig applyTo(ReadConfig base) {
    return base.copyWith(
      // This preset explicitly assigns all three values below.
      indentSource: ParagraphStyleSource.user,
      lineHeightSource: ParagraphStyleSource.user,
      paragraphSpacingSource: ParagraphStyleSource.user,
      fontSize: fontSize,
      lineHeight: lineHeight,
      paragraphSpacing: paragraphSpacing,
      letterSpacing: letterSpacing,
      textColor: textColor,
      backgroundColor: backgroundColor,
      useThemeBackground: false,
      pagePaddingHorizontal: pagePaddingHorizontal,
      pagePaddingVertical: pagePaddingVertical,
      fontBold: fontBold,
      fontItalic: false,
      enableIndent: true,
      enableJustify: true,
    );
  }

  static const presets = [
    ReadThemePreset(
      id: 'paper',
      name: '\u7eb8\u5f20',
      description:
          '\u6696\u8272\u7eb8\u9762\uff0c\u9002\u5408\u957f\u65f6\u95f4\u9605\u8bfb',
      backgroundColor: Color(0xFFF6EEDC),
      textColor: Color(0xFF352A1E),
      fontSize: 19,
      lineHeight: 1.72,
      paragraphSpacing: 0.65,
      letterSpacing: 0,
      pagePaddingHorizontal: 24,
      pagePaddingVertical: 42,
    ),
    ReadThemePreset(
      id: 'eyeCare',
      name: '\u62a4\u773c',
      description:
          '\u4f4e\u9971\u548c\u7eff\u5e95\uff0c\u5bf9\u6bd4\u67d4\u548c',
      backgroundColor: Color(0xFFEAF4E4),
      textColor: Color(0xFF243326),
      fontSize: 18,
      lineHeight: 1.78,
      paragraphSpacing: 0.7,
      letterSpacing: 0,
      pagePaddingHorizontal: 24,
      pagePaddingVertical: 44,
    ),
    ReadThemePreset(
      id: 'clean',
      name: '\u6e05\u723d',
      description:
          '\u6d45\u8272\u754c\u9762\uff0c\u9002\u5408\u767d\u5929\u548c\u5927\u5c4f',
      backgroundColor: Color(0xFFF7FAFC),
      textColor: Color(0xFF25313B),
      fontSize: 18,
      lineHeight: 1.68,
      paragraphSpacing: 0.55,
      letterSpacing: 0,
      pagePaddingHorizontal: 22,
      pagePaddingVertical: 38,
    ),
    ReadThemePreset(
      id: 'ink',
      name: '\u58a8\u6c34',
      description:
          '\u9ad8\u5bf9\u6bd4\u6392\u7248\uff0c\u5b57\u5f62\u66f4\u6e05\u6670',
      backgroundColor: Color(0xFFFFFFFF),
      textColor: Color(0xFF202124),
      fontSize: 18,
      lineHeight: 1.62,
      paragraphSpacing: 0.45,
      letterSpacing: 0,
      pagePaddingHorizontal: 20,
      pagePaddingVertical: 36,
      fontBold: true,
    ),
    ReadThemePreset(
      id: 'relaxed',
      name: '\u5bbd\u677e',
      description:
          '\u5927\u5b57\u53f7\u3001\u5bbd\u884c\u8ddd\uff0c\u51cf\u5c11\u9605\u8bfb\u538b\u529b',
      backgroundColor: Color(0xFFFFF8EC),
      textColor: Color(0xFF3A3028),
      fontSize: 21,
      lineHeight: 1.86,
      paragraphSpacing: 0.85,
      letterSpacing: 0,
      pagePaddingHorizontal: 28,
      pagePaddingVertical: 48,
    ),
    ReadThemePreset(
      id: 'night',
      name: '\u591c\u8bfb',
      description:
          '\u6697\u8272\u4f4e\u523a\u6fc0\uff0c\u9002\u5408\u591c\u95f4',
      backgroundColor: Color(0xFF1F2329),
      textColor: Color(0xFFD8D3C7),
      fontSize: 19,
      lineHeight: 1.78,
      paragraphSpacing: 0.7,
      letterSpacing: 0,
      pagePaddingHorizontal: 24,
      pagePaddingVertical: 44,
    ),
  ];
}
