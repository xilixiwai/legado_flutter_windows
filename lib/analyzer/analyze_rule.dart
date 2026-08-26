import 'dart:convert';
import 'analyze_by_jsoup.dart';
import 'analyze_by_xpath.dart';
import 'analyze_by_jsonpath.dart';
import 'analyze_by_regex.dart';
import 'js_runtime.dart';
import '../utils/logger.dart';
import '../utils/source_args_store.dart';
import '../utils/source_variable_store.dart';
import '../utils/source_variable_utils.dart';
import '../utils/url_utils.dart';

enum AnalyzeMode { css, xpath, json, regex, js, unknown }

class JsStartBrowserRequest {
  final String url;
  final String title;
  final bool awaitResult;
  final bool refetchAfterSuccess;

  const JsStartBrowserRequest({
    required this.url,
    required this.title,
    this.awaitResult = false,
    this.refetchAfterSuccess = true,
  });
}

class SourceRule {
  final String rule;
  final AnalyzeMode mode;
  final String? replaceRegex;
  final String? replacement;
  final bool replaceFirst;
  final bool isOnlyOne; // 正则 OnlyOne 模式
  final Map<String, String> putMap;

  /// 是否为一个 `||` 备选分支的起始规则。
  ///
  /// `a||b@js:x` 会被摊平成 `[a, b, x]`，摊平后无法区分「a 和 b 是两个候选」
  /// 与「a→b 是链式两段」。链式要求前段失配时把空值传给后段，备选要求失配的
  /// 候选不消耗内容、留给下一个候选，两者相反。靠这个标记恢复分支边界。
  final bool isAlternativeStart;

  SourceRule({
    required this.rule,
    required this.mode,
    this.replaceRegex,
    this.replacement,
    this.replaceFirst = false,
    this.isOnlyOne = false,
    this.putMap = const {},
    this.isAlternativeStart = false,
  });

  SourceRule asAlternativeStart() => SourceRule(
    rule: rule,
    mode: mode,
    replaceRegex: replaceRegex,
    replacement: replacement,
    replaceFirst: replaceFirst,
    isOnlyOne: isOnlyOne,
    putMap: putMap,
    isAlternativeStart: true,
  );
}

class _PutRuleExtraction {
  final String rule;
  final Map<String, String> putMap;

  const _PutRuleExtraction({required this.rule, required this.putMap});
}

class AnalyzeRule {
  dynamic _content;
  String? _baseUrl;
  bool _isJson = false;
  final Map<String, String> _variables = {};
  final Map<String, String> _storedVariables = {};
  final Map<String, String> _storedBookVariables = {};
  final Map<String, String> _storedChapterVariables = {};
  final Map<String, String> _storedSourceVariables = {};
  final Map<String, String> _args = {};
  final Map<String, String> _bookInfo = {};
  final Map<String, String> _chapterInfo = {};
  final Map<String, String> _sourceInfo = {};
  final List<JsStartBrowserRequest> _startBrowserRequests = [];
  final Map<String, List<SourceRule>> _ruleCache = {};

  // ignore: prefer_initializing_formals
  AnalyzeRule({String? baseUrl}) : _baseUrl = baseUrl;

  AnalyzeRule setContent(dynamic content, {String? baseUrl}) {
    _content = content;
    if (baseUrl != null) _baseUrl = baseUrl;
    _isJson = _checkIsJson(content);
    return this;
  }

  bool _checkIsJson(dynamic content) {
    if (content is Map || content is List) return true;
    if (content is String) {
      try {
        json.decode(content);
        return true;
      } catch (e) {
        return false;
      }
    }
    return false;
  }

  Map<String, String> get storedVariables =>
      Map<String, String>.unmodifiable(_storedVariables);

  Map<String, String> get storedBookVariables =>
      Map<String, String>.unmodifiable(_storedBookVariables);

  Map<String, String> get storedChapterVariables =>
      Map<String, String>.unmodifiable(_storedChapterVariables);

  Map<String, String> get storedSourceVariables =>
      Map<String, String>.unmodifiable(_storedSourceVariables);

  Map<String, String> get storedArgs => Map<String, String>.unmodifiable(_args);

  List<JsStartBrowserRequest> get startBrowserRequests =>
      List<JsStartBrowserRequest>.unmodifiable(_startBrowserRequests);

  String evalJS(String code, {dynamic content, dynamic result}) {
    if (code.trim().isEmpty) return '';
    return _evalJS(
      _stripModePrefix(code.trim()),
      content ?? _content ?? '',
      result: result,
    );
  }

  String getString(String? rule, {bool isUrl = false}) {
    if (rule == null || rule.isEmpty) return '';
    final ruleList = _splitSourceRule(rule);
    return _getString(ruleList, isUrl: isUrl);
  }

  static bool _chainRuleLogVerified = false;

  String _getString(List<SourceRule> ruleList, {bool isUrl = false}) {
    dynamic result = _content;
    if (result == null || ruleList.isEmpty) return '';

    // 检查是否是链式规则（JSONPath + JS）
    final isChain =
        ruleList.length > 1 &&
        ruleList.any((r) => r.mode == AnalyzeMode.js) &&
        ruleList.any((r) => r.mode != AnalyzeMode.js);

    // 链式规则首次执行时输出确认日志
    if (!_chainRuleLogVerified && isChain) {
      _chainRuleLogVerified = true;
      Logger.module(
        'rule',
        '链式规则首次执行: chainLen=${ruleList.length}, modes=${ruleList.map((r) => r.mode.name).toList()}',
        tag: 'Rule',
      );
    }

    for (var i = 0; i < ruleList.length; i++) {
      final sourceRule = ruleList[i];

      // 进入新的 || 备选分支：把内容重置回原始页面。
      // 上一个分支可能已经把 result 推进成了空值（见下方空结果分支），
      // 不重置的话后续候选就没有内容可匹配。
      if (sourceRule.isAlternativeStart && i > 0) {
        result = _content;
      }

      _putRule(sourceRule.putMap);
      final madeUpSourceRule = _makeUpSourceRule(sourceRule, result);

      // 检查是否包含模板语法 {{...}}
      if (sourceRule.rule.contains('{{')) {
        final templateResult = _processTemplate(sourceRule.rule, result);
        if (templateResult.isNotEmpty &&
            !_templateLooksLikeDynamicRule(sourceRule.rule)) {
          return templateResult;
        }
        if (templateResult.isNotEmpty) {
          // Let selector-like templates continue through the normal rule path.
        } else {
          continue;
        }
      }

      // 正则 OnlyOne 模式
      if (madeUpSourceRule.isOnlyOne && madeUpSourceRule.replaceRegex != null) {
        final contentStr = result.toString();
        final regex = RegExp(madeUpSourceRule.replaceRegex!, dotAll: true);
        final match = regex.firstMatch(contentStr);
        if (match != null) {
          var replacement = madeUpSourceRule.replacement ?? '';
          for (var i = 0; i <= match.groupCount; i++) {
            replacement = replacement.replaceAll('\$$i', match.group(i) ?? '');
          }
          if (replacement.isNotEmpty) {
            return replacement;
          }
        }
        continue;
      }

      // 注入 result 变量（链式规则中前一个规则的结果，非链式规则中为当前内容）
      // 不逐条打日志——此方法每章节调用一次，循环内日志会产生大量无意义输出
      dynamic resultForJs;
      if (sourceRule.mode == AnalyzeMode.js) {
        if (i > 0) {
          // 链式规则：使用前一个规则的结果
          final prevResult = result?.toString() ?? '';
          if (prevResult.isNotEmpty) {
            resultForJs = prevResult;
          }
        } else {
          // 非链式规则：使用当前内容
          resultForJs = result?.toString() ?? '';
        }
        _variables['result'] = resultForJs ?? '';
      }

      final ruleResult = _applyRule(
        result,
        sourceRule,
        previousResult: resultForJs,
      );

      if (ruleResult != null && ruleResult.toString().isNotEmpty) {
        var finalResult = ruleResult;
        if (madeUpSourceRule.replaceRegex != null) {
          finalResult = _replaceRegex(finalResult.toString(), madeUpSourceRule);
        }
        final resultStr = finalResult.toString();

        // 如果是链式规则，将结果传递给下一个规则
        if (isChain && i < ruleList.length - 1) {
          result = resultStr;
          continue;
        }

        if (isUrl && _baseUrl != null && resultStr.isNotEmpty) {
          return _getAbsoluteUrl(resultStr);
        }
        return resultStr;
      }

      // 本阶段没取到值。若下一条是链式续段（而非新的 || 分支起点），必须把空值
      // 推进给它——保持 result 不动会让后段拿到原始整页 HTML，书源里常见的
      // `for (let i in result) {...} result` 会把整页 HTML 原样返回，被上层当成
      // 地址使用。对齐上游 AnalyzeRule 无条件推进 result 的行为。
      final hasNext = i + 1 < ruleList.length;
      if (hasNext && !ruleList[i + 1].isAlternativeStart) {
        result = '';
      }
    }

    Logger.module(
      'rule',
      '_getString 所有规则均未匹配: ${ruleList.length} 条',
      tag: 'Rule',
    );
    return '';
  }

