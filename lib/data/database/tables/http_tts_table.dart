import 'package:drift/drift.dart';

@DataClassName('HttpTtsData')
class HttpTTS extends Table {
  TextColumn get name => text()();
  TextColumn get url => text().withDefault(const Constant(''))();
  TextColumn get contentType => text().nullable()();
  TextColumn get body => text().nullable()();
  IntColumn get lastUpdateTime => integer().withDefault(const Constant(0))();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  TextColumn get variable => text().nullable()();

  @override
  Set<Column> get primaryKey => {name};
}
