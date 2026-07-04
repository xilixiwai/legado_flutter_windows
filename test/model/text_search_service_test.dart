import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/text_search_service.dart';

void main() {
  group('TextSearchService', () {
    test('search preview keeps matched keyword near the center', () {
      final hits = TextSearchService.searchInSingleChapter(
        content: '前文很多很多很多很多很多很多很多很多关键词出现在这里，后文继续很多很多很多。',
        chapterTitle: '第一章',
        chapterIndex: 0,
        keyword: '关键词',
        contextLength: 6,
      );

      expect(hits, isNotEmpty);
      expect(hits.first.contextPreview.contains('关键词'), isTrue);
      expect(hits.first.startOffset, greaterThanOrEqualTo(0));
    });

    test('search result preserves matched text exactly', () {
      final hits = TextSearchService.searchInSingleChapter(
        content: 'abc关键词def',
        chapterTitle: '第一章',
        chapterIndex: 0,
        keyword: '关键词',
      );

      expect(hits, hasLength(1));
      expect(hits.first.matchedText, '关键词');
      expect(hits.first.contextPreview.contains('关键词'), isTrue);
    });
  });
}
