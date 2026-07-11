import 'package:drift/drift.dart';

/// 订阅文章表（订阅源中发现的书源/订阅源条目）
class SubscriptionArticles extends Table {
  TextColumn get sourceUrl => text()();
  TextColumn get title => text()();
  TextColumn get articleUrl => text()();
  TextColumn get description => text().nullable()();
  TextColumn get content => text().nullable()();
  TextColumn get imageUrl => text().nullable()();
  IntColumn get publishTime => integer().withDefault(const Constant(0))();
  BoolColumn get isRead => boolean().withDefault(const Constant(false))();
  BoolColumn get isStarred => boolean().withDefault(const Constant(false))();
  TextColumn get variable => text().nullable()();

  @override
  Set<Column> get primaryKey => {sourceUrl, articleUrl};
}
