import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/database/app_database.dart';
import '../utils/logger.dart';
import 'package:file_picker/file_picker.dart';

/// 备份/恢复/清空数据服务。
///
/// 备份文件格式（1.0.60+156 起）：
/// `{"version": <导出时 schemaVersion>, "exported_at": <毫秒>, "data": {表名: [行], ..., "settings": {...}}}`
///
/// 1.0.59 及之前导出的是扁平结构（表名直接作为顶层键，无 version/data 包装），
/// 恢复端同时接受两种格式；历史上从未存在过其他包装结构。
class BackupService {
  /// 纳入备份的用户数据表。含两张手写 SQL 建的表（book_toc_rules、
  /// book_group_relations，见 app_database.dart 的 `_createBookTocRulesTable`），
  /// 它们没有 Drift 表类，但同样存用户数据。
  /// 注意：HttpTTS 表的 Drift 生成表名是 http_t_t_s（不是 http_tts）。
  static const List<String> backupTables = [
    'books',
    'book_groups',
    'book_group_relations',
    'book_sources',
    'bookmarks',
    'replace_rules',
    'read_records',
    'txt_toc_rules',
    'book_toc_rules',
    'http_t_t_s',
    'rss_sources',
    'rss_stars',
    'dict_rules',
    'rule_subs',
    'servers',
    'keyboard_assists',
    'subscription_sources',
  ];

  /// 明确不备份的表。全部属于可重建或运行时数据：
  /// - chapters：目录可按 bookUrl 重新抓取（本地书由解析重建）；
  /// - caches：正文/目录缓存，由缓存机制管理；
  /// - cookies：站点会话，敏感且过期，失效后重新登录；
  /// - search_books / search_keywords：搜索结果与历史，运行时数据；
  /// - rss_articles / rss_read_records / subscription_articles：文章正文与阅读标记，
  ///   随源重新抓取（rss_stars 用户收藏已纳入备份）。
  static const List<String> excludedTables = [
    'chapters',
    'caches',
    'cookies',
    'search_books',
    'search_keywords',
    'rss_articles',
    'rss_read_records',
    'subscription_articles',
  ];

  /// 备份/清空都覆盖的 SharedPreferences 键：
  /// 前缀匹配的排版/阅读配置、TTS 配置、外观方案、单书配置
  /// （`book_cfg_<hash>_`）与书架偏好（`bookshelf_`），加独立开关。
  /// 设置持久化在全局 SharedPreferences，跨公共/私密资料库共享；
  /// 备份只保存键值（背景图等仅存路径引用，不打包文件本体）。
  static const List<String> _settingsKeyPrefixes = [
    'config_',
    'tts_',
    'app_visual_profile',
    'book_cfg_',
    'bookshelf_',
  ];
  static const List<String> _settingsExactKeys = [
    'night_mode',
    'use_global_config',
    'app_dark_mode',
  ];

  static bool _isSettingKey(String key) =>
      _settingsExactKeys.contains(key) ||
      _settingsKeyPrefixes.any(key.startsWith);

  /// 备份所有数据到用户选择的文件
  static Future<bool> backupData(AppDatabase db) async {
    try {
      // file_picker 12 起 saveFile 的 bytes 必填、且由它负责落盘，
      // 所以必须先收集数据再弹框——顺序和 8.x 相反。
      // 代价是点了备份到弹出对话框之间会等一段收集时间，用户取消则这份收集白做。
      final payload = {
        'version': db.schemaVersion,
        'exported_at': DateTime.now().millisecondsSinceEpoch,
        'data': await collectBackupData(db),
      };
      final bytes = utf8.encode(json.encode(payload, toEncodable: _toEncodable));

      final savedUri = await FilePicker.saveFile(
        dialogTitle: '选择备份保存位置',
        fileName: 'legado_backup_${DateTime.now().millisecondsSinceEpoch}.json',
        bytes: bytes,
        mimeType: 'application/json',
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (savedUri == null) return false;

      LogHelper.info('数据备份完成: ${savedUri.toFilePath()}');
      return true;
    } catch (e) {
      LogHelper.error('备份失败', error: e);
      rethrow;
    }
  }

  /// 收集备份数据（不含包装）。公开供测试直接调用。
  static Future<Map<String, dynamic>> collectBackupData(AppDatabase db) async {
    final data = <String, dynamic>{};
    for (final table in backupTables) {
      final rows = await db.customSelect('SELECT * FROM "$table"').get();
      data[table] = rows
          .map((r) => Map<String, dynamic>.from(r.data))
          .toList();
    }
    data['settings'] = await _collectSettings();
    return data;
  }

  static Future<Map<String, dynamic>> _collectSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final settings = <String, dynamic>{};
    for (final key in prefs.getKeys()) {
      if (!_isSettingKey(key)) continue;
      final value = prefs.get(key);
      if (value != null) settings[key] = value;
    }
    return settings;
  }

