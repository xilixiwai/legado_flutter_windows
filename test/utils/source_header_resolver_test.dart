import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/source_header_resolver.dart';

void main() {
  group('SourceHeaderResolver', () {
    test('parses JSON headers and resolves templates', () {
      final headers = SourceHeaderResolver.parse(
        '{"Referer":"{{base}}","X-Page":"{{page+1}}","Cookie":"sid={{sid}}"}',
        baseUrl: 'https://example.com',
        variables: {'base': 'https://ref.example', 'page': 2, 'sid': 'abc'},
      );

      expect(headers['Referer'], 'https://ref.example');
      expect(headers['X-Page'], '3');
      expect(headers['Cookie'], 'sid=abc');
    });

    test('parses permissive JS object headers', () {
      final headers = SourceHeaderResolver.parse(
        '{User-Agent: "UA/{{page}}", Accept: "text/html"}',
        baseUrl: 'https://example.com',
        variables: {'page': 5},
      );

      expect(headers['User-Agent'], 'UA/5');
      expect(headers['Accept'], 'text/html');
    });

    test('parses plain header lines', () {
      final headers = SourceHeaderResolver.parse(
        'Referer: {{ref}}\nX-Test: ok',
        baseUrl: 'https://example.com',
        variables: {'ref': 'https://source.example/book'},
      );

      expect(headers['Referer'], 'https://source.example/book');
      expect(headers['X-Test'], 'ok');
    });
  });
}
