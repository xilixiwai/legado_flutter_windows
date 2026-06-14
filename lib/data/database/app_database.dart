import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'dart:io';

import '../../utils/path_utils.dart';
import 'tables/books_table.dart';
import 'tables/book_groups_table.dart';
import 'tables/book_sources_table.dart';
import 'tables/chapters_table.dart';
import 'tables/search_books_table.dart';
import 'tables/search_keywords_table.dart';
import 'tables/replace_rules_table.dart';
import 'tables/bookmarks_table.dart';
import 'tables/cookies_table.dart';
import 'tables/rss_sources_table.dart';
import 'tables/rss_articles_table.dart';
import 'tables/rss_stars_table.dart';
import 'tables/rss_read_records_table.dart';
import 'tables/txt_toc_rules_table.dart';
import 'tables/read_records_table.dart';
import 'tables/http_tts_table.dart';
import 'tables/caches_table.dart';
import 'tables/rule_subs_table.dart';
import 'tables/dict_rules_table.dart';
import 'tables/keyboard_assists_table.dart';
import 'tables/servers_table.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [
  Books,
  BookGroups,
  BookSources,
  Chapters,
  SearchBooks,
  SearchKeywords,
  ReplaceRules,
  Bookmarks,
  Cookies,
  RssSources,
  RssArticles,
  RssStars,
  RssReadRecords,
  TxtTocRules,
  ReadRecords,
  HttpTTS,
  Caches,
  RuleSubs,
  DictRules,
  KeyboardAssists,
  Servers,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await _insertDefaultGroups();
          await _createBookTocRulesTable();
          await _createBookGroupRelationsTable();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.addColumn(bookSources, bookSources.charset);
          }
          if (from < 3) {
            await _migrateToV3();
          }
        },
        beforeOpen: (details) async {
          await _insertDefaultGroups();
          await _createBookTocRulesTable();
          await _createBookGroupRelationsTable();
          await _ensureGroupRelationIndexes();
        },
      );

  Future<void> _createBookTocRulesTable() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS book_toc_rules (
        book_url TEXT NOT NULL,
        name TEXT NOT NULL,
        rule TEXT,
        is_enabled INTEGER NOT NULL DEFAULT 1,
        PRIMARY KEY (book_url, name)
      )
    ''');
  }

  /// 创建书籍-分组多对多关联表
  Future<void> _createBookGroupRelationsTable() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS book_group_relations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_url TEXT NOT NULL,
        group_id INTEGER NOT NULL,
        added_at INTEGER NOT NULL,
        UNIQUE(book_url, group_id)
      )
    ''');
  }

  /// 确保关联表索引存在（幂等）
  Future<void> _ensureGroupRelationIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_group_relations_book ON book_group_relations(book_url)'
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_group_relations_group ON book_group_relations(group_id)'
    );
  }

  /// v2 → v3 迁移：添加 is_system 列 + 创建关联表 + 迁移现有分组数据
  Future<void> _migrateToV3() async {
    // 1. 给 book_groups 添加 is_system 列
    try {
      await customStatement(
        "ALTER TABLE book_groups ADD COLUMN is_system INTEGER NOT NULL DEFAULT 0"
      );
    } catch (_) {
      // 列已存在则忽略
    }

    // 2. 创建关联表
    await _createBookGroupRelationsTable();

    // 3. 标记系统分组
    await customStatement(
      "UPDATE book_groups SET is_system = 1 WHERE group_id IN (-1, -2, -3, -4, -5, -11)"
    );

    // 4. 迁移现有书籍的单分组数据到关联表
    // Books.group 字段存储的是 groupId，将其迁移到关联表
    await customStatement('''
      INSERT OR IGNORE INTO book_group_relations (book_url, group_id, added_at)
      SELECT book_url, "group", strftime('%s','now')*1000
      FROM books WHERE "group" IS NOT NULL AND "group" != 0 AND "group" > -1
    ''');
  }

  Future<void> _insertDefaultGroups() async {
    final defaultGroups = [
      BookGroupsCompanion.insert(groupId: const Value(-1), groupName: const Value('全部')),
      BookGroupsCompanion.insert(groupId: const Value(-2), groupName: const Value('本地')),
      BookGroupsCompanion.insert(groupId: const Value(-3), groupName: const Value('音频')),
      BookGroupsCompanion.insert(groupId: const Value(-4), groupName: const Value('网络未分组')),
      BookGroupsCompanion.insert(groupId: const Value(-5), groupName: const Value('本地未分组')),
      BookGroupsCompanion.insert(groupId: const Value(-11), groupName: const Value('更新失败')),
    ];
    for (final g in defaultGroups) {
      await into(bookGroups).insertOnConflictUpdate(g);
    }
    // 标记系统分组
    await customStatement(
      "UPDATE book_groups SET is_system = 1 WHERE group_id IN (-1, -2, -3, -4, -5, -11)"
    );
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    // 使用项目目录
    await PathUtils.ensureDirectories();
    final file = File(PathUtils.dbPath);
    print('[Database] 数据库路径: ${file.path}');
    return NativeDatabase.createInBackground(file);
  });
}
