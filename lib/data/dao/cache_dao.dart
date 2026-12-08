import 'dart:async';
import '../../utils/close_diagnostics.dart';

import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/caches_table.dart';

part 'cache_dao.g.dart';

@DriftAccessor(tables: [Caches])
class CacheDao extends DatabaseAccessor<AppDatabase> with _$CacheDaoMixin {
  CacheDao(super.db);

  /// 参与自动清理的缓存类别。只覆盖"正文与目录"广义范围的四类：
  /// wordcount（字数统计）、webbind（Web 服务绑定）、snapshot 等其他
  /// 类别只打标不自动清理，避免清理范围越过产品规则。
  static const List<String> autoCleanKinds = [
    'content',
    'toc',
    'rawHtml',
    'image',
  ];

  /// 未入架书缓存保留天数的 SharedPreferences 键（纳入备份，config_ 前缀）。
  static const String retentionDaysPrefKey = 'config_cache_retention_days';

  /// 未入架书缓存默认保留天数；0 表示永不自动清理。
  static const int defaultUnshelvedRetentionDays = 7;

  Future<List<Cache>> getAllCaches() => select(caches).get();

  Stream<List<Cache>> watchAllCaches() => select(caches).watch();

  Future<Cache?> getCacheByKey(String key) =>
      (select(caches)..where((t) => t.key.equals(key))).getSingleOrNull();

  Future<int> insertCache(CachesCompanion cache) => into(caches).insert(cache);

  Future<bool> updateCache(CachesCompanion cache) =>
      update(caches).replace(cache);

  Future<int> deleteCache(String key) =>
      (delete(caches)..where((t) => t.key.equals(key))).go();

  /// 保存缓存。带 [bookUrl] 与 [kind] 的行可被生命周期管理识别；
  /// last_access_at 记录写入时间，命中读取时会刷新（见 [getCacheValue]）。
  Future<void> saveCache(
    String key,
    String value,
    int deadline, {
    String? bookUrl,
    String? kind,
  }) async {
    await CloseDiagnostics.observe(
      'cache_write',
      into(caches).insert(
        CachesCompanion.insert(
          key: key,
          value: Value(value),
          deadline: Value(deadline),
          bookUrl: Value(bookUrl),
          kind: Value(kind),
          lastAccessAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
        mode: InsertMode.insertOrReplace,
      ),
    );
  }

  /// Save multiple cache entries in one Drift batch.
  Future<void> saveCaches(
    Map<String, String> values, {
    int deadline = 0,
    String? bookUrl,
    String? kind,
  }) async {
    if (values.isEmpty) return;
    await batch((batch) {
      batch.insertAll(caches, [
        for (final entry in values.entries)
          CachesCompanion.insert(
            key: entry.key,
            value: Value(entry.value),
            deadline: Value(deadline),
            bookUrl: Value(bookUrl),
            kind: Value(kind),
            lastAccessAt: Value(DateTime.now().millisecondsSinceEpoch),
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
      // 命中即刷新最后访问时间（异步，不阻塞调用方）。
      // 自动清理的保留期以此为基准，最近访问过的临时书缓存不会被清。
      unawaited(_touch(key));
      return cache.value;
    }
    return null;
  }

  /// Keep each query/update below SQLite's conservative 999-variable limit.
  static const int presenceBatchSize = 500;

  /// Return only non-empty, unexpired keys and their deadlines, never bodies.
  ///
  /// This has the same retention side effects as [getCacheValue]: expired
  /// rows are deleted and every unexpired row is touched, even NULL/empty
  /// values. Whitespace and embedded NULs are non-empty; SQL text LENGTH and
  /// TRIM would change that contract. A binary comparison with '' does not.
  /// Each bounded transaction finishes its writes before returning; no touch
  /// futures are left queued after the scan. Cancellation stops the next block.
  Future<Map<String, int>> getValidCacheMetadata(
    Iterable<String> keys, {
    bool Function()? isCancelled,
  }) async {
    final uniqueKeys = keys.toSet().toList();
    final result = <String, int>{};
    for (
      var offset = 0;
      offset < uniqueKeys.length;
      offset += presenceBatchSize
    ) {
      if (isCancelled?.call() ?? false) break;
      final end = offset + presenceBatchSize;
      final chunk = uniqueKeys.sublist(
        offset,
        end < uniqueKeys.length ? end : uniqueKeys.length,
      );
      await transaction(() async {
        final now = DateTime.now().millisecondsSinceEpoch;
        final expired =
            caches.deadline.isBiggerThanValue(0) &
            caches.deadline.isSmallerThanValue(now);
        final nonEmpty =
            caches.value.isNotNull() & caches.value.equals('').not();
        final query = selectOnly(caches)
          ..addColumns([caches.key, caches.deadline, expired, nonEmpty])
          ..where(caches.key.isIn(chunk));
        final rows = await query.get();
        final expiredKeys = <String>[];
        final touchedKeys = <String>[];
        for (final row in rows) {
          final key = row.read(caches.key)!;
          if (row.read(expired)!) {
            expiredKeys.add(key);
          } else {
            touchedKeys.add(key);
            if (row.read(nonEmpty)!) {
              result[key] = row.read(caches.deadline)!;
            }
          }
        }
        if (expiredKeys.isNotEmpty) {
          await (delete(caches)..where((t) => t.key.isIn(expiredKeys))).go();
        }
        if (touchedKeys.isNotEmpty) {
          try {
            await (update(caches)..where((t) => t.key.isIn(touchedKeys))).write(
              CachesCompanion(lastAccessAt: Value(now)),
            );
          } catch (_) {
            // As with _touch, a retention write failure must not hide a hit.
          }
        }
      });
    }
    return result;
  }

  Future<void> _touch(String key) async {
    try {
      await (update(caches)..where((t) => t.key.equals(key))).write(
        CachesCompanion(
          lastAccessAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
    } catch (_) {
      // touch 失败不影响读取结果；下次命中会再试。
    }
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

  /// 自动清理"未加入书架的书籍"的正文/目录类缓存。
  ///
  /// 判定与删除在同一条 DELETE 内完成（规则 D 的竞态要求）：清理执行
  /// 瞬间已在书架中的书籍（books 表存在其 book_url）不会被删除；清理
  /// 与加架/阅读在同一数据库连接上串行执行，不存在交错。
  ///
  /// [retentionDays] <= 0 表示永不自动清理，直接返回 0。
  /// `book_url IS NULL` 的历史数据与其他类别（wordcount 等）永不清理。
  Future<int> deleteUnshelvedBookCaches(int retentionDays) async {
    if (retentionDays <= 0) return 0;
    final cutoff =
        DateTime.now().millisecondsSinceEpoch -
        retentionDays * Duration.millisecondsPerDay;
    await customStatement(
      '''
      DELETE FROM caches
      WHERE book_url IS NOT NULL
        AND kind IN (${autoCleanKinds.map((k) => "'$k'").join(', ')})
        AND last_access_at IS NOT NULL
        AND last_access_at < ?
        AND book_url NOT IN (SELECT book_url FROM books)
    ''',
      [cutoff],
    );
    final changed = await customSelect('SELECT changes() AS n').getSingle();
    return changed.data['n'] as int? ?? 0;
  }

  Future<void> deleteAllCaches() => delete(caches).go();

  Future<int> getCachesCount() async {
    final count = caches.key.count();
    final query = selectOnly(caches)..addColumns([count]);
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }
}
