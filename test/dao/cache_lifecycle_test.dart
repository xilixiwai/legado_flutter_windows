import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:path/path.dart' as p;
// This project already uses sqlite3 for constructing historical migration fixtures.
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite3;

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

  Future<void> insertBook(String bookUrl) async {
    await db.customStatement(
      'INSERT INTO books (book_url, name) VALUES (?, ?)',
      [bookUrl, '书-$bookUrl'],
    );
  }

  Future<int> cacheCount() async {
    final rows = await db
        .customSelect('SELECT COUNT(*) AS n FROM caches')
        .get();
    return rows.first.data['n'] as int;
  }

  /// 插入一条带完整生命周期字段的缓存行
  Future<void> insertCacheRow(
    String key, {
    String? bookUrl,
    String kind = 'content',
    int? lastAccessAt,
  }) async {
    await db.customStatement(
      'INSERT INTO caches (key, value, deadline, book_url, kind, last_access_at) '
      'VALUES (?, ?, 0, ?, ?, ?)',
      [key, 'v-$key', bookUrl, kind, lastAccessAt],
    );
  }

  group('缓存生命周期规则', () {
    final now = DateTime.now().millisecondsSinceEpoch;
    final eightDaysAgo = now - 8 * Duration.millisecondsPerDay;
    final threeDaysAgo = now - 3 * Duration.millisecondsPerDay;

    test('规则 A：在架书籍缓存即使超过保留期也不自动清理', () async {
      await insertBook('https://a/1');
      await insertCacheRow(
        'content_a1',
        bookUrl: 'https://a/1',
        lastAccessAt: eightDaysAgo,
      );

      final deleted = await dao.deleteUnshelvedBookCaches(7);
      expect(deleted, 0);
      expect(await cacheCount(), 1);
    });

    test('规则 B：未入架缓存超过保留期后被清理', () async {
      await insertCacheRow(
        'content_old',
        bookUrl: 'https://tmp/1',
        lastAccessAt: eightDaysAgo,
      );
      await insertCacheRow(
        'toc_old',
        bookUrl: 'https://tmp/1',
        kind: 'toc',
        lastAccessAt: eightDaysAgo,
      );

      final deleted = await dao.deleteUnshelvedBookCaches(7);
      expect(deleted, 2);
      expect(await cacheCount(), 0);
    });

    test('规则 B：未入架缓存保留期内不清理', () async {
      await insertCacheRow(
        'content_new',
        bookUrl: 'https://tmp/2',
        lastAccessAt: threeDaysAgo,
      );

      final deleted = await dao.deleteUnshelvedBookCaches(7);
      expect(deleted, 0);
      expect(await cacheCount(), 1);
    });

    test('规则 B：命中读取刷新最后访问时间，期限内再次访问不被清理', () async {
      // 先写入一条"8 天前"的缓存
      await db.customStatement(
        'INSERT INTO caches (key, value, deadline, book_url, kind, last_access_at) '
        'VALUES (?, ?, 0, ?, ?, ?)',
        ['content_touch', '旧正文', 'https://tmp/3', 'content', eightDaysAgo],
      );
      // 命中读取 → touch 刷新 last_access_at
      final value = await dao.getCacheValue('content_touch');
      expect(value, '旧正文');

      final deleted = await dao.deleteUnshelvedBookCaches(7);
      expect(deleted, 0);
      expect(await cacheCount(), 1);
    });

    test('规则 C：从书架移除（books 行删除）后缓存保留并可被识别，超期后才清理', () async {
      await insertBook('https://a/2');
      await dao.saveCache(
        'content_c',
        '正文',
        0,
        bookUrl: 'https://a/2',
        kind: 'content',
      );

      // 模拟"移出书架"：只删 books 行（新语义不再删 caches 行）
      await db.customStatement('DELETE FROM books WHERE book_url = ?', [
        'https://a/2',
      ]);
      // 刚移出：last_access 是刚写入的，未超期 → 保留
      expect(await dao.deleteUnshelvedBookCaches(7), 0);
      expect(await dao.getCacheByKey('content_c'), isNotNull);
    });

    test('规则 C：重新加入书架后缓存恢复保护', () async {
      await insertCacheRow(
        'content_re',
        bookUrl: 'https://tmp/4',
        lastAccessAt: eightDaysAgo,
      );
      // 重新加入书架（books 行出现）——即使缓存已超期也不得清理
      await insertBook('https://tmp/4');

      final deleted = await dao.deleteUnshelvedBookCaches(7);
      expect(deleted, 0);
      expect(await dao.getCacheByKey('content_re'), isNotNull);
    });

    test('历史数据安全：book_url 或 last_access_at 为 NULL 的行永不清理', () async {
      await insertCacheRow('legacy_no_url', lastAccessAt: eightDaysAgo);
      await db.customStatement(
        'INSERT INTO caches (key, value, deadline, book_url, kind) '
        'VALUES (?, ?, 0, ?, ?)',
        ['legacy_no_time', 'v', 'https://tmp/5', 'content'],
      );

      final deleted = await dao.deleteUnshelvedBookCaches(7);
      expect(deleted, 0);
      expect(await cacheCount(), 2);
    });

    test('清理范围限于正文/目录类：wordcount 等其他类别不清理', () async {
      await insertCacheRow(
        'wc_1',
        bookUrl: 'https://tmp/6',
        kind: 'wordcount',
        lastAccessAt: eightDaysAgo,
      );
      await insertCacheRow(
        'wb_1',
        bookUrl: 'https://tmp/6',
        kind: 'webbind',
        lastAccessAt: eightDaysAgo,
      );

      final deleted = await dao.deleteUnshelvedBookCaches(7);
      expect(deleted, 0);
      expect(await cacheCount(), 2);
    });

    test('保留天数 0 表示永不自动清理', () async {
      await insertCacheRow(
        'content_keep',
        bookUrl: 'https://tmp/7',
        lastAccessAt: eightDaysAgo,
      );

      expect(await dao.deleteUnshelvedBookCaches(0), 0);
      expect(await dao.deleteUnshelvedBookCaches(-1), 0);
      expect(await cacheCount(), 1);
    });

    test('规则 D：清理前书架状态即时生效——判定瞬间已在架的缓存不被删除', () async {
      // 缓存行先存在（未架、已超期）
      await insertCacheRow(
        'content_race',
        bookUrl: 'https://a/9',
        lastAccessAt: eightDaysAgo,
      );
      // 在执行清理前把书加回书架——同一连接串行执行，
      // DELETE 内的子查询实时读 books，不会删掉已在架的缓存
      await insertBook('https://a/9');

      final deleted = await dao.deleteUnshelvedBookCaches(7);
      expect(deleted, 0);
      expect(await dao.getCacheByKey('content_race'), isNotNull);
    });

    test('写入打标：saveCache 记录 book_url/kind/last_access_at', () async {
      await dao.saveCache(
        'content_marked',
        '正文',
        0,
        bookUrl: 'https://a/3',
        kind: 'content',
      );
      final row = await dao.getCacheByKey('content_marked');
      expect(row, isNotNull);
      expect(row!.bookUrl, 'https://a/3');
      expect(row.kind, 'content');
      expect(row.lastAccessAt, isNotNull);
    });

    test('deadline 过期清理与临时书清理互不影响', () async {
      await insertCacheRow(
        'content_dead',
        bookUrl: 'https://tmp/8',
        lastAccessAt: threeDaysAgo,
      );
      // 带过期 deadline 的行（旧机制）
      await db.customStatement(
        'INSERT INTO caches (key, value, deadline, book_url, kind, last_access_at) '
        'VALUES (?, ?, ?, ?, ?, ?)',
        ['expired_row', 'v', now - 1000, 'https://tmp/8', 'content', now],
      );

      await dao.deleteExpiredCaches();
      // deadline 行被清，未入架超期行仍在（不同规则）
      expect(await dao.getCacheByKey('expired_row'), isNull);
      expect(await dao.getCacheByKey('content_dead'), isNotNull);

      await dao.deleteUnshelvedBookCaches(1);
      expect(await dao.getCacheByKey('content_dead'), isNull);
    });
  });

  group('caches 表 v14→v15 迁移', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('legado_cache_migrate');
      dbFile = File(p.join(tempDir.path, 'migrate.db'));
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('v14 库打开后自动补列且历史数据完整保留', () async {
      // 1. 用当前 schema 正常建库
      final bootstrap = AppDatabase.forTesting(NativeDatabase(dbFile));
      try {
        await bootstrap.customSelect('SELECT 1').get();
      } finally {
        await bootstrap.close();
      }

      // 2. raw SQLite 模拟回退到 v14：删掉三列、降版本号
      final raw = sqlite3.sqlite3.open(dbFile.path);
      try {
        raw.execute('ALTER TABLE caches DROP COLUMN book_url');
        raw.execute('ALTER TABLE caches DROP COLUMN kind');
        raw.execute('ALTER TABLE caches DROP COLUMN last_access_at');
        raw.execute(
          "INSERT INTO caches (key, value, deadline) VALUES ('content_legacy', '旧正文', 0)",
        );
        raw.execute('PRAGMA user_version = 14');
      } finally {
        raw.close();
      }

      // 3. 重新打开升级到当前版本，包含 v15 补列
      final migrated = AppDatabase.forTesting(NativeDatabase(dbFile));
      try {
        expect(migrated.schemaVersion, 20);

        final cols = await migrated
            .customSelect('PRAGMA table_info(caches)')
            .get();
        final colNames = cols.map((r) => r.data['name']).toSet();
        expect(colNames, containsAll(['book_url', 'kind', 'last_access_at']));
        final version = await migrated
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.data['user_version'], migrated.schemaVersion);

        // 4. 历史数据保留，三个新列为 NULL（永不参与自动清理）
        final legacy = await migrated
            .customSelect("SELECT * FROM caches WHERE key = 'content_legacy'")
            .getSingle();
        expect(legacy.data['value'], '旧正文');
        expect(legacy.data['book_url'], isNull);

        final dao2 = CacheDao(migrated);
        expect(await dao2.deleteUnshelvedBookCaches(7), 0);
        expect(await dao2.getCacheValue('content_legacy'), '旧正文');
      } finally {
        await migrated.close();
      }
    });
  });
}
