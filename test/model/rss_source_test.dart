import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/rss_source.dart';

void main() {
  test('RssSource JSON preserves jsLib, concurrentRate, and cookie switch', () {
    const source = RssSource(
      sourceUrl: 'https://example.com/feed.xml',
      jsLib: 'function normalize(v) { return v; }',
      concurrentRate: '2/1000',
      enabledCookieJar: false,
    );

    final restored = RssSource.fromJson(source.toJson());

    expect(restored.jsLib, source.jsLib);
    expect(restored.concurrentRate, source.concurrentRate);
    expect(restored.enabledCookieJar, false);
  });

  test('RssSource missing jsLib remains null for old JSON', () {
    final source = RssSource.fromJson({
      'sourceUrl': 'https://example.com/feed.xml',
    });

    expect(source.jsLib, isNull);
    expect(source.concurrentRate, isNull);
    expect(source.enabledCookieJar, true);
  });
}