  List<String> getStringList(String? rule) {
    if (rule == null || rule.isEmpty) return [];
    if (_isWholeJsRule(rule)) {
      final ruleList = _splitSourceRule(rule);
      return _getStringList(ruleList);
    }
    Logger.module('rule', 'getStringList 收到规则: "$rule"', tag: 'Rule');

    // 处理 %% 交错规则（优先级最高）
    if (rule.contains('%%')) {
      final parts = rule.split('%%');
      final results = parts.map((p) => getStringList(p.trim())).toList();
      return _interleaveResults(results);
    }

    // 处理 && 连接规则
    if (rule.contains('&&')) {
      final parts = rule.split('&&');
      final allResults = <String>[];
      for (final part in parts) {
        final result = getStringList(part.trim());
        allResults.addAll(result);
      }
      return allResults;
    }

    // 处理 || 备选规则
    if (rule.contains('||')) {
      final parts = rule.split('||');
      for (final part in parts) {
        final result = getStringList(part.trim());
        if (result.isNotEmpty) {
          return result;
        }
      }
      return [];
    }

    // 普通规则处理
    final ruleList = _splitSourceRule(rule);
    Logger.module(
      'rule',
      'getStringList 分割后规则数量: ${ruleList.length}',
      tag: 'Rule',
    );
    return _getStringList(ruleList);
  }

  List<String> getElementHtmlList(String? rule) {
    if (rule == null || rule.isEmpty) return [];
    var actualRule = rule.trim();
    var shouldReverse = false;
    if (actualRule.startsWith('-')) {
      shouldReverse = true;
      actualRule = actualRule.substring(1);
    } else if (actualRule.startsWith('+')) {
      actualRule = actualRule.substring(1);
    }

    List<String> applyOrder(List<String> values) =>
        shouldReverse ? values.reversed.toList() : values;

    if (_isWholeJsRule(actualRule)) {
      final ruleList = _splitSourceRule(actualRule);
      return applyOrder(_getElementHtmlList(ruleList));
    }

    if (actualRule.contains('%%')) {
      final parts = actualRule.split('%%');
      final results = parts.map((p) => getElementHtmlList(p.trim())).toList();
      return applyOrder(_interleaveResults(results));
    }

    if (actualRule.contains('&&')) {
      final parts = actualRule.split('&&');
      final allResults = <String>[];
      for (final part in parts) {
        allResults.addAll(getElementHtmlList(part.trim()));
      }
      return applyOrder(allResults);
    }

    if (actualRule.contains('||')) {
      final parts = actualRule.split('||');
      for (final part in parts) {
        final result = getElementHtmlList(part.trim());
        if (result.isNotEmpty) {
          return applyOrder(result);
        }
      }
      return [];
    }

    final ruleList = _splitSourceRule(actualRule);
    return applyOrder(_getElementHtmlList(ruleList));
  }

  /// 交错合并多个结果列表
  /// 例如：[title1, title2] %% [author1, author2] → [title1, author1, title2, author2]
  List<String> _interleaveResults(List<List<String>> results) {
    if (results.isEmpty) return [];
    if (results.length == 1) return results[0];

    final maxLen = results.map((r) => r.length).reduce((a, b) => a > b ? a : b);
    final interleaved = <String>[];
    for (var i = 0; i < maxLen; i++) {
      for (final result in results) {
        if (i < result.length) {
          interleaved.add(result[i]);
        }
      }
    }
    return interleaved;
  }

  List<String> _getStringList(List<SourceRule> ruleList) {
    dynamic result = _content;
    if (result == null || ruleList.isEmpty) return [];

    final isChain =
        ruleList.length > 1 &&
        ruleList.any((r) => r.mode == AnalyzeMode.js) &&
        ruleList.any((r) => r.mode != AnalyzeMode.js);

    if (isChain) {
      for (var i = 0; i < ruleList.length; i++) {
        final sourceRule = ruleList[i];
        _putRule(sourceRule.putMap);
        final madeUpSourceRule = _makeUpSourceRule(sourceRule, result);
        final ruleResult = _applyRuleList(
          result,
          sourceRule,
          previousResult: result,
        );
        if (ruleResult == null) return [];
        var finalResult = ruleResult;
        if (madeUpSourceRule.replaceRegex != null && finalResult is List) {
          finalResult = finalResult
              .map((e) => _replaceRegex(e.toString(), madeUpSourceRule))
              .toList();
        }
        if (i < ruleList.length - 1) {
          result = finalResult;
          continue;
        }
        if (finalResult is List) {
          return finalResult.map((e) => e.toString()).toList();
        }
        return finalResult.toString().isEmpty ? [] : [finalResult.toString()];
      }
      return [];
    }

    // 处理 || 备用规则：如果第一个规则返回空列表，尝试下一个
    for (final sourceRule in ruleList) {
      _putRule(sourceRule.putMap);
      final madeUpSourceRule = _makeUpSourceRule(sourceRule, result);
      final ruleResult = _applyRuleList(result, sourceRule);
      if (ruleResult != null) {
        var finalResult = ruleResult;
        if (madeUpSourceRule.replaceRegex != null && finalResult is List) {
          finalResult = finalResult
              .map((e) => _replaceRegex(e.toString(), madeUpSourceRule))
              .toList();
        }
        if (finalResult is List && finalResult.isNotEmpty) {
          return finalResult.map((e) => e.toString()).toList();
        }
      }
    }

    return [];
  }

  List<String> _getElementHtmlList(List<SourceRule> ruleList) {
    dynamic result = _content;
    if (result == null || ruleList.isEmpty) return [];

    for (final sourceRule in ruleList) {
      _putRule(sourceRule.putMap);
      final madeUpSourceRule = _makeUpSourceRule(sourceRule, result);
      final ruleResult = _applyRuleElementHtmlList(result, sourceRule);
      if (ruleResult != null) {
        var finalResult = ruleResult;
        if (madeUpSourceRule.replaceRegex != null && finalResult is List) {
          finalResult = finalResult
              .map((e) => _replaceRegex(e.toString(), madeUpSourceRule))
              .toList();
        }
        if (finalResult is List && finalResult.isNotEmpty) {
          return finalResult.map((e) => e.toString()).toList();
        }
      }
    }

    return [];
  }

  dynamic _applyRule(
    dynamic content,
    SourceRule rule, {
    dynamic previousResult,
  }) {
    try {
      if (_isWholeGetRule(rule.rule)) {
        final key = _wholeGetRuleKey(rule.rule);
        final value = _variables[key] ?? '';
        Logger.module('rule', '@get: $key = $value', tag: 'Rule');
        return value;
      }
      final effectiveRule = _makeUpSourceRule(rule, content);
      if (_isWholeGetRule(effectiveRule.rule)) {
        final key = _wholeGetRuleKey(effectiveRule.rule);
        final value = _variables[key] ?? '';
        Logger.module('rule', '@get: $key = $value', tag: 'Rule');
        return value;
      }

      if (effectiveRule.rule.startsWith('@put:')) {
        final jsonStr = effectiveRule.rule.substring(5);
        try {
          final Map<String, dynamic> vars = json.decode(jsonStr);
          vars.forEach((key, value) {
            _variables[key] = value.toString();
            Logger.module('rule', '@put: $key = $value', tag: 'Rule');
          });
        } catch (e) {
          Logger.warning('@put 解析失败: $jsonStr', tag: 'Rule');
        }
        return content; // 返回原内容，继续处理下一个规则
      }

      // 处理 @get: 变量获取
      if (effectiveRule.rule.startsWith('@get:')) {
        final key = effectiveRule.rule.substring(5);
        final value = _variables[key] ?? '';
        Logger.module('rule', '@get: $key = $value', tag: 'Rule');
        return value;
      }

      // 先处理规则中的 <js></js> 标签
      final processedRule = _processJsTags(effectiveRule.rule, content);
      if (_isPureJsTagRule(effectiveRule.rule)) {
        return processedRule;
      }

      dynamic result;
      switch (effectiveRule.mode) {
        case AnalyzeMode.js:
          result = _evalJS(processedRule, content, result: previousResult);
          break;
        case AnalyzeMode.json:
          result = _getJsonString(content, processedRule);
          break;
        case AnalyzeMode.xpath:
          result = _getXPathString(content, processedRule);
          break;
        case AnalyzeMode.regex:
          result = _getRegexString(content, processedRule);
          break;
        case AnalyzeMode.css:
          result = _checkIsJson(content)
              ? _getJsonString(content, processedRule)
              : _getCssString(content, processedRule);
          break;
        default:
          result = _autoDetectAndGetString(content, processedRule);
          break;
      }
      return result;
    } catch (e) {
      return null;
    }
  }

