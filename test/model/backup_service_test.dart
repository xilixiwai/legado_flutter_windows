import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/backup_service.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<Map<String, dynamic>> seedSampleData() async {
    await db.customStatement(
      'INSERT INTO books (book_url, name, author, dur_chapter_index, dur_chapter_pos, "group", can_update) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      ['https://a/1', '测试书A', '作者甲', 3, 42, 1, 1],
    );
    await db.customStatement(
      'INSERT INTO book_groups (group_id, group_name, "show", "order") VALUES (?, ?, ?, ?)',
      [1, '我的分组', 1, 0],
    );
    await db.customStatement(
      'INSERT INTO book_group_relations (book_url, group_id, added_at) VALUES (?, ?, ?)',
      ['https://a/1', 1, 1700000000000],
    );
    await db.customStatement(
      'INSERT INTO bookmarks (book_url, book_name, chapter_name, chapter_url, page_index, content, "time") '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      ['https://a/1', '测试书A', '第3章', 'https://a/1/c3', 0, '书签内容', 123],
    );
    await db.customStatement(
      'INSERT INTO read_records (book_url, read_time, read_chapter, read_page) VALUES (?, ?, ?, ?)',
      ['https://a/1', 1700000000000, 3, 42],
    );
    await db.customStatement(
      'INSERT INTO book_sources ("book_source_url", "book_source_name", enabled) VALUES (?, ?, ?)',
      ['https://src/1', '测试书源', 1],
    );
    final payload = {'data': await BackupService.collectBackupData(db)};
    return payload['data'] as Map<String, dynamic>;
  }

  group('备份与恢复', () {
    test('导出→恢复往返：书架、分组、关系、书签、阅读记录、书源一致', () async {
      final data = await seedSampleData();

      // 模拟"清空后恢复"：先破坏当前库，再从备份恢复
      await BackupService.clearAllData(db);
      await db
          .customStatement('INSERT INTO books (book_url, name) VALUES (?, ?)', [
            'https://other/x',
            '不应残留的书',
          ]);

      await BackupService.restoreBackupData(db, {
        'version': db.schemaVersion,
        'data': data,
      });

      final books = await db.customSelect('SELECT * FROM books').get();
      expect(books, hasLength(1));
      expect(books.first.data['book_url'], 'https://a/1');
      expect(books.first.data['dur_chapter_index'], 3);
      expect(books.first.data['dur_chapter_pos'], 42);
      expect(books.first.data['name'], '测试书A');

      final groups = await db.customSelect('SELECT * FROM book_groups').get();
      // 6 个系统分组（-1/-2/-3/-4/-5/-11，建库即预置）随备份往返，加 1 个用户分组
      expect(groups, hasLength(7));
      expect(
        groups.map((r) => r.data['group_name']),
        contains('我的分组'),
      );
      expect(
        groups.where((r) => r.data['is_system'] == 1),
        hasLength(6),
      );

      final relations = await db
          .customSelect('SELECT * FROM book_group_relations')
          .get();
      expect(relations, hasLength(1));
      expect(relations.first.data['book_url'], 'https://a/1');
      expect(relations.first.data['group_id'], 1);

      final bookmarks = await db.customSelect('SELECT * FROM bookmarks').get();
      expect(bookmarks, hasLength(1));
      expect(bookmarks.first.data['content'], '书签内容');

      final records = await db.customSelect('SELECT * FROM read_records').get();
      expect(records, hasLength(1));
      expect(records.first.data['read_chapter'], 3);

      final sources = await db.customSelect('SELECT * FROM book_sources').get();
      expect(sources, hasLength(1));
      expect(sources.first.data['book_source_name'], '测试书源');
    });

    test('历史扁平格式（1.0.59 及之前导出的文件）可以恢复', () async {
      await db.customStatement(
        'INSERT INTO books (book_url, name) VALUES (?, ?)',
        ['https://a/old', '旧格式书'],
      );
      final flat = await BackupService.collectBackupData(db);

      await BackupService.clearAllData(db);
      expect((await db.customSelect('SELECT * FROM books').get()), isEmpty);

      await BackupService.restoreBackupData(db, flat);

      final books = await db.customSelect('SELECT * FROM books').get();
      expect(books, hasLength(1));
      expect(books.first.data['book_url'], 'https://a/old');
    });

    test('覆盖语义：恢复后不残留备份范围之外的旧书籍', () async {
      final data = await seedSampleData();
      await db.customStatement(
        'INSERT INTO books (book_url, name) VALUES (?, ?)',
        ['https://b/2', '恢复前另一本书'],
      );
      await db.customStatement(
        'INSERT INTO bookmarks (book_url, book_name, chapter_name, chapter_url, content) '
        'VALUES (?, ?, ?, ?, ?)',
        ['https://b/2', '书B', '章节', 'https://b/2/c1', '旧书签'],
      );

      await BackupService.restoreBackupData(db, {
        'version': db.schemaVersion,
        'data': data,
      });

      final books = await db.customSelect('SELECT * FROM books').get();
      expect(books.map((r) => r.data['book_url']), ['https://a/1']);
      final bookmarks = await db.customSelect('SELECT * FROM bookmarks').get();
      expect(bookmarks, hasLength(1));
      expect(bookmarks.first.data['book_url'], 'https://a/1');
    });

    test('设置键按类型往返：bool 保持 bool、double 保持 double、String 保持 String', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('use_global_config', true);
      await prefs.setDouble('config_font_size', 19.5);
      await prefs.setString('config_bg_image_path', 'C:\\背景.png');
      await prefs.setInt('tts_offline_hq_sid', 7);

      final collected = await BackupService.collectBackupData(db);
      final settings = collected['settings'] as Map<String, dynamic>;
      expect(settings['use_global_config'], isTrue);
      expect(settings['config_font_size'], 19.5);
      expect(settings['tts_offline_hq_sid'], 7);

      await prefs.setBool('use_global_config', false);
      await prefs.setDouble('config_font_size', 1.0);
      await BackupService.restoreBackupData(db, {
        'version': db.schemaVersion,
        'data': collected,
      });

      final after = await SharedPreferences.getInstance();
      expect(after.getBool('use_global_config'), isTrue);
      expect(after.getDouble('config_font_size'), 19.5);
      expect(after.getString('config_bg_image_path'), 'C:\\背景.png');
      expect(after.getInt('tts_offline_hq_sid'), 7);
    });

    test('外观、明暗、单书配置与书架偏好纳入备份并正确往返', () async {
      final prefs = await SharedPreferences.getInstance();
      final bookHash = 'book-one'.hashCode.toRadixString(36);
      await prefs.setString('app_visual_profile', 'liquid');
      await prefs.setBool('app_dark_mode', true);
      await prefs.setDouble('book_cfg_${bookHash}_fontSize', 22.0);
      await prefs.setInt('bookshelf_grid_columns', 5);
      await prefs.setInt('bookshelf_sort_mode', 2);

      final collected = await BackupService.collectBackupData(db);
      final settings = collected['settings'] as Map<String, dynamic>;
      expect(settings['app_visual_profile'], 'liquid');
      expect(settings['app_dark_mode'], isTrue);
      expect(settings['book_cfg_${bookHash}_fontSize'], 22.0);
      expect(settings['bookshelf_grid_columns'], 5);
      expect(settings['bookshelf_sort_mode'], 2);

      // 修改当前值再恢复，验证覆盖语义
      await prefs.setString('app_visual_profile', 'quietLibrary');
      await prefs.setBool('app_dark_mode', false);
      await prefs.remove('bookshelf_grid_columns');
      await BackupService.restoreBackupData(db, {
        'version': db.schemaVersion,
        'data': collected,
      });

      final after = await SharedPreferences.getInstance();
      expect(after.getString('app_visual_profile'), 'liquid');
      expect(after.getBool('app_dark_mode'), isTrue);
      expect(after.getDouble('book_cfg_${bookHash}_fontSize'), 22.0);
      expect(after.getInt('bookshelf_grid_columns'), 5);
      expect(after.getInt('bookshelf_sort_mode'), 2);
    });

    test('背景预设列表（StringList）能完整恢复', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('config_bg_image_presets', [
        'C:\\背景\\山.png',
        'C:\\背景\\水.png',
      ]);

      final collected = await BackupService.collectBackupData(db);
      final settings = collected['settings'] as Map<String, dynamic>;
      expect(settings['config_bg_image_presets'], [
        'C:\\背景\\山.png',
        'C:\\背景\\水.png',
      ]);

      await prefs.setStringList('config_bg_image_presets', ['被覆盖.png']);
      await BackupService.restoreBackupData(db, {
        'version': db.schemaVersion,
        'data': collected,
      });

      final after = await SharedPreferences.getInstance();
      expect(after.getStringList('config_bg_image_presets'), [
        'C:\\背景\\山.png',
        'C:\\背景\\水.png',
      ]);
    });

    test('清空数据同时清空外观、单书配置与书架偏好键', () async {
      final prefs = await SharedPreferences.getInstance();
      final bookHash = 'book-one'.hashCode.toRadixString(36);
      await prefs.setString('app_visual_profile', 'liquid');
      await prefs.setBool('app_dark_mode', true);
      await prefs.setDouble('book_cfg_${bookHash}_fontSize', 22.0);
      await prefs.setInt('bookshelf_grid_columns', 5);

      await BackupService.clearAllData(db);

      final after = await SharedPreferences.getInstance();
      expect(after.containsKey('app_visual_profile'), isFalse);
      expect(after.containsKey('app_dark_mode'), isFalse);
      expect(
        after.getKeys().any((key) => key.startsWith('book_cfg_')),
        isFalse,
      );
      expect(
        after.getKeys().any((key) => key.startsWith('bookshelf_')),
        isFalse,
      );
    });

    test('无效文件：空对象、非表内容、损坏包装均被拒绝且数据库不变', () async {
      final data = await seedSampleData();

      await BackupService.restoreBackupData(db, {
        'version': db.schemaVersion,
        'data': data,
      });
      final before = await db.customSelect('SELECT * FROM books').get();

      // 空对象、无表键的 map、表内容不是列表、行不是对象
      for (final bad in <Map<String, dynamic>>[
        {},
        {'version': 14, 'data': {'unrelated': 'value'}},
        {'version': 14, 'data': {for (final t in BackupService.backupTables) t: 123}},
      ]) {
        await expectLater(
          BackupService.restoreBackupData(db, bad),
          throwsA(isA<FormatException>()),
        );
      }
      // 行不是对象
      await expectLater(
        BackupService.restoreBackupData(db, {
          'version': db.schemaVersion,
          'data': {for (final t in BackupService.backupTables) t: ['not-a-row']},
        }),
        throwsA(isA<FormatException>()),
      );

      final after = await db.customSelect('SELECT * FROM books').get();
      expect(after.map((r) => r.data['book_url']).toList(),
          before.map((r) => r.data['book_url']).toList());
    });

    test('恢复中途失败：事务回滚，数据库保持恢复前状态', () async {
      final data = await seedSampleData();
      // 构造会在书源表之后失败的负载：book_toc_rules 行缺少必需主键列
      // （book_toc_rules.book_url 为 NOT NULL），插入应抛错并回滚
      final broken = Map<String, dynamic>.from(data);
      broken['book_toc_rules'] = [
        {'name': '规则名'}, // 缺 book_url 主键列
      ];

      await expectLater(
        BackupService.restoreBackupData(db, {
          'version': db.schemaVersion,
          'data': broken,
        }),
        throwsA(anything),
      );

      // 回滚验证：books 恢复失败前插入的"不应残留的书"不应存在——
      // 若无事务，DELETE+部分 INSERT 已提交，books 会为空或部分恢复
      final books = await db.customSelect('SELECT * FROM books').get();
      expect(books.map((r) => r.data['book_url']).toList(), ['https://a/1']);
      final sources = await db.customSelect('SELECT * FROM book_sources').get();
      expect(sources, hasLength(1));
    });

    test('重复恢复两次结果幂等', () async {
      final data = await seedSampleData();
      final payload = {'version': db.schemaVersion, 'data': data};

      await BackupService.restoreBackupData(db, payload);
      await BackupService.restoreBackupData(db, payload);

      expect((await db.customSelect('SELECT * FROM books').get()), hasLength(1));
      expect(
        (await db.customSelect('SELECT * FROM book_group_relations').get()),
        hasLength(1),
      );
      expect(
        (await db.customSelect('SELECT * FROM bookmarks').get()),
        hasLength(1),
      );
    });

    test('清空数据覆盖全部 25 张表（含手写 SQL 表），不留孤儿关系行', () async {
      await seedSampleData();
      // 另插入不在备份范围的表的数据，验证清空同样覆盖
      await db.customStatement(
        'INSERT INTO caches (key, value) VALUES (?, ?)',
        ['content_abc', '正文'],
      );
      await db.customStatement(
        'INSERT INTO chapters (book_url, url, title, "index", base_url) VALUES (?, ?, ?, ?, ?)',
        ['https://a/1', 'https://a/1/c1', '第1章', 0, 'https://a/1'],
      );

      await BackupService.clearAllData(db);

      final allTables = [...BackupService.backupTables, ...BackupService.excludedTables];
      for (final table in allTables) {
        final rows = await db.customSelect('SELECT * FROM "$table"').get();
        expect(rows, isEmpty, reason: '表 $table 应被清空');
      }
    });

    test('数据库完整性：备份表清单与真实 schema 一致（防再漏表）', () async {
      final listed = [...BackupService.backupTables, ...BackupService.excludedTables];
      final sqliteMaster = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'android_%' AND name NOT LIKE 'room_%'",
          )
          .get();
      final actual = sqliteMaster.map((r) => r.data['name'] as String).toSet();

      for (final table in listed) {
        expect(actual, contains(table), reason: '清单中的表 $table 应真实存在');
      }
      for (final table in actual) {
        expect(listed, contains(table), reason: '真实表 $table 必须被清单明确分类');
      }
    });

    test('缓存与章节不在备份范围（恢复不破坏已缓存正文）', () async {
      await seedSampleData();
      await db.customStatement(
        'INSERT INTO caches (key, value) VALUES (?, ?)',
        ['content_keep', '正文缓存应保留'],
      );

      await BackupService.restoreBackupData(db, {
        'version': db.schemaVersion,
        'data': await BackupService.collectBackupData(db),
      });

      final caches = await db.customSelect('SELECT * FROM caches').get();
      expect(caches, hasLength(1));
      expect(caches.first.data['value'], '正文缓存应保留');
    });
  });
}
