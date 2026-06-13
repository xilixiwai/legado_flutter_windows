import 'package:drift/drift.dart';

class ReadRecords extends Table {
  TextColumn get bookUrl => text()();
  IntColumn get readTime => integer().withDefault(const Constant(0))();
  IntColumn get readChapter => integer().withDefault(const Constant(0))();
  IntColumn get readPage => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {bookUrl};
}
