import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/rss_service.dart';

void main() {
  group('RssService', () {
    test(
      'RSS content falls back to description when encoded content is empty',
      () {
        const xml = '''
<rss version="2.0">
  <channel>
    <item>
      <title>Article</title>
      <link>https://example.com/a</link>
      <description>Description body</description>
    </item>
  </channel>
</rss>
''';

        final articles = RssService.parseFeedXml(
          xml,
          'https://example.com/rss',
        );

        expect(articles, hasLength(1));
        expect(articles.first.content, 'Description body');
      },
    );

    test('Atom date falls back from updated to published', () {
      const xml = '''
<feed xmlns="http://www.w3.org/2005/Atom">
  <entry>
    <title>Entry</title>
    <link href="https://example.com/e" />
    <summary>Summary body</summary>
    <published>2026-07-09T10:20:30Z</published>
  </entry>
</feed>
''';

      final articles = RssService.parseFeedXml(xml, 'https://example.com/atom');

      expect(articles, hasLength(1));
      expect(articles.first.content, 'Summary body');
      expect(
        articles.first.pubDate,
        DateTime.parse('2026-07-09T10:20:30Z').millisecondsSinceEpoch,
      );
    });

    test('concurrent RSS fetches obey the source rate interval', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final requestTimes = <DateTime>[];
      final subscription = server.listen((request) async {
        requestTimes.add(DateTime.now());
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType('application', 'xml')
          ..write('<rss><channel/></rss>');
        await request.response.close();
      });
      final feedUrl = 'http://${server.address.address}:${server.port}/feed';

      try {
        await Future.wait([
          RssService.fetchFeed(feedUrl, concurrentRate: '1200'),
          RssService.fetchFeed(feedUrl, concurrentRate: '1200'),
        ]);

        expect(requestTimes, hasLength(2));
        expect(
          requestTimes.last.difference(requestTimes.first).inMilliseconds,
          greaterThanOrEqualTo(1100),
        );
      } finally {
        await subscription.cancel();
        await server.close(force: true);
      }
    });
  });
}
