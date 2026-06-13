import 'package:drift/drift.dart';

@DataClassName('SearchBookData')
class SearchBooks extends Table {
  TextColumn get bookUrl => text()();
  TextColumn get origin => text()();
  TextColumn get originName => text()();
  TextColumn get name => text().withDefault(const Constant(''))();
  TextColumn get author => text().withDefault(const Constant(''))();
  TextColumn get kind => text().nullable()();
  TextColumn get coverUrl => text().nullable()();
  TextColumn get intro => text().nullable()();
  IntColumn get type => integer().withDefault(const Constant(0))();
  TextColumn get latestChapterTitle => text().nullable()();
  IntColumn get tocUrl => integer().withDefault(const Constant(0))();
  IntColumn get time => integer().withDefault(const Constant(0))();
 TextColumn get wordCount => text().nullable()();
  IntColumn get originOrder => integer().withDefault(const Constant(0))();
  TextColumn get variable => text().nullable()();

  @override
  Set<Column> get primaryKey => {bookUrl, origin};
}
