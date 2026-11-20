import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/book_source_provider.dart';

void main() {
  test('协议在线导入写入数据库、刷新列表，同 URL 再导入不重复', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final provider = BookSourceProvider(database);
    addTearDown(database.close);
    addTearDown(provider.dispose);
    await provider.loadSources();
    final dio = Dio();
    addTearDown(() => dio.close(force: true));
    var requests = 0;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          expect(options.uri.toString(), 'https://example.com/source.json');
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'bookSourceUrl': 'https://novel.example.com',
                'bookSourceName': '版本 ${++requests}',
                'ruleSearch': {'bookList': '.item', 'name': '.title@text'},
              },
            ),
          );
        },
      ),
    );
    const link =
        'yuedu://booksource/importonline?src=https%3A%2F%2Fexample.com%2Fsource.json';
    expect(await provider.importFromOnlineLink(link, dio: dio), 1);
    expect(provider.allSources.single.bookSourceName, '版本 1');
    expect(await provider.importFromOnlineLink(link, dio: dio), 1);
    expect(provider.allSources.single.bookSourceName, '版本 2');
    final rows = await database.select(database.bookSources).get();
    expect(rows, hasLength(1));
    expect(rows.single.ruleSearch, contains('bookList'));
  });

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
