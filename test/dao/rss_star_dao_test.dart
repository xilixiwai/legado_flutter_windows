@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/rss_star_dao.dart';

void main() {
  late AppDatabase db;
  late RssStarDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = RssStarDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  RssStarsCompanion createRssStar({
    String origin = 'https://rss.example.com',
    String link = 'https://rss.example.com/article1',
    String title = '收藏文章',
    String? description,
    String? content,
  }) {
    return RssStarsCompanion.insert(
      origin: origin,
      link: link,
      title: title,
      description: Value(description),
      content: Value(content),
    );
  }

  group('RssStarDao', () {
    test('insertRssStar and getRssStarById', () async {
      final id = await dao.insertRssStar(createRssStar());
      expect(id, greaterThan(0));

      final result = await dao.getRssStarById(id);
      expect(result, isNotNull);
      expect(result!.title, '收藏文章');
    });

    test('getAllRssStars returns stars ordered by starDate desc', () async {
      await dao.insertRssStar(RssStarsCompanion.insert(
        origin: 'https://a.com',
        link: 'https://a.com/1',
        title: '文章1',
        starDate: const Value(1000),
      ));
      await dao.insertRssStar(RssStarsCompanion.insert(
        origin: 'https://a.com',
        link: 'https://a.com/2',
        title: '文章2',
        starDate: const Value(2000),
      ));

      final stars = await dao.getAllRssStars();
      expect(stars.length, 2);
      expect(stars[0].title, '文章2');
    });

    test('deleteRssStar removes star by id', () async {
      final id1 = await dao.insertRssStar(createRssStar(link: 'https://a.com/1'));
      await dao.insertRssStar(createRssStar(link: 'https://a.com/2'));

      await dao.deleteRssStar(id1);

      final remaining = await dao.getAllRssStars();
      expect(remaining.length, 1);
      expect(remaining.first.link, 'https://a.com/2');
    });

    test('getRssStarsByOrigin returns stars from specific origin', () async {
      await dao.insertRssStar(createRssStar(
        origin: 'https://a.com',
        link: 'https://a.com/1',
      ));
      await dao.insertRssStar(createRssStar(
        origin: 'https://a.com',
        link: 'https://a.com/2',
      ));
      await dao.insertRssStar(createRssStar(
        origin: 'https://b.com',
        link: 'https://b.com/1',
      ));

      final fromA = await dao.getRssStarsByOrigin('https://a.com');
      expect(fromA.length, 2);

      final fromB = await dao.getRssStarsByOrigin('https://b.com');
      expect(fromB.length, 1);
    });

    test('getRssStarsCount returns correct count', () async {
      expect(await dao.getRssStarsCount(), 0);

      await dao.insertRssStar(createRssStar(link: 'https://a.com/1'));
      expect(await dao.getRssStarsCount(), 1);

      await dao.insertRssStar(createRssStar(link: 'https://a.com/2'));
      expect(await dao.getRssStarsCount(), 2);
    });

    test('searchRssStars finds by title, description, or content', () async {
      await dao.insertRssStar(createRssStar(
        link: 'https://a.com/1',
        title: 'Flutter教程',
        description: '入门指南',
      ));
      await dao.insertRssStar(createRssStar(
        link: 'https://a.com/2',
        title: 'Dart语言',
        content: '高级特性',
      ));

      final byTitle = await dao.searchRssStars('Flutter');
      expect(byTitle.length, 1);

      final byDesc = await dao.searchRssStars('入门');
      expect(byDesc.length, 1);

      final byContent = await dao.searchRssStars('高级');
      expect(byContent.length, 1);
    });

    test('getRssStarByOriginAndLink finds specific star', () async {
      await dao.insertRssStar(createRssStar(
        origin: 'https://a.com',
        link: 'https://a.com/1',
      ));
      await dao.insertRssStar(createRssStar(
        origin: 'https://a.com',
        link: 'https://a.com/2',
      ));

      final result = await dao.getRssStarByOriginAndLink('https://a.com', 'https://a.com/1');
      expect(result, isNotNull);
      expect(result!.link, 'https://a.com/1');

      final notFound = await dao.getRssStarByOriginAndLink('https://a.com', 'https://a.com/3');
      expect(notFound, isNull);
    });

    test('deleteAllRssStars removes everything', () async {
      await dao.insertRssStar(createRssStar(link: 'https://a.com/1'));
      await dao.insertRssStar(createRssStar(link: 'https://a.com/2'));

      await dao.deleteAllRssStars();

      expect(await dao.getRssStarsCount(), 0);
    });
  });
}
