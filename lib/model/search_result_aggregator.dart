import '../data/entities/search_book.dart';
import '../data/entities/book_source.dart';

/// 搜索结果聚合器：去重、多源聚合、权重排序
class SearchResultAggregator {
  /// 对搜索结果进行去重和聚合
  /// - 同名同作者的书合并为一条，保留最佳来源
  /// - sourceCount 记录来源数量
  /// - 按 来源数量 > 书名精确匹配 > 权重 排序
  static List<SearchBook> aggregate(
    List<SearchBook> results, {
    String keyword = '',
    Map<String, int> sourceWeights = const {},
  }) {
    if (results.isEmpty) return results;

    // 按 name+author 分组
    final groups = <String, List<SearchBook>>{};
    for (final book in results) {
      final key = _dedupKey(book.name, book.author);
      groups.putIfAbsent(key, () => []).add(book);
    }

    // 从每组中选出最佳结果
    final aggregated = <SearchBook>[];
    for (final group in groups.values) {
      final best = _selectBest(group, keyword, sourceWeights);
      aggregated.add(best);
    }

    // 排序
    aggregated.sort((a, b) => _compare(a, b, keyword));

    return aggregated;
  }

  /// 生成去重 key：规范化书名+作者
  static String _dedupKey(String name, String author) {
    return '${_normalize(name)}|${_normalize(author)}';
  }

  /// 规范化字符串：去除空格、标点、大小写
  static String _normalize(String s) {
    return s
        .replaceAll(RegExp(r'[\s\u3000]'), '') // 全角/半角空格
        .replaceAll(RegExp(r'[·・\-_—]'), '') // 常见分隔符
        .replaceAll(RegExp(r'[《》「」『』【】\(\)（）]'), '') // 括号
        .toLowerCase();
  }

  /// 从同组结果中选择最佳来源
  static SearchBook _selectBest(
    List<SearchBook> group,
    String keyword,
    Map<String, int> sourceWeights,
  ) {
    if (group.length == 1) {
      return group.first.copyWith(
        wordCount: '${group.first.wordCount ?? ''}|src:${group.length}',
      );
    }

    // 排序：权重高的优先
    group.sort((a, b) {
      final wa = sourceWeights[a.origin] ?? 0;
      final wb = sourceWeights[b.origin] ?? 0;
      if (wa != wb) return wb.compareTo(wa);
      // 有封面的优先
      if (a.coverUrl != null && b.coverUrl == null) return -1;
      if (a.coverUrl == null && b.coverUrl != null) return 1;
      // 有简介的优先
      if (a.intro != null && b.intro == null) return -1;
      if (a.intro == null && b.intro != null) return 1;
      return 0;
    });

    final best = group.first;

    // 选择最佳封面（优先来自高权重源的封面）
    String? bestCover = best.coverUrl;
    if (bestCover == null || bestCover.isEmpty) {
      for (final book in group) {
        if (book.coverUrl != null && book.coverUrl!.isNotEmpty) {
          bestCover = book.coverUrl;
          break;
        }
      }
    }

    // 选择最佳简介（最长的）
    String? bestIntro = best.intro;
    for (final book in group) {
      if (book.intro != null &&
          (bestIntro == null || book.intro!.length > bestIntro.length)) {
        bestIntro = book.intro;
      }
    }

    // 选择最新章节（来自任意源）
    String? bestLatestChapter = best.latestChapterTitle;
    for (final book in group) {
      if (book.latestChapterTitle != null &&
          book.latestChapterTitle!.isNotEmpty) {
        bestLatestChapter = book.latestChapterTitle;
        break;
      }
    }

    // 用 |src:N 编码来源数量到 wordCount 字段（复用已有字段传递信息）
    final srcCountStr = 'src:${group.length}';

    return best.copyWith(
      coverUrl: bestCover,
      intro: bestIntro,
      latestChapterTitle: bestLatestChapter,
      wordCount: best.wordCount != null && best.wordCount!.isNotEmpty
          ? '${best.wordCount}|$srcCountStr'
          : srcCountStr,
    );
  }

  /// 排序：书名精确匹配 > 来源数量 > 权重
  static int _compare(SearchBook a, SearchBook b, String keyword) {
    if (keyword.isNotEmpty) {
      final aExact = _normalize(a.name).contains(_normalize(keyword));
      final bExact = _normalize(b.name).contains(_normalize(keyword));
      if (aExact && !bExact) return -1;
      if (!aExact && bExact) return 1;
    }

    final aSrc = _extractSourceCount(a.wordCount);
    final bSrc = _extractSourceCount(b.wordCount);
    if (aSrc != bSrc) return bSrc.compareTo(aSrc);

    return 0;
  }

  /// 从 wordCount 字段中提取来源数量
  static int _extractSourceCount(String? wordCount) {
    if (wordCount == null) return 1;
    final match = RegExp(r'src:(\d+)').firstMatch(wordCount);
    if (match != null) {
      return int.tryParse(match.group(1)!) ?? 1;
    }
    return 1;
  }

  /// 从 wordCount 字段中提取来源数量（公开方法，供 UI 使用）
  static int getSourceCount(SearchBook book) {
    return _extractSourceCount(book.wordCount);
  }
}
