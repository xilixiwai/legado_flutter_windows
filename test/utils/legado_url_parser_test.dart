import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/legado_url_parser.dart';

String fakeJs(
  String js, {
  required Map<String, dynamic> variables,
  required String baseUrl,
  Object? result,
  bool asExpression = false,
}) {
  final code = js.trim();
  if (code == 'page') return variables['page'].toString();
  if (code == 'key' || code == 'keyword') {
    return Uri.encodeComponent(variables[code]?.toString() ?? '');
  }
  if (code == 'return "allvisit"') return 'allvisit';
  if (code == "return '/book/' + book.id") {
    final book = variables['book'] as Map;
    return '/book/${book['id']}';
  }
  return '';
}

void main() {
  group('LegadoUrlParser', () {
    test('executes @js before resolving relative url', () {
      final request = LegadoUrlParser.parse(
        "@js:return '/book/' + book.id",
        baseUrl: 'https://example.com/root/index.html',
        variables: {
          'book': {'id': '123'},
        },
        jsEvaluator: fakeJs,
      );

      expect(request.url, 'https://example.com/book/123');
      expect(request.method, 'GET');
    });

    test('executes embedded js tag and page template', () {
      final request = LegadoUrlParser.parse(
        '/top/<js>return "allvisit"</js>_{{page}}/',
        baseUrl: 'https://example.com',
        variables: {'page': 3},
        jsEvaluator: fakeJs,
      );

      expect(request.url, 'https://example.com/top/allvisit_3/');
    });

    test('supports Legado page selector syntax', () {
      final firstPage = LegadoUrlParser.parse(
        '/top/allvisit<,{{page}}>/',
        baseUrl: 'https://example.com',
        variables: {'page': 1},
        jsEvaluator: fakeJs,
      );
      final secondPage = LegadoUrlParser.parse(
        '/top/allvisit<,{{page}}>/',
        baseUrl: 'https://example.com',
        variables: {'page': 2},
        jsEvaluator: fakeJs,
      );

      expect(firstPage.url, 'https://example.com/top/allvisit/');
      expect(secondPage.url, 'https://example.com/top/allvisit2/');
    });

    test('applies page selectors to URL without stripping XML POST body', () {
      final options = jsonEncode({
        'method': 'POST',
        'body':
            '<?xml version="1.0"?><page>{{page}}</page><query>{key}</query>',
      });
      final request = LegadoUrlParser.parse(
        '/api/list<,{{page}}>,$options',
        baseUrl: 'https://example.com',
        variables: {'page': 2, 'key': '中文 query'},
      );

      expect(request.url, 'https://example.com/api/list2');
      expect(
        request.body,
        '<?xml version="1.0"?><page>2</page><query>%E4%B8%AD%E6%96%87%20query</query>',
      );
    });

    test('evaluates simple page arithmetic without js runtime', () {
      final request = LegadoUrlParser.parse(
        '/api/rank?start={{(page-1)*20}}&page={{page+1}}',
        baseUrl: 'https://example.com',
        variables: {'page': 4},
      );

      expect(request.url, 'https://example.com/api/rank?start=60&page=5');
    });

    test('parses url options after template replacement', () {
      final request = LegadoUrlParser.parse(
        '/api/search?q={{key}},{"method":"POST","headers":{"X-From":"test"},"body":{"page":"{{page}}"},"charset":"gbk","retry":2,"webView":true,"webViewDelayTime":1200,"bodyJs":"return result"}',
        baseUrl: 'https://example.com',
        variables: {'key': 'test query', 'page': 5},
        jsEvaluator: fakeJs,
      );

      expect(request.url, 'https://example.com/api/search?q=test%20query');
      expect(request.method, 'POST');
      expect(request.headers?['X-From'], 'test');
      expect(request.body, '{"page":"5"}');
      expect(request.charset, 'gbk');
      expect(request.retry, 2);
      expect(request.useWebView, isTrue);
      expect(request.webViewDelayTime, 1200);
      expect(request.bodyJs, 'return result');
    });

    test('parses proxy url option', () {
      final request = LegadoUrlParser.parse('''/api,{
          "proxy":"http://127.0.0.1:7890",
          "headers":{"X-From":"test"}
        }''', baseUrl: 'https://example.com');

      expect(request.url, 'https://example.com/api');
      expect(request.proxy, 'http://127.0.0.1:7890');
      expect(request.headers?['X-From'], 'test');
    });

    test('parses encoded url options from resolved explore urls', () {
      final request = LegadoUrlParser.parse(
        'https://example.com/api/cate/,%7B%22method%22%3A%22POST%22%2C%22body%22%3A%7B%22page%22%3A%22%7B%7Bpage%7D%7D%22%7D%7D',
        baseUrl: 'https://example.com',
        variables: {'page': 2},
      );

      expect(request.url, 'https://example.com/api/cate/');
      expect(request.method, 'POST');
      expect(request.body, '{"page":"2"}');
    });

    test('webJs option implies WebView loading', () {
      final request = LegadoUrlParser.parse(
        '/reader,{"webJs":"return document.body.innerText"}',
        baseUrl: 'https://example.com',
      );

      expect(request.url, 'https://example.com/reader');
      expect(request.useWebView, isTrue);
      expect(request.webJs, 'return document.body.innerText');
    });

    test('preserves special schemes and dynamic scripts that cannot run', () {
      final importLink = LegadoUrlParser.parse(
        'yuedu://booksource/importonline?src=https://example.com/s.json',
        baseUrl: 'https://example.com',
      );
      final badScript = LegadoUrlParser.parse(
        '@js:return missing.value',
        baseUrl: 'https://example.com',
        jsEvaluator: fakeJs,
      );

      expect(
        importLink.url,
        'yuedu://booksource/importonline?src=https://example.com/s.json',
      );
      expect(badScript.url, '');
    });
  });
}
