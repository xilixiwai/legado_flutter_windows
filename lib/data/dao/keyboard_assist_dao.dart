import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/keyboard_assists_table.dart';

part 'keyboard_assist_dao.g.dart';

@DriftAccessor(tables: [KeyboardAssists])
class KeyboardAssistDao extends DatabaseAccessor<AppDatabase> with _$KeyboardAssistDaoMixin {
  KeyboardAssistDao(AppDatabase db) : super(db);

  Future<List<KeyboardAssist>> getAllKeyboardAssists() =>
      (select(keyboardAssists)..orderBy([(t) => OrderingTerm.asc(t.order)])).get();

  Stream<List<KeyboardAssist>> watchAllKeyboardAssists() =>
      (select(keyboardAssists)..orderBy([(t) => OrderingTerm.asc(t.order)])).watch();

  Future<KeyboardAssist?> getKeyboardAssistById(int id) =>
      (select(keyboardAssists)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<int> insertKeyboardAssist(KeyboardAssistsCompanion keyboardAssist) =>
      into(keyboardAssists).insert(keyboardAssist);

  Future<bool> updateKeyboardAssist(KeyboardAssistsCompanion keyboardAssist) =>
      update(keyboardAssists).replace(keyboardAssist);

  Future<int> deleteKeyboardAssist(int id) =>
      (delete(keyboardAssists)..where((t) => t.id.equals(id))).go();

  Future<List<KeyboardAssist>> getKeyboardAssistsByKeyEvent(String keyEvent) =>
      (select(keyboardAssists)..where((t) => t.keyEvent.equals(keyEvent))).get();

  Future<void> importKeyboardAssists(List<KeyboardAssistsCompanion> keyboardAssistsList) async {
    await batch((batch) {
      batch.insertAll(keyboardAssists, keyboardAssistsList, mode: InsertMode.insertOrReplace);
    });
  }

  Future<void> deleteAllKeyboardAssists() => delete(keyboardAssists).go();
}
