import 'dart:ui';
import 'text_char.dart';

class TextLine {
  final List<TextChar> chars;
  final double lineHeight;
  final double lineWidth;
  final double top;
  final bool isTitle;
  final bool isImage;
  final double topSpacing;

  const TextLine({
    required this.chars,
    this.lineHeight = 0,
    this.lineWidth = 0,
    this.top = 0,
    this.isTitle = false,
    this.isImage = false,
    this.topSpacing = 0,
  });

  String get lineText => chars.map((c) => c.char).join();

  int get charCount => chars.length;

  bool get isEmpty => chars.isEmpty;

  TextLine copyWith({
    List<TextChar>? chars,
    double? lineHeight,
    double? lineWidth,
    double? top,
    bool? isTitle,
    bool? isImage,
    double? topSpacing,
  }) {
    return TextLine(
      chars: chars ?? this.chars,
      lineHeight: lineHeight ?? this.lineHeight,
      lineWidth: lineWidth ?? this.lineWidth,
      top: top ?? this.top,
      isTitle: isTitle ?? this.isTitle,
      isImage: isImage ?? this.isImage,
      topSpacing: topSpacing ?? this.topSpacing,
    );
  }

  @override
  String toString() => 'TextLine(text: $lineText, height: $lineHeight)';
}
