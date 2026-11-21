import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/model/source_rate_limiter.dart';
import 'package:legado_windows/model/web_book.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

enum _Entry { search, explore }

void main() {
  late HttpServer server;
  late StreamSubscription<HttpRequest> subscription;
  late String baseUrl;
  late List<_RequestProbe> requests;

  setUp(() async {
    // Use the installed native engine. Missing/broken JS must fail these real
    // consumer contracts, rather than silently skip an unsupported rule.
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    JsRuntime.resetLibraryCacheForTesting();
    SourceRateLimiter.resetForTest();
    SourceCookieStore.replaceAll({});
    SourceCookieStore.clearPersistence();
    SourceLoginHeaderStore.replaceAll({});
    requests = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    subscription = server.listen((request) async {
      await _respond(request, requests);
    });
  });

  tearDown(() async {
    await server.close(force: true);
    await subscription.cancel();
    SourceCookieStore.replaceAll({});
    SourceCookieStore.clearPersistence();
    SourceLoginHeaderStore.replaceAll({});
    SourceRateLimiter.resetForTest();
    JsRuntime.resetLibraryCacheForTesting();
  });

  for (final entry in _Entry.values) {
    group('WebBook ${entry.name} main request options', () {
      test('HEAD reaches transport and has no response body', () async {
        final books = await _request(
          entry,
          baseUrl,
          path: '/head',
          options: {'method': 'HEAD'},
          rules: {
            'bookList': '''@js:return [JSON.stringify({
              name: result === '' ? 'empty-head' : 'unexpected-body',
              url: '/book/head'
            })];''',
            'name': r'$.name',
            'bookUrl': r'$.url',
          },
        );

        expect(requests, hasLength(1));
        expect(requests.single.method, 'HEAD');
        expect(requests.single.body, isEmpty);
        expect(books.single.name, 'empty-head');
        expect(books.single.bookUrl, '$baseUrl/book/head');
      });

      for (final type in ['binary', 'image/png', '']) {
        test('type $type returns exact hex and bypasses bodyJs', () async {
          // Pinned AnalyzeUrl.kt returns hex for any non-null type, including
          // an empty value, before bodyJs or text decoding.
          final books = await _request(
            entry,
            baseUrl,
            path: '/bytes',
            options: {'type': type, 'bodyJs': '"bodyJs-must-not-run"'},
            rules: {
              'bookList': '''@js:return [JSON.stringify({
                name:String(result), url:'/book/bytes'
              })];''',
              'name': r'$.name',
              'bookUrl': r'$.url',
            },
          );

          expect(books, hasLength(1));
          expect(books.single.name, '00ff80417f');
          expect(books.single.bookUrl, '$baseUrl/book/bytes');
          expect(requests, hasLength(1));
          expect(requests.single.method, 'GET');
        });
      }

      test(
        'default UTF-8 form encodes once and preserves escaped values',
        () async {
          final books = await _request(
            entry,
            baseUrl,
            options: {
              'method': 'POST',
              'body': 'q=中文 空格&fixed=a%2Fb&value=a=b',
            },
          );

          expect(books.single.name, 'fixture-book');
          expect(requests, hasLength(1));
          expect(requests.single.method, 'POST');
          expect(
            requests.single.contentType,
            startsWith('application/x-www-form-urlencoded'),
          );
          expect(
            requests.single.body,
            'q=%E4%B8%AD%E6%96%87+%E7%A9%BA%E6%A0%BC&fixed=a%2Fb&value=a%3Db',
          );
        },
      );

      test('default form uses declared GBK without double encoding', () async {
        await _request(
          entry,
          baseUrl,
          options: {
            'method': 'POST',
            'charset': 'gbk',
            'body': 'q=你好 世界&fixed=a%2Fb',
          },
        );

        expect(requests, hasLength(1));
        expect(requests.single.method, 'POST');
        expect(
          requests.single.contentType,
          startsWith('application/x-www-form-urlencoded'),
        );
        expect(requests.single.body, 'q=%C4%E3%BA%C3+%CA%C0%BD%E7&fixed=a%2Fb');
      });

      test(
        'source response charset does not change default UTF-8 POST',
        () async {
          final books = await _request(
            entry,
            baseUrl,
            sourceCharset: 'gbk',
            options: {'method': 'POST', 'body': 'q=你好 世界&fixed=a%2Fb'},
          );

          expect(books.single.name, 'fixture-book');
          expect(requests, hasLength(1));
          expect(requests.single.method, 'POST');
          expect(
            requests.single.contentType,
            startsWith('application/x-www-form-urlencoded'),
          );
          expect(
            requests.single.body,
            'q=%E4%BD%A0%E5%A5%BD+%E4%B8%96%E7%95%8C&fixed=a%2Fb',
          );
        },
      );

      test('XML POST infers XML MIME and preserves its raw body', () async {
        const xml =
            '<?xml version="1.0"?><page>{{page}}</page><query><q>中文 空格</q></query>';
        await _request(
          entry,
          baseUrl,
          options: {'method': 'POST', 'body': xml},
        );

        expect(requests, hasLength(1));
        expect(requests.single.method, 'POST');
        expect(requests.single.contentType, startsWith('application/xml'));
        expect(
          requests.single.body,
          '<?xml version="1.0"?><page>2</page><query><q>中文 空格</q></query>',
        );
      });

      test(
        'JSON POST keeps JSON MIME, page template, and a single send',
        () async {
          final books = await _request(
            entry,
            baseUrl,
            options: {
              'method': 'POST',
              'body': {'q': '中文 空格', 'page': '{{page}}'},
            },
          );

          expect(books.single.name, 'fixture-book');
          expect(requests, hasLength(1));
          expect(requests.single.method, 'POST');
          expect(requests.single.contentType, startsWith('application/json'));
          expect(jsonDecode(requests.single.body), {'q': '中文 空格', 'page': '2'});
        },
      );

      test('source mixed-case explicit MIME preserves raw POST text', () async {
        const body = 'q=中文 空格&fixed=a%2Fb';
        await _request(
          entry,
          baseUrl,
          sourceHeaders: {'cOnTeNt-TyPe': 'text/plain; charset=UTF-8'},
          options: {'method': 'POST', 'body': body},
        );

        expect(requests, hasLength(1));
        expect(requests.single.contentType, startsWith('text/plain'));
        expect(requests.single.body, body);
      });

      test(
        'URL MIME overrides source MIME regardless of header case',
        () async {
          const body = 'q=中文 空格&fixed=a%2Fb';
          await _request(
            entry,
            baseUrl,
            sourceHeaders: {
              'Content-Type': 'application/json',
              'X-Source': 'source-kept',
            },
            options: {
              'method': 'POST',
              'body': body,
              'headers': {
                'cOnTeNt-TyPe': 'text/plain; charset=UTF-8',
                'X-Rule': 'option-kept',
              },
            },
          );

          expect(requests, hasLength(1));
          expect(requests.single.contentType, startsWith('text/plain'));
          expect(requests.single.body, body);
          expect(requests.single.sourceHeader, 'source-kept');
          expect(requests.single.ruleHeader, 'option-kept');
        },
      );

      test(
        'an empty explicit Content-Type still permits form inference',
        () async {
          await _request(
            entry,
            baseUrl,
            sourceHeaders: {'Content-Type': ''},
            options: {'method': 'POST', 'body': 'q=中文 空格'},
          );

          expect(requests, hasLength(1));
          expect(
            requests.single.contentType,
            startsWith('application/x-www-form-urlencoded'),
          );
          expect(
            requests.single.body,
            'q=%E4%B8%AD%E6%96%87+%E7%A9%BA%E6%A0%BC',
          );
        },
      );

      test('explicit form MIME retains Android raw-body precedence', () async {
        const body = 'q=你好 世界&fixed=a%2Fb';
        await _request(
          entry,
          baseUrl,
          options: {
            'method': 'POST',
            'charset': 'gbk',
            'headers': {'content-type': 'application/x-www-form-urlencoded'},
            'body': body,
          },
        );

        expect(requests, hasLength(1));
        expect(
          requests.single.contentType,
          startsWith('application/x-www-form-urlencoded'),
        );
        expect(requests.single.body, body);
      });

      test('normal GET and bodyJs retain the final redirect URL', () async {
        final books = await _request(
          entry,
          baseUrl,
          path: '/redirect',
          options: {
            'bodyJs': '''JSON.stringify([{
              name:result+'|'+baseUrl,url:'relative-book'
            }])''',
          },
        );

        expect(books, hasLength(1));
        expect(books.single.name, 'main-body|$baseUrl/nested/final/index.html');
        expect(books.single.bookUrl, '$baseUrl/nested/final/relative-book');
        expect(books.single.origin, baseUrl);
        expect(requests.map((request) => request.path), [
          '/redirect',
          '/nested/final/index.html',
        ]);
        expect(requests.every((request) => request.method == 'GET'), isTrue);
      });
    });
  }
}

