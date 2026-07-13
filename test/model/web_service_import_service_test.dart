import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/web_service_import_service.dart';

void main() {
  group('WebServiceImportService', () {
    test('decodes Legado data wrapper', () {
      final items = WebServiceImportService.decodeItems({
        'data': [
          {'bookUrl': 'https://example.com/book/1'},
        ],
      });

      expect(items.single['bookUrl'], 'https://example.com/book/1');
    });

    test('matches book source by bookUrlPattern before host', () {
      final match = WebServiceImportService.matchBook(
        const Book(
          bookUrl: 'https://book.example.net/1',
          origin: 'https://different.example.org',
        ),
        const [
          BookSource(
            bookSourceUrl: 'https://source.example.org',
            bookSourceName: 'pattern',
            bookUrlPattern: r'book\.example\.net',
          ),
          BookSource(
            bookSourceUrl: 'https://different.example.org/rules',
            bookSourceName: 'host',
          ),
        ],
      );

      expect(match.kind, WebServiceSourceMatchKind.pattern);
      expect(match.source?.bookSourceName, 'pattern');
    });

    test('keeps ambiguous host matches unbound', () {
      final match = WebServiceImportService.matchBook(
        const Book(
          bookUrl: 'https://book.example.com/1',
          origin: 'https://example.com/old',
        ),
        const [
          BookSource(bookSourceUrl: 'https://example.com/a'),
          BookSource(bookSourceUrl: 'https://example.com/b'),
        ],
      );

      expect(match.kind, WebServiceSourceMatchKind.ambiguous);
      expect(match.source, isNull);
    });

    test('recognizes Android local books', () {
      expect(
        WebServiceImportService.isLocalBook(
          const Book(bookUrl: 'content://media/external/file/1'),
        ),
        isTrue,
      );
      expect(
        WebServiceImportService.isLocalBook(
          const Book(bookUrl: 'https://example.com/book/1'),
        ),
        isFalse,
      );
    });
  });
}
