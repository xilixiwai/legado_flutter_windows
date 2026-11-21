import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/rss_source_dao.dart';

void main() {
  late AppDatabase db;
  late RssSourceDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = RssSourceDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  RssSourcesCompanion createRssSource({
    String url = 'https://rss.example.com',
    String name = '测试RSS',
    bool enabled = true,
    String? jsLib,
    String? concurrentRate,
  }) {
    return RssSourcesCompanion.insert(
      sourceUrl: url,
      sourceName: Value(name),
      enabled: Value(enabled),
      jsLib: Value(jsLib),
      concurrentRate: Value(concurrentRate),
    );
  }

  group('RssSourceDao', () {
    test('insertRssSource and getRssSourceByUrl', () async {
      await dao.insertRssSource(createRssSource(
        jsLib: 'function rssTitle(v) { return v; }',
        concurrentRate: '1000',
      ));

      final result = await dao.getRssSourceByUrl('https://rss.example.com');
      expect(result, isNotNull);
      expect(result!.sourceName, '测试RSS');
      expect(result.jsLib, contains('rssTitle'));
      expect(result.concurrentRate, '1000');
    });

    test('getAllRssSources returns sources ordered by customOrder', () async {
      await dao.insertRssSource(createRssSource(
        url: 'https://b.com',
        name: '源B',
      ));
      await dao.insertRssSource(RssSourcesCompanion.insert(
        sourceUrl: 'https://a.com',
        sourceName: const Value('源A'),
        customOrder: const Value(1),
      ));

      final sources = await dao.getAllRssSources();
      expect(sources.length, 2);
      expect(sources[0].sourceName, '源B');
    });

    test('deleteRssSource removes source by url', () async {
      await dao.insertRssSource(createRssSource(url: 'https://a.com'));
      await dao.insertRssSource(createRssSource(url: 'https://b.com'));

      await dao.deleteRssSource('https://a.com');

      final remaining = await dao.getAllRssSources();
      expect(remaining.length, 1);
      expect(remaining.first.sourceUrl, 'https://b.com');
    });

    test('getEnabledRssSources returns only enabled sources', () async {
      await dao.insertRssSource(createRssSource(url: 'https://a.com', enabled: true));
      await dao.insertRssSource(createRssSource(url: 'https://b.com', enabled: false));
      await dao.insertRssSource(createRssSource(url: 'https://c.com', enabled: true));

      final enabled = await dao.getEnabledRssSources();
      expect(enabled.length, 2);
    });

    test('enableRssSource toggles enabled state', () async {
      await dao.insertRssSource(createRssSource(enabled: true));

      await dao.enableRssSource('https://rss.example.com', false);

      final result = await dao.getRssSourceByUrl('https://rss.example.com');
      expect(result!.enabled, false);
    });

    test('getRssSourcesByGroup filters by group', () async {
      await dao.insertRssSource(RssSourcesCompanion.insert(
        sourceUrl: 'https://a.com',
        sourceGroup: const Value('新闻'),
      ));
      await dao.insertRssSource(RssSourcesCompanion.insert(
        sourceUrl: 'https://b.com',
        sourceGroup: const Value('技术'),
      ));
      await dao.insertRssSource(RssSourcesCompanion.insert(
        sourceUrl: 'https://c.com',
        sourceGroup: const Value('新闻'),
      ));

      final news = await dao.getRssSourcesByGroup('新闻');
      expect(news.length, 2);
    });

    test('importRssSources batch inserts with replace', () async {
      await dao.insertRssSource(createRssSource(name: '原始'));

      await dao.importRssSources([
        createRssSource(name: '替换后'),
      ]);

      final all = await dao.getAllRssSources();
      expect(all.length, 1);
      expect(all.first.sourceName, '替换后');
    });

    test('deleteAllRssSources removes everything', () async {
      await dao.insertRssSource(createRssSource(url: 'https://a.com'));
      await dao.insertRssSource(createRssSource(url: 'https://b.com'));

      await dao.deleteAllRssSources();

      final all = await dao.getAllRssSources();
      expect(all.isEmpty, true);
    });
  });
}
