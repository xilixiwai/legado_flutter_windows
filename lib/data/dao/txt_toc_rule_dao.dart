import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/txt_toc_rules_table.dart';

part 'txt_toc_rule_dao.g.dart';

@DriftAccessor(tables: [TxtTocRules])
class TxtTocRuleDao extends DatabaseAccessor<AppDatabase> with _$TxtTocRuleDaoMixin {
  TxtTocRuleDao(AppDatabase db) : super(db);

  Future<List<TxtTocRule>> getAllTxtTocRules() =>
      (select(txtTocRules)
            ..orderBy([
              (t) => OrderingTerm.asc(t.serialNumber),
              (t) => OrderingTerm.asc(t.name),
            ]))
          .get();

  Stream<List<TxtTocRule>> watchAllTxtTocRules() => select(txtTocRules).watch();

  Future<TxtTocRule?> getTxtTocRuleByName(String name) =>
      (select(txtTocRules)..where((t) => t.name.equals(name))).getSingleOrNull();

  Future<int> insertTxtTocRule(TxtTocRulesCompanion rule) => into(txtTocRules).insert(rule);

  Future<bool> updateTxtTocRule(TxtTocRulesCompanion rule) => update(txtTocRules).replace(rule);

  Future<int> deleteTxtTocRule(String name) =>
      (delete(txtTocRules)..where((t) => t.name.equals(name))).go();

  Future<List<TxtTocRule>> getEnabledTxtTocRules() =>
      (select(txtTocRules)
            ..where((t) => t.isEnabled.equals(true))
            ..orderBy([
              (t) => OrderingTerm.asc(t.serialNumber),
              (t) => OrderingTerm.asc(t.name),
            ]))
          .get();

  Future<void> enableTxtTocRule(String name, bool enabled) async {
    await (update(txtTocRules)..where((t) => t.name.equals(name)))
        .write(TxtTocRulesCompanion(isEnabled: Value(enabled)));
  }

  Future<void> importTxtTocRules(List<TxtTocRulesCompanion> rules) async {
    await batch((batch) {
      batch.insertAll(txtTocRules, rules, mode: InsertMode.insertOrReplace);
    });
  }

  Future<void> deleteAllTxtTocRules() => delete(txtTocRules).go();
}
