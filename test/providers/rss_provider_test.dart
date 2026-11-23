import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/rss_source_dao.dart';
import 'package:legado_windows/providers/rss_provider.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    SourceCookieStore.replaceAll({});
    SourceCookieStore.clearPersistence();
    SourceLoginHeaderStore.replaceAll({});
  });

  tearDown(() async {
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
    await database.close();
  });

  test(
    'refreshArticles forwards RSS headers, cookie switch, and concurrent rate',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final requestTimes = <DateTime>[];
      final receivedCookies = <String?>[];
      final receivedFeedHeaders = <String?>[];
      final subscription = server.listen((request) async {
        requestTimes.add(DateTime.now());
        receivedCookies.add(request.headers.value(HttpHeaders.cookieHeader));
        receivedFeedHeaders.add(request.headers.value('x-feed-token'));
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType('application', 'xml')
          ..headers.add(
            HttpHeaders.setCookieHeader,
            'response=must-not-store; Path=/',
          )
          ..write('''
<rss version="2.0">
  <channel>
    <item>
      <title>Article</title>
      <link>https://example.test/article</link>
      <description>Body</description>
    </item>
  </channel>
</rss>
''');
        await request.response.close();
      });
      final feedUrl = 'http://${server.address.address}:${server.port}/feed';
      final sourceDao = RssSourceDao(database);
      final provider = RssProvider(database);

      try {
        await sourceDao.insertRssSource(
          RssSourcesCompanion.insert(
            sourceUrl: feedUrl,
            enabledCookieJar: const Value(false),
            concurrentRate: const Value('1200'),
            header: const Value(
              'Cookie: explicit=kept\nX-Feed-Token: configured',
            ),
          ),
        );
        SourceCookieStore.save(server.address.address, 'shared=must-not-send');

        expect(await provider.refreshArticles(feedUrl), 1);
        expect(await provider.refreshArticles(feedUrl), 1);

        expect(receivedCookies, ['explicit=kept', 'explicit=kept']);
        expect(receivedFeedHeaders, ['configured', 'configured']);
        expect(
          requestTimes.last.difference(requestTimes.first).inMilliseconds,
          greaterThanOrEqualTo(1100),
          reason: 'The source concurrentRate must reach RssService.fetchFeed',
        );
        expect(
          SourceCookieStore.cookieForUrl(feedUrl),
          'shared=must-not-send',
          reason: 'Disabled RSS cookie jars must ignore response Set-Cookie',
        );
      } finally {
        await subscription.cancel();
        await server.close(force: true);
      }
    },
  );
}
