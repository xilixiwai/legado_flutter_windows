import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/subscription_article_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';

void main() {
  late AppDatabase db;
  late SubscriptionArticleDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = SubscriptionArticleDao(db);
  });

  tearDown(() => db.close());

  group('SubscriptionArticleDao refresh merge', () {
    test(
      'keeps fetched content, read state, and starred state on refresh',
      () async {
        const sourceUrl = 'https://subscription.example.com';
        const articleUrl = 'https://subscription.example.com/articles/1';
        await dao.insertArticle(
          SubscriptionArticlesCompanion.insert(
            sourceUrl: sourceUrl,
            title: 'Original title',
            articleUrl: articleUrl,
            description: const Value('Original description'),
            content: const Value('Fetched article content'),
            imageUrl: const Value('https://cdn.example.com/original.jpg'),
            publishTime: const Value(1),
            variable: const Value('{"position": 3}'),
          ),
        );
        await dao.markAsRead(sourceUrl, articleUrl, true);
        await dao.toggleStar(sourceUrl, articleUrl, true);

        await dao.importArticles([
          SubscriptionArticlesCompanion.insert(
            sourceUrl: sourceUrl,
            title: 'Refreshed title',
            articleUrl: articleUrl,
            description: const Value('Refreshed description'),
            content: const Value(null),
            imageUrl: const Value('https://cdn.example.com/refreshed.jpg'),
            publishTime: const Value(2),
          ),
        ]);

        final article = await dao.getArticleByUrl(sourceUrl, articleUrl);
        expect(article, isNotNull);
        expect(article!.title, 'Refreshed title');
        expect(article.description, 'Refreshed description');
        expect(article.imageUrl, 'https://cdn.example.com/refreshed.jpg');
        expect(article.publishTime, 2);
        expect(article.content, 'Fetched article content');
        expect(article.isRead, isTrue);
        expect(article.isStarred, isTrue);
        expect(article.variable, '{"position": 3}');
      },
    );

    test('uses a non-empty body returned by a refreshed feed', () async {
      const sourceUrl = 'https://subscription.example.com';
      const articleUrl = 'https://subscription.example.com/articles/1';
      await dao.insertArticle(
        SubscriptionArticlesCompanion.insert(
          sourceUrl: sourceUrl,
          title: 'Original title',
          articleUrl: articleUrl,
          content: const Value('Original content'),
        ),
      );

      await dao.importArticles([
        SubscriptionArticlesCompanion.insert(
          sourceUrl: sourceUrl,
          title: 'Refreshed title',
          articleUrl: articleUrl,
          content: const Value('Refreshed content'),
        ),
      ]);

      final article = await dao.getArticleByUrl(sourceUrl, articleUrl);
      expect(article?.content, 'Refreshed content');
    });
  });
}
