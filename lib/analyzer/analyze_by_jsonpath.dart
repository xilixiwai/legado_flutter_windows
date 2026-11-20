import 'dart:convert';
import 'package:json_path/json_path.dart';
import 'rule_analyzer.dart';
import 'js_object_parser.dart';
import '../utils/logger.dart';

class AnalyzeByJSonPath {
  late final dynamic _root;
  // Keep the old explicit $._root alias without changing the actual JSON root.
  late final Map<String, dynamic> _data;
  final String? _rawString; // 保存原始字符串，用于重试

  AnalyzeByJSonPath(dynamic json) : _rawString = json is String ? json : null {
    final parsed = _parseJson(json);
    _root = parsed;
    _data = parsed is Map<String, dynamic> ? parsed : {'_root': parsed};
    // 调试：打印JSON结构
    if (_data.isNotEmpty) {
      LogHelper.debug(
        '[JSONPath] JSON解析成功, 顶层keys: ${_data.keys.take(10).toList()}',
      );
      // 检查是否有嵌套的data字段
      if (_data.containsKey('data') && _data['data'] is Map) {
        final dataMap = _data['data'] as Map;
        LogHelper.debug(
          '[JSONPath] data字段keys: ${dataMap.keys.take(10).toList()}',
        );
      }
    }
  }

  static dynamic _parseJson(dynamic json) {
    if (json is Map<String, dynamic>) {
      return json;
    }
    if (json is String) {
      // 尝试标准 JSON 解析
      try {
        return jsonDecode(json);
      } catch (e) {
        // 标准 JSON 解析失败，使用 JS 对象字面量解析器
        LogHelper.debug('[JSONPath] 标准 JSON 解析失败: $e');
        // 打印错误位置附近的内容
        if (e is FormatException) {
          final pos = e.offset ?? 0;
          final start = (pos - 50).clamp(0, json.length);
          final end = (pos + 50).clamp(0, json.length);
          LogHelper.debug(
            '[JSONPath] 错误位置 $pos 附近: "${json.substring(start, end)}"',
          );
        }
        try {
          final decoded = JsObjectParser.parse(json);
          if (decoded is Map<String, dynamic>) {
            LogHelper.debug(
              '[JSONPath] JS 对象解析成功, keys: ${decoded.keys.take(5).toList()}',
            );
            return decoded;
          }
          return decoded;
        } catch (e2) {
          LogHelper.debug('[JSONPath] JS 对象解析失败: $e2');
        }
        return {};
      }
    }
    return json;
  }