  dynamic _applyRuleList(
    dynamic content,
    SourceRule rule, {
    dynamic previousResult,
  }) {
    if (_isWholeGetRule(rule.rule)) {
      final value = _variables[_wholeGetRuleKey(rule.rule)] ?? '';
      return value.isEmpty ? <String>[] : [value];
    }
    final effectiveRule = _makeUpSourceRule(rule, content);
    if (_isWholeGetRule(effectiveRule.rule)) {
      final value = _variables[_wholeGetRuleKey(effectiveRule.rule)] ?? '';
      return value.isEmpty ? <String>[] : [value];
    }
    switch (effectiveRule.mode) {
      case AnalyzeMode.js:
        return _evalJSList(effectiveRule.rule, content, result: previousResult);
      case AnalyzeMode.json:
        return _getJsonStringList(content, effectiveRule.rule);
      case AnalyzeMode.xpath:
        return _getXPathStringList(content, effectiveRule.rule);
      case AnalyzeMode.regex:
        return _getRegexStringList(content, effectiveRule.rule);
      case AnalyzeMode.css:
        return _checkIsJson(content)
            ? _getJsonStringList(content, effectiveRule.rule)
            : _getCssStringList(content, effectiveRule.rule);
      default:
        return _autoDetectAndGetStringList(content, effectiveRule.rule);
    }
  }

  dynamic _applyRuleElementHtmlList(dynamic content, SourceRule rule) {
    if (_isWholeGetRule(rule.rule)) {
      final value = _variables[_wholeGetRuleKey(rule.rule)] ?? '';
      return value.isEmpty ? <String>[] : [value];
    }
    final effectiveRule = _makeUpSourceRule(rule, content);
    if (_isWholeGetRule(effectiveRule.rule)) {
      final value = _variables[_wholeGetRuleKey(effectiveRule.rule)] ?? '';
      return value.isEmpty ? <String>[] : [value];
    }
    switch (effectiveRule.mode) {
      case AnalyzeMode.js:
        return _evalJSList(effectiveRule.rule, content);
      case AnalyzeMode.json:
        return _getJsonElementList(content, effectiveRule.rule);
      case AnalyzeMode.xpath:
        return _getXPathElementHtmlList(content, effectiveRule.rule);
      case AnalyzeMode.regex:
        return _getRegexStringList(content, effectiveRule.rule);
      case AnalyzeMode.css:
        return _checkIsJson(content)
            ? _getJsonElementList(content, effectiveRule.rule)
            : _getCssElementHtmlList(content, effectiveRule.rule);
      default:
        return _autoDetectAndGetElementHtmlList(content, effectiveRule.rule);
    }
  }

  String _autoDetectAndGetString(dynamic content, String rule) {
    if (_isJson) return _getJsonString(content, rule);
    if (rule.startsWith('//') || rule.startsWith('./')) {
      return _getXPathString(content, rule);
    }
    return _getCssString(content, rule);
  }

  List<String> _autoDetectAndGetStringList(dynamic content, String rule) {
    if (_isJson) return _getJsonStringList(content, rule);
    if (rule.startsWith('//') || rule.startsWith('./')) {
      return _getXPathStringList(content, rule);
    }
    return _getCssStringList(content, rule);
  }

  List<String> _autoDetectAndGetElementHtmlList(dynamic content, String rule) {
    if (_isJson) return _getJsonStringList(content, rule);
    if (rule.startsWith('//') || rule.startsWith('./')) {
      return _getXPathElementHtmlList(content, rule);
    }
    return _getCssElementHtmlList(content, rule);
  }

  String _getCssString(dynamic content, String rule) {
    try {
      final analyzer = AnalyzeByJSoup(content.toString());
      return analyzer.getStringFirst(rule);
    } catch (_) {
      return '';
    }
  }

  List<String> _getCssStringList(dynamic content, String rule) {
    try {
      final analyzer = AnalyzeByJSoup(content.toString());
      return analyzer.getStringList(rule);
    } catch (_) {
      return [];
    }
  }

  List<String> _getCssElementHtmlList(dynamic content, String rule) {
    try {
      final analyzer = AnalyzeByJSoup(content.toString());
      return analyzer.getElementHtmlList(rule);
    } catch (_) {
      return [];
    }
  }

  String _getXPathString(dynamic content, String rule) {
    try {
      final analyzer = AnalyzeByXPath(content.toString());
      return analyzer.getStringFirst(rule);
    } catch (_) {
      return '';
    }
  }

  List<String> _getXPathStringList(dynamic content, String rule) {
    try {
      final analyzer = AnalyzeByXPath(content.toString());
      return analyzer.getStringList(rule);
    } catch (_) {
      return [];
    }
  }

  List<String> _getXPathElementHtmlList(dynamic content, String rule) {
    try {
      final analyzer = AnalyzeByXPath(content.toString());
      return analyzer.getElementHtmlList(rule);
    } catch (_) {
      return [];
    }
  }

  String _getJsonString(dynamic content, String rule) {
    try {
      final analyzer = AnalyzeByJSonPath(content);
      final result = analyzer.getStringList(_normalizeJsonRule(rule));
      return result.isNotEmpty ? result.first : '';
    } catch (_) {
      return '';
    }
  }

  List<String> _getJsonStringList(dynamic content, String rule) {
    try {
      final analyzer = AnalyzeByJSonPath(content);
      return analyzer.getStringList(_normalizeJsonRule(rule));
    } catch (e) {
      return [];
    }
  }

  List<String> _getJsonElementList(dynamic content, String rule) {
    try {
      final analyzer = AnalyzeByJSonPath(content);
      return analyzer
          .getList(_normalizeJsonRule(rule))
          .map((e) => e is Map || e is List ? json.encode(e) : e.toString())
          .where((s) => s.isNotEmpty)
          .toList();
    } catch (e) {
      return [];
    }
  }

  String _normalizeJsonRule(String rule) {
    final trimmed = rule.trim();
    if (trimmed.isEmpty ||
        trimmed.startsWith(r'$') ||
        trimmed.startsWith('@') ||
        trimmed.startsWith('{')) {
      return rule;
    }

    final isBarePath = RegExp(
      r'^[A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*|\[\d+\])*$',
    ).hasMatch(trimmed);
    return isBarePath ? r'$.' + trimmed : rule;
  }

  String _getRegexString(dynamic content, String rule) {
    try {
      final rules = rule.split('&&');
      final result = AnalyzeByRegex.getElement(content.toString(), rules);
      return result?.isNotEmpty == true ? result!.first : '';
    } catch (e) {
      return '';
    }
  }

  List<String> _getRegexStringList(dynamic content, String rule) {
    try {
      final rules = rule.split('&&');
      final result = AnalyzeByRegex.getElements(content.toString(), rules);
      return result.map((e) => e.isNotEmpty ? e.first : '').toList();
    } catch (e) {
      return [];
    }
  }

