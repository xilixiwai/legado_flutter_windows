import 'dart:convert';
import 'package:json_path/json_path.dart';
import 'rule_analyzer.dart';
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
        // 标准 JSON 解析失败，尝试 Dart 修复
        LogHelper.debug('[JSONPath] 标准 JSON 解析失败，尝试修复 JS 对象格式');
        try {
          final fixed = _fixJsObjectLiteral(json);
          final decoded = jsonDecode(fixed);
          if (decoded is Map<String, dynamic>) {
            LogHelper.debug('[JSONPath] JS 对象格式修复成功');
            return decoded;
          }
          if (decoded is List) {
            return {'_root': decoded};
          }
          return {'_root': decoded};
        } catch (e2) {
          LogHelper.debug('[JSONPath] JS 对象格式修复失败: $e2');
        }
        return {};
      }
    }
    return {'_root': json};
  }

  /// 修复 JavaScript 对象字面量为标准 JSON
  static String _fixJsObjectLiteral(String input) {
    // 1. 处理空值：: , → : null,
    var result = input.replaceAll(RegExp(r':\s*,'), ': null,');

    // 2. 处理末尾空值：: } → : null}
    result = result.replaceAll(RegExp(r':\s*\}'), ': null}');

    // 3. 给未加引号的键名添加双引号
    result = result.replaceAllMapped(
      RegExp(r'(?<=[{,]\s*)(\w+)\s*(?=:)'),
      (match) => '"${match.group(1)}"',
    );

    // 4. 处理带引号的字符串值（可能包含未转义的引号）
    // 匹配模式：冒号后跟着引号开头的值，直到遇到逗号或结尾
    result = result.replaceAllMapped(
      RegExp(r':\s*"([^"]*(?:"[^,}][^"]*)*)"'),
      (match) {
        var value = match.group(1) ?? '';
        // 转义控制字符
        value = value
            .replaceAll('\\', '\\\\')
            .replaceAll('\n', '\\n')
            .replaceAll('\r', '\\r')
            .replaceAll('\t', '\\t')
            .replaceAll('"', '\\"');
        return ': "$value"';
      },
    );

    // 5. 给未加引号的字符串值添加双引号
    result = result.replaceAllMapped(
      RegExp(r':\s*([^,}\]\n"][^,}\]\n]*)\s*(?=[,}\]])'),
      (match) {
        var value = match.group(1)!.trim();
        if (value.isEmpty ||
            value.startsWith('"') ||
            value.startsWith('[') ||
            value.startsWith('{') ||
            _isNumeric(value) ||
            value == 'true' ||
            value == 'false' ||
            value == 'null') {
          return ': $value';
        }
        value = value
            .replaceAll('\\', '\\\\')
            .replaceAll('\n', '\\n')
            .replaceAll('\r', '\\r')
            .replaceAll('\t', '\\t')
            .replaceAll('"', '\\"');
        return ': "$value"';
      },
    );

    return result;
  }

  /// 检查字符串是否为数字
  static bool _isNumeric(String s) {
    if (s.isEmpty) return false;
    return double.tryParse(s) != null || int.tryParse(s) != null;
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
