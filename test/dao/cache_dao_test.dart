@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';

void main() {
  late AppDatabase db;
  late CacheDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = CacheDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('CacheDao', () {
    test('insertCache and getCacheByKey', () async {
      await dao.insertCache(CachesCompanion.insert(
        key: 'test_key',
        value: const Value('test_value'),
      ));

      final result = await dao.getCacheByKey('test_key');
      expect(result, isNotNull);
      expect(result!.value, 'test_value');
    });

    test('getAllCaches returns all caches', () async {
      await dao.insertCache(CachesCompanion.insert(key: 'key1'));
      await dao.insertCache(CachesCompanion.insert(key: 'key2'));

      final caches = await dao.getAllCaches();
      expect(caches.length, 2);
    });

    test('deleteCache removes cache by key', () async {
      await dao.insertCache(CachesCompanion.insert(key: 'key1'));
      await dao.insertCache(CachesCompanion.insert(key: 'key2'));

      await dao.deleteCache('key1');

      final remaining = await dao.getAllCaches();
      expect(remaining.length, 1);
      expect(remaining.first.key, 'key2');
    });

    test('saveCache inserts new or updates existing', () async {
      await dao.saveCache('key1', 'value1', 0);

      var result = await dao.getCacheByKey('key1');
      expect(result!.value, 'value1');

      await dao.saveCache('key1', 'updated', 0);

      result = await dao.getCacheByKey('key1');
      expect(result!.value, 'updated');

      final all = await dao.getAllCaches();
      expect(all.length, 1);
    });

    test('getCacheValue returns value for valid cache', () async {
      final futureDeadline = DateTime.now().millisecondsSinceEpoch + 1000000;
      await dao.saveCache('key1', 'value1', futureDeadline);

      final result = await dao.getCacheValue('key1');
      expect(result, 'value1');
    });

    test('getCacheValue returns null for expired cache', () async {
      final pastDeadline = DateTime.now().millisecondsSinceEpoch - 1000;
      await dao.saveCache('key1', 'value1', pastDeadline);

      final result = await dao.getCacheValue('key1');
      expect(result, isNull);

      final cache = await dao.getCacheByKey('key1');
      expect(cache, isNull);
    });

    test('getCacheValue returns value for cache with no deadline', () async {
      await dao.saveCache('key1', 'value1', 0);

      final result = await dao.getCacheValue('key1');
      expect(result, 'value1');
    });

    test('getCachesCount returns correct count', () async {
      expect(await dao.getCachesCount(), 0);

      await dao.insertCache(CachesCompanion.insert(key: 'key1'));
      expect(await dao.getCachesCount(), 1);

      await dao.insertCache(CachesCompanion.insert(key: 'key2'));
      expect(await dao.getCachesCount(), 2);
    });

    test('deleteAllCaches removes everything', () async {
      await dao.insertCache(CachesCompanion.insert(key: 'key1'));
      await dao.insertCache(CachesCompanion.insert(key: 'key2'));

      await dao.deleteAllCaches();

      expect(await dao.getCachesCount(), 0);
    });
  });
}
