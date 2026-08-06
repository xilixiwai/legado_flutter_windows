import 'text_line.dart';

class TextPage {
  final List<TextLine> lines;
  final int pageIndex;
  final int chapterIndex;
  final String chapterTitle;
  final int startOffset;
  final double pageHeight;
  final double pageWidth;
  final Set<String> anchorIds;

  const TextPage({
    required this.lines,
    required this.pageIndex,
    required this.chapterIndex,
    this.chapterTitle = '',
    this.startOffset = 0,
    this.pageHeight = 0,
    this.pageWidth = 0,
    this.anchorIds = const {},
  });

  int get lineCount => lines.length;

  bool get isEmpty => lines.isEmpty;

  String get pageText => lines.map((l) => l.lineText).join('\n');

  TextLine? getLine(int index) {
    if (index < 0 || index >= lines.length) return null;
    return lines[index];
  }

  TextPage copyWith({
    List<TextLine>? lines,
    int? pageIndex,
    int? chapterIndex,
    String? chapterTitle,
    int? startOffset,
    double? pageHeight,
    double? pageWidth,
    Set<String>? anchorIds,
  }) {
    return TextPage(
      lines: lines ?? this.lines,
      pageIndex: pageIndex ?? this.pageIndex,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      chapterTitle: chapterTitle ?? this.chapterTitle,
      startOffset: startOffset ?? this.startOffset,
      pageHeight: pageHeight ?? this.pageHeight,
      pageWidth: pageWidth ?? this.pageWidth,
      anchorIds: anchorIds ?? this.anchorIds,
    );
  }

  @override
  String toString() =>
      'TextPage(pageIndex: $pageIndex, lines: ${lines.length})';
}
