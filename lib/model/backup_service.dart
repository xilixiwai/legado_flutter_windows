import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/database/app_database.dart';
import '../utils/logger.dart';
import 'package:file_picker/file_picker.dart';

/// 备份/恢复/清空数据服务
class BackupService {
  /// 备份所有数据到用户选择的文件
  static Future<bool> backupData(AppDatabase db) async {
    try {
      // file_picker 12 起 saveFile 的 bytes 必填、且由它负责落盘，
      // 所以必须先收集数据再弹框——顺序和 8.x 相反。
      // 代价是点了备份到弹出对话框之间会等一段收集时间，用户取消则这份收集白做。
      final data = await _collectAllData(db);
      final bytes = utf8.encode(json.encode(data, toEncodable: _toEncodable));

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
      final data = json.decode(jsonStr) as Map<String, dynamic>;

      if (data['version'] == null || data['data'] == null) {
        return '无效的备份文件格式';
      }

      await _restoreAllData(db, data['data'] as Map<String, dynamic>);

      LogHelper.info('数据恢复完成');
      return 'ok';
    } catch (e) {
      LogHelper.error('恢复失败', error: e);
      return '恢复失败: $e';
    }
  }

  /// 清空所有数据
  static Future<void> clearAllData(AppDatabase db) async {
    try {
      await db.customStatement('DELETE FROM bookmarks');
      await db.customStatement('DELETE FROM read_records');
      await db.customStatement('DELETE FROM chapters');
      await db.customStatement('DELETE FROM replace_rules');
      await db.customStatement('DELETE FROM txt_toc_rules');
      await db.customStatement('DELETE FROM book_toc_rules');
      await db.customStatement('DELETE FROM books');
      await db.customStatement('DELETE FROM book_groups');

      final prefs = await SharedPreferences.getInstance();
      final keys = [
        'night_mode',
        'use_global_config',
        'config_font_size',
        'config_line_height',
        'config_paragraph_spacing',
        'config_letter_spacing',
        'config_enable_justify',
        'config_enable_indent',
        'config_padding_h',
        'config_padding_v',
        'config_bg_image_path',
        'tts_offline_hq_model_path',
        'tts_offline_hq_sid',
      ];
      for (final key in keys) {
        await prefs.remove(key);
      }

      LogHelper.info('所有数据已清空');
    } catch (e) {
      LogHelper.error('清空数据失败', error: e);
      rethrow;
    }
  }

  /// 收集所有数据
  static Future<Map<String, dynamic>> _collectAllData(AppDatabase db) async {
    final data = <String, dynamic>{};

    // 书籍
    final books = await db.customSelect('SELECT * FROM books').get();
    data['books'] = books
        .map((r) => Map<String, dynamic>.from(r.data))
        .toList();

    // 书签
    final bookmarks = await db.customSelect('SELECT * FROM bookmarks').get();
    data['bookmarks'] = bookmarks
        .map((r) => Map<String, dynamic>.from(r.data))
        .toList();

    // 替换规则
    final replaceRules = await db
        .customSelect('SELECT * FROM replace_rules')
        .get();
    data['replace_rules'] = replaceRules
        .map((r) => Map<String, dynamic>.from(r.data))
        .toList();

    // 阅读记录
    final readRecords = await db
        .customSelect('SELECT * FROM read_records')
        .get();
    data['read_records'] = readRecords
        .map((r) => Map<String, dynamic>.from(r.data))
        .toList();

    // TXT 目录规则
    final txtTocRules = await db
        .customSelect('SELECT * FROM txt_toc_rules')
        .get();
    data['txt_toc_rules'] = txtTocRules
        .map((r) => Map<String, dynamic>.from(r.data))
        .toList();

    // 书籍目录规则
    final bookTocRules = await db
        .customSelect('SELECT * FROM book_toc_rules')
        .get();
    data['book_toc_rules'] = bookTocRules
        .map((r) => Map<String, dynamic>.from(r.data))
        .toList();

    // 设置 (SharedPreferences)
    final prefs = await SharedPreferences.getInstance();
    final settings = <String, dynamic>{};
    const settingKeys = [
      'night_mode',
      'use_global_config',
      'config_font_size',
      'config_line_height',
      'config_paragraph_spacing',
      'config_letter_spacing',
      'config_enable_justify',
      'config_enable_indent',
      'config_padding_h',
      'config_padding_v',
      'config_bg_image_path',
      'tts_offline_hq_model_path',
      'tts_offline_hq_sid',
    ];
    for (final key in settingKeys) {
      final value = prefs.get(key);
      if (value != null) settings[key] = value;
    }
    data['settings'] = settings;

    // 书籍分组
    final groups = await db.customSelect('SELECT * FROM book_groups').get();
    data['book_groups'] = groups
        .map((r) => Map<String, dynamic>.from(r.data))
        .toList();

    return data;
  }