Future<List<SearchBook>> _request(
  _Entry entry,
  String baseUrl, {
  String path = '/capture',
  Map<String, dynamic> options = const {},
  Map<String, String>? sourceHeaders,
  String? sourceCharset,
  Map<String, String>? rules,
}) async {
  final ruleJson = jsonEncode(
    rules ?? {'bookList': r'$[*]', 'name': r'$.name', 'bookUrl': r'$.url'},
  );
  final url = '$baseUrl$path,${jsonEncode(options)}';
  final source = BookSource(
    bookSourceUrl: baseUrl,
    bookSourceName: 'Main options fixture',
    concurrentRate: '0',
    header: sourceHeaders == null ? null : jsonEncode(sourceHeaders),
    charset: sourceCharset,
    searchUrl: url,
    exploreUrl: url,
    ruleSearch: ruleJson,
    ruleExplore: ruleJson,
  );
  return (entry == _Entry.search
          ? WebBook.searchBook(source: source, keyword: 'fixture', page: 2)
          : WebBook.exploreBooks(source: source, page: 2))
      .timeout(const Duration(seconds: 8));
}

Future<void> _respond(HttpRequest request, List<_RequestProbe> requests) async {
  final body = await utf8.decoder.bind(request).join();
  requests.add(
    _RequestProbe(
      method: request.method,
      path: request.uri.path,
      body: body,
      contentType: request.headers.value(HttpHeaders.contentTypeHeader) ?? '',
      sourceHeader: request.headers.value('X-Source'),
      ruleHeader: request.headers.value('X-Rule'),
    ),
  );
  switch (request.uri.path) {
    case '/head':
      request.response.write('a GET would incorrectly expose this body');
    case '/bytes':
      request.response
        ..headers.contentType = ContentType.binary
        ..add([0, 255, 128, 65, 127]);
    case '/redirect':
      request.response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader, '/nested/final/index.html')
        ..write('redirect-intermediate');
    case '/nested/final/index.html':
      request.response.write('main-body');
    default:
      request.response
        ..headers.contentType = ContentType.json
        ..write(
          jsonEncode([
            {'name': 'fixture-book', 'url': '/book/fixture'},
          ]),
        );
  }
  await request.response.close();
}

class _RequestProbe {
  final String method;
  final String path;
  final String body;
  final String contentType;
  final String? sourceHeader;
  final String? ruleHeader;

  const _RequestProbe({
    required this.method,
    required this.path,
    required this.body,
    required this.contentType,
    this.sourceHeader,
    this.ruleHeader,
  });
}
