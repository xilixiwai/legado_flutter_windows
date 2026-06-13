import '../utils/logger.dart';

/// 正文搜索结果
class SearchHit {
  final int chapterIndex;
  final String chapterTitle;
  final int startOffset;
  final int endOffset;
  final String matchedText;
  final String contextPreview;

  const SearchHit({
    required this.chapterIndex,
    required this.chapterTitle,
    required this.startOffset,
    required this.endOffset,
    required this.matchedText,
    required this.contextPreview,
  });

  @override
  String toString() => 'SearchHit(ch$chapterIndex: "$matchedText")';
}

/// 正文内搜索服务
class TextSearchService {
  /// 在多个章节内容中搜索关键词
  static List<SearchHit> searchInChapters({
    required List<String> chapterContents,
    required List<String> chapterTitles,
    required String keyword,
    bool caseSensitive = false,
    int contextLength = 30,
  }) {
    if (keyword.isEmpty) return [];

    final hits = <SearchHit>[];
    final escapedKeyword = RegExp.escape(keyword);
    final pattern = RegExp(escapedKeyword, caseSensitive: caseSensitive);

    for (var i = 0; i < chapterContents.length; i++) {
      final content = chapterContents[i];
      final title = i < chapterTitles.length ? chapterTitles[i] : '第${i + 1}章';

      for (final match in pattern.allMatches(content)) {
        final start = match.start;
        final end = match.end;
        final matchedText = content.substring(start, end);

        // 上下文预览：以关键词为中心截取，确保始终包含关键词
        final ctxStart = (start - contextLength).clamp(0, content.length);
        final ctxEnd = (end + contextLength).clamp(0, content.length);
        var contextPreview = content.substring(ctxStart, ctxEnd);
        final previewContainsMatch = contextPreview.contains(matchedText);

        // 安全检查：如果截取后不包含关键词，重新以关键词为中心截取
        if (!previewContainsMatch) {
          LogHelper.warning('[搜索预览] 预览不含关键词! match="$matchedText" start=$start end=$end ctxStart=$ctxStart ctxEnd=$ctxEnd preview="${contextPreview.length > 30 ? contextPreview.substring(0, 30) : contextPreview}"');
          final fallbackStart = (start - 20).clamp(0, content.length);
          final fallbackEnd = (end + 20).clamp(0, content.length);
          contextPreview = content.substring(fallbackStart, fallbackEnd);
        }

        // 添加省略号表示前后有截断
        if (ctxStart > 0) contextPreview = '…$contextPreview';
        if (ctxEnd < content.length) contextPreview = '$contextPreview…';

        hits.add(SearchHit(
          chapterIndex: i,
          chapterTitle: title,
          startOffset: start,
          endOffset: end,
          matchedText: matchedText,
          contextPreview: contextPreview,
        ));
      }
    }

    return hits;
  }

  /// 在单个章节中搜索（用于轻量搜索）
  static List<SearchHit> searchInSingleChapter({
    required String content,
    required String chapterTitle,
    required int chapterIndex,
    required String keyword,
    bool caseSensitive = false,
    int contextLength = 30,
  }) {
    return searchInChapters(
      chapterContents: [content],
      chapterTitles: [chapterTitle],
      keyword: keyword,
      caseSensitive: caseSensitive,
      contextLength: contextLength,
    ).map((h) => SearchHit(
      chapterIndex: chapterIndex,
      chapterTitle: chapterTitle,
      startOffset: h.startOffset,
      endOffset: h.endOffset,
      matchedText: h.matchedText,
      contextPreview: h.contextPreview,
    )).toList();
  }
}
