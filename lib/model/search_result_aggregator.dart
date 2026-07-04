import '../data/entities/search_book.dart';

/// 搜索结果聚合器：保守去重、多源合并、权重排序
class SearchResultAggregator {
  static List<SearchBook> aggregate(
    List<SearchBook> results, {
    String keyword = '',
    Map<String, int> sourceWeights = const {},
  }) {
    if (results.isEmpty) return results;

    final groups = <String, List<SearchBook>>{};
    for (final book in results) {
      final key = _dedupKey(book);
      groups.putIfAbsent(key, () => []).add(book);
    }

    final aggregated = <SearchBook>[];
    for (final group in groups.values) {
      aggregated.add(_selectBest(group, sourceWeights));
    }

    aggregated.sort((a, b) => _compare(a, b, keyword, sourceWeights));
    return aggregated;
  }

  static String _dedupKey(SearchBook book) {
    final name = _normalize(book.name);
    final author = _normalize(book.author);
    if (author.isNotEmpty) {
      return '$name|$author';
    }
    final origin = _normalize(book.origin);
    final url = _normalize(book.bookUrl);
    return '$name|$origin|$url';
  }

  static String _normalize(String s) {
    var normalized = s.replaceAll(RegExp(r'\s+'), '');
    for (final ch in const [
      '·',
      '•',
      '・',
      '-',
      '–',
      '—',
      '_',
      '.',
      ',',
      ';',
      ':',
      '!',
      '?',
      '！',
      '？',
      '、',
      '。',
      '(',
      ')',
      '（',
      '）',
      '[',
      ']',
      '【',
      '】',
      '{',
      '}',
      '<',
      '>',
      '《',
      '》',
      '"',
      '“',
      '”',
      '‘',
      '’',
      '\'',
    ]) {
      normalized = normalized.replaceAll(ch, '');
    }
    return normalized.toLowerCase();
  }

  static SearchBook _selectBest(
    List<SearchBook> group,
    Map<String, int> sourceWeights,
  ) {
    if (group.length == 1) {
      return _withSourceCount(group.first, 1);
    }

    group.sort((a, b) {
      final wa = sourceWeights[a.origin] ?? 0;
      final wb = sourceWeights[b.origin] ?? 0;
      if (wa != wb) return wb.compareTo(wa);
      final aCover = _hasText(a.coverUrl);
      final bCover = _hasText(b.coverUrl);
      if (aCover != bCover) return aCover ? -1 : 1;
      final aIntro = _hasText(a.intro);
      final bIntro = _hasText(b.intro);
      if (aIntro != bIntro) return aIntro ? -1 : 1;
      final aLatest = _hasText(a.latestChapterTitle);
      final bLatest = _hasText(b.latestChapterTitle);
      if (aLatest != bLatest) return aLatest ? -1 : 1;
      return a.origin.compareTo(b.origin);
    });

    final best = group.first;
    var bestCover = best.coverUrl;
    if (!_hasText(bestCover)) {
      for (final book in group) {
        if (_hasText(book.coverUrl)) {
          bestCover = book.coverUrl;
          break;
        }
      }
    }

    var bestIntro = best.intro;
    for (final book in group) {
      if (_hasText(book.intro) &&
          (bestIntro == null || book.intro!.length > bestIntro.length)) {
        bestIntro = book.intro;
      }
    }

    var bestLatestChapter = best.latestChapterTitle;
    for (final book in group) {
      if (_hasText(book.latestChapterTitle)) {
        bestLatestChapter = book.latestChapterTitle;
        break;
      }
    }

    final srcCountStr = 'src:${group.length}';
    return best.copyWith(
      coverUrl: bestCover,
      intro: bestIntro,
      latestChapterTitle: bestLatestChapter,
      wordCount: _composeWordCount(best.wordCount, srcCountStr),
    );
  }

  static SearchBook _withSourceCount(SearchBook book, int count) {
    return book.copyWith(
      wordCount: _composeWordCount(book.wordCount, 'src:$count'),
    );
  }

  static String? _composeWordCount(String? current, String srcCount) {
    if (current == null || current.isEmpty) return srcCount;
    if (current.contains('src:')) return current;
    return '$current|$srcCount';
  }

  static bool _hasText(String? value) {
    return value != null && value.trim().isNotEmpty;
  }

  static int _compare(
    SearchBook a,
    SearchBook b,
    String keyword,
    Map<String, int> sourceWeights,
  ) {
    final aScore = _matchScore(a.name, keyword);
    final bScore = _matchScore(b.name, keyword);
    if (aScore != bScore) return aScore.compareTo(bScore);

    final aSrc = _extractSourceCount(a.wordCount);
    final bSrc = _extractSourceCount(b.wordCount);
    if (aSrc != bSrc) return bSrc.compareTo(aSrc);

    final aWeight = sourceWeights[a.origin] ?? 0;
    final bWeight = sourceWeights[b.origin] ?? 0;
    if (aWeight != bWeight) return bWeight.compareTo(aWeight);

    final nameCmp = _normalize(a.name).compareTo(_normalize(b.name));
    if (nameCmp != 0) return nameCmp;

    return _normalize(a.author).compareTo(_normalize(b.author));
  }

  static int _matchScore(String name, String keyword) {
    final normalizedName = _normalize(name);
    final normalizedKeyword = _normalize(keyword);
    if (normalizedKeyword.isEmpty) return 0;
    if (normalizedName == normalizedKeyword) return 0;
    if (normalizedName.startsWith(normalizedKeyword)) return 1;
    if (normalizedName.contains(normalizedKeyword)) return 2;
    return 3;
  }

  static int _extractSourceCount(String? wordCount) {
    if (wordCount == null) return 1;
    final match = RegExp(r'src:(\d+)').firstMatch(wordCount);
    if (match != null) {
      return int.tryParse(match.group(1)!) ?? 1;
    }
    return 1;
  }

  static int getSourceCount(SearchBook book) {
    return _extractSourceCount(book.wordCount);
  }
}
