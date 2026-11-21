import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/data/dao/subscription_source_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';
import 'package:legado_windows/model/source_rate_limiter.dart';

void main() {
  group('Android RSS ruleNextPage import and production pagination', () {
    late AppDatabase database;
    late HttpServer server;
    late String baseUrl;
    late List<String> requests;
    late List<DateTime> requestTimes;

    setUp(() async {
      SourceRateLimiter.resetForTest();
      SourceCookieStore.replaceAll({});
      SourceCookieStore.clearPersistence();
      SourceLoginHeaderStore.replaceAll({});
      SourceRateLimiter.resetForTest();
      database = AppDatabase.forTesting(NativeDatabase.memory());
      requests = [];
      requestTimes = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUrl = 'http://127.0.0.1:${server.port}';
      unawaited(_serve(server, requests, requestTimes));
    });

    tearDown(() async {
      await server.close(force: true);
      await database.close();
      SourceCookieStore.replaceAll({});
      SourceCookieStore.clearPersistence();
      SourceLoginHeaderStore.replaceAll({});
    });

    test(
      'imported Android rule follows the fetched relative next page',
      () async {
        final source = await _importSource(database, {
          'sourceUrl': '$baseUrl/archive/index.html',
          'ruleNextPage': 'a.next@href',
        });

        final first = await SubscriptionParser.fetchArticlesPage(
          sourceUrl: source.sourceUrl,
          sourceRule: source,
        );

        expect(first.articles.single.title, 'First post');
        expect(first.articles.single.articleUrl, '$baseUrl/post/1');
        expect(first.nextPageUrl, '$baseUrl/archive/page/2.html');
        expect(source.articleNextPageRule, 'a.next@href');

        final second = await SubscriptionParser.fetchArticlesPage(
          sourceUrl: first.nextPageUrl!,
          sourceRule: source,
          articleSourceUrl: source.sourceUrl,
        );

        expect(second.articles.single.title, 'Second post');
        expect(second.articles.single.articleUrl, '$baseUrl/post/2');
        expect(second.articles.single.sourceUrl, source.sourceUrl);
        expect(second.nextPageUrl, isNull);
        expect(requests, ['/archive/index.html', '/archive/page/2.html']);
      },
    );

    test(
      'rule-driven RSS evaluates fields with the imported jsLib',
      () async {
        final source = await _importSource(database, {
          'sourceUrl': '$baseUrl/js-feed',
          'jsLib': 'function decorate(value) { return "LIB:" + value; }',
          'ruleArticles': '.item',
          'ruleTitle': 'a@text@js:return decorate(result);',
        });

        final page = await SubscriptionParser.fetchArticlesPage(
          sourceUrl: source.sourceUrl,
          sourceRule: source,
        );

        expect(page.articles.single.title, 'LIB:Library post');
      },
      skip: !canRunJsRuntimeForSubscriptionTest(),
    );

    test(
      'article detail shares the list request source rate limit key',
      () async {
        final source = await _importSource(database, {
          'sourceUrl': '$baseUrl/js-feed',
          'jsLib': 'function decorate(value) { return "LIB:" + value; }',
          'articleContentRule': '#content@text@js:return decorate(result);',
          'concurrentRate': '120',
        });

        final page = await SubscriptionParser.fetchArticlesPage(
          sourceUrl: source.sourceUrl,
          sourceRule: source,
        );
        expect(page.articles.single.title, 'Library post');
        expect(
          await SubscriptionParser.fetchArticleContent(
            articleUrl: '$baseUrl/article/1',
            source: source,
          ),
          'LIB:Detail body',
        );
        expect(
          requestTimes[1].difference(requestTimes[0]).inMilliseconds,
          greaterThanOrEqualTo(100),
        );
      },
      skip: !canRunJsRuntimeForSubscriptionTest(),
    );

    test('imported Android PAGE rule reuses the real page template', () async {
      final template = '$baseUrl/templated?page={{page}}';
      final source = await _importSource(database, {
        'sourceUrl': template,
        'ruleNextPage': 'PAGE',
      });

      final first = await SubscriptionParser.fetchArticlesPage(
        sourceUrl: template,
        sourceRule: source,
      );

      expect(first.articles.single.title, 'Template post 1');
      expect(first.requestUrl, '$baseUrl/templated?page=1');
      expect(first.nextPageUrl, template);

      final second = await SubscriptionParser.fetchArticlesPage(
        sourceUrl: first.nextPageUrl!,
        sourceRule: source,
        page: 2,
      );

      expect(second.articles.single.title, 'Template post 2');
      expect(second.requestUrl, '$baseUrl/templated?page=2');
      expect(second.nextPageUrl, template);
      expect(requests, ['/templated?page=1', '/templated?page=2']);
    });

    final precedenceCases =
        <
          ({
            String name,
            Map<String, Object?> fields,
            String? expectedRule,
            String? expectedPath,
          })
        >[
          (
            name: 'desktop field precedes Android and historical fields',
            fields: {
              'articleNextPageRule': 'a.desktop@href',
              'ruleNextPage': 'a.android@href',
              'ruleNextArticles': 'a.legacy@href',
            },
            expectedRule: 'a.desktop@href',
            expectedPath: '/desktop',
          ),
          (
            name: 'Android field precedes the historical alias',
            fields: {
              'ruleNextPage': 'a.android@href',
              'ruleNextArticles': 'a.legacy@href',
            },
            expectedRule: 'a.android@href',
            expectedPath: '/android',
          ),
          (
            name: 'historical alias remains supported',
            fields: {'ruleNextArticles': 'a.legacy@href'},
            expectedRule: 'a.legacy@href',
            expectedPath: '/legacy',
          ),
          (
            name: 'null desktop field falls back to Android field',
            fields: {
              'articleNextPageRule': null,
              'ruleNextPage': 'a.android@href',
            },
            expectedRule: 'a.android@href',
            expectedPath: '/android',
          ),
          (
            name: 'null Android field falls back to the historical alias',
            fields: {'ruleNextPage': null, 'ruleNextArticles': 'a.legacy@href'},
            expectedRule: 'a.legacy@href',
            expectedPath: '/legacy',
          ),
          (
            name: 'explicit empty desktop field still disables pagination',
            fields: {
              'articleNextPageRule': '',
              'ruleNextPage': 'a.android@href',
              'ruleNextArticles': 'a.legacy@href',
            },
            expectedRule: '',
            expectedPath: null,
          ),
          (
            name: 'explicit empty Android field does not use historical alias',
            fields: {'ruleNextPage': '', 'ruleNextArticles': 'a.legacy@href'},
            expectedRule: '',
            expectedPath: null,
          ),
        ];

    for (final fixture in precedenceCases) {
      test(fixture.name, () async {
        final source = await _importSource(database, {
          'sourceUrl': '$baseUrl/precedence',
          ...fixture.fields,
        });
        final result = SubscriptionParser.parseArticlePageForTest(
          content: '''
            <article class="item"><a href="/post/1">Post</a></article>
            <a class="desktop" href="/desktop">Desktop</a>
            <a class="android" href="/android">Android</a>
            <a class="legacy" href="/legacy">Legacy</a>
          ''',
          pageUrl: source.sourceUrl,
          source: source,
        );

        expect(result.articles.single.title, 'Post');
        expect(source.articleNextPageRule, fixture.expectedRule);
        expect(
          result.nextPageUrl,
          fixture.expectedPath == null
              ? null
              : '$baseUrl${fixture.expectedPath}',
        );
      });
    }
  });
}

