import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

void main() {
  setUp(() {
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
  });

  tearDown(() {
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
  });

  group('SubscriptionParser.prepareWebViewRequest', () {
    test(
      'GET forwards category headers and lets category values override source',
      () {
        final request = SubscriptionParser.prepareWebViewRequest(
          entry: SourceEntry(
            name: 'latest',
            url:
                'https://example.test/list,${jsonEncode({
                  'webView': true,
                  'headers': {'Accept': 'application/json'},
                })}',
          ),
          sourceUrl: 'https://example.test/feed',
          sourceHeader: jsonEncode({
            'User-Agent': 'source-agent',
            'Accept': 'text/html',
            'Referer': 'https://example.test/source',
          }),
        );

        expect(request.method, 'GET');
        expect(request.url, 'https://example.test/list');
        expect(request.headers['Accept'], 'application/json');
        expect(request.headers['Referer'], 'https://example.test/source');
        expect(request.userAgent, 'source-agent');
        expect(request.hasCustomUserAgent, isTrue);
        expect(request.requiresCustomNavigation, isTrue);
      },
    );

    test('POST JSON body preserves explicit content type and UTF-8 bytes', () {
      const body = '{"title":"中文"}';
      final request = SubscriptionParser.prepareWebViewRequest(
        entry: SourceEntry(
          name: 'search',
          url:
              'https://example.test/query,${jsonEncode({
                'webView': true,
                'method': 'POST',
                'body': body,
                'headers': {'Content-Type': 'application/vnd.example+json'},
              })}',
        ),
        sourceUrl: 'https://example.test/feed',
      );

      expect(request.method, 'POST');
      expect(request.body, orderedEquals(utf8.encode(body)));
      expect(request.headers['Content-Type'], 'application/vnd.example+json');
    });

    test('POST form body uses the existing charset encoder', () {
      final request = SubscriptionParser.prepareWebViewRequest(
        entry: SourceEntry(
          name: 'search',
          url:
              'https://example.test/query,${jsonEncode({'webView': true, 'method': 'POST', 'body': 'keyword=中文'})}',
        ),
        sourceUrl: 'https://example.test/feed',
      );

      expect(
        request.headers['Content-Type'],
        'application/x-www-form-urlencoded',
      );
      expect(request.body, 'keyword=%E4%B8%AD%E6%96%87'.codeUnits);
    });

    test('POST GBK form body follows the existing request charset encoding', () {
      final request = SubscriptionParser.prepareWebViewRequest(
        entry: SourceEntry(
          name: 'search',
          url:
              'https://example.test/query,${jsonEncode({'webView': true, 'method': 'POST', 'charset': 'gbk', 'body': 'keyword=中文'})}',
        ),
        sourceUrl: 'https://example.test/feed',
      );

      expect(request.body, 'keyword=%D6%D0%CE%C4'.codeUnits);
    });

    test('preserves persisted login headers and applies the cookie switch', () {
      SourceLoginHeaderStore.saveInMemory('https://example.test/feed', {
        'Authorization': 'Bearer login',
        'Cookie': 'login-session=1',
      });

      final disabled = SubscriptionParser.prepareWebViewRequest(
        entry: const SourceEntry(
          name: 'private',
          url: 'https://example.test/private',
        ),
        sourceUrl: 'https://example.test/feed',
      );
      final enabled = SubscriptionParser.prepareWebViewRequest(
        entry: const SourceEntry(
          name: 'private',
          url: 'https://example.test/private',
        ),
        sourceUrl: 'https://example.test/feed',
        enabledCookieJar: true,
      );

      expect(disabled.headers['Authorization'], 'Bearer login');
      expect(disabled.cookie, isNull);
      expect(enabled.headers['Authorization'], 'Bearer login');
      expect(enabled.cookie, 'login-session=1');
      expect(enabled.headers.keys, isNot(contains('Cookie')));
    });

    test(
      'HEAD is rejected before navigation and implicit GET keeps the old path',
      () {
        expect(
          () => SubscriptionParser.prepareWebViewRequest(
            entry: SourceEntry(
              name: 'head',
              url:
                  'https://example.test/ping,${jsonEncode({'method': 'HEAD'})}',
            ),
            sourceUrl: 'https://example.test/feed',
          ),
          throwsA(
            isA<UnsupportedError>().having(
              (error) => error.message,
              'unsupported method',
              contains('HEAD'),
            ),
          ),
        );
        final get = SubscriptionParser.prepareWebViewRequest(
          entry: const SourceEntry(name: 'home', url: 'https://example.test/'),
          sourceUrl: 'https://example.test/feed',
        );

        expect(get.method, 'GET');
        expect(get.requiresCustomNavigation, isFalse);
      },
    );

    test(
      'enabled shared cookies are returned separately from request headers',
      () {
        SourceCookieStore.save('example.test', 'session=from-store');
        final request = SubscriptionParser.prepareWebViewRequest(
          entry: SourceEntry(
            name: 'secure',
            url:
                'https://example.test/private,${jsonEncode({'webView': true})}',
          ),
          sourceUrl: 'https://example.test/feed',
          enabledCookieJar: true,
        );

        expect(request.cookie, 'session=from-store');
        expect(request.headers.keys, isNot(contains('Cookie')));
      },
    );

    test(
      'explicit cookie remains scoped as a browser cookie when jar is disabled',
      () {
        final request = SubscriptionParser.prepareWebViewRequest(
          entry: SourceEntry(
            name: 'private',
            url:
                'https://example.test/private,${jsonEncode({
                  'webView': true,
                  'headers': {'Cookie': 'explicit=1'},
                })}',
          ),
          sourceUrl: 'https://example.test/feed',
        );

        expect(request.cookie, 'explicit=1');
        expect(request.headers.keys, isNot(contains('Cookie')));
      },
    );

    test('rejects options that WebView cannot preserve', () {
      for (final options in [
        {'webView': true, 'proxy': 'http://127.0.0.1:8080'},
        {'webView': true, 'retry': 2},
        {'webView': true, 'type': 'json'},
        {'webView': true, 'bodyJs': 'result'},
        {'webView': true, 'body': 'x=1'},
        {
          'webView': true,
          'headers': {'Host': 'other.test'},
        },
        {
          'webView': true,
          'headers': {'X-Test': 'bad\r\nInjected: yes'},
        },
      ]) {
        expect(
          () => SubscriptionParser.prepareWebViewRequest(
            entry: SourceEntry(
              name: 'invalid',
              url: 'https://example.test/a,${jsonEncode(options)}',
            ),
            sourceUrl: 'https://example.test/feed',
          ),
          throwsA(anyOf(isA<UnsupportedError>(), isA<FormatException>())),
          reason: '$options',
        );
      }
    });
  });
}
