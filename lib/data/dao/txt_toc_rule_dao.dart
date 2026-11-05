import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/txt_toc_rules_table.dart';

part 'txt_toc_rule_dao.g.dart';

@DriftAccessor(tables: [TxtTocRules])
class TxtTocRuleDao extends DatabaseAccessor<AppDatabase> with _$TxtTocRuleDaoMixin {
  TxtTocRuleDao(super.db);

  Future<List<TxtTocRule>> getAllTxtTocRules() =>
      (select(txtTocRules)
            ..orderBy([
              (t) => OrderingTerm.asc(t.serialNumber),
              (t) => OrderingTerm.asc(t.name),
            ]))
          .get();

  Stream<List<TxtTocRule>> watchAllTxtTocRules() =>
      (select(txtTocRules)..orderBy([
            (t) => OrderingTerm.asc(t.serialNumber),
            (t) => OrderingTerm.asc(t.name),
          ]))
          .watch();

  /// 保存完整列表的展示顺序。只更新排序号，不覆盖规则的其他属性。
  Future<List<TxtTocRule>> saveOrder(List<String> orderedNames) {
    final names = List<String>.of(orderedNames);
    return transaction(() async {
      final current = await getAllTxtTocRules();
      final expected = current.map((rule) => rule.name).toSet();
      if (names.length != expected.length ||
          names.toSet().length != names.length ||
          !expected.containsAll(names)) {
        throw StateError('规则列表已变化，请重新加载后排序');
      }
      await batch((batch) {
        for (var index = 0; index < names.length; index++) {
          batch.update(
            txtTocRules,
            TxtTocRulesCompanion(serialNumber: Value(index)),
            where: (table) => table.name.equals(names[index]),
          );
        }
      });
      final saved = await getAllTxtTocRules();
      for (var index = 0; index < saved.length; index++) {
        if (saved[index].name != names[index] ||
            saved[index].serialNumber != index) {
          throw StateError('规则顺序保存校验失败');
        }
      }
      return saved;
    });
  }

  Future<TxtTocRule?> getTxtTocRuleByName(String name) =>
      (select(txtTocRules)..where((t) => t.name.equals(name))).getSingleOrNull();

  Future<int> insertTxtTocRule(TxtTocRulesCompanion rule) => into(txtTocRules).insert(rule);

  /// 按编辑前的名称更新；重命名冲突或写入失败时保留原记录。
  Future<void> updateTxtTocRule(
    String originalName,
    TxtTocRulesCompanion rule,
  ) => transaction(() async {
    final affected = await (update(txtTocRules)
          ..where((t) => t.name.equals(originalName)))
        .write(rule);
    if (affected != 1) {
      throw StateError('规则更新失败，请重新加载后重试');
    }
  });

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
