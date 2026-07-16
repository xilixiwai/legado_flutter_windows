import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import '../database/app_database.dart';
import '../database/tables/replace_rules_table.dart';

part 'replace_rule_dao.g.dart';

@DriftAccessor(tables: [ReplaceRules])
class ReplaceRuleDao extends DatabaseAccessor<AppDatabase>
    with _$ReplaceRuleDaoMixin {
  ReplaceRuleDao(super.db);

  Future<List<ReplaceRule>> getAllReplaceRules() =>
      (select(replaceRules)..orderBy([(t) => OrderingTerm.asc(t.order)])).get();

  Stream<List<ReplaceRule>> watchAllReplaceRules() => (select(
    replaceRules,
  )..orderBy([(t) => OrderingTerm.asc(t.order)])).watch();

  Future<ReplaceRule?> getReplaceRuleById(int id) =>
      (select(replaceRules)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<int> insertReplaceRule(ReplaceRulesCompanion replaceRule) =>
      into(replaceRules).insert(normalizeInsertCompanion(replaceRule));

  Future<bool> updateReplaceRule(ReplaceRulesCompanion replaceRule) =>
      update(replaceRules).replace(replaceRule);

  Future<int> deleteReplaceRule(int id) =>
      (delete(replaceRules)..where((t) => t.id.equals(id))).go();

  Future<List<ReplaceRule>> getEnabledReplaceRules() =>
      (select(replaceRules)..where((t) => t.isEnabled.equals(true))).get();

  Future<List<ReplaceRule>> getReplaceRulesByGroup(String group) =>
      (select(replaceRules)..where((t) => t.group.equals(group))).get();

  Future<List<ReplaceRule>> getReplaceRulesByBookSourceUrl(
    String bookSourceUrl,
  ) => (select(
    replaceRules,
  )..where((t) => t.bookSourceUrl.equals(bookSourceUrl))).get();

  Future<void> enableReplaceRule(int id, bool enabled) async {
    await (update(replaceRules)..where((t) => t.id.equals(id))).write(
      ReplaceRulesCompanion(isEnabled: Value(enabled)),
    );
  }

  Future<void> importReplaceRules(List<ReplaceRulesCompanion> rules) async {
    await batch((batch) {
      batch.insertAll(
        replaceRules,
        rules.map(normalizeInsertCompanion).toList(),
        mode: InsertMode.insertOrReplace,
      );
    });
  }

  Future<void> deleteAllReplaceRules() => delete(replaceRules).go();

  Future<void> batchUpdateOrder(List<ReplaceRulesCompanion> updates) async {
    await batch((batch) {
      for (final c in updates) {
        batch.update(replaceRules, c, where: (t) => t.id.equals(c.id.value));
      }
    });
  }

  Future<List<ReplaceRule>> searchReplaceRules(String keyword) =>
      (select(replaceRules)..where(
            (t) =>
                t.name.like('%$keyword%') |
                t.pattern.like('%$keyword%') |
                t.replacement.like('%$keyword%'),
          ))
          .get();

  @visibleForTesting
  static ReplaceRulesCompanion normalizeInsertCompanion(
    ReplaceRulesCompanion rule,
  ) {
    if (!rule.id.present || rule.id.value > 0) return rule;
    return rule.copyWith(id: const Value.absent());
  }
}
