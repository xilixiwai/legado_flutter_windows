import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/model/search_result_aggregator.dart';

void main() {
  group('SearchResultAggregator', () {
    test(
      'keeps same-name books from different origins separate when author is empty',
      () {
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

        final aggregated = SearchResultAggregator.aggregate(
          results,
          keyword: '同名书',
        );

        expect(aggregated, hasLength(2));
        expect(aggregated[0].bookUrl, isNot(aggregated[1].bookUrl));
      },
    );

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

      final aggregated = SearchResultAggregator.aggregate(
        results,
        keyword: '书名',
      );

      expect(aggregated, hasLength(1));
      expect(aggregated.first.intro, '更长的简介');
      expect(SearchResultAggregator.getSourceCount(aggregated.first), 2);
    });

    test(
      'merges duplicate books across pages without reordering existing results',
      () {
        final existing = SearchResultAggregator.aggregate([
          const SearchBook(
            bookUrl: 'https://site-a.example/book/1',
            origin: 'https://site-a.example',
            originName: 'A',
            name: '第一本',
            author: '作者甲',
          ),
          const SearchBook(
            bookUrl: 'https://site-a.example/book/2',
            origin: 'https://site-a.example',
            originName: 'A',
            name: '第二本',
            author: '作者乙',
          ),
        ]);
        final incoming = SearchResultAggregator.aggregate([
          const SearchBook(
            bookUrl: 'https://site-b.example/book/1',
            origin: 'https://site-b.example',
            originName: 'B',
            name: '第一本',
            author: '作者甲',
            intro: '来自下一页的更完整简介',
          ),
          const SearchBook(
            bookUrl: 'https://site-b.example/book/3',
            origin: 'https://site-b.example',
            originName: 'B',
            name: '第三本',
            author: '作者丙',
          ),
        ]);

        final merged = SearchResultAggregator.mergePages(existing, incoming);

        expect(merged, hasLength(3));
        expect(merged.map((book) => book.name), ['第一本', '第二本', '第三本']);
        expect(merged.first.intro, '来自下一页的更完整简介');
        expect(SearchResultAggregator.getSourceCount(merged.first), 2);
      },
    );
  });
}
