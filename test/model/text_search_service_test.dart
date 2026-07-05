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

    test('search preview centers the current repeated hit', () {
      final hits = TextSearchService.searchInSingleChapter(
        content: '甲关键词乙xx丙关键词丁xx戊关键词己',
        chapterTitle: '第一章',
        chapterIndex: 0,
        keyword: '关键词',
        contextLength: 4,
      );

      expect(hits, hasLength(3));
      expect(hits[1].contextPreview, contains('丙关键词丁'));
      expect(hits[1].contextPreview, isNot(contains('甲关键词乙')));
      expect(hits[2].contextPreview, contains('戊关键词己'));
      expect(hits[2].contextPreview, isNot(contains('丙关键词丁')));
    });
  });
}
