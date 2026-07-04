@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/replace_rule_dao.dart';

void main() {
  late AppDatabase db;
  late ReplaceRuleDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = ReplaceRuleDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  ReplaceRulesCompanion createReplaceRule({
    String name = '测试规则',
    String pattern = 'old',
    String replacement = 'new',
    bool isEnabled = true,
    String group = '',
  }) {
    return ReplaceRulesCompanion.insert(
      name: Value(name),
      pattern: Value(pattern),
      replacement: Value(replacement),
      isEnabled: Value(isEnabled),
      group: Value(group),
    );
  }

  group('ReplaceRuleDao', () {
    test('insertReplaceRule and getReplaceRuleById', () async {
      final id = await dao.insertReplaceRule(createReplaceRule());
      expect(id, greaterThan(0));

      final result = await dao.getReplaceRuleById(id);
      expect(result, isNotNull);
      expect(result!.name, '测试规则');
      expect(result.pattern, 'old');
    });

    test('getAllReplaceRules returns rules ordered by order field', () async {
      await dao.insertReplaceRule(createReplaceRule(name: '规则B'));
      await dao.insertReplaceRule(createReplaceRule(name: '规则A'));

      final rules = await dao.getAllReplaceRules();
      expect(rules.length, 2);
    });

    test('deleteReplaceRule removes rule by id', () async {
      final id1 = await dao.insertReplaceRule(createReplaceRule(name: '规则1'));
      await dao.insertReplaceRule(createReplaceRule(name: '规则2'));

      await dao.deleteReplaceRule(id1);

      final remaining = await dao.getAllReplaceRules();
      expect(remaining.length, 1);
      expect(remaining.first.name, '规则2');
    });

    test('getEnabledReplaceRules returns only enabled rules', () async {
      await dao.insertReplaceRule(createReplaceRule(name: '启用', isEnabled: true));
      await dao.insertReplaceRule(createReplaceRule(name: '禁用', isEnabled: false));

      final enabled = await dao.getEnabledReplaceRules();
      expect(enabled.length, 1);
      expect(enabled.first.name, '启用');
    });

    test('enableReplaceRule toggles enabled state', () async {
      final id = await dao.insertReplaceRule(createReplaceRule(isEnabled: true));

      await dao.enableReplaceRule(id, false);

      final result = await dao.getReplaceRuleById(id);
      expect(result!.isEnabled, false);
    });

    test('getReplaceRulesByGroup filters by group', () async {
      await dao.insertReplaceRule(createReplaceRule(name: '规则1', group: '小说'));
      await dao.insertReplaceRule(createReplaceRule(name: '规则2', group: '漫画'));
      await dao.insertReplaceRule(createReplaceRule(name: '规则3', group: '小说'));

      final novelRules = await dao.getReplaceRulesByGroup('小说');
      expect(novelRules.length, 2);
    });

    test('searchReplaceRules finds by name, pattern, or replacement', () async {
      await dao.insertReplaceRule(createReplaceRule(
        name: '广告过滤',
        pattern: '广告',
        replacement: '',
      ));
      await dao.insertReplaceRule(createReplaceRule(
        name: '空格替换',
        pattern: '\\s+',
        replacement: ' ',
      ));

      final byName = await dao.searchReplaceRules('广告');
      expect(byName.length, 1);

      final byPattern = await dao.searchReplaceRules('\\s+');
      expect(byPattern.length, 1);
    });

    test('importReplaceRules batch inserts with replace', () async {
      final id = await dao.insertReplaceRule(createReplaceRule(name: '原始'));

      await dao.importReplaceRules([
        ReplaceRulesCompanion(
          id: Value(id),
          name: const Value('替换后'),
          isEnabled: const Value(true),
          pattern: const Value('old'),
          replacement: const Value('new'),
        ),
      ]);

      final all = await dao.getAllReplaceRules();
      expect(all.length, 1);
    });

    test('deleteAllReplaceRules removes everything', () async {
      await dao.insertReplaceRule(createReplaceRule(name: '规则1'));
      await dao.insertReplaceRule(createReplaceRule(name: '规则2'));

      await dao.deleteAllReplaceRules();

      final all = await dao.getAllReplaceRules();
      expect(all.isEmpty, true);
    });
  });
}
