import 'package:drift/drift.dart' hide isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/replace_rule_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/entities/replace_rule.dart' as entity;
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

    test(
      'trims paragraph indentation before prefilling a replacement rule',
      () {
        final pattern = ReplaceRuleEditPage.patternFromSelectedText(
          '　　第一段\r\n  第二段  \n\t第三段',
        );

        expect(pattern, '第一段\n第二段\n第三段');
      },
    );

    test('imports snake_case replace rule fields from backups', () {
      final rule = entity.ReplaceRule.fromJson({
        'id': 0,
        'is_enabled': 1,
        'name': '正文广告',
        'pattern': '【wwW.aiyouShen.cOm】',
        'replacement': '',
        'is_regex': 0,
        'ignore_case': 1,
        'book_source_url': 'http://wap.ujxsw.org/##@鱼',
        'scope': '大奉打更人',
        'scope_title': 0,
        'scope_content': 1,
        'exclude_scope': '番外',
        'timeout_millisecond': 2500,
        'sortOrder': 9,
        'scope_type': 1,
      });

      expect(rule.id, 0);
      expect(rule.isEnabled, isTrue);
      expect(rule.isRegex, isFalse);
      expect(rule.ignoreCase, isTrue);
      expect(rule.bookSourceUrl, 'http://wap.ujxsw.org/##@鱼');
      expect(rule.scopeTitle, isFalse);
      expect(rule.scopeContent, isTrue);
      expect(rule.excludeScope, '番外');
      expect(rule.timeoutMillisecond, 2500);
      expect(rule.order, 9);
      expect(rule.scopeType, 1);
    });
  });
}
