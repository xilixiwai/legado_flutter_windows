import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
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
  ).insert(article, onConflict: _refreshUpsert(article));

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
      for (final article in articles) {
        batch.insert(
          subscriptionArticles,
          article,
          onConflict: _refreshUpsert(article),
        );
      }
    });
  }

  /// Merges a refreshed feed item without discarding locally fetched state.
  static DoUpdate<$SubscriptionArticlesTable, SubscriptionArticle>
  _refreshUpsert(SubscriptionArticlesCompanion article) {
    final keepExistingContent = shouldKeepExistingContentForRefresh(
      article.content,
    );

    return DoUpdate.withExcluded(
      (old, excluded) => SubscriptionArticlesCompanion.custom(
        title: excluded.title,
        description: excluded.description,
        content: keepExistingContent ? old.content : excluded.content,
        imageUrl: excluded.imageUrl,
        publishTime: excluded.publishTime,
        isRead: old.isRead,
        isStarred: old.isStarred,
        variable: coalesce([excluded.variable, old.variable]),
      ),
    );
  }

  @visibleForTesting
  static bool shouldKeepExistingContentForRefresh(Value<String?> content) {
    return !content.present || content.value?.trim().isEmpty != false;
  }

  Future<void> deleteArticlesBySource(String sourceUrl) => (delete(
    subscriptionArticles,
  )..where((t) => t.sourceUrl.equals(sourceUrl))).go();

  Future<void> deleteAllArticles() => delete(subscriptionArticles).go();
}
