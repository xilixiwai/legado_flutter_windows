import '../../../model/local_book/epub_content_marker.dart';

/// 脚注注号绘制时，圆形标记与正文之间的视觉留白。
const double superscriptLinkLeadingGap = 2.5;

/// 为脚注注号圆形边框与后续正文预留的留白。
const double superscriptLinkTrailingGap = 3.5;

class TextChar {
  /// One measured Unicode scalar (one or two UTF-16 code units), or an image
  /// slot. Chapter offsets count code units; selection counts these entries.
  final String char;
  final double width;
  final double height;
  final double x;
  final double y;
  final bool isPunctuation;
  final bool isSpace;
  final bool isBold;
  final bool isItalic;
  final bool isLink;
  final String? linkTarget;
  final bool isSuperscript;
  final double? headingFontSize;
  final int? headingWeight;
  final double headingBaseline;
  final double headingLineHeight;
  final EpubEmphasis? epubEmphasis;
  final double? bodyBaseline;
  final double? bodyFontSize;
  final double baselineShift;
  final double? glyphWidth;
  final EpubImageMarker? inlineImage;

  const TextChar({
    required this.char,
    this.width = 0,
    this.height = 0,
    this.x = 0,
    this.y = 0,
    this.isPunctuation = false,
    this.isSpace = false,
    this.isBold = false,
    this.isItalic = false,
    this.isLink = false,
    this.linkTarget,
    this.isSuperscript = false,
    this.headingFontSize,
    this.headingWeight,
    this.headingBaseline = 0,
    this.headingLineHeight = 0,
    this.epubEmphasis,
    this.bodyBaseline,
    this.bodyFontSize,
    this.baselineShift = 0,
    this.glyphWidth,
    this.inlineImage,
  });

  static TextChar fromChar(
    String char, {
    double width = 0,
    double height = 0,
    bool isBold = false,
    bool isItalic = false,
    bool isLink = false,
    String? linkTarget,
    bool isSuperscript = false,
    double? headingFontSize,
    int? headingWeight,
    double headingBaseline = 0,
    double headingLineHeight = 0,
    EpubEmphasis? epubEmphasis,
    double? bodyBaseline,
    double? bodyFontSize,
    double baselineShift = 0,
    double? glyphWidth,
    EpubImageMarker? inlineImage,
  }) {
    return TextChar(
      char: char,
      width: width,
      height: height,
      isPunctuation: _isPunctuation(char),
      isSpace: char == ' ',
      isBold: isBold,
      isItalic: isItalic,
      isLink: isLink,
      linkTarget: linkTarget,
      isSuperscript: isSuperscript,
      headingFontSize: headingFontSize,
      headingWeight: headingWeight,
      headingBaseline: headingBaseline,
      headingLineHeight: headingLineHeight,
      epubEmphasis: epubEmphasis,
      bodyBaseline: bodyBaseline,
      bodyFontSize: bodyFontSize,
      baselineShift: baselineShift,
      glyphWidth: glyphWidth,
      inlineImage: inlineImage,
    );
  }

  static bool _isPunctuation(String char) {
    const punctuation =
        '，。！？、；：""'
        '（）【】《》…—·';
    return punctuation.contains(char);
  }

  TextChar copyWith({
    String? char,
    double? width,
    double? height,
    double? x,
    double? y,
    bool? isLink,
    String? linkTarget,
    bool? isSuperscript,
    double? baselineShift,
  }) {
    return TextChar(
      char: char ?? this.char,
      width: width ?? this.width,
      height: height ?? this.height,
      x: x ?? this.x,
      y: y ?? this.y,
      isPunctuation: isPunctuation,
      isSpace: isSpace,
      isBold: isBold,
      isItalic: isItalic,
      isLink: isLink ?? this.isLink,
      linkTarget: linkTarget ?? this.linkTarget,
      isSuperscript: isSuperscript ?? this.isSuperscript,
      headingFontSize: headingFontSize,
      headingWeight: headingWeight,
      headingBaseline: headingBaseline,
      headingLineHeight: headingLineHeight,
      epubEmphasis: epubEmphasis,
      bodyBaseline: bodyBaseline,
      bodyFontSize: bodyFontSize,
      baselineShift: baselineShift ?? this.baselineShift,
      glyphWidth: glyphWidth,
      inlineImage: inlineImage,
    );
  }

  @override
  String toString() => 'TextChar(char: $char, width: $width)';
}
