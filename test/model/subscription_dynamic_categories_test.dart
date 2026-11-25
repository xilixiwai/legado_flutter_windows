import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

void main() {
  late AppDatabase db;
  late SubscriptionProvider provider;
  late HttpServer server;
  late String base;
  late List<
    ({String path, String method, String body, String? cookie, String? header})
  >
  requests;
  late bool failCategories;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'subscription_builtin_source_suppressed': true,
    });
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    SourceJsLibraryLoader.shared.resetForTesting();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    provider = SubscriptionProvider(db);
    await provider.loadSources();
    requests = [];
    failCategories = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    server.listen((r) async {
      final body = await utf8.decoder.bind(r).join();
      requests.add((
        path: r.uri.toString(),
        method: r.method,
        body: body,
        cookie: r.headers.value('cookie'),
        header: r.headers.value('x-category'),
      ));
      if (r.uri.path == '/token') {
        r.response.write('real-token');
      } else if (r.uri.path == '/categories') {
        if (failCategories) {
          r.response.statusCode = 503;
        } else {
          r.response.write(
            'Remote::$base/news,${jsonEncode({'method': 'POST', 'body': 'page={{page}}&value=a&&b'})}\nOther::$base/other',
          );
        }
      } else {
        r.response.write(
          '<article><a href="/post">${r.uri.path}</a></article>',
        );
      }
      await r.response.close();
    });
  });
  tearDown(() async {
    provider.dispose();
    await server.close(force: true);
    await db.close();
    SourceJsLibraryLoader.shared.resetForTesting();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
  });

  Future<void> import(
    String rule, {
    Map<String, dynamic> extra = const {},
  }) async {
    await provider.importFromJson(
      SubscriptionParser.parseSourceJson(
        jsonEncode({
          'sourceUrl': '$base/source',
          'sourceName': 'Categories',
          'sortUrl': rule,
          'ruleArticles': 'article',
          'ruleTitle': 'a@text',
          'ruleLink': 'a@href',
          ...extra,
        }),
      ),
    );
  }

  for (final tagged in [false, true]) {
    test(
      'dynamic categories use library and current source, tagged=$tagged',
      () async {
        const script = 'makeCategories(source.variable)';
        await import(
          tagged ? '<js>$script</js>' : '@js:$script',
          extra: {
            'variable': 'news',
            'jsLib':
                'var calls=0; function makeCategories(v) { calls++; '
                'return "Latest::/"+v+"?calls="+calls+"&&Other::/other"; }',
          },
        );
        await provider.refreshSource('$base/source');
        expect(provider.errorMessage, isNull);
        expect(requests.single.path, '/news?calls=1');
        expect(provider.articles.single.title, '/news');
        expect(provider.articles.single.sourceUrl, '$base/source');
      },
    );
  }

  test(
    'static separators preserve nested URL options and escaped delimiters',
    () {
      final entries = SubscriptionParser.parseSortUrl(
        'First::$base/first&&Second::$base/second,${jsonEncode({
          'method': 'POST',
          'body': {'text': 'quote"&&line\n::value'},
        })}\nThird::$base/third',
      );
      expect(entries.map((e) => e.name), ['First', 'Second', 'Third']);
      expect(entries[1].config['body'], {'text': 'quote"&&line\n::value'});
    },
  );

  test(
    'HTTP categories inherit source limit, preserve request options and disable cookies',
    () async {
      await import(
        '@js:var token=java.ajax(baseUrl+"/../token"); '
        'return java.post("$base/categories","token="+token,{}).body();',
        extra: {'concurrentRate': '1', 'enabledCookieJar': false},
      );
      SourceCookieStore.save('127.0.0.1', 'secret=jar');
      await provider
          .refreshSource('$base/source')
          .timeout(const Duration(seconds: 15));
      expect(provider.errorMessage, isNull);
      expect(requests.map((r) => r.path), ['/token', '/categories', '/news']);
      expect(requests[1].body, 'token=real-token');
      expect(requests.last.body, 'page=1&value=a&&b');
      expect(requests.map((r) => r.cookie), everyElement(isNull));
      expect(provider.articles.single.title, '/news');
    },
  );

  test(
    'failed category HTTP never falls back to source page, retry works',
    () async {
      await import('@js:java.ajax("$base/categories")');
      failCategories = true;
      await provider.refreshSource('$base/source');
      expect(provider.errorMessage, isNotNull);
      expect(provider.articles, isEmpty);
      expect(requests.map((r) => r.path), ['/categories']);
      failCategories = false;
      await provider.refreshSource('$base/source');
      expect(provider.errorMessage, isNull);
      expect(requests.map((r) => r.path), [
        '/categories',
        '/categories',
        '/news',
      ]);
    },
  );

  test('selected category request does not rerun the generator', () async {
    await import('@js:throw new Error("must not execute");');
    await provider.refreshSource('$base/source', requestUrl: '$base/selected');
    expect(provider.errorMessage, isNull);
    expect(requests.single.path, '/selected');
  });

  test('source edits are visible on the next category resolution', () async {
    await import(
      '@js:"Current::/"+source.variable',
      extra: {'variable': 'old'},
    );
    await provider.refreshSource('$base/source');
    await provider.updateSource(
      SubscriptionSourcesCompanion(
        sourceUrl: Value('$base/source'),
        variable: const Value('new'),
      ),
    );
    await provider.refreshSource('$base/source');
    expect(provider.errorMessage, isNull);
    expect(requests.map((r) => r.path), ['/old', '/new']);
  });

  test(
    'malformed or object category results fail without sending source HTTP',
    () async {
      for (final rule in [
        '@js:throw new Error("bad");',
        '@js:({title:"bad"})',
        '<js>"broken"',
      ]) {
        await import(rule);
        await provider.updateSource(
          SubscriptionSourcesCompanion(
            sourceUrl: Value('$base/source'),
            sortUrl: Value(rule),
          ),
        );
        await provider.refreshSource('$base/source');
        expect(provider.errorMessage, isNotNull, reason: rule);
      }
      expect(requests, isEmpty);
    },
  );

  test('explicit empty dynamic categories use the source default', () async {
    await import('@js:""');
    await provider.refreshSource('$base/source');
    expect(provider.errorMessage, isNull);
    expect(requests.single.path, '/source');
  });

  test(
    'category HTTP sees current library header and persisted login cookie',
    () async {
      await import(
        '@js:java.ajax("$base/categories")',
        extra: {
          'jsLib': 'function categoryHeader(){return "library";}',
          'header':
              '@js:return JSON.stringify({"X-Category":categoryHeader()+source.variable});',
          'variable': '-current',
        },
      );
      await SourceLoginHeaderStore.save(CacheDao(db), '$base/source', {
        'Cookie': 'session=fresh',
      });
      final entries = await provider.loadSourceEntries('$base/source');
      expect(entries.map((e) => e.name), ['Remote', 'Other']);
      expect(requests.single.cookie, 'session=fresh');
      expect(requests.single.header, 'library-current');
    },
  );

  test(
    'static categories do not initialize an unused failing library',
    () async {
      await import(
        'Static::/news',
        extra: {'jsLib': 'throw new Error("unused");'},
      );
      final entries = await provider.loadSourceEntries('$base/source');
      expect(entries.single.url, '$base/news');
      expect(requests, isEmpty);
    },
  );

  test(
    'category libraries are isolated by source and replaced after edit',
    () async {
      for (final name in ['a', 'b']) {
        await provider.importFromJson(
          SubscriptionParser.parseSourceJson(
            jsonEncode({
              'sourceUrl': '$base/$name',
              'sourceName': name,
              'sortUrl': '@js:menu()',
              'jsLib': 'function menu(){return "$name::/$name/news";}',
            }),
          ),
        );
      }
      expect((await provider.loadSourceEntries('$base/a')).single.name, 'a');
      expect((await provider.loadSourceEntries('$base/b')).single.name, 'b');
      await provider.updateSource(
        SubscriptionSourcesCompanion(
          sourceUrl: Value('$base/a'),
          jsLib: const Value('function menu(){return "Changed::/new";}'),
        ),
      );
      expect(
        (await provider.loadSourceEntries('$base/a')).single.name,
        'Changed',
      );
      expect((await provider.loadSourceEntries('$base/b')).single.name, 'b');
    },
  );
}
