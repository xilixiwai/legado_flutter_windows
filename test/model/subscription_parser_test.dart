import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';

void main() {
  group('SubscriptionParser', () {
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
  );
}
