import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/book_source_provider.dart';

void main() {
  test('导入书源兼容嵌套对象和字符串形式的基础类型', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final provider = BookSourceProvider(database);
    addTearDown(database.close);
    addTearDown(provider.dispose);
    await provider.loadSources();

    final count = await provider.importFromJson(
      jsonEncode([
        {
          'bookSourceUrl': 'https://example.com',
          'bookSourceName': '嵌套规则测试',
          'bookSourceType': '2',
          'enabled': 'false',
          'header': {'User-Agent': 'Legado'},
          'variable': {'token': 'abc'},
          'ruleSearch': {'bookList': r'$.items[*]', 'name': r'$.name'},
        },
      ]),
    );

    expect(count, 1);
    final source = provider.allSources.single;
    expect(source.bookSourceType, 2);
    expect(source.enabled, isFalse);
    expect(source.header, jsonEncode({'User-Agent': 'Legado'}));
    expect(source.variable, jsonEncode({'token': 'abc'}));
    expect(
      source.ruleSearch,
      jsonEncode({'bookList': r'$.items[*]', 'name': r'$.name'}),
    );
  });
}
