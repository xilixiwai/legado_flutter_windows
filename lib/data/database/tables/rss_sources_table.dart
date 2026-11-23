import 'package:drift/drift.dart';

class RssSources extends Table {
  TextColumn get sourceUrl => text()();
  TextColumn get sourceName => text().withDefault(const Constant(''))();
  TextColumn get sourceIcon => text().nullable()();
  BoolColumn get enabledCookieJar =>
      boolean().withDefault(const Constant(true))();
  TextColumn get sourceGroup => text().nullable()();
  IntColumn get customOrder => integer().withDefault(const Constant(0))();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  TextColumn get singleUrl => text().nullable()();
  IntColumn get lastUpdateTime => integer().withDefault(const Constant(0))();
  IntColumn get sort => integer().withDefault(const Constant(0))();
  TextColumn get concurrentRate => text().nullable()();
  TextColumn get header => text().nullable()();
  TextColumn get loginUrl => text().nullable()();
  TextColumn get variable => text().nullable()();
  TextColumn get jsLib => text().nullable()();

  @override
  Set<Column> get primaryKey => {sourceUrl};
}
