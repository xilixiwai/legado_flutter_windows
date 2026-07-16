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
  });
}