  String _evalJS(String code, dynamic content, {dynamic result}) {
    JsRuntime? runtime;
    try {
      runtime = JsRuntime.acquire();

      // 将当前内容注入为 JS 变量
      final contentStr = content?.toString() ?? '';
      runtime.setGlobal('content', contentStr);
      runtime.setGlobal('src', contentStr);
      if (_baseUrl != null) {
        runtime.setGlobal('baseUrl', _baseUrl!);
      }

      // 注入 result 变量（链式规则中前一个规则的结果）
      runtime.setGlobal('result', result ?? '');

      // 注入用户变量
      for (final entry in _variables.entries) {
        runtime.setGlobal(entry.key, entry.value);
      }

      // 注入 book 对象（始终注入，防止 JS 引用 book.kind 等时报错）
      if (_bookInfo.isNotEmpty) {
        runtime.evaluate('var book = ${_mapToJsObject(_bookInfo)};');
      } else {
        runtime.evaluate('var book = {kind: "", name: ""};');
      }

      // 注入 chapter 对象（始终注入）
      if (_chapterInfo.isNotEmpty) {
        runtime.evaluate('var chapter = ${_mapToJsObject(_chapterInfo)};');
      } else {
        runtime.evaluate('var chapter = {title: "", url: ""};');
      }

      // 注入 source 对象（始终注入）
      if (_sourceInfo.isNotEmpty) {
        runtime.evaluate('var source = ${_mapToJsObject(_sourceInfo)};');
      } else {
        runtime.evaluate('var source = {};');
      }

      _installVariableBridge(runtime);

      // 执行 JS 代码
      // 使用全局变量 __js_result__ 传递结果，避免 flutter_js 返回值问题
      runtime.evaluate('var __js_result__ = null;');

      String wrappedCode;
      final trimmedCode = code.trim();

      // 检测代码是否已经是 IIFE 格式：(function(){...})()
      final isIIFE =
          trimmedCode.startsWith('(function') && trimmedCode.endsWith(')()');

      if (isIIFE) {
        // 已经是 IIFE，将返回值赋给全局变量
        wrappedCode = '__js_result__ = $trimmedCode;';
      } else {
        // 统一包装成 IIFE，将返回值赋给全局变量
        // 有 return 时正常返回；无 return 时返回 undefined（后续归一化处理）
        wrappedCode = '__js_result__ = (function() { $trimmedCode })();';
      }

      final ruleHandlers = _ruleBridgeHandlers(
        initialContent: contentStr,
        initialBaseUrl: _baseUrl,
      );
      runtime.evaluateWithMessageHandlers(
        '${_ruleBridgePrelude()}\n$wrappedCode',
        ruleHandlers,
      );
      _syncBridgeState(runtime);

      // 从全局变量获取结果
      var jsResult = runtime.evaluate('__js_result__');
      var jsResultStr = jsResult?.toString() ?? '';

      // 如果 IIFE 返回 null/undefined（无 return 的 JS），尝试给最后一行加 return 重试
      if (!isIIFE &&
          (jsResult == null ||
              jsResultStr == 'null' ||
              jsResultStr == 'undefined')) {
        final lines = trimmedCode.split('\n');
        if (lines.isNotEmpty) {
          var lastIdx = lines.length - 1;
          while (lastIdx > 0 && lines[lastIdx].trim().isEmpty) {
            lastIdx--;
          }
          final lastLine = lines[lastIdx].trim();
          // 仅对表达式语句加 return（跳过声明/控制流）
          if (lastLine.isNotEmpty &&
              !lastLine.startsWith('var ') &&
              !lastLine.startsWith('let ') &&
              !lastLine.startsWith('const ') &&
              !lastLine.startsWith('if ') &&
              !lastLine.startsWith('for ') &&
              !lastLine.startsWith('while ') &&
              !lastLine.startsWith('return ')) {
            lines[lastIdx] = 'return $lastLine';
            final retryCode =
                '__js_result__ = (function() { ${lines.join('\n')} })();';
            runtime.evaluateWithMessageHandlers(
              '${_ruleBridgePrelude()}\n$retryCode',
              ruleHandlers,
            );
            _syncBridgeState(runtime);
            jsResult = runtime.evaluate('__js_result__');
            jsResultStr = jsResult?.toString() ?? '';
          }
        }
      }

      // 归一化：null/undefined/空 → ''
      if (jsResult == null ||
          jsResultStr == 'null' ||
          jsResultStr == 'undefined' ||
          jsResultStr.isEmpty) {
        return '';
      }

      return jsResultStr;
    } catch (e) {
      final fallback = _evalSimpleJsFallback(code, content, result: result);
      if (fallback.isNotEmpty) return fallback;
      Logger.warning('_evalJS 异常: 代码长度=${code.length}', tag: 'Js', error: e);
      return '';
    } finally {
      if (runtime != null) JsRuntime.release(runtime);
    }
  }

  /// 执行 JS 列表规则，并把数组/对象结果转换成可继续嵌套解析的 JSON 字符串。
  Map<String, String Function(dynamic args)> _ruleBridgeHandlers({
    required String initialContent,
    required String? initialBaseUrl,
  }) {
    var bridgeContent = initialContent;
    var bridgeBaseUrl = initialBaseUrl ?? _baseUrl;

    AnalyzeRule bridgeRule() {
      final rule = AnalyzeRule(baseUrl: bridgeBaseUrl);
      rule.setContent(bridgeContent);
      rule.setBook(_bookInfo);
      rule.setChapter(_chapterInfo);
      rule.setSource(_sourceInfo);
      for (final entry in _variables.entries) {
        rule.put(entry.key, entry.value);
      }
      return rule;
    }

    return {
      'rule': (args) {
        try {
          final decoded = args is Map
              ? args
              : args is String
              ? json.decode(args)
              : json.decode(args.toString());
          if (decoded is! Map) return '';
          final action = decoded['action']?.toString() ?? '';
          if (action == 'setContent') {
            bridgeContent = decoded['content']?.toString() ?? '';
            final nextBaseUrl = decoded['baseUrl']?.toString();
            if (nextBaseUrl != null && nextBaseUrl.isNotEmpty) {
              bridgeBaseUrl = nextBaseUrl;
            }
            return '';
          }

          final rawRule = decoded['rule']?.toString() ?? '';
          if (rawRule.isEmpty) return '';
          final rule = bridgeRule();
          switch (action) {
            case 'getString':
              return rule.getString(rawRule, isUrl: decoded['isUrl'] == true);
            case 'getStringList':
              return json.encode(rule.getStringList(rawRule));
            case 'getElements':
              return json.encode(rule.getElementHtmlList(rawRule));
          }
        } catch (e) {
          Logger.warning('JS rule bridge failed', tag: 'Js', error: e);
        }
        return '';
      },
    };
  }

  String _ruleBridgePrelude() {
    return r'''
      (function() {
        if (typeof java === 'undefined' || java === null) { java = {}; }
        function hasRuleBridge() {
          return typeof sendMessage === 'function' &&
              typeof __dartChannels !== 'undefined' &&
              __dartChannels.rule;
        }
        function callRuleBridge(payload) {
          if (!hasRuleBridge()) return '';
          return sendMessage(__dartChannels.rule, JSON.stringify(payload)) || '';
        }
        function parseArray(value) {
          if (!value) return [];
          try {
            var parsed = JSON.parse(String(value));
            return Array.isArray(parsed) ? parsed : [];
          } catch(e) {
            return [];
          }
        }
        java.setContent = function(value, baseUrl) {
          var text = value === undefined || value === null ? '' : String(value);
          callRuleBridge({action: 'setContent', content: text, baseUrl: baseUrl || ''});
          try { content = text; src = text; } catch(e) {}
          return java;
        };
        java.getString = function(rule, isUrl) {
          return callRuleBridge({action: 'getString', rule: String(rule || ''), isUrl: !!isUrl});
        };
        java.getStringList = function(rule, isUrl) {
          return parseArray(callRuleBridge({
            action: 'getStringList',
            rule: String(rule || ''),
            isUrl: !!isUrl
          }));
        };
        java.getElements = function(rule) {
          return parseArray(callRuleBridge({action: 'getElements', rule: String(rule || '')}));
        };
      })();
    ''';
  }

  List<String> _evalJSList(String code, dynamic content, {dynamic result}) {
    final simpleList = _evalSimpleJsListFallback(code, content);
    if (_isSimpleJsListLiteral(code) && simpleList.isNotEmpty) {
      return simpleList;
    }

    final wrappedCode =
        'var __legado_list_value__ = (function() { ${_addImplicitReturn(code)} })(); return JSON.stringify(__legado_list_value__);';
    final jsonText = _evalJS(wrappedCode, content, result: result);
    if (jsonText.isEmpty) return _evalSimpleJsListFallback(code, content);

    try {
      final decoded = json.decode(jsonText);
      if (decoded is List) {
        return decoded
            .map(
              (item) => item is Map || item is List
                  ? json.encode(item)
                  : item?.toString() ?? '',
            )
            .where((item) => item.isNotEmpty)
            .toList();
      }
      if (decoded is Map) {
        return [json.encode(decoded)];
      }
    } catch (_) {
      if (jsonText.startsWith('[') || jsonText.startsWith('{')) {
        return [jsonText];
      }
    }
    return jsonText.isNotEmpty ? [jsonText] : [];
  }

