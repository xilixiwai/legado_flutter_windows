@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/dict_rule_dao.dart';

void main() {
  late AppDatabase db;
  late DictRuleDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = DictRuleDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  DictRulesCompanion createDictRule({
    String name = '测试词典',
    String? rule,
    bool enabled = true,
  }) {
    return DictRulesCompanion.insert(
      name: name,
      rule: Value(rule),
      enabled: Value(enabled),
    );
  }

  group('DictRuleDao', () {
    test('insertDictRule and getDictRuleById', () async {
      final id = await dao.insertDictRule(createDictRule(rule: 'test_rule'));

      final result = await dao.getDictRuleById(id);
      expect(result, isNotNull);
      expect(result!.name, '测试词典');
      expect(result.rule, 'test_rule');
    });

    test('getAllDictRules returns all rules', () async {
      await dao.insertDictRule(createDictRule(name: '词典1'));
      await dao.insertDictRule(createDictRule(name: '词典2'));

      final rules = await dao.getAllDictRules();
      expect(rules.length, 2);
    });

    test('deleteDictRule removes rule by id', () async {
      final id1 = await dao.insertDictRule(createDictRule(name: '词典1'));
      await dao.insertDictRule(createDictRule(name: '词典2'));

      await dao.deleteDictRule(id1);

      final remaining = await dao.getAllDictRules();
      expect(remaining.length, 1);
      expect(remaining.first.name, '词典2');
    });

    test('getEnabledDictRules returns only enabled rules', () async {
      await dao.insertDictRule(createDictRule(name: '词典1', enabled: true));
      await dao.insertDictRule(createDictRule(name: '词典2', enabled: false));
      await dao.insertDictRule(createDictRule(name: '词典3', enabled: true));

      final enabled = await dao.getEnabledDictRules();
      expect(enabled.length, 2);
    });

    test('enableDictRule toggles enabled state', () async {
      final id = await dao.insertDictRule(createDictRule(enabled: true));

      await dao.enableDictRule(id, false);

      final result = await dao.getDictRuleById(id);
      expect(result!.enabled, false);
    });

    test('importDictRules batch inserts with replace', () async {
      final id = await dao.insertDictRule(createDictRule(name: '词典1', rule: 'old_rule'));

      await dao.importDictRules([
        DictRulesCompanion(
          id: Value(id),
          name: const Value('词典1'),
          rule: const Value('new_rule'),
          enabled: const Value(true),
        ),
        createDictRule(name: '词典2'),
      ]);

      final all = await dao.getAllDictRules();
      expect(all.length, 2);

      final rule1 = all.firstWhere((r) => r.name == '词典1');
      expect(rule1.rule, 'new_rule');
    });

    test('deleteAllDictRules removes everything', () async {
      await dao.insertDictRule(createDictRule(name: '词典1'));
      await dao.insertDictRule(createDictRule(name: '词典2'));

      await dao.deleteAllDictRules();

      final all = await dao.getAllDictRules();
      expect(all.isEmpty, true);
    });
  });
}
