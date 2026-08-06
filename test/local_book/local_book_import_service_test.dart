import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/local_book/local_book_import_service.dart';

void main() {
  late AppDatabase database;
  late Directory tempDir;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('legado_empty_import_');
  });

  tearDown(() async {
    await database.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('导入时拒绝零字节 EPUB 文件', () async {
    final file = File('${tempDir.path}${Platform.pathSeparator}未下载完成.epub');
    await file.create();

    final result = await LocalBookImportService(database).addBookFromFile(file);

    expect(result, isNull);
    expect(await database.select(database.books).get(), isEmpty);
  });

  test('导入本地书籍时记录新增时间', () async {
    final file = File('${tempDir.path}${Platform.pathSeparator}新书.txt');
    await file.writeAsString('第一章\n正文');

    final result = await LocalBookImportService(database).addBookFromFile(file);

    expect(result, isNotNull);
    expect(result!.lastCheckTime, greaterThan(0));
    expect(result.syncTime, result.lastCheckTime);
    final saved = await database.select(database.books).getSingle();
    expect(saved.lastCheckTime, result.lastCheckTime);
    expect(saved.syncTime, result.syncTime);
  });
}
