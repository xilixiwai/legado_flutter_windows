import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';
import 'package:legado_windows/providers/subscription_provider.dart';

void main() {
  late AppDatabase db;
  late HttpServer server;
  late String base;
  late List<({String url, String method, String body, String? step})> requests;
  late bool failNext;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'subscription_builtin_source_suppressed': true,
    });
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    SourceJsLibraryLoader.shared.resetForTesting();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    requests = [];
    failNext = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    server.listen((r) async {
      final body = await utf8.decoder.bind(r).join();
      requests.add((
        url: r.uri.toString(),
        method: r.method,
        body: body,
        step: r.headers.value('x-step'),
      ));
      r.response.headers.contentType = ContentType.html;
      if (failNext) {
        failNext = false;
        r.response.statusCode = 503;
      } else if (r.uri.path == '/redirect') {
        r.response.statusCode = 302;
        r.response.headers.set('location', '/feed?offset=0');
      } else if (requests.length <= 3 || r.uri.path == '/constant') {
        final value =
            r.uri.queryParameters['offset'] ??
            r.headers.value('x-step') ??
            body;
        r.response.write(
          '<article><a href="/post/${Uri.encodeComponent(value)}">'
          'Page $value</a></article>',
        );
      }
      await r.response.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await db.close();
    SourceJsLibraryLoader.shared.resetForTesting();
  });

  Future<SubscriptionProvider> provider({String? library}) async {
    final p = SubscriptionProvider(db);
    await p.loadSources();
    addTearDown(p.dispose);
    await p.importFromJson(
      SubscriptionParser.parseSourceJson(
        jsonEncode({
          'sourceUrl': '$base/feed',
          'sourceName': 'Dynamic pages',
          'ruleArticles': 'article',
          'ruleTitle': 'a@text',
          'ruleLink': 'a@href',
          'ruleNextPage': 'PAGE',
          'jsLib': library,
        }),
      ),
    );
    return p;
  }

  for (final rule in ['{{(page - 1) * 20}}', '{{page * 20 - 20}}']) {
    test('PAGE arithmetic reaches subsequent pages: $rule', () async {
      final p = await provider();
      await p.refreshSource(
        '$base/feed',
        requestUrl: '$base/feed?offset=$rule',
      );
      expect(p.errorMessage, isNull);
      expect(p.hasMore, isTrue);
      await p.loadMore('$base/feed');
      await p.loadMore('$base/feed');
      expect(p.hasMore, isTrue);
      await p.loadMore('$base/feed');
      expect(p.hasMore, isFalse);
      expect(requests.map((r) => r.url), [
        '/feed?offset=0',
        '/feed?offset=20',
        '/feed?offset=40',
        '/feed?offset=60',
      ]);
      expect(p.articles, hasLength(3));
    });
  }

  test(
    'whole URL JS runs once per attempted page, never during hasMore',
    () async {
      final p = await provider(
        library:
            'var calls = 0; function next(page) { '
            'calls++; return "$base/feed?offset=" + (page-1)*20 + "&calls=" + calls; }',
      );
      await p.refreshSource('$base/feed', requestUrl: '@js:return next(page);');
      for (var i = 0; i < 10; i++) {
        expect(p.hasMore, isTrue);
      }
      await p.loadMore('$base/feed');
      await p.loadMore('$base/feed');
      expect(p.errorMessage, isNull);
      expect(requests.map((r) => r.url), [
        '/feed?offset=0&calls=1',
        '/feed?offset=20&calls=2',
        '/feed?offset=40&calls=3',
      ]);
    },
  );

  test('same URL POST arithmetic is distinguished by evaluated body', () async {
    final p = await provider();
    await p.refreshSource(
      '$base/feed',
      requestUrl:
          '$base/feed,${jsonEncode({'method': 'POST', 'body': 'offset={{(page-1)*20}}'})}',
    );
    expect(p.hasMore, isTrue);
    await p.loadMore('$base/feed');
    await p.loadMore('$base/feed');
    expect(p.errorMessage, isNull);
    expect(requests.map((r) => r.body), ['offset=0', 'offset=20', 'offset=40']);
    expect(requests.map((r) => r.method), everyElement('POST'));
    expect(p.articles, hasLength(3));
  });

  test(
    'same URL header cursor is distinguished by evaluated explicit header',
    () async {
      final p = await provider();
      await p.refreshSource(
        '$base/feed',
        requestUrl:
            '$base/feed,${jsonEncode({
              'headers': {'X-Step': '{{(page-1)*20}}'},
            })}',
      );
      expect(p.hasMore, isTrue);
      await p.loadMore('$base/feed');
      expect(p.errorMessage, isNull);
      expect(requests.map((r) => r.step), ['0', '20']);
    },
  );

  test(
    'different template values resolving to same request stop before HTTP',
    () async {
      final p = await provider();
      await p.refreshSource(
        '$base/feed',
        requestUrl: '$base/constant?offset={{page % 1}}',
      );
      await p.loadMore('$base/feed');
      expect(p.errorMessage, isNull);
      expect(p.hasMore, isFalse);
      expect(requests, hasLength(1));
    },
  );

  test(
    'PAGE URL selector reaches second URL then stops at repeated last choice',
    () async {
      final p = await provider();
      await p.refreshSource(
        '$base/feed',
        requestUrl: '$base/feed?offset=<0,20>',
      );
      expect(p.hasMore, isTrue);
      await p.loadMore('$base/feed');
      await p.loadMore('$base/feed');
      expect(p.errorMessage, isNull);
      expect(p.hasMore, isFalse);
      expect(requests.map((r) => r.url), ['/feed?offset=0', '/feed?offset=20']);
    },
  );

  test(
    'failed dynamic page retries same page number without marking loaded',
    () async {
      final p = await provider();
      await p.refreshSource(
        '$base/feed',
        requestUrl: '$base/feed?offset={{(page-1)*20}}',
      );
      failNext = true;
      await p.loadMore('$base/feed');
      expect(p.errorMessage, isNotNull);
      expect(p.hasMore, isTrue);
      await p.loadMore('$base/feed');
      expect(p.errorMessage, isNull);
      expect(requests.map((r) => r.url), [
        '/feed?offset=0',
        '/feed?offset=20',
        '/feed?offset=20',
      ]);
      expect(p.articles, hasLength(2));
    },
  );

  test(
    'dynamic request redirecting to loaded GET stops further network loops',
    () async {
      final p = await provider();
      await p.refreshSource(
        '$base/feed',
        requestUrl:
            '@js:return page === 1 ? '
            '"$base/feed?offset=0" : "$base/redirect";',
      );
      await p.loadMore('$base/feed');
      await p.loadMore('$base/feed');
      expect(p.errorMessage, isNull);
      expect(p.hasMore, isFalse);
      expect(requests.map((r) => r.url), [
        '/feed?offset=0',
        '/redirect',
        '/feed?offset=0',
      ]);
    },
  );

  test('refresh resets successful request identities', () async {
    final p = await provider();
    for (var i = 0; i < 2; i++) {
      await p.refreshSource(
        '$base/feed',
        requestUrl: '$base/feed?offset={{(page-1)*20}}',
      );
      expect(p.errorMessage, isNull);
    }
    expect(requests, hasLength(2));
  });

  test('URL option js participates in prepared request identity once', () async {
    final p = await provider(library: 'var calls = 0;');
    await p.refreshSource(
      '$base/feed',
      requestUrl:
          '$base/feed,${jsonEncode({'js': 'calls++; return result + "?offset=" + ((page-1)*20) + "&calls=" + calls;'})}',
    );
    expect(p.hasMore, isTrue);
    await p.loadMore('$base/feed');
    expect(p.errorMessage, isNull);
    expect(requests.map((r) => r.url), [
      '/feed?offset=0&calls=1',
      '/feed?offset=20&calls=2',
    ]);
  });

  test('URL fragment cannot disguise an already loaded request', () async {
    final p = await provider();
    await p.refreshSource('$base/feed', requestUrl: '$base/constant#{{page}}');
    await p.loadMore('$base/feed');
    expect(p.errorMessage, isNull);
    expect(p.hasMore, isFalse);
    expect(requests, hasLength(1));
  });
}
