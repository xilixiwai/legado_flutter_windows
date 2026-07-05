import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/model/search_result_aggregator.dart';

void main() {
  group('SearchResultAggregator', () {
    test('keeps same-name books from different origins separate when author is empty', () {
      final results = [
        const SearchBook(
          bookUrl: 'https://site-a.example/book/1',
          origin: 'https://site-a.example',
          originName: 'A',
          name: '同名书',
          author: '',
        ),
        const SearchBook(
          bookUrl: 'https://site-b.example/book/1',
          origin: 'https://site-b.example',
          originName: 'B',
          name: '同名书',
          author: '',
        ),
      ];

      final aggregated = SearchResultAggregator.aggregate(results, keyword: '同名书');

      expect(aggregated, hasLength(2));
      expect(aggregated[0].bookUrl, isNot(aggregated[1].bookUrl));
    });

    test('merges repeated results from same origin', () {
      final results = [
        const SearchBook(
          bookUrl: 'https://site-a.example/book/1',
          origin: 'https://site-a.example',
          originName: 'A',
          name: '书名',
          author: '作者',
        ),
        const SearchBook(
          bookUrl: 'https://site-a.example/book/1',
          origin: 'https://site-a.example',
          originName: 'A',
          name: '书名',
          author: '作者',
          intro: '更长的简介',
        ),
      ];

      final aggregated = SearchResultAggregator.aggregate(results, keyword: '书名');

      expect(aggregated, hasLength(1));
      expect(aggregated.first.intro, '更长的简介');
      expect(SearchResultAggregator.getSourceCount(aggregated.first), 2);
    });
  });
}
