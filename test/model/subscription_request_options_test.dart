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
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

void main() {
  late AppDatabase db;
  late HttpServer server;
  late String base;
  late List<
    ({String method, String path, String body, Map<String, String> headers})
  >
  requests;
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'subscription_builtin_source_suppressed': true,
    });
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    SourceJsLibraryLoader.shared.resetForTesting();
    SourceCookieStore.clearPersistence();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    requests = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    server.listen((r) async {
      final body = await utf8.decoder.bind(r).join();
      final headers = <String, String>{};
      r.headers.forEach((k, v) => headers[k] = v.join('; '));
      requests.add((
        method: r.method,
        path: r.uri.path,
        body: body,
        headers: headers,
      ));
      if (r.uri.path == '/post') {
        r.response.write('<main>Detail via ${r.method}</main>');
      } else if (r.uri.path == '/redirect') {
        r.response.statusCode = 302;
        r.response.headers.set('location', '/feed');
      } else {
        final page = body.startsWith('page=')
            ? int.tryParse(body.substring(5)) ?? 1
            : 1;
        if (page <= 2) {
          r.response.write('<article><a href="/post">Page $page</a></article>');
        }
      }
      await r.response.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await db.close();
    SourceJsLibraryLoader.shared.resetForTesting();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
  });
  String rule(String path, Map<String, Object?> options) =>
      '$base$path,${jsonEncode(options)}';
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
          'sourceName': 'Options',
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

  test(
    'import preserves nested source request options without changing stored source identity',
    () async {
      final raw = rule('/feed', {
        'method': 'POST',
        'body': {
          'nested': {'key': 'value'},
        },
        'headers': {'X-Url': 'yes'},
      });
      final p = await provider({'sourceUrl': raw});
      expect(p.sources.single.sourceUrl, '$base/feed');
      await p.refreshSource(p.sources.single.sourceUrl);
      expect(p.errorMessage, isNull);
      expect(requests.single.method, 'POST');
      expect(jsonDecode(requests.single.body), {
        'nested': {'key': 'value'},
      });
      expect(requests.single.headers['x-url'], 'yes');
    },
  );
  test(
    'same URL POST PAGE pagination changes body and reaches an empty final page',
    () async {
      final p = await provider({'ruleNextPage': 'PAGE'});
      final raw = rule('/feed', {'method': 'POST', 'body': 'page={{page}}'});
      await p.refreshSource('$base/feed', requestUrl: raw);
      expect(p.hasMore, isTrue);
      await p.loadMore('$base/feed');
      expect(p.hasMore, isTrue);
      await p.loadMore('$base/feed');
      expect(p.hasMore, isFalse);
      expect(p.errorMessage, isNull);
      expect(requests.map((r) => r.body), ['page=1', 'page=2', 'page=3']);
      expect(p.articles.map((a) => a.title), contains('Page 2'));
    },
  );
  test(
    'URL headers override source case-insensitively and explicit cookie survives disabled jar',
    () async {
      final p = await provider({
        'enabledCookieJar': false,
        'header': jsonEncode({'x-url': 'source', 'Cookie': 'source=1'}),
      });
      final raw = rule('/feed', {
        'headers': {'X-URL': 'option', 'cookie': 'explicit=1'},
      });
      await p.refreshSource('$base/feed', requestUrl: raw);
      expect(p.errorMessage, isNull);
      expect(requests.single.headers['x-url'], 'option');
      expect(requests.single.headers['cookie'], 'explicit=1');
    },
  );
  test('detail options from article rule are sent and then cached', () async {
    final target =
        '/post,${jsonEncode({
          'method': 'POST',
          'body': {'id': 7},
          'headers': {'X-Detail': 'yes'},
        })}';
    final p = await provider({'ruleLink': '@js:${jsonEncode(target)}'});
    await p.refreshSource('$base/feed');
    final result = await p.loadArticleContent(p.articles.single);
    expect(result.content, 'Detail via POST');
    await p.loadArticleContent(result);
    expect(requests.where((r) => r.path == '/post'), hasLength(1));
    expect(requests.last.body, '{"id":7}');
    expect(requests.last.headers['x-detail'], 'yes');
  });
  test('HEAD options are sent without importing a body', () async {
    final p = await provider();
    await p.refreshSource(
      '$base/feed',
      requestUrl: rule('/feed', {'method': 'HEAD'}),
    );
    expect(p.errorMessage, isNull);
    expect(requests.single.method, 'HEAD');
    expect(p.articles, isEmpty);
  });
  test(
    'form encoding uses URL charset and explicit content type keeps raw body',
    () async {
      final p = await provider();
      await p.refreshSource(
        '$base/feed',
        requestUrl: rule('/feed', {
          'method': 'POST',
          'charset': 'GBK',
          'body': 'name=中文&fixed=a%2Fb',
        }),
      );
      expect(requests.single.body, 'name=%D6%D0%CE%C4&fixed=a%2Fb');
      await p.refreshSource(
        '$base/feed',
        requestUrl: rule('/feed', {
          'method': 'POST',
          'body': 'raw=a b',
          'headers': {'content-type': 'text/plain'},
        }),
      );
      expect(requests.last.body, 'raw=a b');
      expect(requests.last.headers['content-type'], startsWith('text/plain'));
    },
  );
  test(
    'URL script and shared-library template run once, pagination inspection is passive',
    () async {
      final p = await provider({
        'jsLib': 'var calls=0; function once(){ return ++calls; }',
        'variable': 'fresh',
        'ruleNextPage': 'PAGE',
      });
      final raw = rule('/feed', {
        'method': 'POST',
        'headers': {'X-Once': '{{once()}}', 'X-Source': '{{source.variable}}'},
        'body': 'page={{page}}',
      });
      await p.refreshSource('$base/feed', requestUrl: raw);
      expect(p.errorMessage, isNull);
      expect(requests.single.headers['x-once'], '1');
      expect(requests.single.headers['x-source'], 'fresh');
      await p.loadMore('$base/feed');
      expect(requests.last.headers['x-once'], '2');
    },
  );
  test(
    'explicit URL proxy and URL header proxy override the source proxy',
    () async {
      final p = await provider({
        'header': jsonEncode({'proxy': 'http://127.0.0.1:1'}),
      });
      await p.refreshSource(
        '$base/feed',
        requestUrl: rule('/feed', {'proxy': 'direct'}),
      );
      expect(p.errorMessage, isNull);
      expect(requests, hasLength(1));
      final url =
          'http://subscription.invalid/feed,${jsonEncode({
            'headers': {'proxy': base},
          })}';
      await p.refreshSource('$base/feed', requestUrl: url);
      expect(p.errorMessage, isNull);
      expect(requests, hasLength(2));
      expect(requests.last.headers['proxy'], isNull);
      expect(requests.last.headers['host'], startsWith('subscription.invalid'));
    },
  );
  test(
    'URL option js changes request address once and preserves final parsing base',
    () async {
      final p = await provider({
        'jsLib':
            'var routes=0; function route(){ ++routes; return "$base/feed"; }',
        'ruleTitle': 'a@text@js:return result + ":" + routes;',
      });
      await p.refreshSource(
        '$base/feed',
        requestUrl: rule('/unused', {'js': 'return route();'}),
      );
      expect(p.errorMessage, isNull);
      expect(requests.single.path, '/feed');
      expect(p.articles.single.title, 'Page 1:1');
    },
  );
  test('encoded nested options and XML page element survive import', () async {
    final options = {
      'method': 'POST',
      'body': '<page>{{page}}</page><query>ok</query>',
    };
    final raw = '$base/feed,${Uri.encodeComponent(jsonEncode(options))}';
    final p = await provider({'sourceUrl': raw});
    await p.refreshSource(p.sources.single.sourceUrl);
    expect(p.errorMessage, isNull);
    expect(requests.single.body, '<page>1</page><query>ok</query>');
  });
  test(
    'explicit categories take priority over source-address options',
    () async {
      final p = await provider({
        'sourceUrl': rule('/feed', {'method': 'HEAD'}),
        'sortUrl':
            'Chosen::${rule('/post', {'method': 'POST', 'body': 'id=4'})}',
      });
      await p.refreshSource(p.sources.single.sourceUrl);
      expect(p.errorMessage, isNull);
      expect(requests.single.path, '/post');
      expect(requests.single.method, 'POST');
      expect(requests.single.body, 'id=4');
    },
  );
  test('redirect back to already loaded GET stops pagination', () async {
    final p = await provider({'ruleNextPage': '@js:"/redirect"'});
    await p.refreshSource('$base/feed');
    expect(p.hasMore, isTrue);
    await p.loadMore('$base/feed');
    expect(p.hasMore, isFalse);
    expect(p.errorMessage, isNull);
    expect(requests.map((r) => r.path), ['/feed', '/redirect', '/feed']);
  });
}
