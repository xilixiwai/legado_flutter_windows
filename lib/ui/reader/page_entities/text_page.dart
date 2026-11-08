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

  /// Page-local ranges for the active reference feedback, using existing lines.
  final Map<String, ({int start, int end, bool listMarker})>
  anchorHighlightRanges;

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
    this.anchorHighlightRanges = const {},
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

  ({int start, int end, bool listMarker})? highlightRangeForTarget(
    String target,
  ) {
    for (final entry in anchorHighlightRanges.entries) {
      if (EpubAnchorMarker.matchesTarget(entry.key, target)) return entry.value;
    }
    final start = anchorLineForTarget(target);
    if (start == null) return null;
    var end = start + 1;
    while (end < lines.length && !lines[end - 1].isParagraphEnd) {
      end++;
    }
    return (start: start, end: end, listMarker: false);
  }

  /// A list scope must be verified against the original XHTML. An id on a
  /// paragraph/span inside that list keeps the established paragraph feedback.
  /// Keep continuation ranges on subsequent pages without adding jump anchors.
  static List<TextPage> withReferenceHighlight(
    List<TextPage> pages,
    String target, {
    String? listItemId,
  }) {
    var active = false;
    var finished = false;
    int? listDepth;
    return [
      for (final page in pages)
        (() {
          int? start;
          var end = 0;
          final anchorLine = page.anchorLineForTarget(target);
          for (var i = 0; i < page.lines.length && !finished; i++) {
            final line = page.lines[i];
            if (!active && i == anchorLine) {
              active = true;
              if (listItemId != null && line.listItem?.id == listItemId) {
                listDepth = line.listItem!.depth;
              }
            }
            if (!active) continue;
            final item = line.listItem;
            if (listDepth != null &&
                (item == null ||
                    (item.id != listItemId && item.depth <= listDepth!))) {
              finished = true;
              break;
            }
            start ??= i;
            end = i + 1;
            if (listDepth == null && line.isParagraphEnd) finished = true;
          }
          final existing = page.highlightRangeForTarget(target);
          if (page.anchorHighlightRanges.isEmpty &&
              (start == null ||
                  (listDepth == null &&
                      existing?.start == start &&
                      existing?.end == end))) {
            return page;
          }
          return page.copyWith(
            anchorHighlightRanges: {
              if (start != null)
                target: (start: start, end: end, listMarker: listDepth != null),
            },
          );
        })(),
    ];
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
    Map<String, ({int start, int end, bool listMarker})>? anchorHighlightRanges,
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
      anchorHighlightRanges:
          anchorHighlightRanges ?? this.anchorHighlightRanges,
    );
  }

  @override
  String toString() =>
      'TextPage(pageIndex: $pageIndex, lines: ${lines.length})';
}
