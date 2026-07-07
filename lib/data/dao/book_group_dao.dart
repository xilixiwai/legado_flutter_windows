import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/book_groups_table.dart';
import '../entities/book_group.dart' as entity;
import '../../utils/logger.dart';

part 'book_group_dao.g.dart';

@DriftAccessor(tables: [BookGroups])
class BookGroupDao extends DatabaseAccessor<AppDatabase>
    with _$BookGroupDaoMixin {
  BookGroupDao(super.db);

  // ═══════════════════════════════════════════════════
  // 基础 CRUD（原有方法）
  // ═══════════════════════════════════════════════════

  Future<List<BookGroup>> getAllBookGroups() =>
      (select(bookGroups)..orderBy([(t) => OrderingTerm.asc(t.order)])).get();

  Stream<List<BookGroup>> watchAllBookGroups() =>
      (select(bookGroups)..orderBy([(t) => OrderingTerm.asc(t.order)])).watch();

  Future<BookGroup?> getBookGroupById(int groupId) => (select(
    bookGroups,
  )..where((t) => t.groupId.equals(groupId))).getSingleOrNull();

  Future<int> insertBookGroup(BookGroupsCompanion bookGroup) =>
      into(bookGroups).insert(bookGroup);

  Future<bool> updateBookGroup(BookGroupsCompanion bookGroup) =>
      update(bookGroups).replace(bookGroup);

  Future<int> deleteBookGroup(int groupId) =>
      (delete(bookGroups)..where((t) => t.groupId.equals(groupId))).go();

  Future<void> updateBookGroupOrder(int groupId, int order) async {
    await (update(bookGroups)..where((t) => t.groupId.equals(groupId))).write(
      BookGroupsCompanion(order: Value(order)),
    );
  }

  Future<void> updateBookGroupName(int groupId, String name) async {
    await (update(bookGroups)..where((t) => t.groupId.equals(groupId))).write(
      BookGroupsCompanion(groupName: Value(name)),
    );
  }

  Future<int> getBookGroupsCount() async {
    final count = bookGroups.groupId.count();
    final query = selectOnly(bookGroups)..addColumns([count]);
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<List<BookGroup>> getBookGroupsByShow(bool show) =>
      (select(bookGroups)..where((t) => t.show.equals(show))).get();

  // ═══════════════════════════════════════════════════
  // 多对多关联方法（新增）
  // ═══════════════════════════════════════════════════

  /// 获取用户自定义分组（排除系统分组）
  Future<List<entity.BookGroup>> getUserGroups() async {
    final results = await customSelect(
      'SELECT * FROM book_groups WHERE is_system = 0 ORDER BY "order" ASC',
      readsFrom: {bookGroups},
    ).get();
    return results.map((row) => _rowToBookGroup(row)).toList();
  }

  /// 获取所有分组（含系统分组），按 order 排序
  Future<List<entity.BookGroup>> getAllGroupsSorted() async {
    final results = await customSelect(
      'SELECT * FROM book_groups ORDER BY is_system DESC, "order" ASC',
      readsFrom: {bookGroups},
    ).get();
    return results.map((row) => _rowToBookGroup(row)).toList();
  }

  /// 创建用户自定义分组
  Future<int> createUserGroup(String name) async {
    // 获取当前最大 order
    final maxOrder = await customSelect(
      'SELECT MAX("order") as max_order FROM book_groups',
      readsFrom: {bookGroups},
    ).getSingle();
    final nextOrder = (maxOrder.read<int?>('max_order') ?? 0) + 1;

    return await into(bookGroups).insert(
      BookGroupsCompanion.insert(
        groupName: Value(name),
        order: Value(nextOrder),
      ),
    );
  }

  /// 删除用户自定义分组（系统分组不可删除）
  Future<void> deleteUserGroup(int groupId) async {
    if (entity.BookGroup.systemGroupIds.contains(groupId)) return;
    await transaction(() async {
      // 先删除关联关系
      await customStatement(
        'DELETE FROM book_group_relations WHERE group_id = ?',
        [groupId],
      );
      // 再删除分组
      await (delete(bookGroups)..where((t) => t.groupId.equals(groupId))).go();
    });
  }

  /// 获取书籍所属的分组 ID 列表
  Future<List<int>> getBookGroupIds(String bookUrl) async {
    final results = await customSelect(
      'SELECT group_id FROM book_group_relations WHERE book_url = ?',
      variables: [Variable.withString(bookUrl)],
    ).get();
    final ids = results.map((row) => row.read<int>('group_id')).toList();
    LogHelper.debug('[DAO] getBookGroupIds($bookUrl) => $ids');
    return ids;
  }

  /// 获取所有关联记录（调试用）
  Future<List<Map<String, dynamic>>> getAllRelations() async {
    final results = await customSelect(
      'SELECT * FROM book_group_relations',
    ).get();
    return results
        .map(
          (row) => {
            'book_url': row.read<String>('book_url'),
            'group_id': row.read<int>('group_id'),
          },
        )
        .toList();
  }

  /// 设置书籍的分组（替换全部）
  Future<void> setBookGroups(String bookUrl, List<int> groupIds) async {
    await transaction(() async {
      // 先删除旧关系
      await customStatement(
        'DELETE FROM book_group_relations WHERE book_url = ?',
        [bookUrl],
      );
      // 插入新关系
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final groupId in groupIds) {
        await customStatement(
          'INSERT OR IGNORE INTO book_group_relations (book_url, group_id, added_at) VALUES (?, ?, ?)',
          [bookUrl, groupId, now],
        );
      }
    });
  }

  /// 添加书籍到指定分组
  Future<void> addBookToGroup(String bookUrl, int groupId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await customStatement(
      'INSERT OR IGNORE INTO book_group_relations (book_url, group_id, added_at) VALUES (?, ?, ?)',
      [bookUrl, groupId, now],
    );
  }

  /// 从指定分组移除书籍
  Future<void> removeBookFromGroup(String bookUrl, int groupId) async {
    await customStatement(
      'DELETE FROM book_group_relations WHERE book_url = ? AND group_id = ?',
      [bookUrl, groupId],
    );
  }

  /// 获取指定分组内的书籍 URL 列表（支持系统分组）
  Future<List<String>> getBookUrlsInGroup(int groupId) async {
    String sql;
    if (groupId == entity.BookGroup.idAll) {
      // "全部"：返回所有书籍
      sql = 'SELECT book_url FROM books ORDER BY "order" ASC';
    } else if (groupId == entity.BookGroup.idLocal) {
      // "本地"：返回本地书籍
      sql =
          "SELECT book_url FROM books WHERE origin = 'local' OR origin = 'loc_book'";
    } else if (groupId == entity.BookGroup.idAudio) {
      // "音视频"：返回音频书籍以及可识别的视频源书籍
      sql = """
        WITH media_books AS (
          SELECT
            b.book_url,
            b."order",
            b.type,
            COALESCE(s.book_source_type, 0) AS source_type,
            LOWER(COALESCE(b.book_url, '') || '\n' || COALESCE(b.toc_url, '')) AS book_values,
            LOWER(
              COALESCE(s.book_source_name, '') || '\n' ||
              COALESCE(s.book_source_url, '') || '\n' ||
              COALESCE(s.book_url_pattern, '') || '\n' ||
              COALESCE(s.rule_content, '') || '\n' ||
              COALESCE(s.rule_toc, '') || '\n' ||
              COALESCE(s.rule_book_info, '') || '\n' ||
              COALESCE(s.explore_url, '') || '\n' ||
              COALESCE(s.search_url, '')
            ) AS source_values
          FROM books b
          LEFT JOIN book_sources s ON s.book_source_url = b.origin
        )
        SELECT book_url FROM media_books
        WHERE (type & 32) != 0
           OR source_type = 1
           OR (
             source_type NOT IN (2, 3)
             AND (
               book_values LIKE '%/video/%'
               OR book_values LIKE '%/vod/%'
               OR book_values LIKE '%.m3u8%'
               OR book_values LIKE '%.mp4%'
               OR source_values LIKE '%startbrowser%'
               OR source_values LIKE '%/video/%'
               OR source_values LIKE '%.m3u8%'
               OR source_values LIKE '%.mp4%'
               OR source_values LIKE '%videourl%'
               OR source_values LIKE '%playurl%'
             )
           )
        ORDER BY "order" ASC
      """;
    } else if (groupId == entity.BookGroup.idOnlineUngrouped) {
      // "网络未分组"：在线书籍且不在任何用户分组中
      sql = """SELECT b.book_url FROM books b
               WHERE (b.origin != 'local' AND b.origin != 'loc_book')
               AND b.book_url NOT IN (SELECT book_url FROM book_group_relations)""";
    } else if (groupId == entity.BookGroup.idLocalUngrouped) {
      // "本地未分组"：本地书籍且不在任何用户分组中
      sql = """SELECT b.book_url FROM books b
               WHERE (b.origin = 'local' OR b.origin = 'loc_book')
               AND b.book_url NOT IN (SELECT book_url FROM book_group_relations)""";
    } else {
      // 用户自定义分组：通过关联表查询
      sql = 'SELECT book_url FROM book_group_relations WHERE group_id = ?';
      final results = await customSelect(
        sql,
        variables: [Variable.withInt(groupId)],
      ).get();
      return results.map((row) => row.read<String>('book_url')).toList();
    }
    final results = await customSelect(sql).get();
    return results.map((row) => row.read<String>('book_url')).toList();
  }

  /// 获取指定分组内的书籍数量
  Future<int> getBookCountInGroup(int groupId) async {
    final urls = await getBookUrlsInGroup(groupId);
    return urls.length;
  }

  // ═══════════════════════════════════════════════════
  // 批量操作优化
  // ═══════════════════════════════════════════════════

  /// 批量添加书籍到分组（单次事务）
  Future<void> addBooksToGroupBatch(List<String> bookUrls, int groupId) async {
    if (bookUrls.isEmpty) return;
    await transaction(() async {
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final bookUrl in bookUrls) {
        await customStatement(
          'INSERT OR IGNORE INTO book_group_relations (book_url, group_id, added_at) VALUES (?, ?, ?)',
          [bookUrl, groupId, now],
        );
      }
    });
  }

  /// 批量从分组移除书籍（单次事务）
  Future<void> removeBooksFromGroupBatch(
    List<String> bookUrls,
    int groupId,
  ) async {
    if (bookUrls.isEmpty) return;
    await transaction(() async {
      for (final bookUrl in bookUrls) {
        await customStatement(
          'DELETE FROM book_group_relations WHERE book_url = ? AND group_id = ?',
          [bookUrl, groupId],
        );
      }
    });
  }

  // ═══════════════════════════════════════════════════
  // 数据完整性
  // ═══════════════════════════════════════════════════

  /// 清理孤儿记录（关联表中书籍已删除的记录）
  Future<void> cleanOrphanRecords() async {
    await customStatement("""DELETE FROM book_group_relations
         WHERE book_url NOT IN (SELECT book_url FROM books)""");
  }

  /// 创建关联表索引（幂等操作，可重复调用）
  Future<void> ensureIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_group_relations_book ON book_group_relations(book_url)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_group_relations_group ON book_group_relations(group_id)',
    );
  }

  /// 从查询结果行构建 BookGroup 实体
  entity.BookGroup _rowToBookGroup(QueryRow row) {
    final groupId = row.read<int>('group_id');
    return entity.BookGroup(
      groupId: groupId,
      groupName: row.read<String>('group_name'),
      show: row.read<bool>('show'),
      order: row.read<int>('order'),
      cover: row.read<String?>('cover'),
      variable: row.read<String?>('variable'),
      bookSort: row.read<int?>('book_sort'),
      bookOrder: row.read<int?>('book_order'),
      isSystem: entity.BookGroup.systemGroupIds.contains(groupId),
    );
  }
}
