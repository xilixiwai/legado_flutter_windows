import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/dict_rules_table.dart';

part 'dict_rule_dao.g.dart';

@DriftAccessor(tables: [DictRules])
class DictRuleDao extends DatabaseAccessor<AppDatabase> with _$DictRuleDaoMixin {
  DictRuleDao(AppDatabase db) : super(db);

  Future<List<DictRule>> getAllDictRules() => select(dictRules).get();

  Stream<List<DictRule>> watchAllDictRules() => select(dictRules).watch();

  Future<DictRule?> getDictRuleById(int id) =>
      (select(dictRules)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<int> insertDictRule(DictRulesCompanion dictRule) => into(dictRules).insert(dictRule);

  Future<bool> updateDictRule(DictRulesCompanion dictRule) => update(dictRules).replace(dictRule);

  Future<int> deleteDictRule(int id) =>
      (delete(dictRules)..where((t) => t.id.equals(id))).go();

  Future<List<DictRule>> getEnabledDictRules() =>
      (select(dictRules)..where((t) => t.enabled.equals(true))).get();

  Future<void> enableDictRule(int id, bool enabled) async {
    await (update(dictRules)..where((t) => t.id.equals(id)))
        .write(DictRulesCompanion(enabled: Value(enabled)));
  }

  Future<void> importDictRules(List<DictRulesCompanion> dictRulesList) async {
    await batch((batch) {
      batch.insertAll(dictRules, dictRulesList, mode: InsertMode.insertOrReplace);
    });
  }

  Future<void> deleteAllDictRules() => delete(dictRules).go();
}
