import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../entities/book_toc_rule.dart';
import '../../utils/logger.dart';

class BookTocRuleDao {
  final AppDatabase _db;
  bool _tableEnsured = false;

  BookTocRuleDao(this._db);

  // 容错规则名称列表（容易误匹配，默认禁用）
  static const Set<String> _fallbackRuleNames = {
    '保底匹配',
    '通用规则',
    '等号分隔标题',
  };

  static const List<Map<String, String>> _builtinRules = [
    // === 基础规则 ===
    {'name': '第X章', 'rule': r'^第[零一二三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟０-９\d]+[章节回卷集部篇]'},
    {'name': 'Chapter X', 'rule': r'^Chapter\s+\d+'},
    {'name': '数字序号', 'rule': r'^\d+[\.、]\s*\S+'},
    {'name': '书名号标题', 'rule': r'^【.+?】'},
    {'name': '卷X', 'rule': r'^卷[零一二三四五六七八九十百千万０-９\d]+'},
    {'name': '序章等', 'rule': r'^序章|^序言|^前言|^引子|^楔子|^尾声|^后记|^番外'},
    {'name': '保底匹配', 'rule': r'^.{0,20}(章|节|卷|篇|部|集|回)[^。，；：]*$'},
    // === 目录风格 ===
    {'name': '目录', 'rule': r'^[　\s]{0,4}(?:序章|楔子|正文(?=\s|$|[：:（(【\[]—\-·])|终章|后记|尾声|番外|第\s{0,4}[\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|集(?![合和])|部(?![分赛游])|篇(?!张))).{0,30}$'},
    {'name': '目录(匹配简介)', 'rule': r'^[　\s]{0,4}(?:(?:内容|文章)?简介|文案|前言|序章|楔子|正文(?=\s|$|[：:（(【\[]—\-·])|终章|后记|尾声|番外|第\s{0,4}[\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|集(?![合和])|部(?![分赛游])|回(?![合来事去])|场(?![和合比电是])|篇(?!张))).{0,30}$'},
    {'name': '目录(古典/轻小说)', 'rule': r'^[　\s]{0,4}(?:序章|楔子|正文(?=\s|$|[：:（(【\[]—\-·])|终章|后记|尾声|番外|第\s{0,4}[\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|集(?![合和])|部(?![分赛游])|回(?![合来事去])|场(?![和合比电是])|话|篇(?!张))).{0,30}$'},
    // === 数字分隔符 ===
    {'name': '数字分隔符标题', 'rule': r'^[ 　\t]{0,4}\d{1,5}[:：,.， 、_—\-].{1,30}$'},
    {'name': '大写数字分隔符', 'rule': r'^[ 　\t]{0,4}(?:序章|楔子|正文(?=\s|$|[：:（(【\[]—\-·])|终章|后记|尾声|番外|[零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}章?)[ 、_—\-].{1,30}$'},
    {'name': '数字混合分隔符', 'rule': r'^[ 　\t]{0,4}(?:序章|楔子|正文(?=\s|$|[：:（(【\[]—\-·])|终章|后记|尾声|番外|[零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}章?[ 、_—\-]|\d{1,5}章?[:：,.， 、_—\-]).{0,30}$'},
    // === 英文章节 ===
    {'name': '英文章节', 'rule': r'^[ 　\t]{0,4}(?:[Cc]hapter|[Ss]ection|[Pp]art|ＰＡＲＴ|[Nn][oO][.、]|[Ee]pisode)\s{0,4}\d{1,4}.{0,30}$'},
    // === 符号与特殊格式 ===
    {'name': '符号包裹章节', 'rule': r'^[　\s]{0,4}[【〔〖「『〈［\[](?:第|[Cc]hapter)[\d０-９零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,10}[章节].{0,20}$'},
    {'name': '卷章序号标题', 'rule': r'^[ \t　]{0,4}(?:(?:内容|文章)?简介|文案|前言|序章|楔子|正文(?=\s|$|[：:（(【\[]—\-·])|终章|后记|尾声|番外|[卷章][\d０-９零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8})[ 　]{0,4}.{0,30}$'},
    {'name': '书名括号序号', 'rule': r'^[一-龥]{1,20}[ 　\t]{0,4}[(（][\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}[)）][ 　\t]{0,4}$'},
    {'name': '等号分隔标题', 'rule': r'^={3,6}.{1,40}?={1,6}$'},
    {'name': '字数分割分节', 'rule': r'^[ 　\t]{0,4}(?:.{0,15}分[页节章段]阅读[-_ ]|第\s{0,4}[\d０-９零一二两三四五六七八九十百千万]{1,6}\s{0,4}[页节]).{0,30}$'},
    // === 通用规则（兜底） ===
    {'name': '通用规则', 'rule': r'^.{0,6}(?:[引楔]子|正文(?=\s|$|[：:（(【\[]—\-·])|[引序前]言|[序终]章|扉页|[上中下][部篇卷]|卷首语|后记|尾声|番外|={2,4}|第\s{0,4}[\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|页[、 　]|集(?![合和])|部(?![分是门落])|篇(?!张))).{0,40}$|^.{0,6}[\d０-９零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟a-z]{1,8}[、. 　].{0,20}$'},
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
  /// [rule] 是规则的正则表达式内容，如果为空则尝试从现有记录中获取
  Future<void> setActiveRule(String bookUrl, String name, {String? rule}) async {
    await _ensureTable();
    LogHelper.debug('[BookTocRuleDao] setActiveRule: name=$name, rule=$rule');

    // 先确保该书有规则记录，没有则复制内置规则
    final hasRules = await hasRulesForBook(bookUrl);
    if (!hasRules) {
      await copyBuiltinToBook(bookUrl);
    }
    await _db.customStatement(
      'UPDATE book_toc_rules SET is_enabled = 0 WHERE book_url = ?',
      [bookUrl],
    );
    final affected = await _db.customUpdate(
      'UPDATE book_toc_rules SET is_enabled = 1 WHERE book_url = ? AND name = ?',
      variables: [Variable.withString(bookUrl), Variable.withString(name)],
    );

    LogHelper.debug('[BookTocRuleDao] affected=$affected');

    // 如果规则名不在表中（被删除或自定义规则），插入一条新记录
    if (affected == 0) {
      await _db.customStatement(
        'INSERT OR IGNORE INTO book_toc_rules (book_url, name, rule, is_enabled) VALUES (?, ?, ?, 1)',
        [bookUrl, name, rule ?? ''],
      );
      LogHelper.debug('[BookTocRuleDao] 插入新规则: name=$name, rule=${rule ?? ""}');
    } else {
      // 如果规则已存在，但 rule 为空，更新 rule 字段
      if (rule != null && rule.isNotEmpty) {
        await _db.customStatement(
          'UPDATE book_toc_rules SET rule = ? WHERE book_url = ? AND name = ?',
          [rule, bookUrl, name],
        );
        LogHelper.debug('[BookTocRuleDao] 更新规则 rule: name=$name, rule=$rule');
      }
    }
  }

  Future<void> copyBuiltinToBook(String bookUrl) async {
    await _ensureTable();
    for (final rule in _builtinRules) {
      final isFallback = _fallbackRuleNames.contains(rule['name']);
      await _db.customStatement(
        'INSERT OR IGNORE INTO book_toc_rules (book_url, name, rule, is_enabled) VALUES (?, ?, ?, ?)',
        [bookUrl, rule['name'], rule['rule'], isFallback ? 0 : 1],
      );
    }
    LogHelper.debug('copied ${_builtinRules.length} builtin rules to $bookUrl (${_fallbackRuleNames.length} fallback disabled)');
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