Future<SubscriptionSource> _importSource(
  AppDatabase database,
  Map<String, Object?> fields,
) async {
  final configs = SubscriptionParser.parseSourceJson(
    jsonEncode({
      'sourceName': 'Android pagination fixture',
      'header': '{"proxy":"direct"}',
      'ruleArticles': '.item',
      'ruleTitle': 'a@text',
      'ruleLink': 'a@href',
      ...fields,
    }),
  );
  expect(configs, hasLength(1));
  final dao = SubscriptionSourceDao(database);
  await dao.importSources([
    SubscriptionParser.configToCompanion(configs.single),
  ]);
  final source = await dao.getSourceByUrl(configs.single.sourceUrl);
  expect(source, isNotNull);
  return source!;
}

Future<void> _serve(
  HttpServer server,
  List<String> requests,
  List<DateTime> requestTimes,
) async {
  await for (final request in server) {
    requests.add(request.uri.toString());
    requestTimes.add(DateTime.now());
    request.response.headers.contentType = ContentType.html;
    switch (request.uri.path) {
      case '/archive/index.html':
        request.response.write('''
          <article class="item"><a href="/post/1">First post</a></article>
          <a class="next" href="page/2.html">Next</a>
        ''');
      case '/archive/page/2.html':
        request.response.write(
          '<article class="item"><a href="/post/2">Second post</a></article>',
        );
      case '/templated':
        final page = request.uri.queryParameters['page'];
        request.response.write(
          '<article class="item"><a href="/post/$page">Template post $page</a></article>',
        );
      case '/js-feed':
        request.response.write(
          '<article class="item"><a href="/post/library">Library post</a></article>',
        );
      case '/article/1':
        request.response.write('<div id="content">Detail body</div>');
      default:
        request.response.statusCode = HttpStatus.notFound;
    }
    await request.response.close();
  }
}

bool canRunJsRuntimeForSubscriptionTest() {
  JsRuntime? runtime;
  try {
    runtime = JsRuntime.acquire();
    runtime.evaluate('1 + 1');
    return true;
  } catch (_) {
    return false;
  } finally {
    if (runtime != null) JsRuntime.release(runtime);
  }
}