  /// 恢复所有数据
  static Future<void> _restoreAllData(
    AppDatabase db,
    Map<String, dynamic> data,
  ) async {
    // 1. 书籍分组
    if (data['book_groups'] is List) {
      for (final row in data['book_groups']) {
        await db.customStatement(
          'INSERT OR REPLACE INTO book_groups (group_id, group_name, "show", "order", cover, variable, book_sort, book_order) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
          [
            row['group_id'],
            row['group_name'],
            row['show'] ?? 1,
            row['order'] ?? 0,
            row['cover'],
            row['variable'],
            row['book_sort'],
            row['book_order'],
          ],
        );
      }
    }

    // 2. 书籍
    if (data['books'] is List) {
      for (final row in data['books']) {
        final cols = [
          'book_url',
          'toc_url',
          'origin',
          'origin_name',
          'name',
          'author',
          'kind',
          'custom_tag',
          'cover_url',
          'custom_cover_url',
          'intro',
          'custom_intro',
          'charset',
          'type',
          '"group"',
          'latest_chapter_title',
          'latest_chapter_time',
          'last_check_time',
          'last_check_count',
          'total_chapter_num',
          'dur_chapter_title',
          'dur_chapter_index',
          'dur_chapter_pos',
          'dur_chapter_time',
          'word_count',
          'can_update',
          '"order"',
          'origin_order',
          'variable',
          'read_config',
          'sync_time',
        ];
        final placeholders = cols.map((_) => '?').join(', ');
        final values = cols.map((c) => row[c.replaceAll('"', '')]).toList();
        await db.customStatement(
          'INSERT OR REPLACE INTO books (${cols.join(', ')}) VALUES ($placeholders)',
          values,
        );
      }
    }

    // 3. 书签
    if (data['bookmarks'] is List) {
      await db.customStatement('DELETE FROM bookmarks');
      for (final row in data['bookmarks']) {
        await db.customStatement(
          'INSERT INTO bookmarks (book_url, book_name, chapter_name, chapter_url, book_author, page_index, page_pos, content, "time", variable) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            row['book_url'],
            row['book_name'] ?? '',
            row['chapter_name'] ?? '',
            row['chapter_url'] ?? '',
            row['book_author'] ?? '',
            row['page_index'] ?? 0,
            row['page_pos'],
            row['content'],
            row['time'] ?? 0,
            row['variable'],
          ],
        );
      }
    }

    // 4. 替换规则
    if (data['replace_rules'] is List) {
      await db.customStatement('DELETE FROM replace_rules');
      for (final row in data['replace_rules']) {
        await db.customStatement(
          'INSERT INTO replace_rules (is_enabled, name, "group", pattern, replacement, is_regex, ignore_case, book_source_url, scope, scope_title, scope_content, exclude_scope, timeout_millisecond, "order", scope_type) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            row['is_enabled'] ?? 1,
            row['name'] ?? '',
            row['group'],
            row['pattern'] ?? '',
            row['replacement'] ?? '',
            row['is_regex'] ?? 0,
            row['ignore_case'] ?? 1,
            row['book_source_url'] ?? '',
            row['scope'],
            row['scope_title'] ?? 0,
            row['scope_content'] ?? 1,
            row['exclude_scope'],
            row['timeout_millisecond'] ?? 3000,
            row['order'] ?? 0,
            row['scope_type'],
          ],
        );
      }
    }

    // 5. 阅读记录
    if (data['read_records'] is List) {
      await db.customStatement('DELETE FROM read_records');
      for (final row in data['read_records']) {
        await db.customStatement(
          'INSERT INTO read_records (book_url, read_time, read_chapter, read_page) VALUES (?, ?, ?, ?)',
          [
            row['book_url'],
            row['read_time'] ?? 0,
            row['read_chapter'] ?? 0,
            row['read_page'] ?? 0,
          ],
        );
      }
    }

    // 6. TXT 目录规则
    if (data['txt_toc_rules'] is List) {
      await db.customStatement('DELETE FROM txt_toc_rules');
      for (final row in data['txt_toc_rules']) {
        await db.customStatement(
          'INSERT INTO txt_toc_rules (name, rule, is_enabled, scope) VALUES (?, ?, ?, ?)',
          [row['name'], row['rule'], row['is_enabled'] ?? 1, row['scope']],
        );
      }
    }

    // 7. 书籍目录规则
    if (data['book_toc_rules'] is List) {
      await db.customStatement('DELETE FROM book_toc_rules');
      for (final row in data['book_toc_rules']) {
        await db.customStatement(
          'INSERT INTO book_toc_rules (book_url, name, rule, is_enabled) VALUES (?, ?, ?, ?)',
          [row['book_url'], row['name'], row['rule'], row['is_enabled'] ?? 1],
        );
      }
    }

    // 8. 设置
    if (data['settings'] is Map) {
      final prefs = await SharedPreferences.getInstance();
      for (final entry in (data['settings'] as Map<String, dynamic>).entries) {
        final value = entry.value;
        if (value is bool) {
          await prefs.setBool(entry.key, value);
        } else if (value is num) {
          await prefs.setDouble(entry.key, value.toDouble());
        } else if (value is String) {
          await prefs.setString(entry.key, value);
        }
      }
    }
  }

  /// JSON 编码辅助（处理特殊类型）
  static dynamic _toEncodable(dynamic object) {
    return object.toString();
  }
}
