import '../utils/logger.dart';
import '../utils/text_sanitizer.dart';

class SearchHit {
  final int chapterIndex;
  final String chapterTitle;
  final int startOffset;
  final int endOffset;
  final String matchedText;
  final String contextPreview;
  final int occurrenceIndex;

  const SearchHit({
    required this.chapterIndex,
    required this.chapterTitle,
    required this.startOffset,
    required this.endOffset,
    required this.matchedText,
    required this.contextPreview,
    this.occurrenceIndex = 0,
  });

  @override
  String toString() =>
      'SearchHit(ch$chapterIndex#$occurrenceIndex: "$matchedText")';
}

class SearchSession {
  final String keyword;
  final List<SearchHit> hits = [];
  int _activeIndex = -1;
  bool _isDone = false;

  SearchSession(this.keyword);

  SearchHit? get activeHit => _activeIndex >= 0 && _activeIndex < hits.length
      ? hits[_activeIndex]
      : null;

  int get activeIndex => _activeIndex;
  int get totalCount => hits.length;
  bool get isDone => _isDone;

  String get counterText => _activeIndex >= 0 && hits.isNotEmpty
      ? '${_activeIndex + 1}/${hits.length}'
      : hits.isNotEmpty
      ? '0/${hits.length}'
      : '';

  SearchHit? setActiveIndex(int index) {
    if (index >= 0 && index < hits.length) {
      _activeIndex = index;
      return hits[index];
    }
    return null;
  }

  int indexOf(SearchHit hit) {
    final idx = hits.indexOf(hit);
    if (idx >= 0) _activeIndex = idx;
    return idx;
  }

  SearchHit? next() {
    if (_activeIndex < hits.length - 1) {
      _activeIndex++;
      return hits[_activeIndex];
    }
    return null;
  }

  SearchHit? previous() {
    if (_activeIndex > 0) {
      _activeIndex--;
      return hits[_activeIndex];
    }
    return null;
  }

  void addHits(List<SearchHit> newHits) {
    hits.addAll(newHits);
  }

  void markDone() {
    _isDone = true;
  }

  void reset() {
    hits.clear();
    _activeIndex = -1;
    _isDone = false;
  }
}

class TextSearchService {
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

    var snippetOk = 0;
    var snippetFixed = 0;

    for (var i = 0; i < chapterContents.length; i++) {
      final content = chapterContents[i];
      final title = i < chapterTitles.length ? chapterTitles[i] : '第${i + 1}章';
      var occurrence = 0;

      for (final match in pattern.allMatches(content)) {
        final start = match.start;
        final end = match.end;
        final matchedText = content.substring(start, end);

        var ctxStart = (start - contextLength).clamp(0, content.length);
        var ctxEnd = (end + contextLength).clamp(0, content.length);
        var contextPreview = content.substring(ctxStart, ctxEnd);

        if (!contextPreview.contains(matchedText)) {
          ctxStart = (start - contextLength * 3).clamp(0, content.length);
          ctxEnd = (end + contextLength * 3).clamp(0, content.length);
          contextPreview = content.substring(ctxStart, ctxEnd);
          snippetFixed++;
        } else {
          snippetOk++;
        }

        final keywordIndex = start - ctxStart;
        if (keywordIndex >= 0 && keywordIndex < contextPreview.length) {
          final relativePreviewStart = (keywordIndex - contextLength).clamp(
            0,
            contextPreview.length,
          );
          final relativePreviewEnd =
              (keywordIndex + matchedText.length + contextLength).clamp(
                0,
                contextPreview.length,
              );
          contextPreview = contextPreview.substring(
            relativePreviewStart,
            relativePreviewEnd,
          );
          ctxStart += relativePreviewStart;
          ctxEnd = ctxStart + contextPreview.length;
        }

        if (ctxStart > 0) contextPreview = '…$contextPreview';
        if (ctxEnd < content.length) contextPreview = '$contextPreview…';

        hits.add(
          SearchHit(
            chapterIndex: i,
            chapterTitle: TextSanitizer.displayText(title),
            startOffset: start,
            endOffset: end,
            matchedText: TextSanitizer.displayText(matchedText),
            contextPreview: TextSanitizer.displayText(contextPreview),
            occurrenceIndex: occurrence,
          ),
        );
        occurrence++;
      }
    }

    if (hits.isNotEmpty) {
      LogHelper.info(
        '[搜索结果] 总结果${hits.length}, snippet包含关键词=$snippetOk, 扩大窗口修正=$snippetFixed',
      );
    }

    return hits;
  }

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
        )
        .map(
          (h) => SearchHit(
            chapterIndex: chapterIndex,
            chapterTitle: TextSanitizer.displayText(chapterTitle),
            startOffset: h.startOffset,
            endOffset: h.endOffset,
            matchedText: TextSanitizer.displayText(h.matchedText),
            contextPreview: TextSanitizer.displayText(h.contextPreview),
            occurrenceIndex: h.occurrenceIndex,
          ),
        )
        .toList();
  }
}
