import 'text_line.dart';
import '../../../model/local_book/epub_heading.dart';
import '../../../model/local_book/epub_paragraph.dart';

class TextParagraph {
  final String text;
  final List<TextLine> lines;
  final bool isTitle;
  final int titleLevel;
  final double paragraphSpacing;
  final TextLineAlignment alignment;
  final int startOffset;
  final bool isEpubStyled;
  final Set<String> anchorIds;
  final EpubHeading? epubHeading;
  final EpubParagraphStyle? epubParagraph;

  const TextParagraph({
    required this.text,
    required this.lines,
    this.isTitle = false,
    this.titleLevel = 0,
    this.paragraphSpacing = 0,
    this.alignment = TextLineAlignment.left,
    this.startOffset = 0,
    this.isEpubStyled = false,
    this.anchorIds = const {},
    this.epubHeading,
    this.epubParagraph,
  });

  double get height => lines.fold(0.0, (sum, line) => sum + line.lineHeight);

  TextParagraph copyWith({
    String? text,
    List<TextLine>? lines,
    bool? isTitle,
    int? titleLevel,
    double? paragraphSpacing,
    TextLineAlignment? alignment,
    int? startOffset,
    bool? isEpubStyled,
    Set<String>? anchorIds,
  }) {
    return TextParagraph(
      text: text ?? this.text,
      lines: lines ?? this.lines,
      isTitle: isTitle ?? this.isTitle,
      titleLevel: titleLevel ?? this.titleLevel,
      paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
      alignment: alignment ?? this.alignment,
      startOffset: startOffset ?? this.startOffset,
      isEpubStyled: isEpubStyled ?? this.isEpubStyled,
      anchorIds: anchorIds ?? this.anchorIds,
      epubHeading: epubHeading,
      epubParagraph: epubParagraph,
    );
  }
}
