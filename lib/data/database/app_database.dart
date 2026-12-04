import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'dart:io';

import '../../utils/path_utils.dart';
import '../../utils/logger.dart';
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
import 'tables/subscription_sources_table.dart';
import 'tables/subscription_articles_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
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
    SubscriptionSources,
    SubscriptionArticles,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection(PathUtils.dbPath));

  /// 打开指定路径的资料库。
  ///
  /// 公共资料库继续使用 [AppDatabase] 默认构造；隐私模式通过此构造创建
  /// 完全独立的 SQLite 文件，避免任何查询遗漏导致数据串库。
  AppDatabase.atPath(String databasePath)
    : super(_openConnection(databasePath));

  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 20;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await _ensureBookGroupsIsSystemColumn();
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
      if (from < 4) {
        await m.addColumn(chapters, chapters.level);
        await m.addColumn(chapters, chapters.parentId);
      }
      if (from < 5) {
        await _migrateToV5();
      }
      if (from < 6) {
        await m.createTable(subscriptionSources);
        await m.createTable(subscriptionArticles);
      }
      if (from < 7) {
        // v7: 订阅源表增加规则字段
        // 使用 try-catch 处理列已存在的情况（避免 duplicate column 错误）
        final columnsToAdd = [
          subscriptionSources.singleUrl,
          subscriptionSources.enableJs,
          subscriptionSources.enabledCookieJar,
          subscriptionSources.loadWithBaseUrl,
          subscriptionSources.articleListRule,
          subscriptionSources.articleTitleRule,
          subscriptionSources.articleContentRule,
          subscriptionSources.articleUrlRule,
          subscriptionSources.articleTimeRule,
        ];
        for (final column in columnsToAdd) {
          try {
            await m.addColumn(subscriptionSources, column);
          } catch (e) {
            if (!e.toString().contains('duplicate column')) rethrow;
          }
        }
      }
      if (from < 8) {
        // v8: 订阅源表增加高级配置字段
        final columnsToAdd = [
          subscriptionSources.sourceComment,
          subscriptionSources.variableComment,
          subscriptionSources.sortUrl,
          subscriptionSources.loginUrl,
          subscriptionSources.loginUi,
          subscriptionSources.injectJs,
          subscriptionSources.jsUrlInterceptor,
          subscriptionSources.articleDescriptionRule,
          subscriptionSources.articleNextPageRule,
          subscriptionSources.coverDecodeJs,
          subscriptionSources.contentWhitelist,
          subscriptionSources.contentBlacklist,
        ];
        for (final column in columnsToAdd) {
          try {
            await m.addColumn(subscriptionSources, column);
          } catch (e) {
            if (!e.toString().contains('duplicate column')) rethrow;
          }
        }
      }
      if (from < 9) {
        // v9: 订阅源表补全剩余字段
        final columnsToAdd = [
          subscriptionSources.cacheFirst,
          subscriptionSources.preload,
          subscriptionSources.showWebLog,
          subscriptionSources.style,
          subscriptionSources.articleStyle,
          subscriptionSources.articleImageRule,
        ];
        for (final column in columnsToAdd) {
          try {
            await m.addColumn(subscriptionSources, column);
          } catch (e) {
            if (!e.toString().contains('duplicate column')) rethrow;
          }
        }
      }
      if (from < 10) {
        // v10: 章节表添加漫画图片URL列表字段
        try {
          await m.addColumn(chapters, chapters.imageUrls);
        } catch (e) {
          if (!e.toString().contains('duplicate column')) rethrow;
        }
      }
      if (from < 11) {
        await _migrateToV11(m);
      }
      if (from < 12) {
        await _migrateToV12(m);
      }
      if (from < 13) {
        await _migrateToV13();
      }
      if (from < 14) {
        await _ensureV14Columns();
      }
      if (from < 15) {
        await _ensureV15Columns();
      }
      if (from < 16) {
        await _ensureV16Columns();
      }
      if (from < 17) {
        await _ensureV17Columns();
      }
      if (from < 18) {
        await _ensureV18Columns();
      }
      if (from < 19) {
        await _ensureV19Columns();
      }
      if (from < 20) {
        await _ensureV20Columns();
      }
    },
    beforeOpen: (details) async {
      await _ensureBookGroupsIsSystemColumn();
      await _insertDefaultGroups();
      await _createBookTocRulesTable();
      await _createBookGroupRelationsTable();
      await _ensureGroupRelationIndexes();
      await _ensureV11Columns();
      await _ensureV12Columns();
      await _ensureV13Columns();
      await _ensureV14Columns();
      await _ensureV15Columns();
      await _ensureV16Columns();
      await _ensureV17Columns();
      await _ensureV18Columns();
      await _ensureV19Columns();
      await _ensureV20Columns();
    },
  );

  Future<void> _migrateToV11(Migrator m) async {
    Future<void> addColumn(TableInfo table, GeneratedColumn column) async {
      try {
        await m.addColumn(table, column);
      } catch (e) {
        if (!e.toString().contains('duplicate column')) rethrow;
      }
    }

    await addColumn(replaceRules, replaceRules.scopeTitle);
    await addColumn(replaceRules, replaceRules.scopeContent);
    await addColumn(replaceRules, replaceRules.excludeScope);
    await addColumn(replaceRules, replaceRules.timeoutMillisecond);
    await addColumn(txtTocRules, txtTocRules.sourceId);
    await addColumn(txtTocRules, txtTocRules.example);
    await addColumn(txtTocRules, txtTocRules.serialNumber);
  }

  Future<void> _ensureV11Columns() async {
    final statements = [
      'ALTER TABLE replace_rules ADD COLUMN scope_title INTEGER NOT NULL DEFAULT 0',
      'ALTER TABLE replace_rules ADD COLUMN scope_content INTEGER NOT NULL DEFAULT 1',
      'ALTER TABLE replace_rules ADD COLUMN exclude_scope TEXT',
      'ALTER TABLE replace_rules ADD COLUMN timeout_millisecond INTEGER NOT NULL DEFAULT 3000',
      'ALTER TABLE txt_toc_rules ADD COLUMN source_id INTEGER',
      'ALTER TABLE txt_toc_rules ADD COLUMN example TEXT',
      'ALTER TABLE txt_toc_rules ADD COLUMN serial_number INTEGER NOT NULL DEFAULT 0',
    ];
    for (final statement in statements) {
      try {
        await customStatement(statement);
      } catch (e) {
        if (!e.toString().contains('duplicate column')) rethrow;
      }
    }
  }

  Future<void> _migrateToV12(Migrator m) async {
    try {
      await m.addColumn(bookSources, bookSources.variable);
    } catch (e) {
      if (!e.toString().contains('duplicate column')) rethrow;
    }
  }

  Future<void> _migrateToV13() async {
    await _ensureBookGroupsIsSystemColumn();
  }

  Future<void> _ensureV12Columns() async {
    try {
      await customStatement(
        'ALTER TABLE book_sources ADD COLUMN variable TEXT',
      );
    } catch (e) {
      if (!e.toString().contains('duplicate column')) rethrow;
    }
  }

  Future<void> _ensureV13Columns() async {
    await _ensureBookGroupsIsSystemColumn();
  }

  Future<void> _ensureV14Columns() async {
    try {
      await customStatement(
        'ALTER TABLE subscription_sources ADD COLUMN login_check_js TEXT',
      );
    } catch (e) {
      if (!e.toString().contains('duplicate column')) rethrow;
    }
  }

  /// v15：caches 表新增书籍关联与生命周期字段。
  /// 旧行三列为 NULL：NULL book_url 的行永不参与自动清理（历史数据安全）。
  Future<void> _ensureV15Columns() async {
    final columnsToAdd = [
      'ALTER TABLE caches ADD COLUMN book_url TEXT',
      'ALTER TABLE caches ADD COLUMN kind TEXT',
      'ALTER TABLE caches ADD COLUMN last_access_at INTEGER',
    ];
    for (final sql in columnsToAdd) {
      try {
        await customStatement(sql);
      } catch (e) {
        if (!e.toString().contains('duplicate column')) rethrow;
      }
    }
  }

  /// v16：chapters 表新增 is_fallback。标记等长兜底切分产生的临时章节，
  /// 与正则识别结果区分（旧行默认 false = 真实识别，历史数据不受影响）。
  Future<void> _ensureV16Columns() async {
    try {
      await customStatement(
        'ALTER TABLE chapters ADD COLUMN is_fallback INTEGER NOT NULL DEFAULT 0',
      );
    } catch (e) {
      if (!e.toString().contains('duplicate column')) rethrow;
    }
  }

  /// v17：传统 RSS 源新增共享 JS 库声明。
  Future<void> _ensureV17Columns() async {
    try {
      await customStatement('ALTER TABLE rss_sources ADD COLUMN js_lib TEXT');
    } catch (e) {
      if (!e.toString().contains('duplicate column')) rethrow;
    }
  }

  /// v18：规则驱动订阅源新增共享 JS 库和源级请求限流声明。
  Future<void> _ensureV18Columns() async {
    for (final statement in [
      'ALTER TABLE subscription_sources ADD COLUMN js_lib TEXT',
      'ALTER TABLE subscription_sources ADD COLUMN concurrent_rate TEXT',
    ]) {
      try {
        await customStatement(statement);
      } catch (e) {
        if (!e.toString().contains('duplicate column')) rethrow;
      }
    }
  }

  /// v19: traditional RSS sources gain the Android-compatible cookie switch.
  Future<void> _ensureV19Columns() async {
    try {
      await customStatement(
        'ALTER TABLE rss_sources ADD COLUMN enabled_cookie_jar INTEGER NOT NULL DEFAULT 1',
      );
    } catch (e) {
      if (!e.toString().contains('duplicate column')) rethrow;
    }
  }

  /// v20: book-source subscriptions persist the last successful update time.
  Future<void> _ensureV20Columns() async {
    try {
      await customStatement(
        'ALTER TABLE rule_subs ADD COLUMN last_update_time INTEGER NOT NULL DEFAULT 0',
      );
    } catch (e) {
      if (!e.toString().contains('duplicate column')) rethrow;
    }
  }

  Future<void> _ensureBookGroupsIsSystemColumn() async {
    try {
      await customStatement(
        'ALTER TABLE book_groups ADD COLUMN is_system INTEGER NOT NULL DEFAULT 0',
      );
    } catch (e) {
      if (!e.toString().contains('duplicate column')) rethrow;
    }
  }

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
      'CREATE INDEX IF NOT EXISTS idx_group_relations_book ON book_group_relations(book_url)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_group_relations_group ON book_group_relations(group_id)',
    );
  }

  /// v2 → v3 迁移：添加 is_system 列 + 创建关联表 + 迁移现有分组数据
  Future<void> _migrateToV3() async {
    // 1. 给 book_groups 添加 is_system 列
    try {
      await customStatement(
        "ALTER TABLE book_groups ADD COLUMN is_system INTEGER NOT NULL DEFAULT 0",
      );
    } catch (_) {
      // 列已存在则忽略
    }

    // 2. 创建关联表
    await _createBookGroupRelationsTable();

    // 3. 标记系统分组
    await customStatement(
      "UPDATE book_groups SET is_system = 1 WHERE group_id IN (-1, -2, -3, -4, -5, -11)",
    );

    // 4. 迁移现有书籍的单分组数据到关联表
    // Books.group 字段存储的是 groupId，将其迁移到关联表
    await customStatement('''
      INSERT OR IGNORE INTO book_group_relations (book_url, group_id, added_at)
      SELECT book_url, "group", strftime('%s','now')*1000
      FROM books WHERE "group" IS NOT NULL AND "group" != 0 AND "group" > -1
    ''');
  }

  /// v4 → v5 迁移：移除 books 表的 (name, author) 唯一约束
  /// 同名同作者的书籍可以从不同来源添加（在线书源、本地文件等）
  Future<void> _migrateToV5() async {
    // SQLite 不支持直接删除唯一约束，需要重建表

    // 1. 创建新表（没有 (name, author) 唯一约束）
    await customStatement('''
      CREATE TABLE IF NOT EXISTS books_new (
        book_url TEXT NOT NULL DEFAULT '',
        toc_url TEXT NOT NULL DEFAULT '',
        origin TEXT NOT NULL DEFAULT 'loc_book',
        origin_name TEXT NOT NULL DEFAULT '',
        name TEXT NOT NULL DEFAULT '',
        author TEXT NOT NULL DEFAULT '',
        kind TEXT,
        custom_tag TEXT,
        cover_url TEXT,
        custom_cover_url TEXT,
        intro TEXT,
        custom_intro TEXT,
        charset TEXT,
        type INTEGER NOT NULL DEFAULT 0,
        "group" INTEGER NOT NULL DEFAULT 0,
        latest_chapter_title TEXT,
        latest_chapter_time INTEGER NOT NULL DEFAULT 0,
        last_check_time INTEGER NOT NULL DEFAULT 0,
        last_check_count INTEGER NOT NULL DEFAULT 0,
        total_chapter_num INTEGER NOT NULL DEFAULT 0,
        dur_chapter_title TEXT,
        dur_chapter_index INTEGER NOT NULL DEFAULT 0,
        dur_chapter_pos INTEGER NOT NULL DEFAULT 0,
        dur_chapter_time INTEGER NOT NULL DEFAULT 0,
        word_count TEXT,
        can_update INTEGER NOT NULL DEFAULT 1,
        "order" INTEGER NOT NULL DEFAULT 0,
        origin_order INTEGER NOT NULL DEFAULT 0,
        variable TEXT,
        read_config TEXT,
        sync_time INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (book_url)
      )
    ''');

    // 2. 迁移数据
    await customStatement('''
      INSERT INTO books_new (
        book_url, toc_url, origin, origin_name, name, author, kind,
        custom_tag, cover_url, custom_cover_url, intro, custom_intro,
        charset, type, "group", latest_chapter_title, latest_chapter_time,
        last_check_time, last_check_count, total_chapter_num,
        dur_chapter_title, dur_chapter_index, dur_chapter_pos, dur_chapter_time,
        word_count, can_update, "order", origin_order, variable, read_config, sync_time
      )
      SELECT
        book_url, toc_url, origin, origin_name, name, author, kind,
        custom_tag, cover_url, custom_cover_url, intro, custom_intro,
        charset, type, "group", latest_chapter_title, latest_chapter_time,
        last_check_time, last_check_count, total_chapter_num,
        dur_chapter_title, dur_chapter_index, dur_chapter_pos, dur_chapter_time,
        word_count, can_update, "order", origin_order, variable, read_config, sync_time
      FROM books
    ''');

    // 3. 删除旧表
    await customStatement('DROP TABLE IF EXISTS books');

    // 4. 重命名新表
    await customStatement('ALTER TABLE books_new RENAME TO books');
  }

  Future<void> _insertDefaultGroups() async {
    final defaultGroups = [
      BookGroupsCompanion.insert(
        groupId: const Value(-1),
        groupName: const Value('全部'),
      ),
      BookGroupsCompanion.insert(
        groupId: const Value(-2),
        groupName: const Value('本地'),
      ),
      BookGroupsCompanion.insert(
        groupId: const Value(-3),
        groupName: const Value('音视频'),
      ),
      BookGroupsCompanion.insert(
        groupId: const Value(-4),
        groupName: const Value('网络未分组'),
      ),
      BookGroupsCompanion.insert(
        groupId: const Value(-5),
        groupName: const Value('本地未分组'),
      ),
      BookGroupsCompanion.insert(
        groupId: const Value(-11),
        groupName: const Value('更新失败'),
      ),
    ];
    for (final g in defaultGroups) {
      await into(bookGroups).insertOnConflictUpdate(g);
    }
    // 标记系统分组
    await customStatement(
      "UPDATE book_groups SET is_system = 1 WHERE group_id IN (-1, -2, -3, -4, -5, -11)",
    );
  }
}

LazyDatabase _openConnection(String databasePath) {
  return LazyDatabase(() async {
    await Directory(File(databasePath).parent.path).create(recursive: true);
    final file = File(databasePath);
    LogHelper.info('[Database] 数据库路径: ${file.path}');
    return NativeDatabase.createInBackground(file);
  });
}
