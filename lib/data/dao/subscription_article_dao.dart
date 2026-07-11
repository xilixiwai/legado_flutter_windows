import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/subscription_articles_table.dart';

part 'subscription_article_dao.g.dart';

@DriftAccessor(tables: [SubscriptionArticles])
class SubscriptionArticleDao extends DatabaseAccessor<AppDatabase>
    with _$SubscriptionArticleDaoMixin {
  SubscriptionArticleDao(super.db);

  Future<List<SubscriptionArticle>> getArticlesBySource(String sourceUrl) =>
      (select(subscriptionArticles)
            ..where((t) => t.sourceUrl.equals(sourceUrl))
            ..orderBy([(t) => OrderingTerm.desc(t.publishTime)]))
          .get();

  Stream<List<SubscriptionArticle>> watchArticlesBySource(String sourceUrl) =>
      (select(subscriptionArticles)
            ..where((t) => t.sourceUrl.equals(sourceUrl))
            ..orderBy([(t) => OrderingTerm.desc(t.publishTime)]))
          .watch();

  Future<SubscriptionArticle?> getArticleByUrl(
    String sourceUrl,
    String articleUrl,
  ) =>
      (select(subscriptionArticles)..where(
            (t) =>
                t.sourceUrl.equals(sourceUrl) & t.articleUrl.equals(articleUrl),
          ))
          .getSingleOrNull();

  Future<int> insertArticle(SubscriptionArticlesCompanion article) => into(
    subscriptionArticles,
  ).insert(article, mode: InsertMode.insertOrReplace);

  Future<bool> updateArticle(SubscriptionArticlesCompanion article) =>
      update(subscriptionArticles).replace(article);

  Future<int> deleteArticle(String sourceUrl, String articleUrl) =>
      (delete(subscriptionArticles)..where(
            (t) =>
                t.sourceUrl.equals(sourceUrl) & t.articleUrl.equals(articleUrl),
          ))
          .go();

  Future<void> markAsRead(
    String sourceUrl,
    String articleUrl,
    bool isRead,
  ) async {
    await (update(subscriptionArticles)..where(
          (t) =>
              t.sourceUrl.equals(sourceUrl) & t.articleUrl.equals(articleUrl),
        ))
        .write(SubscriptionArticlesCompanion(isRead: Value(isRead)));
  }

  Future<void> toggleStar(
    String sourceUrl,
    String articleUrl,
    bool isStarred,
  ) async {
    await (update(subscriptionArticles)..where(
          (t) =>
              t.sourceUrl.equals(sourceUrl) & t.articleUrl.equals(articleUrl),
        ))
        .write(SubscriptionArticlesCompanion(isStarred: Value(isStarred)));
  }

  Future<void> updateContent(
    String sourceUrl,
    String articleUrl,
    String content,
  ) async {
    await (update(subscriptionArticles)..where(
          (t) =>
              t.sourceUrl.equals(sourceUrl) & t.articleUrl.equals(articleUrl),
        ))
        .write(SubscriptionArticlesCompanion(content: Value(content)));
  }

  Future<int> getUnreadCount(String sourceUrl) async {
    final count = subscriptionArticles.sourceUrl.count();
    final query = selectOnly(subscriptionArticles)
      ..addColumns([count])
      ..where(subscriptionArticles.sourceUrl.equals(sourceUrl))
      ..where(subscriptionArticles.isRead.equals(false));
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<void> importArticles(
    List<SubscriptionArticlesCompanion> articles,
  ) async {
    await batch((batch) {
      batch.insertAll(
        subscriptionArticles,
        articles,
        mode: InsertMode.insertOrReplace,
      );
    });
  }

  Future<void> deleteArticlesBySource(String sourceUrl) => (delete(
    subscriptionArticles,
  )..where((t) => t.sourceUrl.equals(sourceUrl))).go();

  Future<void> deleteAllArticles() => delete(subscriptionArticles).go();
}
