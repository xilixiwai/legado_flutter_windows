import 'dart:io';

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
      await dao.insertTxtTocRule(
        createTxtTocRule(name: '规则1', isEnabled: true),
      );
      await dao.insertTxtTocRule(
        createTxtTocRule(name: '规则2', isEnabled: false),
      );
      await dao.insertTxtTocRule(
        createTxtTocRule(name: '规则3', isEnabled: true),
      );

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

  group('规则顺序持久化', () {
    Future<void> seed(List<int> serials) async {
      for (var i = 0; i < serials.length; i++) {
        await dao.insertTxtTocRule(
          TxtTocRulesCompanion.insert(
            name: String.fromCharCode(65 + i),
            serialNumber: Value(serials[i]),
            rule: Value('pattern-$i'),
            isEnabled: Value(i.isEven),
            scope: Value('scope-$i'),
            sourceId: Value(100 + i),
            example: Value('example-$i'),
          ),
        );
      }
    }

    test('完整列表重排只修改排序号，修复重复和负序号', () async {
      await seed([0, 0, -10, 99]);
      final before = {
        for (final row in await dao.getAllTxtTocRules()) row.name: row,
      };
      final saved = await dao.saveOrder(['C', 'A', 'B', 'D']);
      expect(saved.map((r) => r.name), ['C', 'A', 'B', 'D']);
      expect(saved.map((r) => r.serialNumber), [0, 1, 2, 3]);
      for (final row in saved) {
        expect(
          row.copyWith(serialNumber: before[row.name]!.serialNumber),
          before[row.name],
        );
      }
      expect(await TxtTocRuleDao(db).getAllTxtTocRules(), saved);
      expect((await dao.getEnabledTxtTocRules()).map((r) => r.name), [
        'C',
        'A',
      ]);
    });

    test('watch 与普通查询使用相同顺序并观察事务提交', () async {
      await seed([10, 0, 10]);
      expect((await dao.watchAllTxtTocRules().first).map((r) => r.name), [
        'B',
        'A',
        'C',
      ]);
      final changed = dao.watchAllTxtTocRules().firstWhere(
        (rows) => rows.first.name == 'C',
      );
      await dao.saveOrder(['C', 'B', 'A']);
      expect((await changed).map((r) => r.name), ['C', 'B', 'A']);
    });

    test('空列表和单条列表正常，无重复或丢失', () async {
      expect(await dao.saveOrder([]), isEmpty);
      await seed([27]);
      final saved = await dao.saveOrder(['A']);
      expect(saved.single.serialNumber, 0);
      expect(saved.single.name, 'A');
    });

    test('拒绝不完整、重复和过期列表，不产生部分更新', () async {
      await seed([8, 4, 6]);
      final before = await dao.getAllTxtTocRules();
      for (final names in <List<String>>[
        ['A', 'B'],
        ['A', 'A', 'C'],
        ['A', 'B', 'missing'],
        ['A', 'B', 'C', 'extra'],
      ]) {
        await expectLater(dao.saveOrder(names), throwsStateError);
        expect(await dao.getAllTxtTocRules(), before);
      }
    });

    test('写入中途失败回滚全部排序号，重试成功', () async {
      await seed([7, 7, 7]);
      final before = await dao.getAllTxtTocRules();
      await db.customStatement('''
        CREATE TRIGGER fail_rule_order BEFORE UPDATE OF serial_number ON txt_toc_rules
        WHEN OLD.name = 'B' BEGIN SELECT RAISE(ABORT, 'isolated failure'); END
      ''');
      await expectLater(
        dao.saveOrder(['C', 'A', 'B']),
        throwsA(isA<Exception>()),
      );
      expect(await dao.getAllTxtTocRules(), before);
      await db.customStatement('DROP TRIGGER fail_rule_order');
      expect((await dao.saveOrder(['C', 'A', 'B'])).map((r) => r.name), [
        'C',
        'A',
        'B',
      ]);
    });

    test('忽略更新也必须校验失败并回滚，不能报告假成功', () async {
      await seed([8, 8, 8]);
      final before = await dao.getAllTxtTocRules();
      await db.customStatement('''
        CREATE TRIGGER ignore_rule_order BEFORE UPDATE OF serial_number ON txt_toc_rules
        WHEN OLD.name = 'B' BEGIN SELECT RAISE(IGNORE); END
      ''');
      await expectLater(dao.saveOrder(['C', 'B', 'A']), throwsStateError);
      expect(await dao.getAllTxtTocRules(), before);
    });

    test('关闭文件数据库、重建连接和 DAO 后恢复相同顺序', () async {
      final directory = await Directory.systemTemp.createTemp(
        'toc-order-restart-',
      );
      final file = File('${directory.path}/isolated.db');
      AppDatabase? fileDb;
      try {
        fileDb = AppDatabase.forTesting(NativeDatabase(file));
        final writer = TxtTocRuleDao(fileDb);
        await writer.importTxtTocRules([
          for (final name in ['A', 'B', 'C', 'D'])
            TxtTocRulesCompanion.insert(name: name),
        ]);
        final saved = await writer.saveOrder(['D', 'A', 'C', 'B']);
        await fileDb.close();
        fileDb = AppDatabase.forTesting(NativeDatabase(file));
        final reopened = await TxtTocRuleDao(fileDb).getAllTxtTocRules();
        expect(reopened, saved);
        expect(reopened.map((r) => r.serialNumber).toSet(), {0, 1, 2, 3});
        expect(reopened.map((r) => r.name).toSet(), {'A', 'B', 'C', 'D'});
      } finally {
        await fileDb?.close();
        await directory.delete(recursive: true);
      }
    });
  });
}
