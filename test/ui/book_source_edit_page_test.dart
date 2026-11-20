import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:legado_windows/data/dao/book_source_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide BookSource;
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/ui/source/book_source_edit_page.dart';
import 'package:legado_windows/utils/source_args_store.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_info_map_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';
import 'package:legado_windows/utils/source_variable_store.dart';

void main() {
  testWidgets('未知书源类型打开编辑页时安全回退为默认类型', (tester) async {
    const source = BookSource(
      bookSourceUrl: 'https://example.com',
      bookSourceName: '兼容测试书源',
      bookSourceType: 4,
    );

    await tester.pumpWidget(
      const MaterialApp(home: BookSourceEditPage(source: source)),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final typeSelector = tester.widget<DropdownButtonFormField<int>>(
      find.byType(DropdownButtonFormField<int>),
    );
    expect(typeSelector.initialValue, 0);
    expect(find.text('默认'), findsOneWidget);
  });

  group('书源编辑页 jsLib 保存链', () {
    late AppDatabase database;
    late BookSourceDao dao;
    late BookSourceProvider sourceProvider;

    setUp(() async {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      dao = BookSourceDao(database);
      sourceProvider = BookSourceProvider(database);
      await sourceProvider.loadSources();
    });

    tearDown(() async {
      sourceProvider.dispose();
      SourceCookieStore.clearPersistence();
      SourceCookieStore.replaceAll({});
      SourceLoginHeaderStore.replaceAll({});
      SourceArgsStore.replaceAll({});
      SourceInfoMapStore.replaceAll({});
      SourceVariableStore.replaceAll({});
      await database.close();
    });

    Future<void> openEditor(
      WidgetTester tester, {
      BookSource? source,
      String? importJson,
    }) async {
      if (source != null) {
        await tester.runAsync(() => sourceProvider.addSource(source));
      }
      await tester.pumpWidget(
        ChangeNotifierProvider<BookSourceProvider>.value(
          value: sourceProvider,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => BookSourceEditPage(
                        source: source,
                        importJson: importJson,
                      ),
                    ),
                  ),
                  child: const Text('打开编辑页'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开编辑页'));
      await tester.pumpAndSettle();
      expect(find.byType(BookSourceEditPage), findsOneWidget);
    }

    Future<void> save(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(ElevatedButton, '保存'));
      for (var attempt = 0; attempt < 20; attempt++) {
        // Saving includes a DAO write followed by Provider reload. Drain real
        // database work, then advance the reverse route animation before
        // checking whether the editor was removed from the widget tree.
        await tester.runAsync(() => dao.getAllBookSources());
        await tester.pump(const Duration(milliseconds: 350));
        if (find.byType(BookSourceEditPage).evaluate().isEmpty) {
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          return;
        }
      }
      fail('书源编辑页保存未完成');
    }

    testWidgets('编辑已有书源保存后保留原有 jsLib', (tester) async {
      const source = BookSource(
        bookSourceUrl: 'https://existing-library.test',
        bookSourceName: '原有书源',
        jsLib: 'function originalLibrary() { return "preserved"; }',
      );
      await openEditor(tester, source: source);
      await tester.enterText(
        find.widgetWithText(TextFormField, '书源名称 *'),
        '编辑后的书源',
      );
      await save(tester);

      final stored = (await tester.runAsync(
        () => dao.getBookSourceByUrl(source.bookSourceUrl),
      ))!;
      expect(stored.bookSourceName, '编辑后的书源');
      expect(stored.jsLib, source.jsLib);
      expect(sourceProvider.allSources.single.jsLib, source.jsLib);
    });

    testWidgets('导入 JSON 新建保存时按原顺序保留 jsLib 对象及 DAO 内容', (tester) async {
      const url = 'https://imported-library.test';
      final libraries = {
        'second-label': 'https://library.test/first.js',
        'first-label': 'https://library.test/second.js',
      };
      await openEditor(
        tester,
        importJson: jsonEncode({
          'bookSourceUrl': url,
          'bookSourceName': '导入书源',
          'jsLib': libraries,
        }),
      );
      await save(tester);

      final stored = (await tester.runAsync(
        () => dao.getBookSourceByUrl(url),
      ))!;
      expect(stored.jsLib, jsonEncode(libraries));
      expect((jsonDecode(stored.jsLib!) as Map<String, dynamic>).keys, [
        'second-label',
        'first-label',
      ]);
      expect(sourceProvider.allSources.single.jsLib, stored.jsLib);
      expect(stored.bookSourceName, '导入书源');
    });

    testWidgets('编辑已有书源时导入新 jsLib 并保存会替换原库', (tester) async {
      const source = BookSource(
        bookSourceUrl: 'https://replaced-library.test',
        bookSourceName: '待替换书源',
        jsLib: 'function oldLibrary() { return "old"; }',
      );
      const replacement = 'function newLibrary() { return "new"; }';
      await openEditor(
        tester,
        source: source,
        importJson: jsonEncode({
          'bookSourceUrl': source.bookSourceUrl,
          'bookSourceName': source.bookSourceName,
          'jsLib': replacement,
        }),
      );
      await save(tester);

      final stored = (await tester.runAsync(
        () => dao.getBookSourceByUrl(source.bookSourceUrl),
      ))!;
      expect(stored.jsLib, replacement);
      expect(stored.jsLib, isNot(source.jsLib));
      expect(sourceProvider.allSources, hasLength(1));
      expect(sourceProvider.allSources.single.jsLib, replacement);
      expect(await tester.runAsync(() => dao.getBookSourcesCount()), 1);
    });
  });
}
