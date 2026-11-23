import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
import 'package:legado_windows/data/dao/subscription_source_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

// Reference: jingshiro ae1c1622 Rss.kt:35-79,98-144 and
// BaseSource.kt:104-130. Headers must execute before list/detail requests,
// using the same library as the subsequent field and pagination rules.
void main() {
  late AppDatabase db;
  late HttpServer server;
  late StreamSubscription<HttpRequest> listener;
  late String base;
  late List<({String path, Map<String, String> headers})> requests;
  late Map<String, String> libraries;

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
    libraries = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    listener = server.listen((request) async {
      final headers = <String, String>{};
      request.headers.forEach(
        (key, values) => headers[key] = values.join('; '),
      );
      requests.add((path: request.uri.path, headers: headers));
      if (request.uri.path.endsWith('.js')) {
        final body = libraries[request.uri.path];
        request.response.statusCode = body == null ? 404 : 200;
        request.response.write(body ?? 'missing');
      } else {
        request.response.headers.add('Set-Cookie', 'response=stored; Path=/');
        if (request.uri.path == '/error') {
          request.response.statusCode = 403;
        } else if (request.uri.path.startsWith('/post')) {
          request.response.write('<div id="body">Article body</div>');
        } else {
          final second = request.uri.path == '/page2';
          request.response.write('''<html><body><article class="item">
<a href="/post${second ? 2 : 1}">${second ? 'Second' : 'First'}</a></article>
${second ? '' : '<a class="next" href="/page2">Next</a>'}</body></html>''');
        }
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await listener.cancel();
    await server.close(force: true);
    await db.close();
    SourceJsLibraryLoader.shared.resetForTesting();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
  });

  Future<SubscriptionSource> source([
    Map<String, Object?> fields = const {},
  ]) async {
    final config = SubscriptionParser.parseSourceJson(
      jsonEncode({
        'sourceUrl': '$base/feed',
        'sourceName': 'Feed',
        'sourceGroup': 'News',
        'variable': '{"token":"one"}',
        'enabledCookieJar': false,
        'ruleArticles': '.item',
        'ruleTitle': 'a@text',
        'ruleLink': 'a@href',
        'ruleContent': '#body@text',
        'ruleNextPage': 'a.next@href',
        ...fields,
      }),
    ).single;
    final dao = SubscriptionSourceDao(db);
    await dao.insertSource(SubscriptionParser.configToCompanion(config));
    return (await dao.getSourceByUrl(config.sourceUrl))!;
  }

  test(
    'provider refresh, pagination and cached detail share header and parsing library',
    () async {
      final s = await source({
        'jsLib': '''var calls = 0;
function auth() { return source.sourceName + ':' + JSON.parse(source.variable).token + ':' + (++calls); }
function decorate(text) { return text + ':' + calls; }''',
        'header':
            '@js:return JSON.stringify({"X-Auth":auth(),"X-Origin":source.sourceUrl,"X-Base":baseUrl});',
        'ruleTitle': 'a@text@js:return decorate(result);',
        'ruleContent': '#body@text@js:return result ? decorate(result) : "";',
        'ruleNextPage': 'a.next@href@js:return calls > 0 ? result : "";',
      });
      final provider = SubscriptionProvider(db);
      addTearDown(provider.dispose);
      await provider.loadSources();
      expect(requests, isEmpty);
      await provider.refreshSource(s.sourceUrl);
      expect(provider.errorMessage, isNull);
      expect(provider.articles.single.title, 'First:1');
      expect(provider.hasMore, isTrue);
      await (db.update(
        db.subscriptionSources,
      )..where((t) => t.sourceUrl.equals(s.sourceUrl))).write(
        const SubscriptionSourcesCompanion(variable: Value('{"token":"two"}')),
      );
      await provider.loadMore(s.sourceUrl);
      expect(provider.errorMessage, isNull);
      expect(
        provider.articles.map((a) => a.title),
        containsAll(['First:1', 'Second:2']),
      );
      expect(provider.hasMore, isFalse);
      final article = provider.articles.firstWhere(
        (a) => a.articleUrl.endsWith('/post2'),
      );
      final detail = await provider.loadArticleContent(article);
      expect(detail.content, 'Article body:3');
      expect(
        (await provider.loadArticleContent(detail)).content,
        detail.content,
      );
      expect(requests.map((r) => r.path), ['/feed', '/page2', '/post2']);
      expect(requests.map((r) => r.headers['x-auth']), [
        'Feed:one:1',
        'Feed:two:2',
        'Feed:two:3',
      ]);
      expect(
        requests.map((r) => r.headers['x-origin']),
        everyElement(s.sourceUrl),
      );
      expect(requests.map((r) => r.headers['x-base']), [
        '$base/feed',
        '$base/page2',
        '$base/post2',
      ]);
      expect(
        provider.articles.every((a) => a.sourceUrl == s.sourceUrl),
        isTrue,
      );
    },
  );

  test(
    'ordered remote libraries are ready before first header and reused for detail',
    () async {
      libraries['/a.js'] = "var prefix = 'A';";
      libraries['/b.js'] =
          "function token() { return prefix + ':' + source.sourceName; }";
      final s = await source({
        'jsLib': jsonEncode({'a': '$base/a.js', 'b': '$base/b.js'}),
        'header': '<js>return JSON.stringify({"X-Auth":token()});</js>',
      });
      await SubscriptionParser.fetchArticlesPage(
        sourceUrl: s.sourceUrl,
        sourceRule: s,
      );
      await SubscriptionParser.fetchArticleContent(
        articleUrl: '$base/post1',
        source: s,
      );
      expect(requests.map((r) => r.path), [
        '/a.js',
        '/b.js',
        '/feed',
        '/post1',
      ]);
      expect(
        requests
            .where((r) => !r.path.endsWith('.js'))
            .map((r) => r.headers['x-auth']),
        ['A:Feed', 'A:Feed'],
      );
    },
  );

  test(
    'concurrent sources isolate helpers and explicit header override keeps context',
    () async {
      const js =
          'var calls=0; function token() { return source.sourceName + (++calls); }';
      final a = await source({'sourceName': 'A', 'jsLib': js});
      final b = await source({
        'sourceUrl': '$base/other',
        'sourceName': 'B',
        'jsLib': js,
      });
      await Future.wait([
        for (final s in [a, b])
          SubscriptionParser.fetchArticlesPage(
            sourceUrl: s.sourceUrl,
            sourceRule: s,
            header:
                '{"X-Auth":"{{token()}}","X-Group":"{{source.sourceGroup}}"}',
          ),
      ]);
      expect(
        requests.map((r) => r.headers['x-auth']),
        containsAll(['A1', 'B1']),
      );
      expect(requests.map((r) => r.headers['x-group']), everyElement('News'));
    },
  );

  for (final detail in [false, true]) {
    test(
      'library failure blocks ${detail ? 'detail' : 'list'} HTTP and repaired library retries',
      () async {
        var s = await source({
          'jsLib': "throw new Error('broken');",
          'header': 'X-Auth: {{token()}}',
        });
        Future<Object> fetch() => detail
            ? SubscriptionParser.fetchArticleContent(
                articleUrl: '$base/post1',
                source: s,
              )
            : SubscriptionParser.fetchArticlesPage(
                sourceUrl: s.sourceUrl,
                sourceRule: s,
              );
        await expectLater(fetch(), throwsA(isA<SourceJsLibraryException>()));
        expect(requests, isEmpty);
        s = s.copyWith(
          jsLib: const Value("function token() { return 'repaired'; }"),
        );
        await fetch();
        expect(requests.single.headers['x-auth'], 'repaired');
      },
    );
  }

  for (final detail in [false, true]) {
    test(
      'disabled jar gates ${detail ? 'detail' : 'list'} cookies and keeps explicit headers',
      () async {
        var s = await source({'header': '{"X-Auth":"configured"}'});
        SourceLoginHeaderStore.saveInMemory(s.sourceUrl, {
          'cOoKiE': 'login=hidden',
          'X-Login': 'kept',
        });
        SourceCookieStore.save('127.0.0.1', 'shared=hidden');
        Future<Object> fetch() => detail
            ? SubscriptionParser.fetchArticleContent(
                articleUrl: '$base/post1',
                source: s,
              )
            : SubscriptionParser.fetchArticlesPage(
                sourceUrl: s.sourceUrl,
                sourceRule: s,
              );
        await fetch();
        expect(requests.last.headers['cookie'], isNull);
        expect(requests.last.headers['x-login'], 'kept');
        expect(SourceCookieStore.cookieForUrl(s.sourceUrl), 'shared=hidden');
        s = s.copyWith(header: const Value('{"Cookie":"explicit=kept"}'));
        await fetch();
        expect(requests.last.headers['cookie'], 'explicit=kept');
        s = s.copyWith(enabledCookieJar: true, header: const Value(null));
        await fetch();
        expect(requests.last.headers['cookie'], 'login=hidden');
        expect(
          SourceCookieStore.cookieForUrl(s.sourceUrl),
          contains('response=stored'),
        );
      },
    );
  }

  test(
    'disabled jar ignores error-response cookies and no-library templates see source',
    () async {
      final s = await source({'header': '{"X-Auth":"{{source.sourceName}}"}'});
      await expectLater(
        SubscriptionParser.fetchArticleContent(
          articleUrl: '$base/error',
          source: s,
        ),
        throwsA(anything),
      );
      expect(requests.single.headers['x-auth'], 'Feed');
      expect(SourceCookieStore.cookieForUrl(s.sourceUrl), isNull);
    },
  );
}
