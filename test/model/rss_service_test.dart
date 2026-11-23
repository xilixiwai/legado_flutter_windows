import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/rss_service.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

void main() {
  group('RssService', () {
    tearDown(() {
      SourceCookieStore.replaceAll({});
      SourceCookieStore.clearPersistence();
      SourceLoginHeaderStore.replaceAll({});
    });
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

    test(
      'cookie jar switch gates automatic request and response cookies',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        final receivedCookies = <String?>[];
        final subscription = server.listen((request) async {
          receivedCookies.add(request.headers.value(HttpHeaders.cookieHeader));
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType('application', 'xml')
            ..headers.add(
              HttpHeaders.setCookieHeader,
              'response=stored; Path=/',
            )
            ..write('<rss><channel/></rss>');
          await request.response.close();
        });
        final feedUrl = 'http://${server.address.address}:${server.port}/feed';

        try {
          SourceCookieStore.save(server.address.address, 'session=old');

          await RssService.fetchFeed(feedUrl, enabledCookieJar: false);
          expect(receivedCookies, [null]);
          expect(
            SourceCookieStore.cookieForUrl(feedUrl),
            'session=old',
            reason: 'Set-Cookie must not be saved when the jar is disabled',
          );

          await RssService.fetchFeed(feedUrl);
          expect(receivedCookies.last, 'session=old');
          expect(
            SourceCookieStore.cookieForUrl(feedUrl),
            contains('response=stored'),
          );

          SourceCookieStore.save('localhost', 'other-host=isolated');
          await RssService.fetchFeed(feedUrl);
          expect(receivedCookies.last, 'session=old; response=stored');

          await RssService.fetchFeed(
            feedUrl,
            enabledCookieJar: false,
            header: 'Cookie: explicit=kept',
          );
          expect(receivedCookies.last, 'explicit=kept');
        } finally {
          await subscription.cancel();
          await server.close(force: true);
        }
      },
    );

    test(
      'disabled cookie jar filters login cookie but preserves other headers and explicit cookie',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        final receivedCookies = <String?>[];
        final receivedLoginHeaders = <String?>[];
        final subscription = server.listen((request) async {
          receivedCookies.add(request.headers.value(HttpHeaders.cookieHeader));
          receivedLoginHeaders.add(request.headers.value('x-login-token'));
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType('application', 'xml')
            ..write('<rss><channel/></rss>');
          await request.response.close();
        });
        final feedUrl = 'http://${server.address.address}:${server.port}/feed';

        try {
          SourceLoginHeaderStore.saveInMemory(feedUrl, {
            'cOoKiE': 'login=session',
            'X-Login-Token': 'login-token',
          });
          SourceCookieStore.save(server.address.address, 'shared=stored');

          await RssService.fetchFeed(feedUrl, enabledCookieJar: false);
          expect(receivedCookies, [null]);
          expect(receivedLoginHeaders, ['login-token']);
          expect(SourceCookieStore.cookieForUrl(feedUrl), 'shared=stored');

          await RssService.fetchFeed(
            feedUrl,
            enabledCookieJar: false,
            header: 'Cookie: explicit=kept',
          );
          expect(receivedCookies.last, 'explicit=kept');
          expect(receivedLoginHeaders.last, 'login-token');

          await RssService.fetchFeed(feedUrl);
          expect(receivedCookies.last, 'login=session');
        } finally {
          await subscription.cancel();
          await server.close(force: true);
        }
      },
    );

    test(
      'cookie jar saves cookies from HTTP error responses when enabled',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        final subscription = server.listen((request) async {
          request.response
            ..statusCode = HttpStatus.forbidden
            ..headers.add(
              HttpHeaders.setCookieHeader,
              'challenge=ready; Path=/',
            );
          await request.response.close();
        });
        final feedUrl = 'http://${server.address.address}:${server.port}/feed';

        try {
          await expectLater(RssService.fetchFeed(feedUrl), throwsA(anything));
          expect(SourceCookieStore.cookieForUrl(feedUrl), 'challenge=ready');

          SourceCookieStore.remove(server.address.address);
          await expectLater(
            RssService.fetchFeed(feedUrl, enabledCookieJar: false),
            throwsA(anything),
          );
          expect(SourceCookieStore.cookieForUrl(feedUrl), isNull);
        } finally {
          await subscription.cancel();
          await server.close(force: true);
        }
      },
    );
  });
}
