import 'text_line.dart';

class TextParagraph {
  final String text;
  final List<TextLine> lines;
  final bool isTitle;
  final int titleLevel;
  final double paragraphSpacing;

  const TextParagraph({
    required this.text,
    required this.lines,
    this.isTitle = false,
    this.titleLevel = 0,
    this.paragraphSpacing = 0,
  });

  double get height => lines.fold(0.0, (sum, line) => sum + line.lineHeight);

  TextParagraph copyWith({
    String? text,
    List<TextLine>? lines,
    bool? isTitle,
    int? titleLevel,
    double? paragraphSpacing,
  }) {
    return TextParagraph(
      text: text ?? this.text,
      lines: lines ?? this.lines,
      isTitle: isTitle ?? this.isTitle,
      titleLevel: titleLevel ?? this.titleLevel,
      paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
    );
  }
}
