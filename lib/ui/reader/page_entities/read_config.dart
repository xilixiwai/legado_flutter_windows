import 'dart:ui';
import '../page_view/page_view.dart';

enum ProgressDisplay { pageNumber, percentage }

class ReadConfig {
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
  final PageFlipStyle flipStyle;
  final ProgressDisplay progressDisplay;
  final bool enableTextStyles;
  final bool fontBold;
  final bool fontItalic;
  final int preloadCount;

  const ReadConfig({
    this.fontSize = 18.0,
    this.lineHeight = 1.8,
    this.paragraphSpacing = 0.5,
    this.letterSpacing = 0.0,
    this.fontFamily = '',
    this.textColor = const Color(0xFF333333),
    this.backgroundColor = const Color(0xFFF5F5DC),
    this.pagePaddingHorizontal = 20.0,
    this.pagePaddingVertical = 40.0,
    this.enableJustify = true,
    this.enableIndent = true,
    this.rememberPosition = true,
    this.showNightModeColors = false,
    this.backgroundImagePath,
    this.flipStyle = PageFlipStyle.none,
    this.progressDisplay = ProgressDisplay.pageNumber,
    this.enableTextStyles = true,
    this.fontBold = false,
    this.fontItalic = false,
    this.preloadCount = 3,
  });

  Color get effectiveBackgroundColor =>
      showNightModeColors ? const Color(0xFF1E1E1E) : backgroundColor;
  Color get effectiveTextColor =>
      showNightModeColors ? const Color(0xFFE0E0E0) : textColor;

  double get actualLineHeight => fontSize * lineHeight;

  ReadConfig copyWith({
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
    String? backgroundImagePath,
    PageFlipStyle? flipStyle,
    ProgressDisplay? progressDisplay,
    bool? enableTextStyles,
    bool? fontBold,
    bool? fontItalic,
    int? preloadCount,
  }) {
    return ReadConfig(
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      fontFamily: fontFamily ?? this.fontFamily,
      textColor: textColor ?? this.textColor,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      pagePaddingHorizontal: pagePaddingHorizontal ?? this.pagePaddingHorizontal,
      pagePaddingVertical: pagePaddingVertical ?? this.pagePaddingVertical,
      enableJustify: enableJustify ?? this.enableJustify,
      enableIndent: enableIndent ?? this.enableIndent,
      rememberPosition: rememberPosition ?? this.rememberPosition,
      showNightModeColors: showNightModeColors ?? this.showNightModeColors,
      backgroundImagePath: backgroundImagePath ?? this.backgroundImagePath,
      flipStyle: flipStyle ?? this.flipStyle,
      progressDisplay: progressDisplay ?? this.progressDisplay,
      enableTextStyles: enableTextStyles ?? this.enableTextStyles,
      fontBold: fontBold ?? this.fontBold,
      fontItalic: fontItalic ?? this.fontItalic,
      preloadCount: preloadCount ?? this.preloadCount,
    );
  }
}
