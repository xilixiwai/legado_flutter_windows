import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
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

void main() {
  late AppDatabase db;
  late HttpServer server;
  late String base;
  late List<({String path, String method, String body, String? cookie})>
  requests;
  late Set<String> denied;

  String article(String title) =>
      '<article><a href="post">$title</a></article>';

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
    denied = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    server.listen((r) async {
      final body = await utf8.decoder.bind(r).join();
      final path = r.uri.path;
      requests.add((
        path: path,
        method: r.method,
        body: body,
        cookie: r.headers.value('cookie'),
      ));
      r.response.headers.contentType = ContentType.html;
      r.response.headers.set('x-check', 'real');
      if (denied.contains(path) || path == '/denied') {
        r.response.statusCode = 401;
        r.response.write(article('Error must not be imported'));
      } else {
        switch (path) {
          case '/redirect':
            r.response.statusCode = 302;
            r.response.headers.set('location', '/fixed/list');
          case '/fixed/list':
            r.response.write(
              '${article('Recovered')}<a class="next" href="next">Next</a>',
            );
          case '/fixed/next':
            r.response.write(article('Second'));
          case '/fixed/post':
            r.response.write('<main>Recovered body</main>');
          case '/token':
            r.response.headers.add('set-cookie', 'aux=1; Path=/');
            r.response.write('real-token');
          case '/renew':
            r.response.headers.add('set-cookie', 'sid=fresh; Path=/');
            r.response.write('renewed');
          case '/authenticated':
            r.response.write(
              article(
                r.headers.value('cookie')?.contains('sid=fresh') == true
                    ? 'Authenticated'
                    : 'Stale cookie',
              ),
            );
          case '/empty':
            break;
          case '/commit':
            r.response.write(
              article(body == 'token=real-token' ? 'Committed' : 'BAD'),
            );
          default:
            r.response.write(article('Original'));
        }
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

  Future<SubscriptionProvider> provider(
    String? check, {
    Map<String, Object?> extra = const {},
  }) async {
    final p = SubscriptionProvider(db);
    await p.loadSources();
    addTearDown(p.dispose);
    await p.importFromJson(
      SubscriptionParser.parseSourceJson(
        jsonEncode({
          'sourceUrl': '$base/feed',
          'sourceName': 'Login response',
          'ruleArticles': 'article',
          'ruleTitle': 'a@text',
          'ruleLink': 'a@href',
          'ruleContent': 'main@text',
          'ruleNextPage': '.next@href',
          'loginCheckJs': check,
          ...extra,
        }),
      ),
    );
    return p;
  }

  test(
    'replacement controls list, next page and redirected detail base',
    () async {
      final p = await provider('return java.connect("$base/redirect");');
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, 'Recovered');
      expect(p.articles.single.articleUrl, '$base/fixed/post');
      expect(p.articles.single.sourceUrl, '$base/feed');
      expect(p.hasMore, isTrue);
      await db
          .update(db.subscriptionSources)
          .write(
            const SubscriptionSourcesCompanion(
              loginCheckJs: Value('return result;'),
            ),
          );
      await p.loadMore('$base/feed');
      expect(p.errorMessage, isNull);
      expect(requests.any((r) => r.path == '/fixed/next'), isTrue);
      // Both pages deliberately share a link; pagination deduplicates as before.
      final loaded = await p.loadArticleContent(p.articles.single);
      expect(loaded.content, 'Recovered body');
    },
  );

  test(
    '401 reaches check with real metadata and can return successful response',
    () async {
      final p = await provider('''
if (result.code() !== 401 || result.headers().get('X-Check') !== 'real' ||
    result.isSuccessful() || result.body.indexOf('Error') < 0 ||
    result.url !== '$base/denied') throw new Error('bad metadata');
return java.connect('$base/redirect');
''');
      await p.refreshSource('$base/feed', requestUrl: '$base/denied');
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, 'Recovered');
      expect(p.articles.single.articleUrl, '$base/fixed/post');
    },
  );

  test(
    'dependent login HTTP replays once with source library and cookie policy',
    () async {
      final p = await provider(
        '''
var token = java.ajax('/token');
return java.connect('/commit,' + JSON.stringify({method:'POST', body:'token=' + token}));
''',
        extra: {
          'concurrentRate': '1',
          'enabledCookieJar': false,
          'jsLib':
              'function unusedLibraryHelper() { return source.sourceName; }',
        },
      );
      await SourceLoginHeaderStore.save(CacheDao(db), '$base/feed', {
        'Authorization': 'fixture',
      });
      SourceCookieStore.putCookie(base, 'stored', '1');
      await p.refreshSource('$base/feed').timeout(const Duration(seconds: 12));
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, 'Committed');
      expect(requests.where((r) => r.path == '/token'), hasLength(1));
      expect(requests.where((r) => r.path == '/commit'), hasLength(1));
      expect(requests.last.method, 'POST');
      expect(requests.last.body, 'token=real-token');
      expect(requests.map((r) => r.cookie), everyElement(isNull));
      expect(SourceCookieStore.getCookie(base), isNot(contains('aux=1')));
    },
  );

  for (final check in <String?>[
    null,
    'true',
    'return result;',
    'return java.connect("/denied");',
    'throw new Error("bad check");',
  ]) {
    test('unrecovered HTTP error is not saved: $check', () async {
      final p = await provider(check);
      await p.refreshSource('$base/feed', requestUrl: '$base/denied');
      expect(p.errorMessage, isNotNull);
      expect(p.articles, isEmpty);
      expect(
        (await db.select(db.subscriptionSources).getSingle()).lastUpdateTime,
        0,
      );
    });
  }

  test('failed replacement of success cannot import an error page', () async {
    final p = await provider('return java.connect("/denied");');
    await p.refreshSource('$base/feed');
    expect(p.errorMessage, isNotNull);
    expect(p.articles, isEmpty);
  });

  test(
    'failed detail recovery leaves cache empty then permits retry',
    () async {
      final p = await provider('return result;');
      await p.refreshSource('$base/feed', requestUrl: '$base/fixed/list');
      final item = p.articles.single;
      denied.add('/fixed/post');
      await expectLater(p.loadArticleContent(item), throwsA(anything));
      expect(
        (await db.select(db.subscriptionArticles).getSingle()).content,
        isNull,
      );
      denied.clear();
      await db
          .update(db.subscriptionSources)
          .write(
            SubscriptionSourcesCompanion(
              loginCheckJs: Value('return java.connect("$base/fixed/post");'),
            ),
          );
      final loaded = await p.loadArticleContent(item);
      expect(loaded.content, 'Recovered body');
      final before = requests.length;
      await p.loadArticleContent(loaded);
      expect(requests, hasLength(before));
    },
  );

  test(
    'bodyJs result stays available to legacy property checks and source library',
    () async {
      final p = await provider(
        'return allowed() && result.code() === 200;',
        extra: {
          'variable': 'yes',
          'jsLib':
              'function allowed() { return source.variable === "yes" && result.body.indexOf("Converted") >= 0; }',
        },
      );
      await p.refreshSource(
        '$base/feed',
        requestUrl:
            '$base/feed,${jsonEncode({'bodyJs': 'result.replace("Original", "Converted")'})}',
      );
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, 'Converted');
    },
  );

  test(
    'malformed response and JS errors are rejected before persistence',
    () async {
      final p = await provider('return {body:"bad", url:"$base/fake"};');
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, isNotNull);
      expect(p.articles, isEmpty);
    },
  );

  test(
    'pagination can recover HTTP error and retry failed replacement',
    () async {
      final p = await provider('return result;');
      await p.refreshSource('$base/feed', requestUrl: '$base/fixed/list');
      denied.add('/fixed/next');
      await p.loadMore('$base/feed');
      expect(p.errorMessage, isNotNull);
      expect(p.hasMore, isTrue);
      expect(p.articles.single.title, 'Recovered');
      await db
          .update(db.subscriptionSources)
          .write(
            const SubscriptionSourcesCompanion(
              loginCheckJs: Value('''
if (result.code() === 401) return java.connect('/commit,{"method":"POST","body":"token=real-token"}');
return result;
'''),
            ),
          );
      await p.loadMore('$base/feed');
      expect(p.errorMessage, isNull);
      expect(p.articles.map((a) => a.title), contains('Committed'));
      expect(p.hasMore, isFalse);
      expect(requests.where((r) => r.path == '/fixed/next'), hasLength(2));
    },
  );

  test(
    'returned response uses method facade without boolean coercion of body',
    () async {
      final p = await provider('''
var response = java.connect('/fixed/list');
if (response.code() !== 200 || response.headers().get('x-check') !== 'real' ||
    response.body().indexOf('Recovered') < 0 || response.url() !== '$base/fixed/list')
  throw new Error('missing returned response metadata');
return response;
''');
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, 'Recovered');
    },
  );

  test(
    'empty successful replacement does not fall back to original body',
    () async {
      final p = await provider('return java.connect("/empty");');
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, isNull);
      expect(p.articles, isEmpty);
    },
  );

  test('error response bypasses bodyJs before login recovery', () async {
    final p = await provider('''
if (result.body.indexOf('Error') < 0) throw new Error('error was transformed');
return java.connect('/fixed/list');
''');
    await p.refreshSource(
      '$base/feed',
      requestUrl:
          '$base/denied,${jsonEncode({'bodyJs': 'java.ajax("/token"); "transformed"', 'retry': 2})}',
    );
    expect(p.errorMessage, isNull);
    expect(p.articles.single.title, 'Recovered');
    expect(requests.where((r) => r.path == '/denied'), hasLength(1));
    expect(requests.where((r) => r.path == '/token'), isEmpty);
  });

  test(
    'bounded replay exhaustion fails without importing original body',
    () async {
      final p = await provider('''
for (var i=0; i<8; i++) java.ajax('/token?i=' + i);
return result;
''');
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, contains('登录'));
      expect(p.articles, isEmpty);
      expect(requests.where((r) => r.path == '/token'), hasLength(6));
    },
  );

  test('check syntax error blocks parsing without a shared library', () async {
    final p = await provider('return (');
    await p.refreshSource('$base/feed');
    expect(p.errorMessage, contains('登录'));
    expect(p.articles, isEmpty);
  });

  test(
    'recovery uses refreshed automatic cookie instead of main request snapshot',
    () async {
      final p = await provider('''
java.ajax('/renew');
return java.connect('/authenticated');
''');
      await SourceLoginHeaderStore.save(CacheDao(db), '$base/feed', {
        'Authorization': 'fixture',
      });
      SourceCookieStore.putCookie(base, 'sid', 'old');
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, isNull);
      expect(p.articles.single.title, 'Authenticated');
      expect(requests.first.cookie, contains('sid=old'));
      expect(requests.last.cookie, contains('sid=fresh'));
    },
  );

  test('explicit source cookie still overrides jar during recovery', () async {
    final p = await provider(
      '''
java.ajax('/renew');
return java.connect('/authenticated');
''',
      extra: {'header': '{"Cookie":"sid=explicit"}'},
    );
    SourceCookieStore.putCookie(base, 'sid', 'old');
    await p.refreshSource('$base/feed');
    expect(p.errorMessage, isNull);
    expect(requests.map((r) => r.cookie), everyElement('sid=explicit'));
  });
}
