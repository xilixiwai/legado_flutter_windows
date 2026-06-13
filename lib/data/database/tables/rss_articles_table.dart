import 'package:drift/drift.dart';

class RssArticles extends Table {
  TextColumn get origin => text()();
  TextColumn get sort => text().nullable()();
  TextColumn get title => text()();
  TextColumn get link => text()();
  TextColumn get description => text().nullable()();
  TextColumn get image => text().nullable()();
  TextColumn get content => text().nullable()();
  TextColumn get variable => text().nullable()();
  IntColumn get pubDate => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {origin, link};
}
