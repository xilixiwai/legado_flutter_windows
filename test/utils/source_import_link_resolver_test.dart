import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/source_import_link_resolver.dart';

void main() {
  group('SourceImportLinkResolver', () {
    test('keeps normal http json url', () {
      const url = 'https://example.com/booksource.json';

      expect(SourceImportLinkResolver.resolveBookSourceUrl(url), url);
    });

    test('extracts src from yuedu booksource import link', () {
      const link =
          'yuedu://booksource/importonline?src=https://www.yckceo.com/yuedu/shuyuan/json/id/7544.json';

      expect(
        SourceImportLinkResolver.resolveBookSourceUrl(link),
        'https://www.yckceo.com/yuedu/shuyuan/json/id/7544.json',
      );
      expect(SourceImportLinkResolver.isBookSourceImportLink(link), isTrue);
    });

    test('extracts encoded src from yuedu import link', () {
      const link =
          'yuedu://booksource/importonline?src=https%3A%2F%2Fexample.com%2Fsources.json';

      expect(
        SourceImportLinkResolver.resolveBookSourceUrl(link),
        'https://example.com/sources.json',
      );
    });

    test('rejects import link without src', () {
      expect(
        SourceImportLinkResolver.resolveBookSourceUrl(
          'yuedu://booksource/importonline',
        ),
        isNull,
      );
    });
  });
}
