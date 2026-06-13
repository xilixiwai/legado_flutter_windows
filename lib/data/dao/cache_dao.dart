import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/caches_table.dart';
import '../../utils/logger.dart';

part 'cache_dao.g.dart';

@DriftAccessor(tables: [Caches])
class CacheDao extends DatabaseAccessor<AppDatabase> with _$CacheDaoMixin {
  CacheDao(AppDatabase db) : super(db);

  Future<List<Cache>> getAllCaches() => select(caches).get();

  Stream<List<Cache>> watchAllCaches() => select(caches).watch();

  Future<Cache?> getCacheByKey(String key) =>
      (select(caches)..where((t) => t.key.equals(key))).getSingleOrNull();

  Future<int> insertCache(CachesCompanion cache) => into(caches).insert(cache);

  Future<bool> updateCache(CachesCompanion cache) => update(caches).replace(cache);

  Future<int> deleteCache(String key) =>
      (delete(caches)..where((t) => t.key.equals(key))).go();

  Future<void> saveCache(String key, String value, int deadline) async {
    LogHelper.debug('[缓存DAO] 保存: key=$key, 长度=${value.length}, deadline=$deadline');
    await into(caches).insert(
      CachesCompanion.insert(
        key: key,
        value: Value(value),
        deadline: Value(deadline),
      ),
      mode: InsertMode.insertOrReplace,
    );
    LogHelper.debug('[缓存DAO] 保存成功: $key');
  }

  Future<String?> getCacheValue(String key) async {
    LogHelper.debug('[缓存DAO] 查询: key=$key');
    final cache = await getCacheByKey(key);
    if (cache != null) {
      if (cache.deadline > 0 && cache.deadline < DateTime.now().millisecondsSinceEpoch) {
        LogHelper.debug('[缓存DAO] 缓存已过期，删除: $key');
        await deleteCache(key);
        return null;
      }
      LogHelper.debug('[缓存DAO] 命中: key=$key, 长度=${cache.value?.length ?? 0}');
      return cache.value;
    }
    LogHelper.debug('[缓存DAO] 未命中: $key');
    return null;
  }

  Future<void> deleteExpiredCaches() async {
    await (delete(caches)..where((t) => t.deadline.isSmallerThanValue(DateTime.now().millisecondsSinceEpoch) & t.deadline.isBiggerThanValue(0))).go();
  }

  Future<void> deleteAllCaches() => delete(caches).go();

  Future<int> getCachesCount() async {
    final count = caches.key.count();
    final query = selectOnly(caches)..addColumns([count]);
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }
}