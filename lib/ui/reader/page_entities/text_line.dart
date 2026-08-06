import 'text_char.dart';

enum TextLineAlignment { left, center, right, justify }

class TextLine {
  final List<TextChar> chars;
  final double lineHeight;
  final double lineWidth;
  final double top;
  final int startOffset;
  final bool isTitle;
  final bool isParagraphEnd;
  final bool isImage;
  final String? imagePath;
  final double imageWidth;
  final double imageHeight;

  /// Image source crop expressed as fractions of the decoded image.
  ///
  /// Long EPUB images may span multiple reader pages. Keeping the crop in
  /// normalized coordinates also works when the decoder downsizes a source
  /// image before painting it.
  final double imageSourceTop;
  final double imageSourceHeight;
  final double topSpacing;
  final TextLineAlignment alignment;
  final bool isEpubStyled;

  const TextLine({
    required this.chars,
    this.lineHeight = 0,
    this.lineWidth = 0,
    this.top = 0,
    this.startOffset = 0,
    this.isTitle = false,
    this.isParagraphEnd = false,
    this.isImage = false,
    this.imagePath,
    this.imageWidth = 0,
    this.imageHeight = 0,
    this.imageSourceTop = 0,
    this.imageSourceHeight = 1,
    this.topSpacing = 0,
    this.alignment = TextLineAlignment.left,
    this.isEpubStyled = false,
  });

  String get lineText => chars.map((c) => c.char).join();

  int get charCount => chars.length;

  bool get isEmpty => chars.isEmpty;

  TextLine copyWith({
    List<TextChar>? chars,
    double? lineHeight,
    double? lineWidth,
    double? top,
    int? startOffset,
    bool? isTitle,
    bool? isParagraphEnd,
    bool? isImage,
    String? imagePath,
    double? imageWidth,
    double? imageHeight,
    double? imageSourceTop,
    double? imageSourceHeight,
    double? topSpacing,
    TextLineAlignment? alignment,
    bool? isEpubStyled,
  }) {
    return TextLine(
      chars: chars ?? this.chars,
      lineHeight: lineHeight ?? this.lineHeight,
      lineWidth: lineWidth ?? this.lineWidth,
      top: top ?? this.top,
      startOffset: startOffset ?? this.startOffset,
      isTitle: isTitle ?? this.isTitle,
      isParagraphEnd: isParagraphEnd ?? this.isParagraphEnd,
      isImage: isImage ?? this.isImage,
      imagePath: imagePath ?? this.imagePath,
      imageWidth: imageWidth ?? this.imageWidth,
      imageHeight: imageHeight ?? this.imageHeight,
      imageSourceTop: imageSourceTop ?? this.imageSourceTop,
      imageSourceHeight: imageSourceHeight ?? this.imageSourceHeight,
      topSpacing: topSpacing ?? this.topSpacing,
      alignment: alignment ?? this.alignment,
      isEpubStyled: isEpubStyled ?? this.isEpubStyled,
    );
  }

  @override
  String toString() => 'TextLine(text: $lineText, height: $lineHeight)';
}
