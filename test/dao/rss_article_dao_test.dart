@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/rss_article_dao.dart';

void main() {
  late AppDatabase db;
  late RssArticleDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = RssArticleDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  RssArticlesCompanion createRssArticle({
    String origin = 'https://rss.example.com',
    String link = 'https://rss.example.com/article1',
    String title = '测试文章',
    String? description,
    String? content,
  }) {
    return RssArticlesCompanion.insert(
      origin: origin,
      link: link,
      title: title,
      description: Value(description),
      content: Value(content),
    );
  }

  group('RssArticleDao', () {
    test('insertRssArticle and getRssArticleByUrl', () async {
      await dao.insertRssArticle(createRssArticle());

      final result = await dao.getRssArticleByUrl(
        'https://rss.example.com',
        'https://rss.example.com/article1',
      );
      expect(result, isNotNull);
      expect(result!.title, '测试文章');
    });

    test('getAllRssArticles returns articles ordered by pubDate desc', () async {
      await dao.insertRssArticle(RssArticlesCompanion.insert(
        origin: 'https://rss.example.com',
        link: 'https://a.com/1',
        title: '文章1',
        pubDate: const Value(1000),
      ));
      await dao.insertRssArticle(RssArticlesCompanion.insert(
        origin: 'https://rss.example.com',
        link: 'https://a.com/2',
        title: '文章2',
        pubDate: const Value(2000),
      ));

      final articles = await dao.getAllRssArticles();
      expect(articles.length, 2);
      expect(articles[0].title, '文章2');
    });

    test('deleteRssArticle removes article by origin and link', () async {
      await dao.insertRssArticle(createRssArticle(
        link: 'https://a.com/1',
      ));
      await dao.insertRssArticle(createRssArticle(
        link: 'https://a.com/2',
      ));

      await dao.deleteRssArticle('https://rss.example.com', 'https://a.com/1');

      final remaining = await dao.getAllRssArticles();
      expect(remaining.length, 1);
      expect(remaining.first.link, 'https://a.com/2');
    });

    test('getRssArticlesByOrigin returns articles from specific origin', () async {
      await dao.insertRssArticle(createRssArticle(
        origin: 'https://a.com',
        link: 'https://a.com/1',
      ));
      await dao.insertRssArticle(createRssArticle(
        origin: 'https://a.com',
        link: 'https://a.com/2',
      ));
      await dao.insertRssArticle(createRssArticle(
        origin: 'https://b.com',
        link: 'https://b.com/1',
      ));

      final fromA = await dao.getRssArticlesByOrigin('https://a.com');
      expect(fromA.length, 2);

      final fromB = await dao.getRssArticlesByOrigin('https://b.com');
      expect(fromB.length, 1);
    });

    test('getRssArticlesCount returns correct count', () async {
      expect(await dao.getRssArticlesCount(), 0);

      await dao.insertRssArticle(createRssArticle(link: 'https://a.com/1'));
      expect(await dao.getRssArticlesCount(), 1);
    });

    test('getRssArticlesCountByOrigin returns correct count for origin', () async {
      await dao.insertRssArticle(createRssArticle(
        origin: 'https://a.com',
        link: 'https://a.com/1',
      ));
      await dao.insertRssArticle(createRssArticle(
        origin: 'https://a.com',
        link: 'https://a.com/2',
      ));
      await dao.insertRssArticle(createRssArticle(
        origin: 'https://b.com',
        link: 'https://b.com/1',
      ));

      expect(await dao.getRssArticlesCountByOrigin('https://a.com'), 2);
      expect(await dao.getRssArticlesCountByOrigin('https://b.com'), 1);
    });

    test('searchRssArticles finds by title, description, or content', () async {
      await dao.insertRssArticle(createRssArticle(
        link: 'https://a.com/1',
        title: 'Flutter教程',
        description: '入门指南',
      ));
      await dao.insertRssArticle(createRssArticle(
        link: 'https://a.com/2',
        title: 'Dart语言',
        content: '高级特性',
      ));

      final byTitle = await dao.searchRssArticles('Flutter');
      expect(byTitle.length, 1);

      final byDesc = await dao.searchRssArticles('入门');
      expect(byDesc.length, 1);

      final byContent = await dao.searchRssArticles('高级');
      expect(byContent.length, 1);
    });

    test('deleteRssArticlesByOrigin removes all articles from origin', () async {
      await dao.insertRssArticle(createRssArticle(
        origin: 'https://a.com',
        link: 'https://a.com/1',
      ));
      await dao.insertRssArticle(createRssArticle(
        origin: 'https://a.com',
        link: 'https://a.com/2',
      ));
      await dao.insertRssArticle(createRssArticle(
        origin: 'https://b.com',
        link: 'https://b.com/1',
      ));

      await dao.deleteRssArticlesByOrigin('https://a.com');

      final remaining = await dao.getAllRssArticles();
      expect(remaining.length, 1);
      expect(remaining.first.origin, 'https://b.com');
    });

    test('deleteAllRssArticles removes everything', () async {
      await dao.insertRssArticle(createRssArticle(link: 'https://a.com/1'));
      await dao.insertRssArticle(createRssArticle(link: 'https://a.com/2'));

      await dao.deleteAllRssArticles();

      expect(await dao.getRssArticlesCount(), 0);
    });
  });
}
