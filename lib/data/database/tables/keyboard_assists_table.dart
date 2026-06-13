import 'package:drift/drift.dart';

class KeyboardAssists extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get keyEvent => text().withDefault(const Constant(''))();
  TextColumn get action => text().withDefault(const Constant(''))();
  IntColumn get order => integer().withDefault(const Constant(0))();
}
