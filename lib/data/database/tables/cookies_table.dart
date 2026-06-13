import 'package:drift/drift.dart';

class Cookies extends Table {
  TextColumn get host => text()();
  TextColumn get cookie => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {host};
}
