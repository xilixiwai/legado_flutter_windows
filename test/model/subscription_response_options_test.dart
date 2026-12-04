import 'dart:convert';
import 'dart:io';

import 'package:charset/charset.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/model/source_rate_limiter.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

import '../fixtures/gb18030_fixture.dart';

void main() {
  late AppDatabase db;
  late HttpServer server;
  late String base;
  late List<({String path, String body, String? cookie})> requests;
  late int drops;

  String list(String title) => '<article><a href="post">$title</a></article>';
  String options(String path, Map<String, Object?> config) =>
      '$base$path,${jsonEncode(config)}';

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'subscription_builtin_source_suppressed': true,
    });
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    SourceJsLibraryLoader.shared.resetForTesting();
    SourceRateLimiter.resetForTest();
    SourceCookieStore.clearPersistence();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    requests = [];
    drops = 0;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    server.listen((r) async {
      final body = await utf8.decoder.bind(r).join();
      requests.add((
        path: r.uri.path,
        body: body,
        cookie: r.headers.value('cookie'),
      ));
      if (r.uri.path == '/retry' && drops-- > 0) {
        // POST prevents the platform HTTP client from retrying an idempotent
        // GET itself; only the source's declared retry may replay this request.
        (await r.response.detachSocket()).destroy();
        return;
      }
      r.response.headers.contentType = ContentType.html;
      switch (r.uri.path) {
        case '/charset':
          r.response.add(const GbkCodec().encode(list('中文订阅')));
        case '/header':
          r.response.headers.set('content-type', 'text/html; charset=GBK');
          r.response.add(const GbkCodec().encode(list('中文订阅')));
        case '/meta':
          r.response.headers.set('content-type', 'text/html');
          r.response.add(
            const GbkCodec().encode('<meta charset="gb2312">${list('中文订阅')}'),
          );
        case '/gb18030':
          r.response.headers.set('content-type', 'text/html; charset=gb18030');
          r.response.add(gb18030FixtureBytes(list('ASCII前𠀀後tail')));
        case '/binary':
          r.response.add([0, 15, 128, 255]);
        case '/redirect':
          r.response.statusCode = 302;
          r.response.headers.set('location', '/final/wrapped');
        case '/final/wrapped':
          r.response.write(jsonEncode({'html': list('Decoded')}));
        case '/token':
        case '/final/token':
          r.response.headers.add('set-cookie', 'from_aux=1; Path=/');
          r.response.write('real-token');
        case '/commit':
          r.response.write(
            list(body == 'token=real-token' ? 'Committed' : 'BAD'),
          );
        case '/feed':
          r.response.write(list('First'));
        case '/page2':
          r.response.write(jsonEncode({'html': list('Second')}));
        case '/post':
          r.response.write(jsonEncode({'html': '<main>正文内容</main>'}));
        case '/denied':
          r.response.statusCode = 403;
          r.response.write(list('Must not import'));
        default:
          r.response.write(list('Original'));
      }
      await r.response.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await db.close();
    SourceJsLibraryLoader.shared.resetForTesting();
    SourceRateLimiter.resetForTest();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
  });

  Future<SubscriptionProvider> provider([
    Map<String, Object?> fields = const {},
  ]) async {
    final p = SubscriptionProvider(db);
    await p.loadSources();
    addTearDown(p.dispose);
    await p.importFromJson(
      SubscriptionParser.parseSourceJson(
        jsonEncode({
          'sourceUrl': '$base/feed',
          'sourceName': 'Response options',
          'ruleArticles': 'article',
          'ruleTitle': 'a@text',
          'ruleLink': 'a@href',
          'ruleContent': 'main@text',
          ...fields,
        }),
      ),
    );
    return p;
  }

  for (final path in ['/charset', '/header', '/meta']) {
    test('response decoding through Provider: $path', () async {
      final p = await provider();
      await p.refreshSource(
        '$base/feed',
        requestUrl: options(path, {if (path == '/charset') 'charset': 'GBK'}),
      );
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, '中文订阅');
    });
  }

  test(
    'shared AnalyzeUrl response decoding keeps GB18030 in subscription pages',
    () async {
      final p = await provider();
      await p.refreshSource('$base/feed', requestUrl: options('/gb18030', {}));

      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, 'ASCII前𠀀後tail');
      expect(requests.map((r) => r.path), ['/gb18030']);
    },
  );

  for (final type in ['binary', '']) {
    test('type=$type exposes raw hex and bypasses bodyJs', () async {
      final p = await provider({
        'ruleArticles':
            '''@js:return ['<article><a href="/post">'+result+'</a></article>'];''',
      });
      await p.refreshSource(
        '$base/feed',
        requestUrl: options('/binary', {
          'type': type,
          'bodyJs': 'java.ajax("$base/token"); return "must not execute";',
        }),
      );
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, '000f80ff');
      expect(requests.map((r) => r.path), ['/binary']);
    });
  }

  test(
    'bodyJs shares library and source, then login and fields use transformed body',
    () async {
      final p = await provider({
        'jsLib':
            'var transforms=0; function unwrap(v){++transforms; return JSON.parse(v).html;}',
        'variable': 'current',
        'ruleTitle': 'a@text@js:return result+":"+transforms;',
        'loginCheckJs': 'return result.body.indexOf("Decoded-current") >= 0;',
      });
      await p.refreshSource(
        '$base/feed',
        requestUrl: options('/redirect', {
          'bodyJs':
              'return unwrap(result).replace("Decoded", "Decoded-"+source.variable);',
        }),
      );
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, 'Decoded-current:1');
      expect(p.articles.single.articleUrl, '$base/final/post');
    },
  );

  test(
    'bodyJs HTTP dependencies execute one POST without source-limit deadlock or cookie leak',
    () async {
      final p = await provider({
        'concurrentRate': '1',
        'enabledCookieJar': false,
      });
      await SourceLoginHeaderStore.save(CacheDao(db), '$base/feed', {
        'Cookie': 'login=secret',
      });
      SourceCookieStore.save('127.0.0.1', 'jar=secret');
      await p
          .refreshSource(
            '$base/feed',
            requestUrl: options('/wrapped', {
              'bodyJs':
                  '''
var token=java.ajax('$base/token');
return java.post('$base/commit','token='+token,{}).body();
''',
            }),
          )
          .timeout(const Duration(seconds: 15));
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, 'Committed');
      expect(requests.map((r) => r.path), ['/wrapped', '/token', '/commit']);
      expect(requests.last.body, 'token=real-token');
      expect(requests.map((r) => r.cookie), everyElement(isNull));
      expect(SourceCookieStore.cookieForUrl(base), isNot(contains('from_aux')));
    },
  );

  test('bodyJs relative HTTP uses the final redirected base', () async {
    final p = await provider({'concurrentRate': '1'});
    await p.refreshSource(
      '$base/feed',
      requestUrl: options('/redirect', {
        'bodyJs':
            'return JSON.parse(result).html.replace("Decoded", java.ajax("token"));',
      }),
    );
    expect(p.errorMessage, isNull);
    expect(p.articles.single.title, 'real-token');
    expect(requests.map((r) => r.path), [
      '/redirect',
      '/final/wrapped',
      '/final/token',
    ]);
    expect(p.articles.single.articleUrl, '$base/final/post');
  });

  test(
    'bodyJs can produce a default feed and an explicit empty response',
    () async {
      final feed =
          '<rss version="2.0"><channel><title>Feed</title><item><title>新闻</title><link>$base/post</link></item></channel></rss>';
      final p = await provider({'ruleArticles': ''});
      await p.refreshSource(
        '$base/feed',
        requestUrl: options('/original', {
          'bodyJs': 'return ${jsonEncode(feed)};',
        }),
      );
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, '新闻');
      final empty = await SubscriptionParser.fetchArticlesPage(
        sourceUrl: options('/original', {'bodyJs': 'return "";'}),
      );
      expect(empty.articles, isEmpty);
    },
  );

  test(
    'pagination and detail transform before parsing and cache the result',
    () async {
      final detail =
          '/post,${jsonEncode({'bodyJs': 'return JSON.parse(result).html;'})}';
      final p = await provider({
        'ruleLink': '@js:${jsonEncode(detail)}',
        'ruleNextPage':
            '@js:${jsonEncode(options('/page2', {'bodyJs': 'return JSON.parse(result).html;'}))}',
      });
      await p.refreshSource('$base/feed');
      await p.loadMore('$base/feed');
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, 'Second');
      final article = await p.loadArticleContent(p.articles.single);
      expect(article.content, '正文内容');
      await p.loadArticleContent(article);
      expect(requests.map((r) => r.path), ['/feed', '/page2', '/post']);
      expect(p.hasMore, isFalse);
    },
  );

  test(
    'transport retry reuses prepared request and transforms only the successful response',
    () async {
      drops = 1;
      final p = await provider({
        'jsLib':
            'var urls=0; var transforms=0; function target(){++urls; return "$base/retry";}',
        'ruleTitle': 'a@text@js:return result+":"+urls+":"+transforms;',
      });
      await p.refreshSource(
        '$base/feed',
        requestUrl: options('/unused', {
          'method': 'POST',
          'body': 'page=1',
          'retry': 1,
          'js': 'return target();',
          'bodyJs': '++transforms; return result;',
        }),
      );
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, 'Original:1:1');
      expect(requests.map((r) => (r.path, r.body)), [
        ('/retry', 'page=1'),
        ('/retry', 'page=1'),
      ]);
    },
  );

  test(
    'retry exhaustion reports failure and never imports or transforms',
    () async {
      drops = 5;
      final p = await provider();
      await p.refreshSource(
        '$base/feed',
        requestUrl: options('/retry', {
          'method': 'POST',
          'retry': 1,
          'bodyJs': 'java.ajax("$base/token"); return result;',
        }),
      );
      expect(p.errorMessage, isNotNull);
      expect(p.articles, isEmpty);
      expect(requests.map((r) => r.path), ['/retry', '/retry']);
    },
  );

  test(
    'script failure retains original body and does not replay the main POST',
    () async {
      final p = await provider();
      await p.refreshSource(
        '$base/feed',
        requestUrl: options('/original', {
          'method': 'POST',
          'retry': 2,
          'bodyJs': 'throw new Error("transform failed");',
        }),
      );
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, 'Original');
      expect(requests, hasLength(1));
    },
  );

  test(
    'HTTP error remains rejected without replay or executing bodyJs',
    () async {
      final p = await provider();
      await p.refreshSource(
        '$base/feed',
        requestUrl: options('/denied', {
          'retry': 2,
          'bodyJs': 'java.ajax("$base/token"); return result;',
        }),
      );
      expect(p.errorMessage, isNotNull);
      expect(p.articles, isEmpty);
      expect(requests.map((r) => r.path), ['/denied']);
    },
  );
}
