import 'dart:convert';
import 'package:json_path/json_path.dart';
import 'rule_analyzer.dart';
import 'js_object_parser.dart';
import '../utils/logger.dart';

class AnalyzeByJSonPath {
  late final Map<String, dynamic> _data;
  final String? _rawString; // 保存原始字符串，用于重试

  AnalyzeByJSonPath(dynamic json) : _rawString = json is String ? json : null {
    _data = _parseJson(json);
  }

  static Map<String, dynamic> _parseJson(dynamic json) {
    if (json is Map<String, dynamic>) {
      return json;
    }
    if (json is String) {
      // 尝试标准 JSON 解析
      try {
        final decoded = jsonDecode(json);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        if (decoded is List) {
          return {'_root': decoded};
        }
        return {'_root': decoded};
      } catch (e) {
        // 标准 JSON 解析失败，使用 JS 对象字面量解析器
        LogHelper.debug('[JSONPath] 标准 JSON 解析失败，使用 JS 对象解析器');
        try {
          final decoded = JsObjectParser.parse(json);
          if (decoded is Map<String, dynamic>) {
            LogHelper.debug('[JSONPath] JS 对象解析成功, keys: ${decoded.keys.take(5).toList()}');
            return decoded;
          }
          if (decoded is List) {
            return {'_root': decoded};
          }
          return {'_root': decoded};
        } catch (e2) {
          LogHelper.debug('[JSONPath] JS 对象解析失败: $e2');
        }
        return {};
      }
    }
    return {'_root': json};
  }

  String? getString(String rule) {
    if (rule.isEmpty) return null;

    final ruleAnalyzes = RuleAnalyzer(rule, code: true);
    final rules = ruleAnalyzes.splitRule(['&&', '||']);

    if (rules.length == 1) {
      ruleAnalyzes.reSetPos();
      final result = ruleAnalyzes.innerRule(
        inner: '{\$.',
        replacer: (r) => getString(r),
      );

      if (result.isEmpty) {
        return _readString(rule);
      }
      return result;
    } else {
      final textList = <String>[];
      for (final rl in rules) {
        final temp = getString(rl);
        if (temp != null && temp.isNotEmpty) {
          textList.add(temp);
          if (ruleAnalyzes.elementsType == '||') {
            break;
          }
        }
      }
      return textList.join('\n');
    }
  }

  List<String> getStringList(String rule) {
    final result = <String>[];
    if (rule.isEmpty) return result;

    LogHelper.debug('[JSONPath] getStringList 规则: $rule');

    final ruleAnalyzes = RuleAnalyzer(rule, code: true);
    final rules = ruleAnalyzes.splitRule(['&&', '||', '%%']);

    LogHelper.debug('[JSONPath] splitRule 结果: ${rules.length} 条规则');

    if (rules.length == 1) {
      ruleAnalyzes.reSetPos();
      final st = ruleAnalyzes.innerRule(
        inner: '{\$.',
        replacer: (r) => getString(r),
      );

      LogHelper.debug('[JSONPath] innerRule 结果: "${st.isEmpty ? "空" : st}"');

      if (st.isEmpty) {
        final values = _readValues(rule);
        LogHelper.debug('[JSONPath] _readValues 结果: ${values.length} 个');
        result.addAll(values);
      } else {
        result.add(st);
      }
      return result;
    } else {
      final results = <List<String>>[];
      for (final rl in rules) {
        final temp = getStringList(rl);
        if (temp.isNotEmpty) {
          results.add(temp);
          if (ruleAnalyzes.elementsType == '||') {
            break;
          }
        }
      }

      if (results.isNotEmpty) {
        if (ruleAnalyzes.elementsType == '%%') {
          final maxLength = results.map((r) => r.length).reduce((a, b) => a > b ? a : b);
          for (var i = 0; i < maxLength; i++) {
            for (final temp in results) {
              if (i < temp.length) {
                result.add(temp[i]);
              }
            }
          }
        } else {
          for (final temp in results) {
            result.addAll(temp);
          }
        }
      }
      return result;
    }
  }

  dynamic getObject(String rule) {
    return _readRaw(rule);
  }

