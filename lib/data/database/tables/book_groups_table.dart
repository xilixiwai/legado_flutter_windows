import 'package:drift/drift.dart';

class BookGroups extends Table {
  IntColumn get groupId => integer()();
  TextColumn get groupName => text().withDefault(const Constant(''))();
  BoolColumn get show => boolean().withDefault(const Constant(true))();
  IntColumn get order => integer().withDefault(const Constant(0))();
  TextColumn get cover => text().nullable()();
  TextColumn get variable => text().nullable()();
  IntColumn get bookSort => integer().nullable()();
  IntColumn get bookOrder => integer().nullable()();

  @override
  Set<Column> get primaryKey => {groupId};
}
