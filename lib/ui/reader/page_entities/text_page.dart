import 'text_line.dart';
import '../../../model/local_book/epub_content_marker.dart';

class TextPage {
  final List<TextLine> lines;
  final int pageIndex;
  final int chapterIndex;
  final String chapterTitle;
  final int startOffset;
  final double pageHeight;
  final double pageWidth;
  final Set<String> anchorIds;

  /// 锚点所属段落在本页的首行；仅为绘制定位，不改变分页和正文偏移。
  final Map<String, int> anchorLineIndices;

  const TextPage({
    required this.lines,
    required this.pageIndex,
    required this.chapterIndex,
    this.chapterTitle = '',
    this.startOffset = 0,
    this.pageHeight = 0,
    this.pageWidth = 0,
    this.anchorIds = const {},
    this.anchorLineIndices = const {},
  });

  int get lineCount => lines.length;

  bool get isEmpty => lines.isEmpty;

  int? anchorLineForTarget(String target) {
    for (final entry in anchorLineIndices.entries) {
      if (EpubAnchorMarker.matchesTarget(entry.key, target) &&
          entry.value >= 0 &&
          entry.value < lines.length) {
        return entry.value;
      }
    }
    return null;
  }

  String get pageText => lines.map((l) => l.plainText).join('\n');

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
    Map<String, int>? anchorLineIndices,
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
      anchorLineIndices: anchorLineIndices ?? this.anchorLineIndices,
    );
  }

  @override
  String toString() =>
      'TextPage(pageIndex: $pageIndex, lines: ${lines.length})';
}
