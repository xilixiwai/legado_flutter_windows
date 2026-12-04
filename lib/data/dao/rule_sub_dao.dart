import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/rule_subs_table.dart';

part 'rule_sub_dao.g.dart';

@DriftAccessor(tables: [RuleSubs])
class RuleSubDao extends DatabaseAccessor<AppDatabase> with _$RuleSubDaoMixin {
  RuleSubDao(super.db);

  Future<List<RuleSub>> getAllRuleSubs() =>
      (select(ruleSubs)..orderBy([(t) => OrderingTerm.asc(t.customOrder)])).get();

  Stream<List<RuleSub>> watchAllRuleSubs() =>
      (select(ruleSubs)..orderBy([(t) => OrderingTerm.asc(t.customOrder)])).watch();

  Future<RuleSub?> getRuleSubByUrl(String sourceUrl) =>
      (select(ruleSubs)..where((t) => t.sourceUrl.equals(sourceUrl))).getSingleOrNull();

  Future<int> insertRuleSub(RuleSubsCompanion ruleSub) => into(ruleSubs).insert(ruleSub);

  Future<bool> updateRuleSub(RuleSubsCompanion ruleSub) => update(ruleSubs).replace(ruleSub);

  Future<int> deleteRuleSub(String sourceUrl) =>
      (delete(ruleSubs)..where((t) => t.sourceUrl.equals(sourceUrl))).go();

  Future<List<RuleSub>> getEnabledRuleSubs() =>
      (select(ruleSubs)..where((t) => t.enabled.equals(true))).get();

  Future<void> enableRuleSub(String sourceUrl, bool enabled) async {
    await (update(ruleSubs)..where((t) => t.sourceUrl.equals(sourceUrl)))
        .write(RuleSubsCompanion(enabled: Value(enabled)));
  }

  Future<void> updateLastUpdateTime(
    String sourceUrl,
    int lastUpdateTime,
  ) async {
    await (update(ruleSubs)..where((t) => t.sourceUrl.equals(sourceUrl)))
        .write(RuleSubsCompanion(lastUpdateTime: Value(lastUpdateTime)));
  }

  Future<void> importRuleSubs(List<RuleSubsCompanion> ruleSubsList) async {
    await batch((batch) {
      batch.insertAll(ruleSubs, ruleSubsList, mode: InsertMode.insertOrReplace);
    });
  }

  Future<void> deleteAllRuleSubs() => delete(ruleSubs).go();
}
