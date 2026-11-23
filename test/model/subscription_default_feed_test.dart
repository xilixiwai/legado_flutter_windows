import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/rss_service.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';
import 'package:legado_windows/providers/subscription_provider.dart';

// Empty ruleArticles selects the default XML parser in the fixed reference
// jingshiro ae1c1622 RssParserByRule.kt:39-42. Using optional next/content rules
// with a default feed is a desktop extension built on the existing consumers.
void main() {
  late AppDatabase db;
  late HttpServer server;
  late StreamSubscription<HttpRequest> listener;
  late String base;
  late Map<String, String> bodies;
  late Map<String, String> redirects;
  late List<String> requests;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'subscription_builtin_source_suppressed': true,
    });
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    bodies = {};
    redirects = {};
    requests = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    listener = server.listen((request) async {
      final path = request.uri.path;
      requests.add(path);
      if (redirects.containsKey(path)) {
        request.response.statusCode = 302;
        request.response.headers.set('location', redirects[path]!);
      } else {
        request.response.headers.contentType = ContentType(
          'application',
          'xml',
        );
        request.response.write(bodies[path] ?? '');
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await listener.cancel();
    await server.close(force: true);
    await db.close();
  });

  Future<SubscriptionProvider> provider(Map<String, Object?> fields) async {
    final p = SubscriptionProvider(db);
    await p.loadSources();
    addTearDown(p.dispose);
    final configs = SubscriptionParser.parseSourceJson(
      jsonEncode({'sourceUrl': '$base/feed', 'sourceName': 'Feed', ...fields}),
    );
    expect(await p.importFromJson(configs), 1);
    return p;
  }

  test(
    'imported default RSS reaches DAO, detail rule and cached content',
    () async {
      bodies['/feed'] = '''<rss><channel><item><title>News</title>
<link>/post</link><description>Only a summary</description>
</item></channel></rss>''';
      bodies['/post'] = '<html><body><main>Full article</main></body></html>';
      final p = await provider({'ruleContent': 'main@text'});
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, isNull);
      expect(p.articles, hasLength(1));
      final a = p.articles.single;
      expect(a.sourceUrl, '$base/feed');
      expect(a.articleUrl, '$base/post');
      expect(a.description, 'Only a summary');
      expect(
        a.content,
        isNull,
        reason: 'Summary must not bypass a configured detail rule',
      );
      final detail = await p.loadArticleContent(a);
      expect(detail.content, 'Full article');
      expect((await p.loadArticleContent(detail)).content, 'Full article');
      expect(requests, ['/feed', '/post']);
    },
  );

  test(
    'default Atom keeps inline HTML and prefers the browser alternate link',
    () async {
      bodies['/feed'] = '''<feed xmlns="http://www.w3.org/2005/Atom">
<entry><title>Atom news</title><link rel="self" href="/api/1"/>
<link rel="alternate" type="application/json" href="/json/1"/>
<link rel="alternate" type="text/html" href="/article/1"/>
<summary>Summary</summary><content type="html">&lt;p&gt;Full HTML&lt;/p&gt;</content>
<updated>2026-11-23T01:02:03Z</updated></entry></feed>''';
      final p = await provider({});
      await p.refreshSource('$base/feed');
      expect(p.articles, hasLength(1));
      final a = p.articles.single;
      expect(a.articleUrl, '$base/article/1');
      expect(a.content, '<p>Full HTML</p>');
      expect(
        a.publishTime,
        DateTime.utc(2026, 11, 23, 1, 2, 3).millisecondsSinceEpoch,
      );
      await p.loadArticleContent(a);
      expect(requests, ['/feed']);
    },
  );

  test(
    'default RSS follows explicit next rule after redirect, keeps origin and stops cycle',
    () async {
      redirects['/feed'] = '/news/page1';
      bodies['/news/page1'] =
          '''<rss><channel><item><title>One</title><link>one</link></item>
<next>page2</next></channel></rss>''';
      bodies['/news/page2'] =
          '''<rss><channel><item><title>Two</title><link>two</link></item>
<next>page1</next></channel></rss>''';
      final p = await provider({
        'ruleArticles': '  ',
        'ruleNextPage': 'next@text',
      });
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, isNull);
      expect(p.articles, hasLength(1));
      expect(p.articles.single.articleUrl, '$base/news/one');
      expect(p.hasMore, isTrue);
      await p.loadMore('$base/feed');
      expect(
        p.articles.map((a) => a.articleUrl),
        containsAll(['$base/news/one', '$base/news/two']),
      );
      expect(p.articles.every((a) => a.sourceUrl == '$base/feed'), isTrue);
      expect(p.hasMore, isFalse);
      await p.loadMore('$base/feed');
      expect(requests, ['/feed', '/news/page1', '/news/page2']);
    },
  );

  test('empty RSS does not treat URLs in channel metadata as articles', () async {
    bodies['/feed'] =
        '<rss><channel><title>Empty</title><link>$base/home</link><description><![CDATA[<a href="$base/advert">Not an article</a>]]></description></channel></rss>';
    final result = await SubscriptionParser.fetchArticles(
      sourceUrl: '$base/feed',
    );
    expect(result, isEmpty);
  });

  test('explicit list rules retain precedence over automatic XML', () async {
    bodies['/feed'] =
        '''<rss><channel><item><title>Default</title><link>/default</link></item>
<div class="custom"><a href="/chosen">Chosen</a></div></channel></rss>''';
    final p = await provider({
      'ruleArticles': '.custom',
      'ruleTitle': 'a@text',
      'ruleLink': 'a@href',
    });
    await p.refreshSource('$base/feed');
    expect(p.articles.single.title, 'Chosen');
    expect(p.articles.single.articleUrl, '$base/chosen');
  });

  test(
    'traditional RSS HTTP uses redirect and nested xml:base for links and images',
    () async {
      redirects['/feed'] = '/news/feed.xml';
      bodies['/news/feed.xml'] =
          '''<rss xml:base="../assets/"><channel><item xml:base="posts/">
<title>Relative</title><link xml:base="../">story</link>
<enclosure xml:base="../../img/" type="image/png" url="cover.png"/>
</item></channel></rss>''';
      final articles = await RssService.fetchFeed('$base/feed');
      expect(articles.single.origin, '$base/feed');
      expect(articles.single.link, '$base/assets/story');
      expect(articles.single.image, '$base/img/cover.png');
    },
  );

  test('Atom without an alternate link skips self/enclosure-only entries', () {
    final articles = RssService.parseFeedXml(
      '''<feed xmlns="http://www.w3.org/2005/Atom">
<entry><title>API only</title><link rel="self" href="/api"/></entry>
<entry><title>Article</title><link href="//example.test/article"/></entry></feed>''',
      '$base/feed',
    );
    expect(articles, hasLength(1));
    expect(articles.single.link, 'http://example.test/article');
  });

  test(
    'RDF default parser preserves body and resolves relative article links',
    () async {
      bodies['/feed'] =
          '''<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
xmlns="http://purl.org/rss/1.0/" xmlns:content="http://purl.org/rss/1.0/modules/content/">
<channel><title>RDF</title></channel><item><title>RDF entry</title><link>/rdf</link>
<content:encoded><![CDATA[<p>Body</p>]]></content:encoded></item></rdf:RDF>''';
      final articles = await SubscriptionParser.fetchArticles(
        sourceUrl: '$base/feed',
      );
      expect(articles, hasLength(1));
      expect(articles.single.articleUrl, '$base/rdf');
      expect(articles.single.content, '<p>Body</p>');
    },
  );

  test('detail rules receive the final URL after relative redirects', () async {
    redirects['/article'] = '/details/one';
    redirects['/details/one'] = 'two';
    bodies['/details/two'] = '<html><body>Article</body></html>';
    final p = await provider({'ruleContent': '@js:baseUrl'});
    final source = p.sources.single;
    final content = await SubscriptionParser.fetchArticleContent(
      articleUrl: '$base/article',
      source: source,
    );
    expect(content, '$base/details/two');
    expect(requests, ['/article', '/details/one', '/details/two']);
  });
}
