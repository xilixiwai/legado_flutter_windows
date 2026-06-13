import 'package:drift/drift.dart';

class Bookmarks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get bookUrl => text()();
  TextColumn get bookName => text().withDefault(const Constant(''))();
  TextColumn get chapterName => text().withDefault(const Constant(''))();
  TextColumn get chapterUrl => text().withDefault(const Constant(''))();
  TextColumn get bookAuthor => text().withDefault(const Constant(''))();
  IntColumn get pageIndex => integer().withDefault(const Constant(0))();
  TextColumn get pagePos => text().nullable()();
  TextColumn get content => text().nullable()();
  IntColumn get time => integer().withDefault(const Constant(0))();
  TextColumn get variable => text().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {bookUrl, chapterUrl, pageIndex},
  ];
}
