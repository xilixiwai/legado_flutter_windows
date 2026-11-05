import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/book_toc_rule_dao.dart';
import 'package:legado_windows/data/dao/txt_toc_rule_dao.dart';
import 'package:legado_windows/ui/reader/book_toc_rule_page.dart';
import 'package:legado_windows/ui/settings/txt_toc_rule_settings_page.dart';

void main() {
  late AppDatabase db;
  late TxtTocRuleDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = TxtTocRuleDao(db);
  });

  tearDown(() => db.close());

  Future<void> settle(WidgetTester tester) async {
    // 保存包括事务及随后重新读取列表，逐次排空真实 I/O 后检查页面状态。
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => dao.getAllTxtTocRules());
      await tester.pump();
      final busy = tester
          .widgetList<AbsorbPointer>(find.byType(AbsorbPointer))
          .any((widget) => widget.absorbing);
      if (!busy && find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        await tester.pumpAndSettle();
        return;
      }
    }
    fail('规则保存或加载未结束');
  }

  Future<List<TxtTocRule>> rows(WidgetTester tester) async =>
      (await tester.runAsync(() => dao.getAllTxtTocRules()))!;

  Future<void> open(WidgetTester tester, {bool seed = true}) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    if (seed) {
      await tester.runAsync(() async {
        for (var i = 0; i < 3; i++) {
          final name = String.fromCharCode(65 + i);
          await dao.insertTxtTocRule(
            TxtTocRulesCompanion.insert(
              name: name,
              rule: Value('^$name'),
              example: Value('样例$name'),
              scope: const Value('hidden-scope'),
              sourceId: Value(100 + i),
              serialNumber: Value(i),
            ),
          );
        }
      });
    }
    await tester.pumpWidget(
      Provider<AppDatabase>.value(
        value: db,
        child: const MaterialApp(home: TxtTocRuleSettingsPage()),
      ),
    );
    await settle(tester);
  }

  Future<void> edit(WidgetTester tester, String name) async {
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(ElevatedButton, '保存'));
    await settle(tester);
    expect(tester.takeException(), isNull);
  }

  for (final field in ['正文', '说明样例', '启用状态']) {
    testWidgets('编辑同名规则$field保存成功，保留隐藏属性和排序', (tester) async {
      await open(tester);
      final before = await rows(tester);
      await edit(tester, 'A');
      if (field == '正文') {
        await tester.enterText(find.widgetWithText(TextField, '正则表达式'), '^New');
      } else if (field == '说明样例') {
        await tester.enterText(find.byType(TextField).last, '新说明样例');
      } else {
        await tester.tap(find.widgetWithText(SwitchListTile, '启用'));
      }
      await save(tester);
      final after = await rows(tester);
      expect(after, [
        before.first.copyWith(
          rule: Value(field == '正文' ? '^New' : '^A'),
          example: Value(field == '说明样例' ? '新说明样例' : '样例A'),
          isEnabled: field != '启用状态',
        ),
        ...before.skip(1),
      ]);
      expect(find.text('保存失败，规则名可能已存在'), findsNothing);
    });
  }

  testWidgets('重命名为新名称成功，原属性和排序保留', (tester) async {
    await open(tester);
    final before = await rows(tester);
    await edit(tester, 'A');
    await tester.enterText(find.widgetWithText(TextField, '规则名称'), 'Z');
    await save(tester);
    expect(await rows(tester), [
      before.first.copyWith(name: 'Z'),
      ...before.skip(1),
    ]);
    expect(find.text('A'), findsNothing);
    expect(find.text('Z'), findsOneWidget);
  });

  testWidgets('重命名重名时提示失败，双方完整记录保留', (tester) async {
    await open(tester);
    final before = await rows(tester);
    await edit(tester, 'A');
    await tester.enterText(find.widgetWithText(TextField, '规则名称'), 'B');
    await tester.enterText(find.widgetWithText(TextField, '正则表达式'), '^New');
    await save(tester);
    expect(await rows(tester), before);
    expect(find.text('保存失败，规则名可能已存在'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('数据库写入失败回滚，显示原提示且可重试', (tester) async {
    await open(tester);
    final before = await rows(tester);
    await tester.runAsync(
      () => db.customStatement('''
      CREATE TRIGGER fail_edit AFTER UPDATE ON txt_toc_rules
      WHEN OLD.name = 'A' BEGIN SELECT RAISE(FAIL, 'isolated edit failure'); END
    '''),
    );
    await edit(tester, 'A');
    await tester.enterText(find.widgetWithText(TextField, '规则名称'), 'Z');
    await save(tester);
    expect(await rows(tester), before);
    expect(find.text('保存失败，规则名可能已存在'), findsOneWidget);
    await tester.runAsync(() => db.customStatement('DROP TRIGGER fail_edit'));
    await edit(tester, 'A');
    await tester.enterText(find.widgetWithText(TextField, '规则名称'), 'Z');
    await save(tester);
    expect(await rows(tester), [
      before.first.copyWith(name: 'Z'),
      ...before.skip(1),
    ]);
  });

  for (final duplicate in [false, true]) {
    testWidgets(duplicate ? '新增重复名称拒绝且不覆盖' : '新增不同名称仍正常保存', (tester) async {
      await open(tester);
      final before = await rows(tester);
      await tester.tap(find.byTooltip('添加规则'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, '规则名称'),
        duplicate ? 'A' : 'D',
      );
      await tester.enterText(find.widgetWithText(TextField, '正则表达式'), '^New');
      await tester.tap(find.widgetWithText(ElevatedButton, '添加'));
      await settle(tester);
      final after = await rows(tester);
      if (duplicate) {
        expect(after, before);
        expect(find.text('保存失败，规则名可能已存在'), findsOneWidget);
      } else {
        expect(after.length, 4);
        expect(after.where((row) => row.name != 'D'), before);
        expect(after.singleWhere((row) => row.name == 'D').rule, '^New');
      }
    });
  }

  testWidgets('置顶拖动后编辑再重进页面，优先顺序和书籍已选规则不变', (tester) async {
    await open(tester);
    final bookDao = BookTocRuleDao(db);
    await tester.runAsync(
      () => bookDao.setActiveRule('isolated-book', 'B', rule: '^BookB'),
    );
    await tester.tap(find.byKey(const ValueKey('move-to-top-C')));
    await settle(tester);
    tester
        .widget<ReorderableListView>(find.byType(ReorderableListView))
        .onReorderItem!(2, 1);
    await settle(tester);
    await edit(tester, 'C');
    await tester.enterText(find.widgetWithText(TextField, '正则表达式'), '^NewC');
    await save(tester);
    await tester.pumpWidget(const SizedBox());
    await open(tester, seed: false);
    expect((await rows(tester)).map((row) => row.name), ['C', 'B', 'A']);
    expect(
      tester
          .widgetList<ListTile>(find.byType(ListTile))
          .map((tile) => (tile.title! as Text).data),
      ['C', 'B', 'A'],
    );
    await tester.runAsync(() async {
      expect((await dao.getEnabledTxtTocRules()).map((row) => row.rule), [
        '^NewC',
        '^B',
        '^A',
      ]);
      expect(await bookDao.getEnabledPatternsForBook('isolated-book'), [
        '^BookB',
      ]);
    });
    await tester.pumpWidget(
      Provider<AppDatabase>.value(
        value: db,
        child: const MaterialApp(
          home: BookTocRuleSettingsPage(
            bookUrl: 'isolated-book',
            bookName: '隔离书籍',
          ),
        ),
      ),
    );
    await settle(tester);
    expect(
      tester
          .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
          .groupValue,
      'B',
    );
    expect(
      tester
          .widgetList<RadioListTile<String>>(find.byType(RadioListTile<String>))
          .map((tile) => tile.value),
      ['C', 'B', 'A'],
    );
  });
}
