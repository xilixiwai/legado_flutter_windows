// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'subscription_source_dao.dart';

// ignore_for_file: type=lint
mixin _$SubscriptionSourceDaoMixin on DatabaseAccessor<AppDatabase> {
  $SubscriptionSourcesTable get subscriptionSources =>
      attachedDatabase.subscriptionSources;
  SubscriptionSourceDaoManager get managers =>
      SubscriptionSourceDaoManager(this);
}

class SubscriptionSourceDaoManager {
  final _$SubscriptionSourceDaoMixin _db;
  SubscriptionSourceDaoManager(this._db);
  $$SubscriptionSourcesTableTableManager get subscriptionSources =>
      $$SubscriptionSourcesTableTableManager(
        _db.attachedDatabase,
        _db.subscriptionSources,
      );
}
