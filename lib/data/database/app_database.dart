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
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await _insertDefaultGroups();
          await _createBookTocRulesTable();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.addColumn(bookSources, bookSources.charset);
          }
        },
        beforeOpen: (details) async {
          await _insertDefaultGroups();
          await _createBookTocRulesTable();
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
