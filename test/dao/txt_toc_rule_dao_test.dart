@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/txt_toc_rule_dao.dart';

void main() {
  late AppDatabase db;
  late TxtTocRuleDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = TxtTocRuleDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  TxtTocRulesCompanion createTxtTocRule({
    String name = '测试规则',
    String? rule,
    bool isEnabled = true,
  }) {
    return TxtTocRulesCompanion.insert(
      name: name,
      rule: Value(rule),
      isEnabled: Value(isEnabled),
    );
  }

  group('TxtTocRuleDao', () {
    test('insertTxtTocRule and getTxtTocRuleByName', () async {
      await dao.insertTxtTocRule(createTxtTocRule(rule: '第.*章'));

      final result = await dao.getTxtTocRuleByName('测试规则');
      expect(result, isNotNull);
      expect(result!.rule, '第.*章');
    });

    test('getAllTxtTocRules returns all rules', () async {
      await dao.insertTxtTocRule(createTxtTocRule(name: '规则1'));
      await dao.insertTxtTocRule(createTxtTocRule(name: '规则2'));

      final rules = await dao.getAllTxtTocRules();
      expect(rules.length, 2);
    });

    test('deleteTxtTocRule removes rule by name', () async {
      await dao.insertTxtTocRule(createTxtTocRule(name: '规则1'));
      await dao.insertTxtTocRule(createTxtTocRule(name: '规则2'));

      await dao.deleteTxtTocRule('规则1');

      final remaining = await dao.getAllTxtTocRules();
      expect(remaining.length, 1);
      expect(remaining.first.name, '规则2');
    });

    test('getEnabledTxtTocRules returns only enabled rules', () async {
      await dao.insertTxtTocRule(createTxtTocRule(name: '规则1', isEnabled: true));
      await dao.insertTxtTocRule(createTxtTocRule(name: '规则2', isEnabled: false));
      await dao.insertTxtTocRule(createTxtTocRule(name: '规则3', isEnabled: true));

      final enabled = await dao.getEnabledTxtTocRules();
      expect(enabled.length, 2);
    });

    test('enableTxtTocRule toggles enabled state', () async {
      await dao.insertTxtTocRule(createTxtTocRule(isEnabled: true));

      await dao.enableTxtTocRule('测试规则', false);

      final result = await dao.getTxtTocRuleByName('测试规则');
      expect(result!.isEnabled, false);
    });

    test('importTxtTocRules batch inserts with replace', () async {
      await dao.insertTxtTocRule(createTxtTocRule(name: '规则1', rule: 'old'));

      await dao.importTxtTocRules([
        createTxtTocRule(name: '规则1', rule: 'new'),
        createTxtTocRule(name: '规则2'),
      ]);

      final all = await dao.getAllTxtTocRules();
      expect(all.length, 2);

      final rule1 = all.firstWhere((r) => r.name == '规则1');
      expect(rule1.rule, 'new');
    });

    test('deleteAllTxtTocRules removes everything', () async {
      await dao.insertTxtTocRule(createTxtTocRule(name: '规则1'));
      await dao.insertTxtTocRule(createTxtTocRule(name: '规则2'));

      await dao.deleteAllTxtTocRules();

      final all = await dao.getAllTxtTocRules();
      expect(all.isEmpty, true);
    });
  });
}
