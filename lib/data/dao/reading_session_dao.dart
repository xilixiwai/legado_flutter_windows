import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import '../../utils/close_diagnostics.dart';
import '../database/app_database.dart';

class ReadingSessionDao {
  final AppDatabase _db;
  static final Expando<Future<void>> _ensureFutures = Expando<Future<void>>();
  static final Expando<Future<void>> _pendingWrites = Expando<Future<void>>();

  ReadingSessionDao(this._db);

  @visibleForTesting
  static const statsPerBookSql = '''
    SELECT
      s.book_url,
      COALESCE((
        SELECT s2.book_name
        FROM reading_sessions s2
        WHERE s2.book_url = s.book_url
          AND NULLIF(TRIM(s2.book_name), '') IS NOT NULL
        ORDER BY s2.id DESC
        LIMIT 1
      ), '') as book_name,
      COALESCE(SUM(s.duration_ms), 0) as d,
      COALESCE(SUM(s.words_read), 0) as w
    FROM reading_sessions s
    WHERE s.is_visible = 1
    GROUP BY s.book_url
    ORDER BY d DESC, w DESC
  ''';

  Future<void> ensureReady() => _ensureTable();

  Future<void> _ensureTable() async {
    final existing = _ensureFutures[_db];
    if (existing != null) {
      await existing;
      return;
    }
    final future = _ensureTableInternal();
    _ensureFutures[_db] = future;
    try {
      await future;
    } catch (_) {
      _ensureFutures[_db] = null;
      rethrow;
    }
  }

  Future<void> _ensureTableInternal() async {
    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS reading_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_url TEXT NOT NULL,
        book_name TEXT,
        session_date TEXT NOT NULL,
        duration_ms INTEGER NOT NULL DEFAULT 0,
        words_read INTEGER NOT NULL DEFAULT 0,
        is_visible INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await _ensureBookNameColumn();
    await _ensureIsVisibleColumn();
  }

  Future<void> _ensureBookNameColumn() async {
    await _ensureColumn(
      columnName: 'book_name',
      addColumnSql: 'ALTER TABLE reading_sessions ADD COLUMN book_name TEXT',
    );
  }

  Future<void> _ensureIsVisibleColumn() async {
    await _ensureColumn(
      columnName: 'is_visible',
      addColumnSql:
          'ALTER TABLE reading_sessions ADD COLUMN is_visible INTEGER NOT NULL DEFAULT 1',
    );
  }

  Future<void> _ensureColumn({
    required String columnName,
    required String addColumnSql,
  }) async {
    final columns = await _db
        .customSelect('PRAGMA table_info(reading_sessions)')
        .get();
    final hasColumn = columns.any(
      (row) => row.read<String>('name') == columnName,
    );
    if (!hasColumn) {
      await _db.customStatement(addColumnSql);
    }
  }

  /// 等待指定资料库中已经发起的阅读会话写入完成。
  ///
  /// 阅读页在 dispose 中不能 await 统计写入；资料库切换前通过这个入口
  /// 收尾，避免旧 SQLite 已关闭时仍有会话写入。
  static Future<void> waitForPendingWrites(AppDatabase database) async {
    while (true) {
      final pending = _pendingWrites[database];
      if (pending == null) return;
      try {
        await pending;
      } catch (_) {
        // 收尾失败可能已同步排入一次重试，先等最新队尾再决定结果。
        if (identical(pending, _pendingWrites[database])) rethrow;
      }
      if (identical(pending, _pendingWrites[database])) return;
    }
  }

  Future<void> insertSession({
    required String bookUrl,
    String? bookName,
    required int durationMs,
    required int wordsRead,
  }) {
    final previous = _pendingWrites[_db] ?? Future<void>.value();
    final write = previous
        .catchError((_) {})
        .then(
          (_) => _insertSessionInternal(
            bookUrl: bookUrl,
            bookName: bookName,
            durationMs: durationMs,
            wordsRead: wordsRead,
          ),
        );
    _pendingWrites[_db] = write;
    return CloseDiagnostics.observe('reading_session_write', write);
  }

  Future<void> _insertSessionInternal({
    required String bookUrl,
    String? bookName,
    required int durationMs,
    required int wordsRead,
  }) async {
    await _ensureTable();
    if (durationMs <= 0 && wordsRead <= 0) return;
    final today = _todayStr();
    await _db.customStatement(
      'INSERT INTO reading_sessions (book_url, book_name, session_date, duration_ms, words_read) VALUES (?, ?, ?, ?, ?)',
      [bookUrl, bookName, today, durationMs, wordsRead],
    );
  }

