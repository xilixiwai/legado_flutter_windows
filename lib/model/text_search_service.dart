import '../utils/logger.dart';

/// 正文搜索结果
class SearchHit {
  final int chapterIndex;
  final String chapterTitle;
  final int startOffset;
  final int endOffset;
  final String matchedText;
  final String contextPreview;
  /// 该命中在章节内的第几次出现（0-based，用于 next/prev 精确定位）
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
  String toString() => 'SearchHit(ch$chapterIndex#$occurrenceIndex: "$matchedText")';
}

/// 搜索会话：管理搜索结果列表和当前激活索引
///
/// 所有搜索状态集中管理，避免分散在多个字段中导致不一致。
class SearchSession {
  final String keyword;
  final List<SearchHit> hits = [];
  int _activeIndex = -1;
  bool _isDone = false;

  SearchSession(this.keyword);

  /// 当前激活的搜索命中
  SearchHit? get activeHit => _activeIndex >= 0 && _activeIndex < hits.length
      ? hits[_activeIndex]
      : null;

  /// 当前激活索引（0-based，-1 表示无激活）
  int get activeIndex => _activeIndex;

  /// 总命中数
  int get totalCount => hits.length;

  /// 是否搜索完成
  bool get isDone => _isDone;

  /// 计数显示文本，如 "3/18"
  String get counterText => _activeIndex >= 0 && hits.isNotEmpty
      ? '${_activeIndex + 1}/${hits.length}'
      : hits.isNotEmpty ? '0/${hits.length}' : '';

  /// 设置激活索引并返回对应的 SearchHit
  SearchHit? setActiveIndex(int index) {
    if (index >= 0 && index < hits.length) {
      _activeIndex = index;
      return hits[index];
    }
    return null;
  }

  /// 根据 SearchHit 查找并设置激活索引
  int indexOf(SearchHit hit) {
    final idx = hits.indexOf(hit);
    if (idx >= 0) _activeIndex = idx;
    return idx;
  }

  /// 下一个命中
  SearchHit? next() {
    if (_activeIndex < hits.length - 1) {
      _activeIndex++;
      return hits[_activeIndex];
    }
    return null;
  }

  /// 上一个命中
  SearchHit? previous() {
    if (_activeIndex > 0) {
      _activeIndex--;
      return hits[_activeIndex];
    }
    return null;
  }

  /// 批量添加搜索结果
  void addHits(List<SearchHit> newHits) {
    hits.addAll(newHits);
  }

  /// 标记搜索完成
  void markDone() {
    _isDone = true;
  }

  /// 重置
  void reset() {
    hits.clear();
    _activeIndex = -1;
    _isDone = false;
  }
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

    var snippetOk = 0;
    var snippetFixed = 0;

    for (var i = 0; i < chapterContents.length; i++) {
      final content = chapterContents[i];
      final title = i < chapterTitles.length ? chapterTitles[i] : '第${i + 1}章';
      var occurrence = 0; // 章节内命中计数

      for (final match in pattern.allMatches(content)) {
        final start = match.start;
        final end = match.end;
        final matchedText = content.substring(start, end);

        // 以命中位置为中心截取 snippet
        var ctxStart = (start - contextLength).clamp(0, content.length);
        var ctxEnd = (end + contextLength).clamp(0, content.length);
        var contextPreview = content.substring(ctxStart, ctxEnd);

        // 验证 snippet 包含关键词，不包含则扩大窗口
        if (!contextPreview.contains(matchedText)) {
          ctxStart = (start - contextLength * 3).clamp(0, content.length);
          ctxEnd = (end + contextLength * 3).clamp(0, content.length);
          contextPreview = content.substring(ctxStart, ctxEnd);
          snippetFixed++;
        } else {
          snippetOk++;
        }

        // 添加省略号
        if (ctxStart > 0) contextPreview = '…$contextPreview';
        if (ctxEnd < content.length) contextPreview = '$contextPreview…';

        hits.add(SearchHit(
          chapterIndex: i,
          chapterTitle: title,
          startOffset: start,
          endOffset: end,
          matchedText: matchedText,
          contextPreview: contextPreview,
          occurrenceIndex: occurrence,
        ));
        occurrence++;
      }
    }

    if (hits.isNotEmpty) {
      LogHelper.info('[搜索结果] 总结果=${hits.length}, snippet含关键词=$snippetOk, 扩大窗口修正=$snippetFixed');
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