  /// 从用户选择的文件恢复数据
  static Future<String> restoreData(AppDatabase db) async {
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: '选择备份文件',
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (picked == null || picked.path == null) {
        return '已取消';
      }

      final file = File(picked.path!);
      final jsonStr = await file.readAsString();
      final parsed = json.decode(jsonStr);
      if (parsed is! Map<String, dynamic>) {
        return '无效的备份文件格式';
      }

      await restoreBackupData(db, parsed);

      LogHelper.info('数据恢复完成');
      return 'ok';
    } catch (e) {
      LogHelper.error('恢复失败', error: e);
      return '恢复失败: $e';
    }
  }

  /// 从解析后的 JSON map 恢复。接受两种格式：
  /// - 当前包装格式 `{version, data}`；
  /// - 1.0.59 及之前的历史扁平格式（表名直接在顶层）。
  /// 公开供测试直接调用。整个数据库写入在一个事务内，失败整体回滚。
  static Future<void> restoreBackupData(
    AppDatabase db,
    Map<String, dynamic> parsed,
  ) async {
    final data = _extractPayload(parsed);
    if (data == null) {
      throw const FormatException('无效的备份文件格式');
    }

    await db.transaction(() async {
      // 覆盖语义：先清空与备份范围一致的表（与界面文案一致），
      // 再按备份内容恢复。无外键约束，顺序无关，先删后插避免残留。
      for (final table in backupTables) {
        await db.customStatement('DELETE FROM "$table"');
      }
      for (final table in backupTables) {
        final rows = data[table];
        if (rows == null) continue;
        if (rows is! List) {
          throw FormatException('备份中表 "$table" 的内容不是列表');
        }
        final validCols = await _tableColumns(db, table);
        for (final row in rows) {
          if (row is! Map) {
            throw FormatException('备份中表 "$table" 存在非对象行');
          }
          await _insertRow(
            db,
            table,
            Map<String, dynamic>.from(row),
            validCols,
          );
        }
      }
      // 旧格式备份（无 is_system 列）恢复后，系统分组会被写成默认值 0；
      // 这里统一重置，保证系统分组标记始终正确。
      await db.customStatement(
        'UPDATE book_groups SET is_system = 1 '
        'WHERE group_id IN (-1, -2, -3, -4, -5, -11)',
      );
    });

    // 设置不在数据库事务范围内，放在数据恢复成功之后执行。
    await _restoreSettings(data['settings']);
  }

  /// 判别备份格式并取出数据负载。
  /// 包装格式必须至少含一个备份表键——完全不含表键的内容不是有效快照，
  /// 拒绝它以避免"只备份了部分表"的文件清空其余表。
  static Map<String, dynamic>? _extractPayload(Map<String, dynamic> parsed) {
    final wrapped = parsed['data'];
    if (wrapped is Map<String, dynamic>) {
      if (wrapped.keys.any(backupTables.contains)) return wrapped;
      return null;
    }
    // 历史扁平格式：顶层直接是表名键（version/data 键均缺失或不成对）。
    if (parsed.keys.any(backupTables.contains)) return parsed;
    return null;
  }

  /// 当前表的实际列名集合（来自 sqlite master，与 schema 保持同步，
  /// 恢复时只写入交集列——数据库新增列走默认值，删除的列被忽略）。
  static Future<Set<String>> _tableColumns(AppDatabase db, String table) async {
    final info = await db.customSelect('PRAGMA table_info("$table")').get();
    return info.map((r) => r.data['name'] as String).toSet();
  }

  static Future<void> _insertRow(
    AppDatabase db,
    String table,
    Map<String, dynamic> row,
    Set<String> validCols,
  ) async {
    final cols = row.keys.where(validCols.contains).toList()..sort();
    if (cols.isEmpty) return;
    final colSql = cols.map((c) => '"$c"').join(', ');
    final placeholders = List.filled(cols.length, '?').join(', ');
    final values = cols.map((c) => row[c]).toList();
    await db.customStatement(
      'INSERT OR REPLACE INTO "$table" ($colSql) VALUES ($placeholders)',
      values,
    );
  }

  static Future<void> _restoreSettings(dynamic settings) async {
    if (settings is! Map) return;
    final prefs = await SharedPreferences.getInstance();
    for (final entry in settings.entries) {
      final key = entry.key.toString();
      if (!_isSettingKey(key)) continue;
      final value = entry.value;
      if (value is bool) {
        await prefs.setBool(key, value);
      } else if (value is int) {
        await prefs.setInt(key, value);
      } else if (value is num) {
        await prefs.setDouble(key, value.toDouble());
      } else if (value is String) {
        await prefs.setString(key, value);
      } else if (value is List) {
        // 字符串列表（如 config_bg_image_presets）。JSON 反序列化得到
        // List<dynamic>，逐项转成 String 后写入；空列表同样覆盖。
        await prefs.setStringList(
          key,
          value.map((item) => item.toString()).toList(),
        );
      }
    }
  }

  /// 清空所有数据：数据库全部 25 张表（备份范围 + 明确排除的可重建表）
  /// 以及已知的设置键。
  static Future<void> clearAllData(AppDatabase db) async {
    try {
      final allTables = [...backupTables, ...excludedTables];
      for (final table in allTables) {
        await db.customStatement('DELETE FROM "$table"');
      }

      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs.getKeys().where(_isSettingKey).toList()) {
        await prefs.remove(key);
      }

      LogHelper.info('所有数据已清空');
    } catch (e) {
      LogHelper.error('清空数据失败', error: e);
      rethrow;
    }
  }

  /// JSON 编码辅助（处理特殊类型）
  static dynamic _toEncodable(dynamic object) {
    return object.toString();
  }
}