  List<dynamic> getList(String rule) {
    final result = <dynamic>[];
    if (rule.isEmpty) return result;

    final ruleAnalyzes = RuleAnalyzer(rule, code: true);
    final rules = ruleAnalyzes.splitRule(['&&', '||', '%%']);

    if (rules.length == 1) {
      try {
        final raw = _readRaw(rules[0]);
        if (raw is List) {
          return List<dynamic>.from(raw);
        }
        return [raw];
      } catch (e) {
        return result;
      }
    } else {
      final results = <List<dynamic>>[];
      for (final rl in rules) {
        final temp = getList(rl);
        if (temp.isNotEmpty) {
          results.add(temp);
          if (ruleAnalyzes.elementsType == '||') {
            break;
          }
        }
      }

      if (results.isNotEmpty) {
        if (ruleAnalyzes.elementsType == '%%') {
          final maxLength = results.map((r) => r.length).reduce((a, b) => a > b ? a : b);
          for (var i = 0; i < maxLength; i++) {
            for (final temp in results) {
              if (i < temp.length) {
                result.add(temp[i]);
              }
            }
          }
        } else {
          for (final temp in results) {
            result.addAll(temp);
          }
        }
      }
      return result;
    }
  }

  String _readString(String path) {
    try {
      final jsonPath = JsonPath(path);
      var matches = jsonPath.read(_data);

      // 如果没有匹配，且数据是空的，尝试用原始字符串直接解析
      if (matches.isEmpty && _data.isEmpty && _rawString != null) {
        try {
          matches = jsonPath.read(_rawString);
        } catch (_) {}
      }

      if (matches.isEmpty) return '';
      return matches.map((m) => m.value?.toString() ?? '').join('\n');
    } catch (e) {
      return '';
    }
  }

  List<String> _readValues(String path) {
    try {
      LogHelper.debug('[JSONPath] _readValues 路径: $path');
      LogHelper.debug('[JSONPath] _readValues 数据类型: ${_data.runtimeType}');

      final jsonPath = JsonPath(path);

      // 尝试直接读取已解析的数据
      var matches = jsonPath.read(_data);
      LogHelper.debug('[JSONPath] _readValues 匹配数量: ${matches.length}');

      // 如果没有匹配，尝试自动检测常见字段名
      if (matches.isEmpty) {
        final autoField = _autoDetectField(path, _data);
        if (autoField != null) {
          LogHelper.debug('[JSONPath] 自动检测到字段: $autoField');
          final newPath = path.replaceFirst(RegExp(r'\$\.\w+'), '\$.$autoField');
          LogHelper.debug('[JSONPath] 使用新路径: $newPath');
          try {
            final newJsonPath = JsonPath(newPath);
            matches = newJsonPath.read(_data);
            LogHelper.debug('[JSONPath] 自动检测匹配数量: ${matches.length}');
          } catch (e) {
            LogHelper.debug('[JSONPath] 自动检测解析失败: $e');
          }
        }
      }

      // 如果没有匹配，且数据是空的，尝试用原始字符串直接解析
      if (matches.isEmpty && _data.isEmpty && _rawString != null) {
        LogHelper.debug('[JSONPath] 数据为空，尝试用原始字符串直接解析');
        try {
          matches = jsonPath.read(_rawString);
          LogHelper.debug('[JSONPath] 原始字符串解析匹配数量: ${matches.length}');
        } catch (e) {
          LogHelper.debug('[JSONPath] 原始字符串解析也失败: $e');
        }
      }

      return matches.map((m) => m.value?.toString() ?? '').toList();
    } catch (e) {
      LogHelper.debug('[JSONPath] 解析失败: $path, 错误: $e');
      return [];
    }
  }

  /// 自动检测常见字段名（当配置的字段不存在时）
  String? _autoDetectField(String path, Map<String, dynamic> data) {
    // 从路径中提取字段名，例如 $.rows[*] -> rows
    final match = RegExp(r'\$\.\s*(\w+)').firstMatch(path);
    if (match == null) return null;

    final configuredField = match.group(1);

    // 如果配置的字段已存在，不需要自动检测
    if (data.containsKey(configuredField)) return null;

    // 常见的列表字段名
    const commonFields = ['data', 'rows', 'list', 'items', 'result', 'content', 'records'];

    for (final field in commonFields) {
      if (data.containsKey(field) && data[field] is List) {
        return field;
      }
    }

    return null;
  }

  dynamic _readRaw(String path) {
    try {
      final jsonPath = JsonPath(path);
      var matches = jsonPath.read(_data);

      // 如果没有匹配，且数据是空的，尝试用原始字符串直接解析
      if (matches.isEmpty && _data.isEmpty && _rawString != null) {
        try {
          matches = jsonPath.read(_rawString);
        } catch (_) {}
      }

      if (matches.isEmpty) return null;
      if (matches.length == 1) return matches.first.value;
      return matches.map((m) => m.value).toList();
    } catch (e) {
      return null;
    }
  }
}
