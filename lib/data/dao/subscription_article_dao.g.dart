// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'subscription_article_dao.dart';

// ignore_for_file: type=lint
mixin _$SubscriptionArticleDaoMixin on DatabaseAccessor<AppDatabase> {
  $SubscriptionArticlesTable get subscriptionArticles =>
      attachedDatabase.subscriptionArticles;
  SubscriptionArticleDaoManager get managers =>
      SubscriptionArticleDaoManager(this);
}

class SubscriptionArticleDaoManager {
  final _$SubscriptionArticleDaoMixin _db;
  SubscriptionArticleDaoManager(this._db);
  $$SubscriptionArticlesTableTableManager get subscriptionArticles =>
      $$SubscriptionArticlesTableTableManager(
        _db.attachedDatabase,
        _db.subscriptionArticles,
      );
}