  dynamic _queryRoot(String path) {
    if (_root is! Map &&
        (path == r'$._root' ||
            path.startsWith(r'$._root[') ||
            path.startsWith(r'$._root.'))) {
      return _data;
    }
    return _root;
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
          final maxLength = results
              .map((r) => r.length)
              .reduce((a, b) => a > b ? a : b);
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
        if (raw == null) return result;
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
          final maxLength = results
              .map((r) => r.length)
              .reduce((a, b) => a > b ? a : b);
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
      var matches = jsonPath.read(_queryRoot(path));

      // 如果没有匹配，且数据是空的，尝试用原始字符串直接解析
      if (matches.isEmpty && _data.isEmpty && _rawString != null) {
        try {
          matches = jsonPath.read(_rawString);
        } catch (_) {}
      }

      return _stringValues(matches, path).join('\n');
    } catch (e) {
      return '';
    }
  }

  List<String> _readValues(String path) {
    try {
      LogHelper.debug('[JSONPath] _readValues 路径: $path');
      LogHelper.debug('[JSONPath] _readValues 数据类型: ${_data.runtimeType}');

      final jsonPath = JsonPath(path);
      var effectivePath = path;

      // 尝试直接读取已解析的数据
      Iterable<JsonPathMatch> matches = [];
      try {
        matches = jsonPath.read(_queryRoot(path));
      } catch (e) {
        LogHelper.debug('[JSONPath] 直接读取失败: $e');
      }
      LogHelper.debug('[JSONPath] _readValues 匹配数量: ${matches.length}');

      // 调试：如果匹配失败，打印数据结构
      if (matches.isEmpty) {
        LogHelper.debug('[JSONPath] 数据keys: ${_data.keys.toList()}');
        // 检查常见的嵌套结构
        for (final key in _data.keys) {
          final value = _data[key];
          if (value is Map) {
            LogHelper.debug(
              '[JSONPath] $key 是Map, keys: ${value.keys.take(5).toList()}',
            );
          } else if (value is List) {
            LogHelper.debug('[JSONPath] $key 是List, 长度: ${value.length}');
          }
        }
      }

      // 如果没有匹配，尝试自动检测嵌套路径
      if (matches.isEmpty) {
        final detectedPath = _autoDetectPath(path, _data);
        if (detectedPath != null && detectedPath != path) {
          LogHelper.debug('[JSONPath] 自动检测路径: $path -> $detectedPath');
          try {
            final newJsonPath = JsonPath(detectedPath);
            matches = newJsonPath.read(_queryRoot(detectedPath));
            effectivePath = detectedPath;
            LogHelper.debug('[JSONPath] 自动检测匹配数量: ${matches.length}');
          } catch (e) {
            LogHelper.debug('[JSONPath] 自动检测解析失败: $e');
          }
        }
      }

      // 如果还是没有匹配，尝试字段别名映射
      if (matches.isEmpty) {
        final aliasPath = _getFieldAlias(path, _data);
        if (aliasPath != null && aliasPath != path) {
          LogHelper.debug('[JSONPath] 字段别名: $path -> $aliasPath');
          try {
            final aliasJsonPath = JsonPath(aliasPath);
            matches = aliasJsonPath.read(_queryRoot(aliasPath));
            effectivePath = aliasPath;
            LogHelper.debug('[JSONPath] 别名匹配数量: ${matches.length}');
          } catch (e) {
            LogHelper.debug('[JSONPath] 别名解析失败: $e');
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

      return _stringValues(matches, effectivePath);
    } catch (e) {
      LogHelper.debug('[JSONPath] 解析失败: $path, 错误: $e');
      return [];
    }
  }

  /// Jayway returns a selected array directly for a definite path, but a
  /// result-list wrapper for wildcard/filter/recursive paths. A single match
  /// alone cannot distinguish those cases: `$..names` must keep nested arrays.
  static List<String> _stringValues(
    Iterable<JsonPathMatch> matches,
    String path,
  ) {
    final values = matches.map((match) => match.value).toList();
    // Android's ctx.read<Any> rejects a direct null; its catch returns empty.
    // Null inside a selected List is instead stringified per item as "null".
    if (_isDefinitePath(path) && values.length == 1 && values.single == null) {
      return [];
    }
    final Iterable<dynamic> entries =
        _isDefinitePath(path) && values.length == 1 && values.single is List
        ? values.single as List
        : values;
    return entries.map((value) {
      // json-smart arrays/maps stringify as JSON, not Dart's [A, B]/{key: A}.
      if (value is List || value is Map) return jsonEncode(value);
      return value.toString();
    }).toList();
  }

  static bool _isDefinitePath(String path) {
    String? quote;
    var escaped = false;
    for (var i = 0; i < path.length; i++) {
      final char = path[i];
      if (quote != null) {
        if (escaped) {
          escaped = false;
        } else if (char == r'\') {
          escaped = true;
        } else if (char == quote) {
          quote = null;
        }
        continue;
      }
      if (char == '"' || char == "'") {
        quote = char;
      } else if (char == '*' ||
          char == '?' ||
          char == ',' ||
          char == ':' ||
          (char == '.' && i + 1 < path.length && path[i + 1] == '.')) {
        return false;
      }
    }
    return true;
  }

  /// 自动检测路径（当配置的路径不存在时）
  /// 支持嵌套对象和数组字段
  String? _autoDetectPath(String path, Map<String, dynamic> data) {
    // 从路径中提取第一个字段名，例如 $.resourceName -> resourceName
    final match = RegExp(r'\$\.\s*(\w+)').firstMatch(path);
    if (match == null) return null;

    final configuredField = match.group(1)!;

    // 如果配置的字段已存在，不需要自动检测
    if (data.containsKey(configuredField)) return null;

    LogHelper.debug('[JSONPath] 自动检测路径: $path, 目标字段: $configuredField');
    LogHelper.debug('[JSONPath] 当前数据keys: ${data.keys.toList()}');

    // 常见的容器字段名（可能是嵌套的数据结构）
    const containerFields = ['data', 'result', 'content', 'response', 'body'];

    for (final container in containerFields) {
      if (!data.containsKey(container)) continue;

      final containerValue = data[container];
      LogHelper.debug(
        '[JSONPath] 检查容器: $container, 类型: ${containerValue.runtimeType}',
      );

      // 情况1: 容器是 Map，检查字段是否在其中
      if (containerValue is Map) {
        if (containerValue.containsKey(configuredField)) {
          LogHelper.debug('[JSONPath] 在 $container 中找到 $configuredField');
          return path.replaceFirst('\$', '\$.$container');
        }

        // 检查是否有嵌套的容器（如 data.bookInfo.resourceName）
        for (final nested in [
          'bookInfo',
          'book',
          'info',
          'detail',
          'state',
          'list',
          'items',
        ]) {
          if (containerValue.containsKey(nested)) {
            final nestedValue = containerValue[nested];
            LogHelper.debug(
              '[JSONPath] 检查嵌套: $container.$nested, 类型: ${nestedValue.runtimeType}',
            );

            if (nestedValue is Map) {
              if (nestedValue.containsKey(configuredField)) {
                LogHelper.debug(
                  '[JSONPath] 在 $container.$nested 中找到 $configuredField',
                );
                return path.replaceFirst('\$', '\$.$container.$nested');
              }
            } else if (nestedValue is List && path.contains('[*]')) {
              // 数组路径，如 $.books[*] -> $.data.state[*]
              LogHelper.debug('[JSONPath] 发现数组: $container.$nested, 尝试替换路径');

              // 检查数组元素是否包含 items/books 等字段，需要继续下钻
              if (nestedValue.isNotEmpty) {
                final firstElement = nestedValue.first;
                if (firstElement is Map) {
                  LogHelper.debug(
                    '[JSONPath] 数组元素keys: ${firstElement.keys.toList()}',
                  );
                  // 检查是否有常见的书籍列表字段
                  const bookListFields = [
                    'items',
                    'books',
                    'rows',
                    'list',
                    'dataList',
                    'novelList',
                  ];
                  for (final bookField in bookListFields) {
                    if (firstElement.containsKey(bookField) &&
                        firstElement[bookField] is List) {
                      LogHelper.debug(
                        '[JSONPath] 发现书籍列表字段: $container.$nested[*].$bookField',
                      );
                      return '\$.$container.$nested[*].$bookField[*]';
                    }
                  }
                }
              }

              return '\$.$container.$nested[*]';
            }
          }
        }

        // 遍历所有key查找可能的数组
        for (final key in containerValue.keys) {
          final value = containerValue[key];
          if (value is List && path.contains('[*]')) {
            LogHelper.debug('[JSONPath] 发现数组字段: $container.$key');
            return '\$.$container.$key[*]';
          }
          // 递归检查嵌套Map
          if (value is Map) {
            for (final subKey in value.keys) {
              final subValue = value[subKey];
              if (subValue is List && path.contains('[*]')) {
                LogHelper.debug('[JSONPath] 发现深层数组: $container.$key.$subKey');
                return '\$.$container.$key.$subKey[*]';
              }
            }
          }
        }
      }

      // 情况2: 容器是 List，检查是否是数组路径
      if (containerValue is List && path.contains('[*]')) {
        LogHelper.debug('[JSONPath] 容器是数组: $container');
        return path.replaceFirst(RegExp(r'\$\.\w+'), '\$.$container');
      }
    }

    // 检查常见的数组字段
    const arrayFields = ['rows', 'list', 'items', 'records', 'books', 'state'];
    for (final field in arrayFields) {
      if (data.containsKey(field) &&
          data[field] is List &&
          path.contains('[*]')) {
        LogHelper.debug('[JSONPath] 找到数组字段: $field');
        return path.replaceFirst(RegExp(r'\$\.\w+'), '\$.$field');
      }
    }

    return null;
  }

  /// 字段别名映射（当规则字段不存在时，尝试常见的替代字段）
  String? _getFieldAlias(String path, Map<String, dynamic> data) {
    // 常见的字段别名映射
    const fieldAliases = {
      'name': ['title', 'bookName', 'book_name', 'resourceName', 'novelName'],
      'bookUrl': ['jump_url', 'bookUrl', 'book_url', 'url', 'link', 'jumpUrl'],
      'author': ['author', 'writer', 'authorName'],
      'coverUrl': ['cover_url', 'coverUrl', 'cover', 'img', 'image', 'pic'],
      'intro': ['intro', 'abstract', 'description', 'desc', 'summary'],
      'kind': ['kind', 'category', 'type', 'genre', 'tag'],
      'lastChapter': [
        'lastChapter',
        'last_chapter',
        'latestChapter',
        'newestChapter',
      ],
    };

    // 从路径中提取字段名，例如 $.name -> name
    final match = RegExp(r'\$\.\s*(\w+)').firstMatch(path);
    if (match == null) return null;

    final fieldName = match.group(1)!;

    // 检查是否有别名
    if (fieldAliases.containsKey(fieldName)) {
      final aliases = fieldAliases[fieldName]!;
      for (final alias in aliases) {
        if (data.containsKey(alias)) {
          LogHelper.debug('[JSONPath] 字段别名: $fieldName -> $alias');
          return path.replaceFirst('\$.$fieldName', '\$.$alias');
        }
      }
    }

    return null;
  }

  dynamic _readRaw(String path) {
    try {
      final jsonPath = JsonPath(path);
      var matches = jsonPath.read(_queryRoot(path));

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
