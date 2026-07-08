import 'package:drift/drift.dart';

class ReplaceRules extends Table {
  IntColumn get id => integer().autoIncrement()();
  BoolColumn get isEnabled => boolean().withDefault(const Constant(true))();
  TextColumn get name => text().withDefault(const Constant(''))();
  TextColumn get group => text().nullable()();
  TextColumn get pattern => text().withDefault(const Constant(''))();
  TextColumn get replacement => text().withDefault(const Constant(''))();
  BoolColumn get isRegex => boolean().withDefault(const Constant(false))();
  BoolColumn get ignoreCase => boolean().withDefault(const Constant(true))();
  TextColumn get bookSourceUrl => text().withDefault(const Constant(''))();
  TextColumn get scope => text().nullable()();
  BoolColumn get scopeTitle => boolean().withDefault(const Constant(false))();
  BoolColumn get scopeContent => boolean().withDefault(const Constant(true))();
  TextColumn get excludeScope => text().nullable()();
  IntColumn get timeoutMillisecond => integer().withDefault(const Constant(3000))();
  IntColumn get order => integer().withDefault(const Constant(0))();
  IntColumn get scopeType => integer().nullable()();
}
