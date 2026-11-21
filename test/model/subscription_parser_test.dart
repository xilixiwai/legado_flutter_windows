import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';
import 'package:legado_windows/model/subscription/subscription_webview_rules.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

bool canRunJsRuntime() {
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

void main() {
  final jsRuntimeAvailable = canRunJsRuntime();

  group('SubscriptionParser', () {
    setUp(() {
      SourceCookieStore.replaceAll({});
      SourceLoginHeaderStore.replaceAll({});
    });

    test('parses article rules through AnalyzeRule for HTML sources', () {
      final articles = SubscriptionParser.parseWithRulesForTest(
        '''
        <html>
          <body>
            <article class="item">
              <a class="title" href="/a/1.html">First post</a>
              <p class="desc">Short summary</p>
              <img src="/img/1.jpg">
              <time>1783516403</time>
            </article>
            <article class="item">
              <a class="title" href="https://cdn.example.com/a/2.html">Second post</a>
              <p class="desc">Another summary</p>
            </article>
          </body>
        </html>
        ''',
        'https://example.com/rss/index.html',
        _source(
          articleListRule: '.item',
          articleTitleRule: '.title@text',
          articleUrlRule: '.title@href',
          articleDescriptionRule: '.desc@text',
          articleImageRule: 'img@src',
          articleTimeRule: 'time@text',
        ),
      );

      expect(articles, hasLength(2));
      expect(articles.first.title, 'First post');
      expect(articles.first.articleUrl, 'https://example.com/a/1.html');
      expect(articles.first.description, 'Short summary');
      expect(articles.first.imageUrl, 'https://example.com/img/1.jpg');
      expect(articles.first.publishTime, 1783516403);
      expect(articles.last.articleUrl, 'https://cdn.example.com/a/2.html');
    });

    test('parses article rules through AnalyzeRule for JSON sources', () {
      final articles = SubscriptionParser.parseWithRulesForTest(
        '''
        {
          "items": [
            {"title": "JSON post", "url": "/json/1", "desc": "From JSON"}
          ]
        }
        ''',
        'https://example.com/feed',
        _source(
          articleListRule: r'$.items[*]',
          articleTitleRule: r'$.title',
          articleUrlRule: r'$.url',
          articleDescriptionRule: r'$.desc',
        ),
      );

      expect(articles, hasLength(1));
      expect(articles.single.title, 'JSON post');
      expect(articles.single.articleUrl, 'https://example.com/json/1');
      expect(articles.single.description, 'From JSON');
    });

    test('keeps regex fallback for legacy subscription rules', () {
      final articles = SubscriptionParser.parseWithRulesForTest(
        'title=Legacy;url=/legacy/1;time=123',
        'https://example.com/feed',
        _source(
          articleListRule: r'title=([^;]+);url=([^;]+);time=(\d+)',
          articleTitleRule: '1',
          articleUrlRule: '2',
          articleTimeRule: '3',
        ),
      );

      expect(articles, hasLength(1));
      expect(articles.single.title, 'Legacy');
      expect(articles.single.articleUrl, 'https://example.com/legacy/1');
      expect(articles.single.publishTime, 123);
    });

    test('parses article content after fetching an article detail page', () {
      final content = SubscriptionParser.parseArticleContentForTest(
        content:
            '<main><article id="body"><p>Full content</p></article></main>',
        articleUrl: 'https://example.com/article/1',
        source: _source(articleContentRule: '#body@html'),
      );

      expect(content, '<p>Full content</p>');
    });

    test('resolves a relative next-page rule against the fetched page', () {
      final page = SubscriptionParser.parseArticlePageForTest(
        content:
            '<article class="item"><a href="/post/1">Post</a></article><a class="next" href="page/2">Next</a>',
        pageUrl: 'https://example.com/archive/index.html',
        source: _source(
          articleListRule: '.item',
          articleTitleRule: 'a@text',
          articleUrlRule: 'a@href',
          articleNextPageRule: 'a.next@href',
        ),
      );

      expect(page.nextPageUrl, 'https://example.com/archive/page/2');
    });

    test('keeps the page template for PAGE pagination rules', () {
      final page = SubscriptionParser.parseArticlePageForTest(
        content: '<article class="item"><a href="/post/1">Post</a></article>',
        pageUrl: 'https://example.com/feed?page=1',
        pageTemplateUrl: 'https://example.com/feed?page={{page}}',
        source: _source(
          articleListRule: '.item',
          articleTitleRule: 'a@text',
          articleUrlRule: 'a@href',
          articleNextPageRule: 'PAGE',
        ),
      );

      expect(page.nextPageUrl, 'https://example.com/feed?page={{page}}');
      expect(
        SubscriptionParser.resolveRequestUrl(page.nextPageUrl!, page: 2),
        'https://example.com/feed?page=2',
      );
    });

    test('does not expose a next page when the rule is empty', () {
      final page = SubscriptionParser.parseArticlePageForTest(
        content: '<article class="item"><a href="/post/1">Post</a></article>',
        pageUrl: 'https://example.com/feed',
        source: _source(
          articleListRule: '.item',
          articleTitleRule: 'a@text',
          articleUrlRule: 'a@href',
        ),
      );

      expect(page.nextPageUrl, isNull);
    });

    test('imports source-project URL interception field alias', () {
      final configs = SubscriptionParser.parseSourceJson(
        '''{"sourceUrl":"https://example.com/feed","shouldOverrideUrlLoading":"return url.includes('blocked');"}''',
      );

      expect(configs, hasLength(1));
      expect(
        configs.single.jsUrlInterceptor,
        "return url.includes('blocked');",
      );
    });

    test('imports subscription login status check script', () {
      final configs = SubscriptionParser.parseSourceJson(
        '''{"sourceUrl":"https://example.com/feed","loginCheckJs":"return document.cookie.includes('sid=');"}''',
      );

      expect(
        configs.single.loginCheckJs,
        "return document.cookie.includes('sid=');",
      );
    });

    test('uses Android RSS cookie-jar default for JSON imports', () {
      final configs = SubscriptionParser.parseSourceJson(
        '{"sourceUrl":"https://example.com/feed"}',
      );

      expect(configs, hasLength(1));
      expect(configs.single.enabledCookieJar, isTrue);
      expect(
        SubscriptionParser.configToCompanion(
          configs.single,
        ).enabledCookieJar.value,
        isTrue,
      );

      final explicitFalse = SubscriptionParser.parseSourceJson(
        '{"sourceUrl":"https://example.com/feed-2","enabledCookieJar":false}',
      );
      expect(explicitFalse.single.enabledCookieJar, isFalse);
    });

    test('imports and stores jsLib and concurrentRate for rule sources', () {
      final configs = SubscriptionParser.parseSourceJson(
        '{"sourceUrl":"https://example.com/feed","jsLib":"function label() { return \\\"ok\\\"; }","concurrentRate":"5/1000"}',
      );

      expect(configs.single.jsLib, contains('function label()'));
      expect(configs.single.concurrentRate, '5/1000');
      final companion = SubscriptionParser.configToCompanion(configs.single);
      expect(companion.jsLib.value, configs.single.jsLib);
      expect(companion.concurrentRate.value, '5/1000');
    });

    test('resolves source headers and shared login cookie for feed requests', () {
      SourceCookieStore.save('example.com', 'sid=abc', persist: false);

      final requestConfig = SubscriptionParser.requestConfigFor(
        sourceUrl: 'https://example.com/feed',
        header:
            '{"User-Agent":"Subscription UA","X-Mode":"rss","proxy":"http://127.0.0.1:7890"}',
        enabledCookieJar: true,
      );

      expect(requestConfig.headers['User-Agent'], 'Subscription UA');
      expect(requestConfig.headers['X-Mode'], 'rss');
      expect(requestConfig.headers['Cookie'], 'sid=abc');
      expect(requestConfig.headers.containsKey('proxy'), isFalse);
      expect(requestConfig.proxy, 'http://127.0.0.1:7890');
    });

    test('merges saved login headers into subscription requests', () {
      SourceLoginHeaderStore.replaceAll({
        'https://example.com/feed': {
          'Authorization': 'Bearer token',
          'Cookie': 'session=abc',
        },
      });

      final requestConfig = SubscriptionParser.requestConfigFor(
        sourceUrl: 'https://example.com/article/1',
        enabledCookieJar: false,
      );

      expect(requestConfig.headers['Authorization'], 'Bearer token');
      expect(requestConfig.headers['Cookie'], 'session=abc');
    });

    test(
      'evaluates URL interception JS with url and source context',
      () {
        final result = SubscriptionWebViewRules.evaluateUrlInterceptor(
          source: _source(
            jsUrlInterceptor:
                "return url.includes('blocked') && source.sourceName === 'Example';",
          ),
          url: 'https://example.com/blocked',
        );

        expect(result.intercepted, isTrue);
      },
      skip: !jsRuntimeAvailable,
    );
  });
}

SubscriptionSource _source({
  String? articleListRule,
  String? articleTitleRule,
  String? articleDescriptionRule,
  String? articleContentRule,
  String? articleUrlRule,
  String? articleImageRule,
  String? articleTimeRule,
  String? articleNextPageRule,
  String? jsUrlInterceptor,
}) {
  return SubscriptionSource(
    sourceUrl: 'https://example.com/feed',
    sourceName: 'Example',
    enabled: true,
    lastUpdateTime: 0,
    customOrder: 0,
    singleUrl: false,
    enableJs: false,
    enabledCookieJar: false,
    loadWithBaseUrl: false,
    cacheFirst: false,
    preload: false,
    showWebLog: false,
    articleStyle: 0,
    articleListRule: articleListRule,
    articleTitleRule: articleTitleRule,
    articleDescriptionRule: articleDescriptionRule,
    articleContentRule: articleContentRule,
    articleUrlRule: articleUrlRule,
    articleImageRule: articleImageRule,
    articleTimeRule: articleTimeRule,
    articleNextPageRule: articleNextPageRule,
    jsUrlInterceptor: jsUrlInterceptor,
  );
}
