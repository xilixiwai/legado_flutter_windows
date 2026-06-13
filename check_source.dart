import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'lib/data/database/app_database.dart';

void main() async {
  final db = AppDatabase();

  try {
    // 查询所有书源
    final sources = await db.select(db.bookSources).get();

    print('=== 数据库中的书源列表 ===');
    print('总数: ${sources.length}\n');

    for (final source in sources) {
      print('书源名称: ${source.bookSourceName}');
      print('书源URL: ${source.bookSourceUrl}');
      print('ruleBookInfo: ${source.ruleBookInfo ?? "(空)"}');
      print('---');
    }

    // 查找包含 "悠久" 的书源
    final youjiuSources = sources.where(
      (s) => (s.bookSourceName ?? '').contains('悠久') ||
             (s.bookSourceUrl ?? '').contains('youjiu'),
    ).toList();

    if (youjiuSources.isNotEmpty) {
      print('\n=== 悠久小说 书源详情 ===');
      for (final source in youjiuSources) {
        print('书源名称: ${source.bookSourceName}');
        print('书源URL: ${source.bookSourceUrl}');
        print('ruleBookInfo: ${source.ruleBookInfo ?? "(空)"}');
        print('ruleToc: ${source.ruleToc ?? "(空)"}');
        print('ruleContent: ${source.ruleContent ?? "(空)"}');
        print('ruleSearch: ${source.ruleSearch ?? "(空)"}');
        print('header: ${source.header ?? "(空)"}');
        print('charset: ${source.charset ?? "(空)"}');
      }
    } else {
      print('\n未找到包含"悠久"的书源');
    }
  } catch (e, stackTrace) {
    print('错误: $e');
    print('堆栈: $stackTrace');
  } finally {
    await db.close();
  }
}
