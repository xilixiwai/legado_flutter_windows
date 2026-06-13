import 'package:drift/drift.dart';

class RssReadRecords extends Table {
  TextColumn get origin => text()();
  TextColumn get link => text()();

  @override
  Set<Column> get primaryKey => {origin, link};
}
