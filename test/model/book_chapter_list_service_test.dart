import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/book_chapter_list.dart';

void main() {
  group('BookChapterListService', () {
    test('builds toc AnalyzeUrl with Legado request options', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'Test Source',
        header: '{"X-Source":"source"}',
      );
      const book = Book(
        bookUrl: 'https://example.com/book/1',
        tocUrl: 'https://example.com/api/toc',
        name: 'Demo',
      );

      final analyzeUrl = BookChapterListService.buildTocAnalyzeUrlForTest(
        source: source,
        book: book,
        url:
            '/api/toc,{"method":"POST","headers":{"X-Toc":"toc"},"body":{"id":"1"},"charset":"gbk","retry":2}',
      );

      expect(analyzeUrl.url, 'https://example.com/api/toc');
      expect(analyzeUrl.isPost(), isTrue);
      expect(analyzeUrl.body, '{"id":"1"}');
      expect(analyzeUrl.charset, 'gbk');
      expect(analyzeUrl.retry, 2);
      expect(analyzeUrl.headers['X-Source'], 'source');
      expect(analyzeUrl.headers['X-Toc'], 'toc');
      expect(analyzeUrl.headers['Referer'], 'https://example.com/book/1');
    });
  });
}
