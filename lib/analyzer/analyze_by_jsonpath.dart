import 'dart:convert';
import 'package:json_path/json_path.dart';
import 'rule_analyzer.dart';

class AnalyzeByJSonPath {
  final dynamic _json;
  late final Map<String, dynamic> _data;

  AnalyzeByJSonPath(dynamic json) : _json = json {
    _data = _parseJson(json);
  }

  static Map<String, dynamic> _parseJson(dynamic json) {
    if (json is Map<String, dynamic>) {
      return json;
    }
    if (json is String) {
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

    final ruleAnalyzes = RuleAnalyzer(rule, code: true);
    final rules = ruleAnalyzes.splitRule(['&&', '||', '%%']);

    if (rules.length == 1) {
      ruleAnalyzes.reSetPos();
      final st = ruleAnalyzes.innerRule(
        inner: '{\$.',
        replacer: (r) => getString(r),
      );

      if (st.isEmpty) {
        final values = _readValues(rule);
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
      final matches = jsonPath.read(_data);
      if (matches.isEmpty) return '';
      return matches.map((m) => m.value?.toString() ?? '').join('\n');
    } catch (e) {
      return '';
    }
  }

  List<String> _readValues(String path) {
    try {
      final jsonPath = JsonPath(path);
      final matches = jsonPath.read(_data);
      return matches.map((m) => m.value?.toString() ?? '').toList();
    } catch (e) {
      return [];
    }
  }

  dynamic _readRaw(String path) {
    try {
      final jsonPath = JsonPath(path);
      final matches = jsonPath.read(_data);
      if (matches.isEmpty) return null;
      if (matches.length == 1) return matches.first.value;
      return matches.map((m) => m.value).toList();
    } catch (e) {
      return null;
    }
  }
}
