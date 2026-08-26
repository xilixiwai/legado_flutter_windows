import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/book_source_dao.dart';

void main() {
  late AppDatabase db;
  late BookSourceDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = BookSourceDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  BookSourcesCompanion createSource({
    String url = 'https://source1.com',
    String name = '测试书源',
    String? group,
    bool enabled = true,
  }) {
    return BookSourcesCompanion.insert(
      bookSourceUrl: url,
      bookSourceName: name,
      bookSourceGroup: Value(group),
      enabled: Value(enabled),
    );
  }

  group('BookSourceDao', () {
    test('insertBookSource and getBookSourceByUrl', () async {
      await dao.insertBookSource(createSource());

      final result = await dao.getBookSourceByUrl('https://source1.com');
      expect(result, isNotNull);
      expect(result!.bookSourceName, '测试书源');
    });

    test('getAllBookSources returns all sources', () async {
      await dao.insertBookSource(createSource(url: 'https://a.com', name: '源A'));
      await dao.insertBookSource(createSource(url: 'https://b.com', name: '源B'));

      final sources = await dao.getAllBookSources();
      expect(sources.length, 2);
    });

    test('deleteBookSource removes source by url', () async {
      await dao.insertBookSource(createSource(url: 'https://a.com'));
      await dao.insertBookSource(createSource(url: 'https://b.com'));

      await dao.deleteBookSource('https://a.com');

      final remaining = await dao.getAllBookSources();
      expect(remaining.length, 1);
      expect(remaining.first.bookSourceUrl, 'https://b.com');
    });

    test('enableBookSource toggles enabled state', () async {
      await dao.insertBookSource(createSource(enabled: true));

      await dao.enableBookSource('https://source1.com', false);

      final result = await dao.getBookSourceByUrl('https://source1.com');
      expect(result!.enabled, false);
    });

    test('getEnabledBookSources returns only enabled sources', () async {
      await dao.insertBookSource(createSource(url: 'https://a.com', enabled: true));
      await dao.insertBookSource(createSource(url: 'https://b.com', enabled: false));
      await dao.insertBookSource(createSource(url: 'https://c.com', enabled: true));

      final enabled = await dao.getEnabledBookSources();
      expect(enabled.length, 2);
    });

    test('enableAllBookSources enables/disables all sources', () async {
      await dao.insertBookSource(createSource(url: 'https://a.com', enabled: true));
      await dao.insertBookSource(createSource(url: 'https://b.com', enabled: false));

      await dao.enableAllBookSources(false);

      final all = await dao.getAllBookSources();
      for (final source in all) {
        expect(source.enabled, false);
      }
    });

    test('getBookSourcesCount returns correct count', () async {
      expect(await dao.getBookSourcesCount(), 0);

      await dao.insertBookSource(createSource(url: 'https://a.com'));
      expect(await dao.getBookSourcesCount(), 1);

      await dao.insertBookSource(createSource(url: 'https://b.com'));
      expect(await dao.getBookSourcesCount(), 2);
    });

    test('searchBookSources finds by name, url, or group', () async {
      await dao.insertBookSource(createSource(
        url: 'https://source-a.com',
        name: '笔趣阁',
        group: '小说',
      ));
      await dao.insertBookSource(createSource(
        url: 'https://source-b.com',
        name: '起点',
        group: '正版',
      ));

      final byName = await dao.searchBookSources('笔趣');
      expect(byName.length, 1);

      final byUrl = await dao.searchBookSources('source-a');
      expect(byUrl.length, 1);

      final byGroup = await dao.searchBookSources('小说');
      expect(byGroup.length, 1);
    });

    test('getBookSourcesByGroup filters by group', () async {
      await dao.insertBookSource(createSource(url: 'https://a.com', group: '小说'));
      await dao.insertBookSource(createSource(url: 'https://b.com', group: '正版'));
      await dao.insertBookSource(createSource(url: 'https://c.com', group: '小说'));

      final novelSources = await dao.getBookSourcesByGroup('小说');
      expect(novelSources.length, 2);
    });

    test('getAllBookSourceGroups returns distinct groups', () async {
      await dao.insertBookSource(createSource(url: 'https://a.com', group: '小说'));
      await dao.insertBookSource(createSource(url: 'https://b.com', group: '正版'));
      await dao.insertBookSource(createSource(url: 'https://c.com', group: '小说'));

      final groups = await dao.getAllBookSourceGroups();
      expect(groups.length, 2);
      expect(groups, containsAll(['小说', '正版']));
    });

    test('importBookSources batch inserts with replace', () async {
      await dao.insertBookSource(createSource(url: 'https://a.com', name: '原始'));

      await dao.importBookSources([
        createSource(url: 'https://a.com', name: '替换后'),
        createSource(url: 'https://b.com', name: '新增'),
      ]);

      final all = await dao.getAllBookSources();
      expect(all.length, 2);

      final a = await dao.getBookSourceByUrl('https://a.com');
      expect(a!.bookSourceName, '替换后');
    });

    test('deleteAllBookSources removes everything', () async {
      await dao.insertBookSource(createSource(url: 'https://a.com'));
      await dao.insertBookSource(createSource(url: 'https://b.com'));

      await dao.deleteAllBookSources();

      expect(await dao.getBookSourcesCount(), 0);
    });

    test('updateLastUpdateTime sets timestamp', () async {
      await dao.insertBookSource(createSource());

      await dao.updateLastUpdateTime('https://source1.com');

      final result = await dao.getBookSourceByUrl('https://source1.com');
      expect(result!.lastUpdateTime, greaterThan(0));
    });

    test('清空 loginUrl 后能真正落库', () async {
      await dao.insertBookSource(
        BookSourcesCompanion.insert(
          bookSourceUrl: 'https://source1.com',
          bookSourceName: '带登录的书源',
          loginUrl: const Value('https://source1.com/login'),
        ),
      );

      await dao.updateBookSource(
        BookSourcesCompanion(
          bookSourceUrl: const Value('https://source1.com'),
          bookSourceName: const Value('带登录的书源'),
          loginUrl: const Value(null),
        ),
      );

      final result = await dao.getBookSourceByUrl('https://source1.com');
      expect(result!.loginUrl, null);
    });
  });
}
