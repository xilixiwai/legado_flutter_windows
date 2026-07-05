import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_url.dart';

void main() {
  group('AnalyzeUrl', () {
    group('basic url parsing', () {
      test('simple url', () {
        final url = AnalyzeUrl('https://example.com');
        expect(url.url, 'https://example.com');
        expect(url.method, 'GET');
      });

      test('url with base', () {
        final url = AnalyzeUrl('/path/to/resource', baseUrl: 'https://example.com');
        expect(url.url, 'https://example.com/path/to/resource');
      });

      test('absolute url ignores base', () {
        final url = AnalyzeUrl('https://other.com/path', baseUrl: 'https://example.com');
        expect(url.url, 'https://other.com/path');
      });
    });

    group('page replacement', () {
      test('{{page}} replacement', () {
        final url = AnalyzeUrl('https://example.com?page={{page}}', page: 3);
        expect(url.url, 'https://example.com?page=3');
      });

      test('{{page-1}} replacement', () {
        final url = AnalyzeUrl('https://example.com?page={{page-1}}', page: 3);
        expect(url.url, 'https://example.com?page=2');
      });

      test('{{page+1}} replacement', () {
        final url = AnalyzeUrl('https://example.com?page={{page+1}}', page: 3);
        expect(url.url, 'https://example.com?page=4');
      });

      test('<page> replacement', () {
        final url = AnalyzeUrl('https://example.com?page=<page>', page: 5);
        expect(url.url, 'https://example.com?page=5');
      });
    });

    group('method parsing', () {
      test('@post: prefix', () {
        final url = AnalyzeUrl('@post:https://example.com/api');
        expect(url.url, 'https://example.com/api');
        expect(url.method, 'POST');
      });

      test('{method=POST} header', () {
        final url = AnalyzeUrl('https://example.com{method=POST}');
        expect(url.url, 'https://example.com');
        expect(url.method, 'POST');
      });
    });

    group('headers parsing', () {
      test('{headers={}} header', () {
        final url = AnalyzeUrl('https://example.com{headers={Content-Type=application/json}}');
        expect(url.url, 'https://example.com');
        expect(url.headers['Content-Type'], 'application/json');
      });
    });

    group('body parsing', () {
      test('@body: prefix', () {
        final url = AnalyzeUrl('https://example.com@api@body:data=test');
        expect(url.url, 'https://example.com@api');
        expect(url.body, 'data=test');
      });
    });

    group('search params', () {
      test('replace search params', () {
        final url = AnalyzeUrl(
          'https://example.com/search?q={key}',
          searchParams: {'key': 'test query'},
        );
        expect(url.url, 'https://example.com/search?q=test%20query');
      });
    });

    group('search url building', () {
      test('buildSearchUrl supports {{key}} and {key}', () {
        final modern = AnalyzeUrl.buildSearchUrl(
          searchUrl: 'https://example.com/search?q={{key}}',
          keyword: 'test query',
        );
        expect(modern, 'https://example.com/search?q=test%20query');

        final legacy = AnalyzeUrl.buildSearchUrl(
          searchUrl: 'https://example.com/search?q={key}',
          keyword: 'test query',
        );
        expect(legacy, 'https://example.com/search?q=test%20query');
      });
    });

    group('toUrlOption', () {
      test('creates UrlOption', () {
        final url = AnalyzeUrl('https://example.com', headers: {'Cookie': 'test'});
        final option = url.toUrlOption();
        expect(option.url, 'https://example.com');
        expect(option.method, 'GET');
        expect(option.headers['Cookie'], 'test');
      });
    });

    group('static builders', () {
      test('buildSearchUrl', () {
        final url = AnalyzeUrl.buildSearchUrl(
          searchUrl: 'https://example.com/search?q={{key}}&page={{page}}',
          keyword: 'test',
          page: 2,
        );
        expect(url, 'https://example.com/search?q=test&page=2');
      });

      test('buildExploreUrl', () {
        final url = AnalyzeUrl.buildExploreUrl(
          exploreUrl: 'https://example.com/explore?page={{page}}',
          page: 3,
        );
        expect(url, 'https://example.com/explore?page=3');
      });
    });
  });
}
