import 'package:drift/drift.dart';

class TxtTocRules extends Table {
  TextColumn get name => text()();
  TextColumn get rule => text().nullable()();
  BoolColumn get isEnabled => boolean().withDefault(const Constant(true))();
  TextColumn get scope => text().nullable()();

  @override
  Set<Column> get primaryKey => {name};
}
