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

    test('extracts import link embedded in a webpage navigation url', () {
      const link =
          'https://www.yckceo.com/go?target=yuedu%3A%2F%2Fbooksource%2Fimportonline%3Fsrc%3Dhttps%253A%252F%252Fexample.com%252Fsources.json';

      expect(SourceImportLinkResolver.isBookSourceImportLink(link), isTrue);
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

    test('extracts the real source-repository button', () {
      const html =
          '<a href="yuedu://booksource/importonline?src=https://www.yckceo.com/yuedu/shuyuan/json/id/8141.json" type="button">3.x一键导入</a>';
      expect(
        SourceImportLinkResolver.resolveBookSourceUrl(html),
        'https://www.yckceo.com/yuedu/shuyuan/json/id/8141.json',
      );
    });

    test('does not include a single-quoted onclick suffix in src', () {
      const action =
          "add('legado://booksource/importonline?src=https%3A%2F%2Fexample.com%2Fs.json');";
      expect(
        SourceImportLinkResolver.resolveBookSourceUrl(action),
        'https://example.com/s.json',
      );
    });

    test(
      'supports mixed case legado protocol and preserves encoded source query',
      () {
        final src = 'https://example.com/s.json?token=a&key=b+c';
        expect(
          SourceImportLinkResolver.resolveBookSourceUrl(
            'LEGADO://booksource/importonline?src=${Uri.encodeComponent(src)}',
          ),
          src,
        );
      },
    );

    test(
      'does not treat ordinary or other action links as book-source imports',
      () {
        for (final value in [
          'https://example.com/source.json',
          'yuedu://rss/importonline?src=x',
          'yuedu://booksource/other?src=x',
        ]) {
          expect(
            SourceImportLinkResolver.isBookSourceImportLink(value),
            isFalse,
          );
        }
      },
    );
  });
}
