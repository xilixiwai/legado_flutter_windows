import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/caches_table.dart';

part 'cache_dao.g.dart';

@DriftAccessor(tables: [Caches])
class CacheDao extends DatabaseAccessor<AppDatabase> with _$CacheDaoMixin {
  CacheDao(super.db);

  Future<List<Cache>> getAllCaches() => select(caches).get();

  Stream<List<Cache>> watchAllCaches() => select(caches).watch();

  Future<Cache?> getCacheByKey(String key) =>
      (select(caches)..where((t) => t.key.equals(key))).getSingleOrNull();

  Future<int> insertCache(CachesCompanion cache) => into(caches).insert(cache);

  Future<bool> updateCache(CachesCompanion cache) =>
      update(caches).replace(cache);

  Future<int> deleteCache(String key) =>
      (delete(caches)..where((t) => t.key.equals(key))).go();

  Future<void> saveCache(String key, String value, int deadline) async {
    await into(caches).insert(
      CachesCompanion.insert(
        key: key,
        value: Value(value),
        deadline: Value(deadline),
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  /// Save multiple cache entries in one Drift batch.
  Future<void> saveCaches(
    Map<String, String> values, {
    int deadline = 0,
  }) async {
    if (values.isEmpty) return;
    await batch((batch) {
      batch.insertAll(caches, [
        for (final entry in values.entries)
          CachesCompanion.insert(
            key: entry.key,
            value: Value(entry.value),
            deadline: Value(deadline),
          ),
      ], mode: InsertMode.insertOrReplace);
    });
  }

  Future<String?> getCacheValue(String key) async {
    final cache = await getCacheByKey(key);
    if (cache != null) {
      if (cache.deadline > 0 &&
          cache.deadline < DateTime.now().millisecondsSinceEpoch) {
        await deleteCache(key);
        return null;
      }
      return cache.value;
    }
    return null;
  }

  Future<void> deleteExpiredCaches() async {
    await (delete(caches)..where(
          (t) =>
              t.deadline.isSmallerThanValue(
                DateTime.now().millisecondsSinceEpoch,
              ) &
              t.deadline.isBiggerThanValue(0),
        ))
        .go();
  }

  Future<void> deleteAllCaches() => delete(caches).go();

  Future<int> getCachesCount() async {
    final count = caches.key.count();
    final query = selectOnly(caches)..addColumns([count]);
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }
}
