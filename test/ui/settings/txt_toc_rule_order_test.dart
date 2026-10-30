import 'dart:async';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  tearDown(() async => db.close());

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() async {
      // 等实际数据库 I/O，而不是用固定延时猜测排序保存何时完成。
      await dao.getAllTxtTocRules();
    });
    await tester.pumpAndSettle();
  }

  Future<void> open(
    WidgetTester tester, {
    List<String> names = const ['A', 'B', 'C', 'D'],
  }) async {
    await tester.runAsync(() async {
      await dao.importTxtTocRules([
        for (var i = 0; i < names.length; i++)
          TxtTocRulesCompanion.insert(
            name: names[i],
            rule: Value('pattern-${names[i]}'),
            serialNumber: Value(i),
            isEnabled: Value(i.isEven),
          ),
      ]);
    });
    await tester.pumpWidget(
      Provider<AppDatabase>.value(
        value: db,
        child: const MaterialApp(home: TxtTocRuleSettingsPage()),
      ),
    );
    await settle(tester);
  }

  List<String> visibleOrder(WidgetTester tester) => tester
      .widgetList<ListTile>(find.byType(ListTile))
      .map((tile) => (tile.title! as Text).data!)
      .toList();

  Finder top(String name) => find.byKey(ValueKey('move-to-top-$name'));

  Future<void> assertSaved(WidgetTester tester, List<String> expected) async {
    await settle(tester);
    expect(visibleOrder(tester), expected);
    await tester.runAsync(() async {
      final saved = await dao.getAllTxtTocRules();
      expect(saved.map((r) => r.name), expected);
      expect(
        saved.map((r) => r.serialNumber),
        List.generate(expected.length, (i) => i),
      );
      expect(saved.map((r) => r.name).toSet().length, expected.length);
    });
    expect(tester.takeException(), isNull);
  }

  void reorder(WidgetTester tester, int oldIndex, int newIndex) {
    tester
        .widget<ReorderableListView>(find.byType(ReorderableListView))
        .onReorderItem!(oldIndex, newIndex);
  }

  testWidgets('第三条置顶，其他相对顺序不变；重建页面恢复', (tester) async {
    await open(tester);
    await tester.tap(top('C'));
    // 不等待数据库就先更新列表。
    await tester.pump();
    expect(visibleOrder(tester), ['C', 'A', 'B', 'D']);
    await assertSaved(tester, ['C', 'A', 'B', 'D']);
    await tester.pumpWidget(const SizedBox());
    await open(tester, names: []);
    await assertSaved(tester, ['C', 'A', 'B', 'D']);
  });

  testWidgets('最后一条置顶；首条按钮禁用', (tester) async {
    await open(tester);
    expect(tester.widget<IconButton>(top('A')).onPressed, isNull);
    await tester.tap(top('A'));
    await assertSaved(tester, ['A', 'B', 'C', 'D']);
    await tester.tap(top('D'));
    await assertSaved(tester, ['D', 'A', 'B', 'C']);
    expect(tester.widget<IconButton>(top('D')).onPressed, isNull);
  });

  testWidgets('连续置顶不同规则', (tester) async {
    await open(tester);
    await tester.tap(top('C'));
    await assertSaved(tester, ['C', 'A', 'B', 'D']);
    await tester.tap(top('B'));
    await assertSaved(tester, ['B', 'C', 'A', 'D']);
    await tester.tap(top('D'));
    await assertSaved(tester, ['D', 'B', 'C', 'A']);
  });

  testWidgets('拖动向下和向上均持久化，目标索引不重复修正', (tester) async {
    await open(tester);
    reorder(tester, 0, 2);
    await assertSaved(tester, ['B', 'C', 'A', 'D']);
    reorder(tester, 3, 1);
    await assertSaved(tester, ['B', 'D', 'C', 'A']);
  });

  testWidgets('先拖动再置顶', (tester) async {
    await open(tester);
    reorder(tester, 1, 3);
    await assertSaved(tester, ['A', 'C', 'D', 'B']);
    await tester.tap(top('D'));
    await assertSaved(tester, ['D', 'A', 'C', 'B']);
  });

  testWidgets('先置顶再拖动', (tester) async {
    await open(tester);
    await tester.tap(top('C'));
    await assertSaved(tester, ['C', 'A', 'B', 'D']);
    reorder(tester, 0, 3);
    await assertSaved(tester, ['A', 'B', 'D', 'C']);
  });

  testWidgets('实际长按拖动手势保存到数据库', (tester) async {
    await open(tester);
    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(const Offset(0, 200));
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await assertSaved(tester, ['B', 'A', 'C', 'D']);
  });

  testWidgets('编辑器仅修改排序号，同名保存不再主键冲突并共用连续排序', (tester) async {
    await open(tester);
    await tester.tap(find.text('C'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '排序号'), '-1');
    await tester.tap(find.widgetWithText(ElevatedButton, '保存'));
    await assertSaved(tester, ['C', 'A', 'B', 'D']);
    await tester.runAsync(() async {
      final row = (await dao.getTxtTocRuleByName('C'))!;
      expect(row.rule, 'pattern-C');
      expect(row.isEnabled, isTrue);
    });
  });

  testWidgets('保存失败回滚 UI 和数据库，显示错误并可重试', (tester) async {
    await open(tester);
    await tester.runAsync(
      () => db.customStatement('''
      CREATE TRIGGER fail_order BEFORE UPDATE OF serial_number ON txt_toc_rules
      WHEN OLD.name = 'B' BEGIN SELECT RAISE(ABORT, 'isolated failure'); END
    '''),
    );
    await tester.tap(top('C'));
    await assertSaved(tester, ['A', 'B', 'C', 'D']);
    expect(find.text('排序保存失败，已恢复原顺序，请重试'), findsOneWidget);
    await tester.runAsync(() => db.customStatement('DROP TRIGGER fail_order'));
    await tester.tap(top('C'));
    await assertSaved(tester, ['C', 'A', 'B', 'D']);
  });

  testWidgets('保存未完成时锁定重复置顶、拖动、其他操作和返回', (tester) async {
    await open(tester);
    late Completer<void> gate;
    late Completer<void> entered;
    late Future<void> blocker;
    await tester.runAsync(() async {
      gate = Completer<void>();
      entered = Completer<void>();
      blocker = db.transaction(() async {
        entered.complete();
        await gate.future;
      });
      await entered.future;
    });
    try {
      final staleTop = tester.widget<IconButton>(top('D')).onPressed!;
      await tester.tap(top('C'));
      // 即使框架重建前旧回调再次到达，也不启动第二次保存。
      staleTop();
      reorder(tester, 0, 3);
      await tester.pump();
      expect(visibleOrder(tester), ['C', 'A', 'B', 'D']);
      expect(find.textContaining('正在保存顺序'), findsOneWidget);
      expect(tester.widget<IconButton>(top('D')).onPressed, isNull);
      expect(
        tester
            .widgetList<IconButton>(find.byType(IconButton))
            .singleWhere((b) => b.tooltip == '返回')
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widgetList<IconButton>(find.byType(IconButton))
            .singleWhere((b) => b.tooltip == '添加规则')
            .onPressed,
        isNull,
      );
      expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
    } finally {
      await tester.runAsync(() async {
        gate.complete();
        await blocker;
      });
    }
    await assertSaved(tester, ['C', 'A', 'B', 'D']);
    await tester.tap(top('D'));
    await assertSaved(tester, ['D', 'C', 'A', 'B']);
  });

  testWidgets('外部销毁页面不取消已提交的排序任务，也不setState已销毁页面', (tester) async {
    await open(tester);
    late Completer<void> gate;
    late Completer<void> entered;
    late Future<void> blocker;
    await tester.runAsync(() async {
      gate = Completer<void>();
      entered = Completer<void>();
      blocker = db.transaction(() async {
        entered.complete();
        await gate.future;
      });
      await entered.future;
    });
    await tester.tap(top('D'));
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      gate.complete();
      await blocker;
    });
    await settle(tester);
    await open(tester, names: []);
    await assertSaved(tester, ['D', 'A', 'B', 'C']);
  });

  for (final names in <List<String>>[
    [],
    ['A'],
  ]) {
    testWidgets('${names.length}条规则正常，单条置顶禁用', (tester) async {
      await open(tester, names: names);
      if (names.isEmpty) {
        expect(find.text('暂无自定义规则'), findsOneWidget);
        expect(find.byTooltip('调整到顶部'), findsNothing);
      } else {
        expect(tester.widget<IconButton>(top('A')).onPressed, isNull);
        await assertSaved(tester, ['A']);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('排序不改变规则内容、启用状态、当前选中规则或阅读页返回结果', (tester) async {
    await open(tester);
    await tester.runAsync(
      () => BookTocRuleDao(
        db,
      ).setActiveRule('isolated-book', 'B', rule: 'book-pattern'),
    );
    late List<TxtTocRule> before;
    await tester.runAsync(() async {
      before = await dao.getAllTxtTocRules();
    });
    await tester.tap(top('D'));
    await assertSaved(tester, ['D', 'A', 'B', 'C']);
    await tester.runAsync(() async {
      final after = await dao.getAllTxtTocRules();
      for (final row in after) {
        final old = before.singleWhere((r) => r.name == row.name);
        expect(row.copyWith(serialNumber: old.serialNumber), old);
      }
      final active = await BookTocRuleDao(
        db,
      ).getEnabledRulesForBook('isolated-book');
      expect(active.single.name, 'B');
      expect(active.single.rule, 'book-pattern');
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
          .widgetList<RadioListTile<String>>(find.byType(RadioListTile<String>))
          .map((r) => r.value),
      ['D', 'A', 'B', 'C'],
    );
    expect(
      tester
          .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
          .groupValue,
      'B',
    );
  });

  for (final brightness in Brightness.values) {
    testWidgets('窄窗口200%字体 ${brightness.name} 无溢出，可滚动和键盘聚焦', (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await open(tester);
      await tester.pumpWidget(
        Provider<AppDatabase>.value(
          value: db,
          child: MaterialApp(
            theme: ThemeData(brightness: brightness),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: const TxtTocRuleSettingsPage(),
          ),
        ),
      );
      await settle(tester);
      await tester.ensureVisible(top('D'));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, isNotNull);
      expect(tester.takeException(), isNull);
    });
  }
}