  Future<Map<String, int>> getTodayStats() async {
    await _ensureTable();
    final today = _todayStr();
    final rows = await _db
        .customSelect(
          'SELECT COALESCE(SUM(duration_ms),0) as d, COALESCE(SUM(words_read),0) as w FROM reading_sessions WHERE is_visible = 1 AND session_date = ?',
          variables: [Variable.withString(today)],
        )
        .get();
    return {
      'durationMs': rows.first.read<int>('d'),
      'wordsRead': rows.first.read<int>('w'),
    };
  }

  Future<Map<String, int>> getWeeklyStats() async {
    await _ensureTable();
    final rows = await _db
        .customSelect(
          'SELECT COALESCE(SUM(duration_ms),0) as d, COALESCE(SUM(words_read),0) as w FROM reading_sessions WHERE is_visible = 1 AND session_date >= ?',
          variables: [Variable.withString(_weekStartStr())],
        )
        .get();
    return {
      'durationMs': rows.first.read<int>('d'),
      'wordsRead': rows.first.read<int>('w'),
    };
  }

  Future<Map<String, int>> getTotalStats() async {
    await _ensureTable();
    final rows = await _db
        .customSelect(
          'SELECT COALESCE(SUM(duration_ms),0) as d, COALESCE(SUM(words_read),0) as w FROM reading_sessions',
        )
        .get();
    return {
      'durationMs': rows.first.read<int>('d'),
      'wordsRead': rows.first.read<int>('w'),
    };
  }

  Future<List<Map<String, dynamic>>> getStatsPerBook() async {
    await _ensureTable();
    final rows = await _db.customSelect(statsPerBookSql).get();
    return rows
        .map(
          (r) => {
            'bookUrl': r.read<String>('book_url'),
            'bookName': r.read<String>('book_name'),
            'durationMs': r.read<int>('d'),
            'wordsRead': r.read<int>('w'),
          },
        )
        .toList();
  }

  Future<void> deleteBookSessions(String bookUrl) async {
    await _ensureTable();
    await _db.customStatement(
      'UPDATE reading_sessions SET is_visible = 0 WHERE book_url = ?',
      [bookUrl],
    );
  }

  Future<void> deleteAllSessions() async {
    await _ensureTable();
    await _db.customStatement('UPDATE reading_sessions SET is_visible = 0');
  }

  Future<void> clearBookDuration(String bookUrl) async {
    await _ensureTable();
    await _db.customStatement(
      'UPDATE reading_sessions SET duration_ms = 0 WHERE book_url = ?',
      [bookUrl],
    );
  }

  Future<void> clearAllDuration() async {
    await _ensureTable();
    await _db.customStatement('UPDATE reading_sessions SET duration_ms = 0');
  }

  Future<void> purgeHiddenSessions() async {
    await _ensureTable();
    await _db.customStatement(
      'DELETE FROM reading_sessions WHERE is_visible = 0',
    );
  }

  /// 获取最近 N 天的每日统计
  Future<List<Map<String, dynamic>>> getDailyStats(int days) async {
    await _ensureTable();
    final startDate = DateTime.now().subtract(Duration(days: days - 1));
    final startStr =
        '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
    final rows = await _db
        .customSelect(
          'SELECT session_date, COALESCE(SUM(duration_ms),0) as d, COALESCE(SUM(words_read),0) as w FROM reading_sessions WHERE is_visible = 1 AND session_date >= ? GROUP BY session_date ORDER BY session_date',
          variables: [Variable.withString(startStr)],
        )
        .get();
    return rows
        .map(
          (r) => {
            'date': r.read<String>('session_date'),
            'durationMs': r.read<int>('d'),
            'wordsRead': r.read<int>('w'),
          },
        )
        .toList();
  }

  /// 获取连续阅读天数
  Future<int> getContinuousDays() async {
    await _ensureTable();
    final rows = await _db
        .customSelect(
          'SELECT DISTINCT session_date FROM reading_sessions WHERE is_visible = 1 ORDER BY session_date DESC',
        )
        .get();

    if (rows.isEmpty) return 0;

    final dates = rows.map((r) => r.read<String>('session_date')).toList();
    var streak = 0;
    var checkDate = DateTime.now();

    for (final dateStr in dates) {
      final expected =
          '${checkDate.year}-${checkDate.month.toString().padLeft(2, '0')}-${checkDate.day.toString().padLeft(2, '0')}';
      if (dateStr == expected) {
        streak++;
        checkDate = checkDate.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }

    return streak;
  }

  String _todayStr() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  String _weekStartStr() {
    final n = DateTime.now();
    final m = n.subtract(Duration(days: n.weekday - 1));
    return '${m.year}-${m.month.toString().padLeft(2, '0')}-${m.day.toString().padLeft(2, '0')}';
  }
}
