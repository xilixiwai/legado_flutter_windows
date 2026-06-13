import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../entities/book_toc_rule.dart';
import '../../utils/logger.dart';

class BookTocRuleDao {
  final AppDatabase _db;
  bool _tableEnsured = false;

  BookTocRuleDao(this._db);

  static const List<Map<String, String>> _builtinRules = [
    {'name': '第X章', 'rule': r'^第[零一二三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟\d]+[章节回卷集部篇]'},
    {'name': 'Chapter X', 'rule': r'^Chapter\s+\d+'},
    {'name': '数字序号', 'rule': r'^\d+[\.、]\s*\S+'},
    {'name': '书名号标题', 'rule': r'^【.+?】'},
    {'name': '卷X', 'rule': r'^卷[零一二三四五六七八九十百千万\d]+'},
    {'name': '序章等', 'rule': r'^序章|^序言|^前言|^引子|^楔子|^尾声|^后记|^番外'},
    {'name': '保底匹配', 'rule': r'^.{0,20}(章|节|卷|篇|部|集|回)[^。，；：]*$'},
  ];

  Future<void> _ensureTable() async {
    if (_tableEnsured) return;
    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS book_toc_rules (
        book_url TEXT NOT NULL,
        name TEXT NOT NULL,
        rule TEXT,
        is_enabled INTEGER NOT NULL DEFAULT 1,
        PRIMARY KEY (book_url, name)
      )
    ''');
    _tableEnsured = true;
  }

  Future<List<BookTocRule>> getAllRulesForBook(String bookUrl) async {
    await _ensureTable();
    final rows = await _db.customSelect(
      'SELECT * FROM book_toc_rules WHERE book_url = ? ORDER BY rowid',
      variables: [Variable.withString(bookUrl)],
    ).get();
    return rows.map((r) => BookTocRule(
      bookUrl: r.read<String>('book_url'),
      name: r.read<String>('name'),
      rule: r.read<String?>('rule'),
      isEnabled: r.read<int>('is_enabled') == 1,
    )).toList();
  }

  Future<List<BookTocRule>> getEnabledRulesForBook(String bookUrl) async {
    await _ensureTable();
    final rows = await _db.customSelect(
      'SELECT * FROM book_toc_rules WHERE book_url = ? AND is_enabled = 1 ORDER BY rowid',
      variables: [Variable.withString(bookUrl)],
    ).get();
    return rows.map((r) => BookTocRule(
      bookUrl: r.read<String>('book_url'),
      name: r.read<String>('name'),
      rule: r.read<String?>('rule'),
      isEnabled: true,
    )).toList();
  }

  Future<List<String>> getEnabledPatternsForBook(String bookUrl) async {
    await _ensureTable();
    final rows = await _db.customSelect(
      'SELECT rule FROM book_toc_rules WHERE book_url = ? AND is_enabled = 1 AND rule IS NOT NULL ORDER BY rowid',
      variables: [Variable.withString(bookUrl)],
    ).get();
    return rows.map((r) => r.read<String>('rule')).toList();
  }

  Future<void> upsertRule(BookTocRule rule) async {
    await _ensureTable();
    await _db.customStatement(
      'INSERT OR REPLACE INTO book_toc_rules (book_url, name, rule, is_enabled) VALUES (?, ?, ?, ?)',
      [rule.bookUrl, rule.name, rule.rule, rule.isEnabled ? 1 : 0],
    );
  }

  Future<void> deleteRule(String bookUrl, String name) async {
    await _ensureTable();
    await _db.customStatement(
      'DELETE FROM book_toc_rules WHERE book_url = ? AND name = ?',
      [bookUrl, name],
    );
  }

  Future<void> enableRule(String bookUrl, String name, bool enabled) async {
    await _ensureTable();
    await _db.customStatement(
      'UPDATE book_toc_rules SET is_enabled = ? WHERE book_url = ? AND name = ?',
      [enabled ? 1 : 0, bookUrl, name],
    );
  }

  /// 将指定规则设为唯一启用规则（禁用该书所有其它规则）
  Future<void> setActiveRule(String bookUrl, String name) async {
    await _ensureTable();
    await _db.customStatement(
      'UPDATE book_toc_rules SET is_enabled = 0 WHERE book_url = ?',
      [bookUrl],
    );
    await _db.customStatement(
      'UPDATE book_toc_rules SET is_enabled = 1 WHERE book_url = ? AND name = ?',
      [bookUrl, name],
    );
  }

  Future<void> copyBuiltinToBook(String bookUrl) async {
    await _ensureTable();
    for (final rule in _builtinRules) {
      await _db.customStatement(
        'INSERT OR IGNORE INTO book_toc_rules (book_url, name, rule, is_enabled) VALUES (?, ?, ?, 1)',
        [bookUrl, rule['name'], rule['rule']],
      );
    }
    LogHelper.debug('copied ${_builtinRules.length} builtin rules to $bookUrl');
  }

  Future<void> resetToDefaults(String bookUrl) async {
    await _ensureTable();
    await _db.customStatement(
      'DELETE FROM book_toc_rules WHERE book_url = ?',
      [bookUrl],
    );
    await copyBuiltinToBook(bookUrl);
    LogHelper.debug('reset rules to defaults for $bookUrl');
  }

  Future<bool> hasRulesForBook(String bookUrl) async {
    await _ensureTable();
    final rows = await _db.customSelect(
      'SELECT COUNT(*) as cnt FROM book_toc_rules WHERE book_url = ?',
      variables: [Variable.withString(bookUrl)],
    ).get();
    return rows.first.read<int>('cnt') > 0;
  }
}
