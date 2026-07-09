import 'package:drift/drift.dart' hide isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/replace_rule_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/ui/settings/replace_rule_edit_page.dart';

void main() {
  group('ReplaceRule regression', () {
    test('omits non-positive id before inserting replace rule', () {
      final normalized = ReplaceRuleDao.normalizeInsertCompanion(
        const ReplaceRulesCompanion(
          id: Value(0),
          name: Value('广告域名'),
          pattern: Value('wwW.aiyouShen.cOm'),
          replacement: Value(''),
        ),
      );

      expect(normalized.toColumns(true), isNot(contains('id')));
    });

    test('keeps positive id for imported replace rule upsert', () {
      final normalized = ReplaceRuleDao.normalizeInsertCompanion(
        const ReplaceRulesCompanion(
          id: Value(12),
          name: Value('已有规则'),
          pattern: Value('old'),
          replacement: Value('new'),
        ),
      );

      expect(normalized.toColumns(true)['id'], isNotNull);
    });

    test('uses copied content summary as default rule name', () {
      final name = ReplaceRuleEditPage.defaultRuleNameFromPattern('''
        【wwW.aiyouShen.cOm】

        加入书架,看书不迷路
      ''');

      expect(name, '【wwW.aiyouShen.cOm】 加入书架,看书不迷路');
    });

    test('truncates long copied content default rule name', () {
      final name = ReplaceRuleEditPage.defaultRuleNameFromPattern(
        '这是一个非常长的广告片段，需要作为替换规则名称时只保留摘要，避免整段正文塞进名称输入框。',
      );

      expect(name.endsWith('...'), isTrue);
      expect(name.length, 43);
    });
  });
}
