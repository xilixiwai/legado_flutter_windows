import 'package:drift/drift.dart';

class Servers extends Table {
  TextColumn get name => text()();
  TextColumn get host => text().withDefault(const Constant(''))();
  IntColumn get port => integer().withDefault(const Constant(1122))();
  TextColumn get secretKey => text().withDefault(const Constant(''))();
  BoolColumn get enabled => boolean().withDefault(const Constant(false))();
  TextColumn get variable => text().nullable()();

  @override
  Set<Column> get primaryKey => {name};
}
