import 'package:drift/drift.dart';

class TxtTocRules extends Table {
  TextColumn get name => text()();
  TextColumn get rule => text().nullable()();
  BoolColumn get isEnabled => boolean().withDefault(const Constant(true))();
  TextColumn get scope => text().nullable()();
  IntColumn get sourceId => integer().nullable()();
  TextColumn get example => text().nullable()();
  IntColumn get serialNumber => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {name};
}