  List<String> _evalSimpleJsListFallback(String code, dynamic content) {
    final trimmed = _stripJsReturn(code);
    if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
      try {
        final decoded = json.decode(trimmed.replaceAll("'", '"'));
        if (decoded is List) {
          return decoded
              .map(
                (item) => item is Map || item is List
                    ? json.encode(item)
                    : item?.toString() ?? '',
              )
              .where((item) => item.isNotEmpty)
              .toList();
        }
      } catch (_) {
        final inner = trimmed.substring(1, trimmed.length - 1).trim();
        if (inner.isNotEmpty) {
          return inner
              .split(',')
              .map(
                (item) =>
                    item.trim().replaceAll(RegExp(r'''^['"]|['"]$'''), ''),
              )
              .where((item) => item.isNotEmpty)
              .toList();
        }
      }
    }

    final scalar = _evalSimpleJsFallback(code, content);
    return scalar.isEmpty ? [] : [scalar];
  }

  bool _isSimpleJsListLiteral(String code) {
    final trimmed = _stripJsReturn(code);
    return trimmed.startsWith('[') && trimmed.endsWith(']');
  }

  String _evalSimpleJsFallback(String code, dynamic content, {dynamic result}) {
    final trimmed = _stripJsReturn(code);
    if (trimmed.isEmpty) return '';

    final quoted = RegExp(r'''^['"]([\s\S]*)['"]$''').firstMatch(trimmed);
    if (quoted != null) return quoted.group(1) ?? '';

    final resultAssign = RegExp(
      r'''(?:^|;|\n)\s*result\s*=\s*(['"])([\s\S]*?)\1\s*;?\s*$''',
      multiLine: true,
    ).firstMatch(trimmed);
    if (resultAssign != null) return resultAssign.group(2) ?? '';

    final simpleValue = _readSimpleJsValue(trimmed, content, result: result);
    if (simpleValue != null) return simpleValue;

    final lines = trimmed
        .split(RegExp(r'[;\n]'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.isNotEmpty) {
      return _readSimpleJsValue(lines.last, content, result: result) ?? '';
    }
    return '';
  }

  String _stripJsReturn(String code) {
    var trimmed = code.trim();
    if (trimmed.startsWith('return ')) {
      trimmed = trimmed.substring(7).trim();
    }
    if (trimmed.endsWith(';')) {
      trimmed = trimmed.substring(0, trimmed.length - 1).trim();
    }
    return trimmed;
  }

  String? _readSimpleJsValue(
    String expression,
    dynamic content, {
    dynamic result,
  }) {
    final expr = _stripJsReturn(expression);
    switch (expr) {
      case 'book.name':
        return _bookInfo['name'] ?? '';
      case 'book.author':
        return _bookInfo['author'] ?? '';
      case 'book.bookUrl':
        return _bookInfo['bookUrl'] ?? '';
      case 'book.tocUrl':
        return _bookInfo['tocUrl'] ?? '';
      case 'baseUrl':
        return _baseUrl ?? '';
      case 'result':
        return result?.toString() ?? '';
      case 'src':
      case 'content':
        return content?.toString() ?? '';
    }

    final bookField = RegExp(
      r'^book\.([A-Za-z_][A-Za-z0-9_]*)$',
    ).firstMatch(expr);
    if (bookField != null) {
      return _bookInfo[bookField.group(1)] ?? '';
    }

    if (expr.contains('baseUrl') &&
        expr.contains('.replace') &&
        expr.contains('index')) {
      final base = (_baseUrl ?? content?.toString() ?? '').split(',').first;
      return base.replaceFirst('index', 'gallery');
    }

    if (expr.contains('url.replace') && expr.contains('index')) {
      final base = (_baseUrl ?? content?.toString() ?? '').split(',').first;
      return base.replaceFirst('index', 'gallery');
    }

    return null;
  }

  String _addImplicitReturn(String code) {
    final trimmedCode = code.trim();
    final lines = trimmedCode.split('\n');
    if (lines.isEmpty) return trimmedCode;

    var lastIdx = lines.length - 1;
    while (lastIdx > 0 && lines[lastIdx].trim().isEmpty) {
      lastIdx--;
    }
    final lastLine = lines[lastIdx].trim();
    final lastStatementStart = lastLine.lastIndexOf(';') + 1;
    final prefix = lastLine.substring(0, lastStatementStart);
    var expression = lastLine.substring(lastStatementStart).trim();
    if (expression.endsWith(';')) {
      expression = expression.substring(0, expression.length - 1).trim();
    }
    if (expression.isEmpty) return trimmedCode;
    if (expression.startsWith('var ') ||
        expression.startsWith('let ') ||
        expression.startsWith('const ') ||
        expression.startsWith('if ') ||
        expression.startsWith('for ') ||
        expression.startsWith('while ')) {
      return trimmedCode;
    }
    lines[lastIdx] = '$prefix return $expression;';
    return lines.join('\n');
  }

  /// 处理规则中的 `<js></js>` 标签
  /// 例如: `tag.li<js></js>//a`  →  先执行 JS，再用结果继续解析
  SourceRule _makeUpSourceRule(SourceRule rule, dynamic content) {
    final effectiveRule = _makeUpRuleText(rule.rule, content);
    final effectiveReplaceRegex = _makeUpRuleText(rule.replaceRegex, content);
    final effectiveReplacement = _makeUpRuleText(rule.replacement, content);
    if (effectiveRule == rule.rule &&
        effectiveReplaceRegex == rule.replaceRegex &&
        effectiveReplacement == rule.replacement) {
      return rule;
    }
    final strippedRule = _stripModePrefix((effectiveRule ?? '').trim());
    return SourceRule(
      rule: strippedRule,
      mode: _detectMode(effectiveRule ?? ''),
      replaceRegex: effectiveReplaceRegex,
      replacement: effectiveReplacement,
      replaceFirst: rule.replaceFirst,
      isOnlyOne: rule.isOnlyOne,
      putMap: rule.putMap,
    );
  }

  String? _makeUpRuleText(String? value, dynamic content) {
    if (value == null || value.isEmpty) return value;
    var result = value.replaceAllMapped(
      RegExp(r'@get:\{([^}]+)\}', caseSensitive: false),
      (match) => _variables[match.group(1)?.trim() ?? ''] ?? '',
    );
    if (!result.contains('{{')) return result;

    result = result.replaceAllMapped(RegExp(r'\{\{([\s\S]*?)\}\}'), (match) {
      var inner = match.group(1)?.trim() ?? '';
      if (inner.isEmpty) return '';
      if (inner.startsWith('@@')) {
        inner = inner.substring(2);
        return getString(inner);
      }
      if (_looksLikeNestedRule(inner)) {
        return getString(inner);
      }
      return _evalJS(inner, content);
    });
    return result;
  }

  bool _looksLikeNestedRule(String rule) {
    final lower = rule.toLowerCase();
    return rule.startsWith('@') ||
        rule.startsWith(r'$.') ||
        rule.startsWith(r'$[') ||
        rule.startsWith('//') ||
        rule.startsWith('./') ||
        lower.startsWith('css:') ||
        lower.startsWith('xpath:') ||
        lower.startsWith('json:') ||
        lower.startsWith('regex:');
  }

  bool _templateLooksLikeDynamicRule(String rule) {
    final trimmed = rule.trimLeft();
    final lower = trimmed.toLowerCase();
    return trimmed.startsWith('#') ||
        trimmed.startsWith('.') ||
        trimmed.startsWith('//') ||
        trimmed.startsWith('./') ||
        trimmed.startsWith(r'$.') ||
        trimmed.startsWith(r'$[') ||
        lower.startsWith('@css:') ||
        lower.startsWith('css:') ||
        lower.startsWith('@xpath:') ||
        lower.startsWith('xpath:') ||
        lower.startsWith('@json:') ||
        lower.startsWith('json:') ||
        lower.startsWith('@regex:') ||
        lower.startsWith('regex:') ||
        lower.startsWith('tag.') ||
        lower.startsWith('class.') ||
        lower.startsWith('id.') ||
        lower.startsWith('text');
  }

  bool _isWholeGetRule(String rule) {
    return RegExp(
      r'^@get:\{?([^}]+)\}?$',
      caseSensitive: false,
    ).hasMatch(rule.trim());
  }

  String _wholeGetRuleKey(String rule) {
    final match = RegExp(
      r'^@get:\{?([^}]+)\}?$',
      caseSensitive: false,
    ).firstMatch(rule.trim());
    return match?.group(1)?.trim() ?? '';
  }

  String _processJsTags(String rule, dynamic content) {
    final jsPattern = RegExp(r'<js>(.*?)</js>', dotAll: true);
    if (!jsPattern.hasMatch(rule)) return rule;

    final buffer = StringBuffer();
    var lastEnd = 0;

    for (final match in jsPattern.allMatches(rule)) {
      // 添加 JS 标签前的部分
      buffer.write(rule.substring(lastEnd, match.start));

      // 执行 JS 代码
      final jsCode = match.group(1) ?? '';
      final result = _evalJS(jsCode, content);
      buffer.write(result);

      lastEnd = match.end;
    }

    // 添加最后一部分
    buffer.write(rule.substring(lastEnd));
    return buffer.toString();
  }

  bool _isPureJsTagRule(String rule) {
    final trimmed = rule.trim();
    return RegExp(
      r'^<js>[\s\S]*</js>$',
      caseSensitive: false,
    ).hasMatch(trimmed);
  }

  /// 处理 {{@@...}} 模板语法
  /// 支持：
  /// - {{@@.bk-intro-bd@textNodes}} - 简单模板
  /// - {{@@.bk-intro-bd@textNodes##regex##replacement}} - 带正则替换
  /// - {{@@...##...}}{{@@...##...}} - 多模板拼接
  String _processTemplate(String rule, dynamic content) {
    // 匹配 {{...}} 模板（支持嵌套的 ##）
    // 使用非贪婪匹配，但要正确处理 ## 内的 } 字符
    final templatePattern = RegExp(r'\{\{(.*?)\}\}', dotAll: true);
    if (!templatePattern.hasMatch(rule)) return rule;

    Logger.module('rule', '处理模板语法', tag: 'Rule');

    final buffer = StringBuffer();
    var lastEnd = 0;

    for (final match in templatePattern.allMatches(rule)) {
      // 添加模板前的部分
      buffer.write(rule.substring(lastEnd, match.start));

      // 提取模板内的完整内容（包括 ## 部分）
      var innerContent = match.group(1) ?? '';

      // 去掉开头的 @@ 标记
      if (innerContent.startsWith('@@')) {
        innerContent = innerContent.substring(2);
      }

      // 分离核心规则和正则替换部分
      String coreRule;
      String? replaceRegex;

      if (innerContent.contains('##')) {
        final parts = innerContent.split('##');
        coreRule = parts[0];
        if (parts.length >= 2) {
          replaceRegex = parts[1];
        }
      } else {
        coreRule = innerContent;
      }

      // 解析核心规则
      try {
        var result = getString(coreRule);

        // 应用正则替换
        if (replaceRegex != null && replaceRegex.isNotEmpty) {
          try {
            final patterns = replaceRegex.split('|');
            final List<RegExp> regexList = [];
            for (final p in patterns) {
              final trimmed = p.trim();
              if (trimmed.isEmpty) continue;
              try {
                regexList.add(RegExp(trimmed, multiLine: true));
              } catch (_) {}
            }

            if (regexList.isNotEmpty) {
              final lines = result.split('\n');
              final List<String> filteredLines = [];
              for (final line in lines) {
                bool shouldKeep = true;
                for (final regex in regexList) {
                  if (regex.hasMatch(line)) {
                    shouldKeep = false;
                    break;
                  }
                }
                if (shouldKeep) {
                  filteredLines.add(line);
                }
              }
              result = filteredLines.join('\n');
            }
          } catch (e) {
            Logger.warning('正则替换失败', tag: 'Rule', error: e);
          }
        }

        buffer.write(result);
      } catch (e) {
        Logger.module('rule', '模板解析失败', tag: 'Rule');
        buffer.write(match.group(0));
      }

      lastEnd = match.end;
    }

    // 添加最后一部分
    buffer.write(rule.substring(lastEnd));
    return buffer.toString();
  }

  void _putRule(Map<String, String> putMap) {
    for (final entry in putMap.entries) {
      _variables[entry.key] = getString(entry.value);
    }
  }

  _PutRuleExtraction _extractPutRules(String rule) {
    final putMap = <String, String>{};
    final cleanRule = rule.replaceAllMapped(
      RegExp(r'@put:(\{[^}]+?\})', caseSensitive: false),
      (match) {
        final jsonStr = match.group(1) ?? '';
        try {
          final decoded = json.decode(jsonStr);
          if (decoded is Map) {
            for (final entry in decoded.entries) {
              putMap[entry.key.toString()] = entry.value?.toString() ?? '';
            }
          }
        } catch (e) {
          Logger.warning('@put 解析失败: $jsonStr', tag: 'Rule', error: e);
        }
        return '';
      },
    );
    return _PutRuleExtraction(rule: cleanRule, putMap: putMap);
  }

  SourceRule _sourceRule({
    required String rule,
    required AnalyzeMode mode,
    String? replaceRegex,
    String? replacement,
    bool replaceFirst = false,
    bool isOnlyOne = false,
  }) {
    final extracted = _extractPutRules(rule);
    final cleanRule = _stripModePrefix(extracted.rule.trim());
    final cleanMode = rule.trimLeft().startsWith('@put:')
        ? _detectMode(extracted.rule)
        : mode;
    return SourceRule(
      rule: cleanRule,
      mode: cleanMode,
      replaceRegex: replaceRegex,
      replacement: replacement,
      replaceFirst: replaceFirst,
      isOnlyOne: isOnlyOne,
      putMap: extracted.putMap,
    );
  }

  String _replaceRegex(String result, SourceRule rule) {
    if (rule.replaceRegex == null) return result;
    try {
      final pattern = rule.replaceRegex!;
      final replacement = rule.replacement ?? '';
      try {
        final regex = RegExp(pattern, multiLine: true);
        return result.replaceAll(regex, replacement);
      } catch (_) {
        return result.replaceAll(pattern, replacement);
      }
    } catch (e) {
      return result;
    }
  }

  String _getAbsoluteUrl(String url) {
    if (_baseUrl == null) return url;
    return UrlUtils.absolute(url, _baseUrl!);
  }

  List<SourceRule> _splitSourceRule(String ruleStr) {
    if (_ruleCache.containsKey(ruleStr)) {
      return _ruleCache[ruleStr]!;
    }

    final rules = <SourceRule>[];

    if (_isWholeJsRule(ruleStr)) {
      rules.add(
        _sourceRule(
          rule: _stripModePrefix(ruleStr.trim()),
          mode: AnalyzeMode.js,
        ),
      );
      _ruleCache[ruleStr] = rules;
      return rules;
    }

    // 处理 || 备用规则：先尝试第一个，为空则尝试第二个。
    // 摊平进同一列表，用 isAlternativeStart 保留分支边界供取值时分组。
    if (ruleStr.contains('||')) {
      final alternatives = ruleStr.split('||');
      for (final alt in alternatives) {
        final trimmed = alt.trim();
        if (trimmed.isEmpty) continue;
        final altRules = _splitSourceRule(trimmed);
        if (altRules.isEmpty) continue;
        rules.add(altRules.first.asAlternativeStart());
        rules.addAll(altRules.skip(1));
      }
      _ruleCache[ruleStr] = rules;
      return rules;
    }

    // 处理多行规则：JSONPath + @js: 代码
    // 例如: $.serialID\n@js:...
    // 需要分割成两个规则：JSONPath 提取值，JS 处理值
    if (ruleStr.contains('\n@js:') || ruleStr.contains('\njs:')) {
      final lines = ruleStr.split('\n');
      final jsonPathPart = lines[0].trim();
      final jsPart = lines.sublist(1).join('\n').trim();

      if (jsonPathPart.isNotEmpty) {
        // 添加 JSONPath 规则
        final jsonMode = _detectMode(jsonPathPart);
        rules.add(
          _sourceRule(rule: _stripModePrefix(jsonPathPart), mode: jsonMode),
        );
      }

      if (jsPart.isNotEmpty) {
        // 添加 JS 规则
        rules.add(
          _sourceRule(rule: _stripModePrefix(jsPart), mode: AnalyzeMode.js),
        );
      }

      _ruleCache[ruleStr] = rules;
      return rules;
    }

    // 处理 ## 替换规则：rule##regex##replacement 或 ##regex##replacement###
    // 注意：如果是模板语法 {{...}}，不应该在这里分割 ##
    final inlineJsIndex = _inlineJsIndex(ruleStr);
    if (inlineJsIndex > 0) {
      final selectorPart = ruleStr.substring(0, inlineJsIndex).trim();
      final jsPart = ruleStr.substring(inlineJsIndex).trim();
      if (selectorPart.isNotEmpty) {
        rules.add(
          _sourceRule(
            rule: _stripModePrefix(selectorPart),
            mode: _detectMode(selectorPart),
          ),
        );
      }
      if (jsPart.isNotEmpty) {
        rules.add(
          _sourceRule(rule: _stripModePrefix(jsPart), mode: AnalyzeMode.js),
        );
      }
      _ruleCache[ruleStr] = rules;
      return rules;
    }

    String? replaceRegex;
    String? replacement;
    String cleanRule = ruleStr;
    bool isOnlyOne = false; // 正则 OnlyOne 模式

    // 检查是否包含模板语法 {{...}}，支持规则中任意位置的模板
    // 例如: "☁️ 更新时间：\n\n{{@@.block_txt2@tag.p.6@text##更新时间：}}"
    if (ruleStr.contains('{{')) {
      // 检查是否包含模板
      final templatePattern = RegExp(r'\{\{.*?\}\}', dotAll: true);
      final matches = templatePattern.allMatches(ruleStr).toList();

      if (matches.isNotEmpty) {
        // 包含模板，整体作为一个规则，不分割 ##
        Logger.module('rule', '检测到模板语法，不分割 ##', tag: 'Rule');
        rules.add(_sourceRule(rule: ruleStr, mode: AnalyzeMode.css));
        _ruleCache[ruleStr] = rules;
        return rules;
      }
    }

    if (ruleStr.contains('##')) {
      // 检查是否为 OnlyOne 模式（以 ### 结尾）
      if (ruleStr.endsWith('###')) {
        isOnlyOne = true;
        // 去掉末尾的 ###
        final withoutTrailing = ruleStr.substring(0, ruleStr.length - 3);
        final parts = withoutTrailing.split('##');
        if (parts.length >= 2) {
          cleanRule = parts[0]; // 可能为空（OnlyOne 模式下通常为空）
          replaceRegex = parts[1];
          replacement = parts.length >= 3 ? parts[2] : '';
        }
      } else {
        final parts = ruleStr.split('##');
        if (parts.length >= 2) {
          cleanRule = parts[0];
          replaceRegex = parts[1];
          replacement = parts.length >= 3 ? parts[2] : '';
        }
      }
    }

    final mode = _detectMode(cleanRule);
    final finalRule = _stripModePrefix(cleanRule);

    rules.add(
      _sourceRule(
        rule: finalRule,
        mode: mode,
        replaceRegex: replaceRegex,
        replacement: replacement,
        isOnlyOne: isOnlyOne,
      ),
    );

    _ruleCache[ruleStr] = rules;
    return rules;
  }

  int _inlineJsIndex(String rule) {
    final atIndex = rule.indexOf('@js:');
    final plainIndex = rule.indexOf('js:');
    final candidates = [
      if (atIndex > 0) atIndex,
      if (plainIndex > 0) plainIndex,
    ]..sort();
    for (final index in candidates) {
      final previous = rule[index - 1];
      if (previous == '@' || previous == '\n' || previous == '\r') continue;
      return index;
    }
    return -1;
  }

  AnalyzeMode _detectMode(String rule) {
    final lowerRule = rule.toLowerCase();
    // +AllInOne 模式：整个规则是 JS 表达式，返回列表
    if (rule.startsWith('+')) return AnalyzeMode.js;
    // :AllInOne 模式：整个规则是正则表达式
    if (rule.startsWith(':')) return AnalyzeMode.regex;
    if (lowerRule.startsWith('@css:')) return AnalyzeMode.css;
    if (lowerRule.startsWith('css:')) return AnalyzeMode.css;
    if (lowerRule.startsWith('@xpath:') || lowerRule.startsWith('xpath:')) {
      return AnalyzeMode.xpath;
    }
    if (lowerRule.startsWith('@json:') || lowerRule.startsWith('json:')) {
      return AnalyzeMode.json;
    }
    if (lowerRule.startsWith('@regex:') || lowerRule.startsWith('regex:')) {
      return AnalyzeMode.regex;
    }
    if (lowerRule.startsWith('@js:') || lowerRule.startsWith('js:')) {
      return AnalyzeMode.js;
    }
    if (rule.startsWith('//') || rule.startsWith('./')) {
      return AnalyzeMode.xpath;
    }
    if (rule.startsWith(r'$.')) return AnalyzeMode.json;
    return AnalyzeMode.css;
  }

  bool _isWholeJsRule(String rule) {
    final trimmed = rule.trimLeft();
    final lowerRule = trimmed.toLowerCase();
    return lowerRule.startsWith('@js:') ||
        lowerRule.startsWith('js:') ||
        trimmed.startsWith('+') ||
        _isPureJsTagRule(trimmed);
  }

  String _stripModePrefix(String rule) {
    // 处理 +AllInOne 前缀
    if (rule.startsWith('+')) return rule.substring(1);
    // 处理 :AllInOne 前缀（正则）
    if (rule.startsWith(':')) return rule.substring(1);
    final prefixes = [
      '@css:',
      '@xpath:',
      '@json:',
      '@regex:',
      '@js:',
      'css:',
      'xpath:',
      'json:',
      'regex:',
      'js:',
    ];
    final lowerRule = rule.toLowerCase();
    for (final prefix in prefixes) {
      if (lowerRule.startsWith(prefix)) {
        return rule.substring(prefix.length);
      }
    }
    final jsTagMatch = RegExp(
      r'^\s*<js>([\s\S]*)</js>\s*$',
      caseSensitive: false,
    ).firstMatch(rule);
    if (jsTagMatch != null) {
      return jsTagMatch.group(1) ?? '';
    }
    return rule;
  }

  void put(String key, String value) {
    _variables[key] = value;
  }

  String get(String key) {
    return _variables[key] ?? '';
  }

  /// 设置 book 对象属性，供 JS 中使用 book.xxx
  void setBook(Map<String, String> bookInfo) {
    _bookInfo.clear();
    _bookInfo.addAll(bookInfo);
  }

  /// 设置 chapter 对象属性，供 JS 中使用 chapter.xxx
  void setChapter(Map<String, String> chapterInfo) {
    _chapterInfo.clear();
    _chapterInfo.addAll(chapterInfo);
  }

  /// 设置 source 对象属性，供 JS 中使用 source.xxx
  void setSource(Map<String, String> sourceInfo) {
    _sourceInfo.clear();
    _sourceInfo.addAll(sourceInfo);
    final sourceUrl =
        sourceInfo['bookSourceUrl'] ?? sourceInfo['sourceUrl'] ?? '';
    if (sourceUrl.trim().isEmpty) return;
    final storedVariable = SourceVariableStore.variableForSourceUrl(sourceUrl);
    if (storedVariable != null) {
      _sourceInfo['variable'] =
          SourceVariableUtils.merge(
            sourceInfo['variable'],
            SourceVariableUtils.decode(storedVariable),
          ) ??
          storedVariable;
    }
    _args
      ..clear()
      ..addAll(SourceArgsStore.argsForSourceUrl(sourceUrl));
  }

  void _installVariableBridge(JsRuntime runtime) {
    final ruleVars = <String, String>{..._variables};
    final bookVars = _decodeVariableMap(_bookInfo['variable']);
    final chapterVars = _decodeVariableMap(_chapterInfo['variable']);
    final sourceVars = _decodeVariableMap(_sourceInfo['variable']);

    runtime.evaluate('''
      var __ruleVariables = ${_mapToJsObject(ruleVars)};
      var __bookVariables = ${_mapToJsObject(bookVars)};
      var __chapterVariables = ${_mapToJsObject(chapterVars)};
      var __sourceVariables = ${_mapToJsObject(sourceVars)};
      var __sourceArgs = ${_mapToJsObject(_args)};
      var __javaPutVariables = {};
      var __storedBookVariables = {};
      var __storedChapterVariables = {};
      var __storedSourceVariables = {};
      var __startBrowserRequests = [];
      var __toastMessages = [];

      (function() {
        function asString(value) {
          if (value === undefined || value === null) return '';
          return String(value);
        }

        function getFrom(map, key) {
          key = asString(key);
          if (!map) return '';
          if (Object.prototype.hasOwnProperty.call(map, key)) {
            return asString(map[key]);
          }
          return '';
        }

        function putTo(map, key, value, storedMap) {
          key = asString(key);
          value = asString(value);
          map[key] = value;
          if (storedMap) {
            storedMap[key] = value;
            __javaPutVariables[key] = value;
          }
          return value;
        }

        function attachVariableApi(target, variables, storedMap) {
          if (!target) return;
          target.__variables = variables || {};
          target.getVariable = function(key) {
            var value = getFrom(target.__variables, key);
            if (value !== '') return value;
            return getFrom(target, key);
          };
          target.putVariable = function(key, value) {
            return putTo(target.__variables, key, value, storedMap);
          };
          target.getVariables = function() {
            return target.__variables;
          };
          target.get = target.getVariable;
          target.put = target.putVariable;
        }

        attachVariableApi(book, __bookVariables, __storedBookVariables);
        attachVariableApi(chapter, __chapterVariables, __storedChapterVariables);
        attachVariableApi(source, __sourceVariables, __storedSourceVariables);

        if (typeof java === 'undefined' || java === null) { java = {}; }
        java.get = function(key) {
          key = asString(key);
          if (key === 'bookName' && book && book.name) return asString(book.name);
          if (key === 'title' && chapter && chapter.title) return asString(chapter.title);
          return getFrom(__chapterVariables, key) ||
              getFrom(__bookVariables, key) ||
              getFrom(__ruleVariables, key) ||
              getFrom(__sourceVariables, key);
        };
        java.put = function(key, value) {
          var stored = putTo(__ruleVariables, key, value, __javaPutVariables);
          if (chapter && chapter.__variables) putTo(chapter.__variables, key, value, null);
          else if (book && book.__variables) putTo(book.__variables, key, value, null);
          else if (source && source.__variables) putTo(source.__variables, key, value, null);
          return stored;
        };
        java.getArgs = function(key) {
          if (arguments.length === 0 || key === undefined || key === null) {
            return __sourceArgs;
          }
          return getFrom(__sourceArgs, key);
        };
        java.saveArgs = function(key, value) {
          if (key && typeof key === 'object') {
            for (var itemKey in key) {
              if (Object.prototype.hasOwnProperty.call(key, itemKey)) {
                putTo(__sourceArgs, itemKey, key[itemKey], false);
              }
            }
            return __sourceArgs;
          }
          return putTo(__sourceArgs, key, value, false);
        };
        java.getVariable = java.get;
        java.putVariable = java.put;
        java.getVariables = function() { return __ruleVariables; };
        globalThis.getArgs = java.getArgs;
        globalThis.saveArgs = java.saveArgs;
        java.toast = function(msg) {
          __toastMessages.push(asString(msg));
          return asString(msg);
        };
        java.startBrowser = function(url, title) {
          var item = {
            url: asString(url),
            title: asString(title),
            awaitResult: false,
            refetchAfterSuccess: false
          };
          __startBrowserRequests.push(item);
          return item.url;
        };
        function callableValue(value) {
          var text = asString(value);
          var fn = function() { return text; };
          fn.toString = function() { return text; };
          fn.valueOf = function() { return text; };
          return fn;
        }
        java.startBrowserAwait = function(url, title, refetchAfterSuccess) {
          var item = {
            url: asString(url),
            title: asString(title),
            awaitResult: true,
            refetchAfterSuccess: refetchAfterSuccess !== false
          };
          __startBrowserRequests.push(item);
          var body = '';
          return {
            raw: {
              request: { url: item.url },
              code: 200,
              message: 'OK'
            },
            url: callableValue(item.url),
            body: callableValue(body),
            code: callableValue(200),
            message: callableValue('OK'),
            headers: function() { return {}; },
            isSuccessful: callableValue(true),
            errorBody: function() { return null; },
            toString: function() { return 'Response{code=200, message=OK, url=' + item.url + '}'; }
          };
        };
      })();
      var getVariable = java.getVariable;
      var putVariable = java.putVariable;
      var getVariables = java.getVariables;
    ''');
  }

  void _syncBridgeState(JsRuntime runtime) {
    try {
      final stateRaw = runtime.evaluate('''
        JSON.stringify({
          vars: typeof __ruleVariables === 'undefined' ? {} : __ruleVariables,
          putVars: typeof __javaPutVariables === 'undefined' ? {} : __javaPutVariables,
          bookVars: typeof __storedBookVariables === 'undefined' ? {} : __storedBookVariables,
          chapterVars: typeof __storedChapterVariables === 'undefined' ? {} : __storedChapterVariables,
          sourceVars: typeof __storedSourceVariables === 'undefined' ? {} : __storedSourceVariables,
          args: typeof __sourceArgs === 'undefined' ? {} : __sourceArgs,
          startBrowser: typeof __startBrowserRequests === 'undefined' ? [] : __startBrowserRequests
        })
      ''');
      if (stateRaw == null || stateRaw.toString().isEmpty) return;
      final decoded = json.decode(stateRaw.toString());
      if (decoded is! Map) return;

      final vars = decoded['vars'];
      if (vars is Map) {
        for (final entry in vars.entries) {
          _variables[entry.key.toString()] = entry.value?.toString() ?? '';
        }
      }

      final putVars = decoded['putVars'];
      if (putVars is Map) {
        for (final entry in putVars.entries) {
          final key = entry.key.toString();
          final value = entry.value?.toString() ?? '';
          _variables[key] = value;
          _storedVariables[key] = value;
        }
      }

      void syncScopedVariables(Object? raw, Map<String, String> scopedStore) {
        if (raw is! Map) return;
        for (final entry in raw.entries) {
          final key = entry.key.toString();
          final value = entry.value?.toString() ?? '';
          scopedStore[key] = value;
          _storedVariables[key] = value;
        }
      }

      syncScopedVariables(decoded['bookVars'], _storedBookVariables);
      syncScopedVariables(decoded['chapterVars'], _storedChapterVariables);
      syncScopedVariables(decoded['sourceVars'], _storedSourceVariables);
      if (_storedSourceVariables.isNotEmpty) {
        final sourceUrl =
            _sourceInfo['bookSourceUrl'] ?? _sourceInfo['sourceUrl'] ?? '';
        if (sourceUrl.trim().isNotEmpty) {
          final merged = SourceVariableStore.mergeInMemory(
            sourceUrl,
            _storedSourceVariables,
            fallback: _sourceInfo['variable'],
          );
          if (merged != null) _sourceInfo['variable'] = merged;
        }
      }

      final args = decoded['args'];
      if (args is Map) {
        _args.clear();
        for (final entry in args.entries) {
          _args[entry.key.toString()] = entry.value?.toString() ?? '';
        }
        final sourceUrl =
            _sourceInfo['bookSourceUrl'] ?? _sourceInfo['sourceUrl'] ?? '';
        if (sourceUrl.trim().isNotEmpty) {
          SourceArgsStore.saveInMemory(sourceUrl, _args);
        }
      }

      final browserItems = decoded['startBrowser'];
      if (browserItems is List) {
        for (final item in browserItems) {
          if (item is! Map) continue;
          final url = item['url']?.toString() ?? '';
          if (url.isEmpty) continue;
          final title = item['title']?.toString() ?? '';
          final awaitResult =
              item['awaitResult'] == true ||
              item['awaitResult'].toString() == 'true';
          final refetchAfterSuccess =
              item['refetchAfterSuccess'] == true ||
              item['refetchAfterSuccess'].toString() == 'true';
          final exists = _startBrowserRequests.any(
            (request) =>
                request.url == url &&
                request.title == title &&
                request.awaitResult == awaitResult,
          );
          if (!exists) {
            _startBrowserRequests.add(
              JsStartBrowserRequest(
                url: url,
                title: title,
                awaitResult: awaitResult,
                refetchAfterSuccess: refetchAfterSuccess,
              ),
            );
          }
        }
      }
    } catch (e) {
      Logger.warning('JS bridge state sync failed', tag: 'Js', error: e);
    }
  }

  static Map<String, String> _decodeVariableMap(String? raw) {
    if (raw == null || raw.trim().isEmpty) return {};
    try {
      final decoded = json.decode(raw);
      if (decoded is Map) {
        return decoded.map(
          (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
        );
      }
    } catch (_) {}
    return {};
  }

  static String _mapToJsObject(Map<String, String> map) => json.encode(map);
}
