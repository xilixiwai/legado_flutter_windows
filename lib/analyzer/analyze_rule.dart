import 'dart:convert';
import 'analyze_by_jsoup.dart';
import 'analyze_by_xpath.dart';
import 'analyze_by_jsonpath.dart';
import 'js_runtime.dart';
import 'rule_analyzer.dart';
import '../utils/logger.dart';
import '../utils/source_args_store.dart';
import '../utils/source_info_map_store.dart';
import '../utils/source_variable_store.dart';
import '../utils/source_variable_utils.dart';
import '../utils/text_sanitizer.dart';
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

/// A value returned by an element rule, retaining regex captures when the
/// element was produced by a regex AllInOne stage.
class AnalyzeElementResult {
  final String value;
  final List<String?>? captureGroups;

  const AnalyzeElementResult({required this.value, this.captureGroups});
}

class SourceRule {
  final String rule;
  final AnalyzeMode mode;
  final String? replaceRegex;
  final String? replacement;
  final bool replaceFirst;
  final bool isOnlyOne; // 正则 OnlyOne 模式
  final Map<String, String> putMap;
  final bool isCaptureLiteral;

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
    this.isCaptureLiteral = false,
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
    isCaptureLiteral: isCaptureLiteral,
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
  String? _redirectUrl;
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
  List<String?>? _regexGroups;
  bool _preserveRegexGroups = false;
  final List<JsStartBrowserRequest> _startBrowserRequests = [];
  final Map<String, List<SourceRule>> _ruleCache = {};

  // ignore: prefer_initializing_formals
  AnalyzeRule({String? baseUrl, String? redirectUrl}) : _baseUrl = baseUrl {
    if (redirectUrl != null) setRedirectUrl(redirectUrl);
  }

  /// Keep the script's original base separate from the page that supplied
  /// relative links. A data payload or invalid URL must not replace that page.
  AnalyzeRule setRedirectUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri != null && UrlUtils.isHttpUrl(url) && uri.host.isNotEmpty) {
      _redirectUrl = url;
    }
    return this;
  }

  AnalyzeRule setContent(dynamic content, {String? baseUrl}) {
    _content = content;
    _regexGroups = null;
    _preserveRegexGroups = false;
    if (baseUrl != null) _baseUrl = baseUrl;
    _isJson = _checkIsJson(content);
    return this;
  }

  /// Capture groups used by subsequent rule-template interpolation.
  ///
  /// A null value means that no regex capture context is available. An empty
  /// list is a valid context and therefore causes out-of-range `$n` tokens to
  /// be omitted, matching Android's List-based rule expansion.
  List<String?>? get regexGroups =>
      _regexGroups == null ? null : List<String?>.unmodifiable(_regexGroups!);

  /// Sets the capture context consumed by later rule stages.
  AnalyzeRule setRegexGroups(List<String?>? groups) {
    _regexGroups = groups == null ? null : List<String?>.from(groups);
    _preserveRegexGroups = groups != null;
    return this;
  }

  /// Returns element values with their regex capture context when available.
  ///
  /// Regex AllInOne rules (`:pattern`, `regex:pattern`) return one item per
  /// match, with group zero in [AnalyzeElementResult.value] and all groups in
  /// [AnalyzeElementResult.captureGroups]. Other element rules return their
  /// normal serialized values and a null capture list.
  List<AnalyzeElementResult> getElementResults(String? rule) {
    _regexGroups = null;
    _preserveRegexGroups = false;
    if (rule == null || rule.trim().isEmpty || _content == null) return [];
    final trimmed = rule.trim();
    var actualRule = trimmed;
    var shouldReverse = false;
    if (actualRule.startsWith('-')) {
      shouldReverse = true;
      actualRule = actualRule.substring(1);
    } else if (actualRule.startsWith('+')) {
      actualRule = actualRule.substring(1);
    }

    // A whole JS program owns its logical operators. Splitting it as selector
    // branches would turn an array expression into a boolean/list fragment.
    if (_isWholeJsRule(actualRule)) {
      final values = _getElementHtmlList(_splitSourceRule(actualRule));
      final ordered = shouldReverse ? values.reversed : values;
      return ordered
          .map((value) => AnalyzeElementResult(value: value))
          .toList();
    }

    final combination = _splitOutsideJsTags(actualRule, ['&&', '||', '%%']);
    final parts = combination.parts;
    if (parts.length > 1) {
      List<AnalyzeElementResult> results;
      if (combination.separator == '||') {
        results = <AnalyzeElementResult>[];
        for (final part in parts) {
          final candidate = getElementResults(part.trim());
          if (candidate.isNotEmpty) {
            results = candidate;
            break;
          }
        }
      } else {
        final partResults = parts
            .map((part) => getElementResults(part.trim()))
            .toList();
        results = combination.separator == '%%'
            ? RuleAnalyzer.interleave(partResults)
            : partResults.expand((items) => items).toList();
      }

      final orderedResults = shouldReverse
          ? results.reversed.toList()
          : results;
      _setRegexGroupsFromElementResults(orderedResults);
      return orderedResults;
    }

    final actualRules = _splitSourceRule(actualRule);
    if (actualRules.length == 1 &&
        actualRules.single.mode == AnalyzeMode.regex) {
      try {
        final prepared = _makeUpSourceRule(actualRules.single, _content);
        final rawResults = _getRegexElementResults(_content, prepared.rule);
        final results = prepared.replaceRegex == null
            ? rawResults
            : rawResults
                  .map(
                    (result) => AnalyzeElementResult(
                      value: _replaceRegex(result.value, prepared),
                      captureGroups: result.captureGroups,
                    ),
                  )
                  .toList();
        final orderedResults = shouldReverse
            ? results.reversed.toList()
            : results;
        _regexGroups = orderedResults.isEmpty
            ? null
            : List<String?>.from(orderedResults.first.captureGroups!);
        _preserveRegexGroups = _regexGroups != null;
        return orderedResults;
      } catch (_) {
        _regexGroups = null;
        _preserveRegexGroups = false;
        return [];
      }
    }
    _regexGroups = null;
    final results = getElementHtmlList(
      actualRule,
    ).map((value) => AnalyzeElementResult(value: value)).toList();
    return shouldReverse ? results.reversed.toList() : results;
  }

  void _setRegexGroupsFromElementResults(List<AnalyzeElementResult> results) {
    final groups = results.isEmpty ? null : results.first.captureGroups;
    _regexGroups = groups == null ? null : List<String?>.from(groups);
    _preserveRegexGroups = _regexGroups != null;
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

  String getString(String? rule, {bool isUrl = false, bool unescape = true}) {
    if (rule == null || rule.isEmpty) return '';
    final ruleList = _splitSourceRule(rule);
    final result = _getString(ruleList, isUrl: isUrl);
    return unescape ? TextSanitizer.unescapeHtmlEntities(result) : result;
  }

  static bool _chainRuleLogVerified = false;

  String _getString(List<SourceRule> ruleList, {bool isUrl = false}) {
    dynamic result = _content;
    if (result == null || ruleList.isEmpty) return '';

    // 检查是否是链式规则（JSONPath + JS）
    final isChain =
        ruleList.length > 1 &&
        ruleList.skip(1).any((rule) => !rule.isAlternativeStart);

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

      // 注入 result 变量（链式规则中前一个规则的结果，非链式规则中为当前内容）
      // 不逐条打日志——此方法每章节调用一次，循环内日志会产生大量无意义输出
      dynamic resultForJs;
      if (sourceRule.mode == AnalyzeMode.js) {
        resultForJs = result;
      }
      final hasContinuation =
          i + 1 < ruleList.length && !ruleList[i + 1].isAlternativeStart;

      final ruleResult = _applyRule(
        result,
        madeUpSourceRule,
        previousResult: resultForJs,
        isUrl: isUrl,
        isLiteral: _isLiteralTemplate(sourceRule),
        preserveJsResult: hasContinuation,
      );

      if (ruleResult != null && ruleResult.toString().isNotEmpty) {
        var finalResult = ruleResult;
        if (madeUpSourceRule.replaceRegex != null) {
          finalResult = _replaceRegex(finalResult.toString(), madeUpSourceRule);
        }
        final resultStr = finalResult.toString();

        // 如果是链式规则，将结果传递给下一个规则
        if (hasContinuation) {
          result = finalResult;
          continue;
        }

        if (isUrl &&
            (_redirectUrl ?? _baseUrl) != null &&
            resultStr.isNotEmpty) {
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

  List<String> getStringList(String? rule, {bool isUrl = false}) {
    final values = _getRawStringList(rule);
    if (!isUrl) return values;

    // Finish the whole pipeline before filtering or deduplicating. Doing this
    // inside a branch changes %% row counts and || branch selection.
    return values
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .map(_getAbsoluteUrl)
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList();
  }

  List<String> _getRawStringList(String? rule) {
    if (rule == null || rule.isEmpty) return [];
    if (_isWholeJsRule(rule)) {
      final ruleList = _splitSourceRule(rule);
      return _getStringList(ruleList);
    }
    Logger.module('rule', 'getStringList 收到规则: "$rule"', tag: 'Rule');

    final combination = _splitOutsideJsTags(rule, ['&&', '||', '%%']);
    final parts = combination.parts;

    if (parts.length > 1 && combination.separator == '%%') {
      final results = parts.map((p) => _getRawStringList(p.trim())).toList();
      return RuleAnalyzer.interleave(results);
    }

    // 处理 && 连接规则
    if (parts.length > 1 && combination.separator == '&&') {
      final allResults = <String>[];
      for (final part in parts) {
        final result = _getRawStringList(part.trim());
        allResults.addAll(result);
      }
      return allResults;
    }

    // 处理 || 备选规则
    if (parts.length > 1 && combination.separator == '||') {
      for (final part in parts) {
        final result = _getRawStringList(part.trim());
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

    final combination = _splitOutsideJsTags(actualRule, ['&&', '||', '%%']);
    final parts = combination.parts;

    if (parts.length > 1 && combination.separator == '%%') {
      final results = parts.map((p) => getElementHtmlList(p.trim())).toList();
      return applyOrder(RuleAnalyzer.interleave(results));
    }

    if (parts.length > 1 && combination.separator == '&&') {
      final allResults = <String>[];
      for (final part in parts) {
        allResults.addAll(getElementHtmlList(part.trim()));
      }
      return applyOrder(allResults);
    }

    if (parts.length > 1 && combination.separator == '||') {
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

  List<String> _getStringList(List<SourceRule> ruleList) {
    dynamic result = _content;
    if (result == null || ruleList.isEmpty) return [];

    for (var i = 0; i < ruleList.length; i++) {
      final sourceRule = ruleList[i];
      if (sourceRule.isAlternativeStart && i > 0) result = _content;
      _putRule(sourceRule.putMap);
      final madeUpSourceRule = _makeUpSourceRule(sourceRule, result);
      final ruleResult = _applyRuleList(
        result,
        madeUpSourceRule,
        previousResult: result,
        isLiteral: _isLiteralTemplate(sourceRule),
      );
      if (ruleResult != null) {
        var finalResult = ruleResult;
        if (madeUpSourceRule.replaceRegex != null && finalResult is List) {
          finalResult = finalResult
              .map(
                (e) => _replaceRegex(_stringifyStageValue(e), madeUpSourceRule),
              )
              .toList();
        } else if (madeUpSourceRule.replaceRegex != null) {
          finalResult = _replaceRegex(
            _stringifyStageValue(finalResult),
            madeUpSourceRule,
          );
        }
        if (i + 1 < ruleList.length && !ruleList[i + 1].isAlternativeStart) {
          result = finalResult;
          continue;
        }
        if (finalResult is List && finalResult.isNotEmpty) {
          return finalResult.map(_stringifyStageValue).toList();
        }
        if (finalResult is String && finalResult.isNotEmpty) {
          return finalResult.split('\n');
        }
        if (finalResult is! List) {
          final text = _stringifyStageValue(finalResult);
          if (text.isNotEmpty) return [text];
        }
      }
      if (i + 1 < ruleList.length && !ruleList[i + 1].isAlternativeStart) {
        result = <String>[];
      }
    }

    return [];
  }

  List<String> _getElementHtmlList(List<SourceRule> ruleList) {
    dynamic result = _content;
    if (result == null || ruleList.isEmpty) return [];

    for (var i = 0; i < ruleList.length; i++) {
      final sourceRule = ruleList[i];
      if (sourceRule.isAlternativeStart && i > 0) result = _content;
      _putRule(sourceRule.putMap);
      final madeUpSourceRule = _makeUpSourceRule(sourceRule, result);
      final ruleResult = _applyRuleElementHtmlList(
        result,
        madeUpSourceRule,
        isLiteral: _isLiteralTemplate(sourceRule),
      );
      if (ruleResult != null) {
        var finalResult = ruleResult;
        if (madeUpSourceRule.replaceRegex != null && finalResult is List) {
          finalResult = finalResult
              .map(
                (e) => _replaceRegex(_stringifyStageValue(e), madeUpSourceRule),
              )
              .toList();
        }
        if (i + 1 < ruleList.length && !ruleList[i + 1].isAlternativeStart) {
          result = finalResult;
          continue;
        }
        if (finalResult is List && finalResult.isNotEmpty) {
          return finalResult.map(_stringifyStageValue).toList();
        }
        if (finalResult is! List) {
          final text = _stringifyStageValue(finalResult);
          if (text.isNotEmpty) return [text];
        }
      }
      if (i + 1 < ruleList.length && !ruleList[i + 1].isAlternativeStart) {
        result = <String>[];
      }
    }

    return [];
  }

  dynamic _applyRule(
    dynamic content,
    SourceRule rule, {
    dynamic previousResult,
    bool isUrl = false,
    bool isLiteral = false,
    bool preserveJsResult = false,
  }) {
    try {
      if (_isWholeGetRule(rule.rule)) {
        final key = _wholeGetRuleKey(rule.rule);
        final value = _variables[key] ?? '';
        Logger.module('rule', '@get: $key = $value', tag: 'Rule');
        return value;
      }
      final effectiveRule = rule;
      if (isLiteral || effectiveRule.isCaptureLiteral) {
        return effectiveRule.rule;
      }
      if (effectiveRule.rule.isEmpty && effectiveRule.replaceRegex != null) {
        return content;
      }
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

      final processedRule = effectiveRule.rule;

      dynamic result;
      switch (effectiveRule.mode) {
        case AnalyzeMode.js:
          result = preserveJsResult
              ? _evalJSList(
                  processedRule,
                  content,
                  result: previousResult,
                  preserveResult: true,
                )
              : _evalJS(processedRule, content, result: previousResult);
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
              : _getCssString(content, processedRule, firstOnly: isUrl);
          break;
        default:
          result = _autoDetectAndGetString(content, processedRule);
          break;
      }
      return result;
    } on SourceJsLibraryException {
      rethrow;
    } catch (e) {
      return null;
    }
  }

  dynamic _applyRuleList(
    dynamic content,
    SourceRule rule, {
    dynamic previousResult,
    bool isLiteral = false,
  }) {
    if (_isWholeGetRule(rule.rule)) {
      final value = _variables[_wholeGetRuleKey(rule.rule)] ?? '';
      return value.isEmpty ? <String>[] : [value];
    }
    final effectiveRule = rule;
    if (isLiteral || effectiveRule.isCaptureLiteral) {
      return effectiveRule.rule.isEmpty ? <String>[] : [effectiveRule.rule];
    }
    if (effectiveRule.rule.isEmpty && effectiveRule.replaceRegex != null) {
      return content is List ? content : [content?.toString() ?? ''];
    }
    if (_isWholeGetRule(effectiveRule.rule)) {
      final value = _variables[_wholeGetRuleKey(effectiveRule.rule)] ?? '';
      return value.isEmpty ? <String>[] : [value];
    }
    switch (effectiveRule.mode) {
      case AnalyzeMode.js:
        return _evalJSList(
          effectiveRule.rule,
          content,
          result: previousResult,
          preserveResult: true,
        );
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

  dynamic _applyRuleElementHtmlList(
    dynamic content,
    SourceRule rule, {
    bool isLiteral = false,
  }) {
    if (_isWholeGetRule(rule.rule)) {
      final value = _variables[_wholeGetRuleKey(rule.rule)] ?? '';
      return value.isEmpty ? <String>[] : [value];
    }
    final effectiveRule = rule;
    if (isLiteral || effectiveRule.isCaptureLiteral) {
      return effectiveRule.rule.isEmpty ? <String>[] : [effectiveRule.rule];
    }
    if (_isWholeGetRule(effectiveRule.rule)) {
      final value = _variables[_wholeGetRuleKey(effectiveRule.rule)] ?? '';
      return value.isEmpty ? <String>[] : [value];
    }
    switch (effectiveRule.mode) {
      case AnalyzeMode.js:
        return _evalJSList(
          effectiveRule.rule,
          content,
          result: content,
          preserveResult: true,
        );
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
    if (rule.startsWith('/') || rule.startsWith('./')) {
      return _getXPathString(content, rule);
    }
    return _getCssString(content, rule);
  }

  List<String> _autoDetectAndGetStringList(dynamic content, String rule) {
    if (_isJson) return _getJsonStringList(content, rule);
    if (rule.startsWith('/') || rule.startsWith('./')) {
      return _getXPathStringList(content, rule);
    }
    return _getCssStringList(content, rule);
  }

  List<String> _autoDetectAndGetElementHtmlList(dynamic content, String rule) {
    if (_isJson) return _getJsonStringList(content, rule);
    if (rule.startsWith('/') || rule.startsWith('./')) {
      return _getXPathElementHtmlList(content, rule);
    }
    return _getCssElementHtmlList(content, rule);
  }

  String _getCssString(dynamic content, String rule, {bool firstOnly = false}) {
    try {
      final analyzer = AnalyzeByJSoup(content.toString());
      final values = analyzer.getStringList(rule);
      return firstOnly
          ? (values.isEmpty ? '' : values.first)
          : values.join('\n');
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
      return analyzer.getStringList(rule).join('\n');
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
      return result.join('\n');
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
      final results = _getRegexElementResults(content, rule);
      return results.isNotEmpty ? results.first.value : '';
    } catch (e) {
      return '';
    }
  }

  List<String> _getRegexStringList(dynamic content, String rule) {
    try {
      return _getRegexElementResults(
        content,
        rule,
      ).map((result) => result.value).toList();
    } catch (e) {
      return [];
    }
  }

  List<AnalyzeElementResult> _getRegexElementResults(
    dynamic content,
    String rule,
  ) {
    final rules = rule.split('&&');
    if (rules.isEmpty || rules.any((part) => part.isEmpty)) {
      _regexGroups = null;
      return [];
    }

    var current = content?.toString() ?? '';
    for (var index = 0; index < rules.length; index++) {
      final pattern = RegExp(rules[index], dotAll: true);
      final matches = pattern.allMatches(current).toList();
      if (matches.isEmpty) {
        if (!_preserveRegexGroups) _regexGroups = null;
        return [];
      }
      if (index + 1 < rules.length) {
        current = matches.map((match) => match.group(0) ?? '').join();
        continue;
      }

      final results = matches
          .map(
            (match) => AnalyzeElementResult(
              value: match.group(0) ?? '',
              captureGroups: List<String?>.generate(
                match.groupCount + 1,
                match.group,
              ),
            ),
          )
          .toList();
      if (!_preserveRegexGroups) {
        _regexGroups = results.isEmpty
            ? null
            : List<String?>.from(results.first.captureGroups!);
      }
      return results;
    }
    if (!_preserveRegexGroups) _regexGroups = null;
    return [];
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
        runtime.setGlobalExpression('book', _mapToJsObject(_bookInfo));
      } else {
        runtime.setGlobalExpression('book', '{kind: "", name: ""}');
      }

      // 注入 chapter 对象（始终注入）
      if (_chapterInfo.isNotEmpty) {
        runtime.setGlobalExpression('chapter', _mapToJsObject(_chapterInfo));
      } else {
        runtime.setGlobalExpression('chapter', '{title: "", url: ""}');
      }

      // 注入 source 对象（始终注入）
      if (_sourceInfo.isNotEmpty) {
        runtime.setGlobalExpression('source', _mapToJsObject(_sourceInfo));
      } else {
        runtime.setGlobalExpression('source', '{}');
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
        wrappedCode,
        ruleHandlers,
        prelude: _ruleBridgePrelude(),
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
              retryCode,
              ruleHandlers,
              prelude: _ruleBridgePrelude(),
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
    } on SourceJsLibraryException {
      rethrow;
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
      final rule = AnalyzeRule(
        baseUrl: bridgeBaseUrl,
        redirectUrl: _redirectUrl,
      );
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
              return rule.getString(
                rawRule,
                isUrl: decoded['isUrl'] == true,
                unescape: decoded['unescape'] != false,
              );
            case 'getStringList':
              return json.encode(
                rule.getStringList(rawRule, isUrl: decoded['isUrl'] == true),
              );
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
        java.getString = function(rule, isUrl, unescape) {
          return callRuleBridge({
            action: 'getString',
            rule: String(rule || ''),
            isUrl: !!isUrl,
            unescape: unescape !== false
          });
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

  String _stringifyStageValue(dynamic value) => value is Map || value is List
      ? json.encode(value)
      : value?.toString() ?? '';

  dynamic _evalJSList(
    String code,
    dynamic content, {
    dynamic result,
    bool preserveResult = false,
  }) {
    final simpleList = _evalSimpleJsListFallback(code, content);
    if (!preserveResult &&
        _isSimpleJsListLiteral(code) &&
        simpleList.isNotEmpty) {
      return simpleList;
    }

    final wrappedCode =
        'var __legado_list_value__ = (function() { ${_addImplicitReturn(code)} })(); return JSON.stringify(__legado_list_value__);';
    final jsonText = _evalJS(wrappedCode, content, result: result);
    if (jsonText.isEmpty) return _evalSimpleJsListFallback(code, content);

    try {
      final decoded = json.decode(jsonText);
      if (preserveResult) return decoded;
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
      if (decoded is String) {
        return decoded.isEmpty ? [] : decoded.split('\n');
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

  /// Interpolate a stage once, then split its final replacement suffix.
  SourceRule _makeUpSourceRule(SourceRule rule, dynamic content) {
    final templateReplacementStart = rule.rule.contains('{{')
        ? _findTemplateReplacementStart(rule.rule)
        : null;
    // A whole @get is a value stage. Keep its identity so its value is not
    // subsequently interpreted as a CSS selector by the prepared stage.
    String? effectiveRule = rule.rule;
    if (!_isWholeGetRule(rule.rule)) {
      if (templateReplacementStart == null) {
        effectiveRule = _makeUpRuleText(rule.rule, content);
      } else {
        final prefix = _makeUpRuleText(
          rule.rule.substring(0, templateReplacementStart),
          content,
        );
        final suffix = _makeUpRuleText(
          rule.rule.substring(templateReplacementStart),
          content,
          interpolateCaptureGroups: false,
        );
        effectiveRule = '${prefix ?? ''}${suffix ?? ''}';
      }
    }
    final lowerOriginalRule = rule.rule.trimLeft().toLowerCase();
    final captureInterpolatedRule = templateReplacementStart == null
        ? rule.rule
        : rule.rule.substring(0, templateReplacementStart);
    final isCaptureLiteral =
        rule.isCaptureLiteral ||
        (_regexGroups != null &&
            _containsCaptureToken(captureInterpolatedRule) &&
            !lowerOriginalRule.startsWith('@regex:') &&
            !lowerOriginalRule.startsWith('regex:'));
    // `$n` is a rule-template token only before the `##` suffix. The suffix
    // replacement itself has independent regex replacement semantics.
    var effectiveReplaceRegex = _makeUpRuleText(
      rule.replaceRegex,
      content,
      interpolateCaptureGroups: false,
    );
    var effectiveReplacement = _makeUpRuleText(
      rule.replacement,
      content,
      interpolateCaptureGroups: false,
    );
    var replaceFirst = rule.replaceFirst;
    if (rule.rule.contains('{{') && effectiveRule != null) {
      final parts = effectiveRule.split('##');
      effectiveRule = parts.first.trim();
      if (parts.length > 1) effectiveReplaceRegex = parts[1];
      if (parts.length > 2) effectiveReplacement = parts[2];
      if (parts.length > 3) replaceFirst = true;
    }
    if (effectiveRule == rule.rule &&
        effectiveReplaceRegex == rule.replaceRegex &&
        effectiveReplacement == rule.replacement &&
        replaceFirst == rule.replaceFirst &&
        isCaptureLiteral == rule.isCaptureLiteral) {
      return rule;
    }
    final strippedRule = _stripModePrefix((effectiveRule ?? '').trim());
    return SourceRule(
      rule: strippedRule,
      mode: rule.mode == AnalyzeMode.js || rule.mode == AnalyzeMode.regex
          ? rule.mode
          : _detectMode(effectiveRule ?? ''),
      replaceRegex: effectiveReplaceRegex,
      replacement: effectiveReplacement,
      replaceFirst: replaceFirst,
      isOnlyOne: rule.isOnlyOne,
      putMap: rule.putMap,
      isCaptureLiteral: isCaptureLiteral,
      isAlternativeStart: rule.isAlternativeStart,
    );
  }

  int? _findTemplateReplacementStart(String value) {
    var templateDepth = 0;
    for (var index = 0; index < value.length - 1; index++) {
      if (value.startsWith('{{', index)) {
        templateDepth++;
        index++;
      } else if (templateDepth > 0 && value.startsWith('}}', index)) {
        templateDepth--;
        index++;
      } else if (templateDepth == 0 && value.startsWith('##', index)) {
        return index;
      }
    }
    return null;
  }

  bool _containsCaptureToken(String value) =>
      RegExp(r'\$(\d{1,2})').hasMatch(value);

  String? _makeUpRuleText(
    String? value,
    dynamic content, {
    bool interpolateCaptureGroups = true,
  }) {
    if (value == null || value.isEmpty) return value;
    var result = value;
    if (interpolateCaptureGroups) {
      result = _replaceCaptureTokens(result);
    }
    result = result.replaceAllMapped(
      RegExp(r'@get:\{([^}]+)\}', caseSensitive: false),
      (match) => _variables[match.group(1)?.trim() ?? ''] ?? '',
    );
    if (!result.contains('{{')) return result;

    result = result.replaceAllMapped(RegExp(r'\{\{([\s\S]*?)\}\}'), (match) {
      var inner = match.group(1)?.trim() ?? '';
      if (inner.isEmpty) return '';
      if (inner.startsWith('@@')) {
        inner = inner.substring(2);
        return _getString(_splitSourceRule(inner));
      }
      if (_looksLikeNestedRule(inner)) {
        return _getString(_splitSourceRule(inner));
      }
      return _evalJS(inner, content, result: content);
    });
    return result;
  }

  String _replaceCaptureTokens(String value) {
    final groups = _regexGroups;
    if (groups == null) return value;
    return value.replaceAllMapped(RegExp(r'\$(\d{1,2})'), (match) {
      final token = match.group(0)!;
      final index = int.parse(match.group(1)!);
      // Rule-template `$0` is deliberately literal. `$0` in a `##`
      // replacement remains handled by _expandRegexReplacement instead.
      if (index == 0) return token;
      if (index >= groups.length) return '';
      return groups[index] ?? '';
    });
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
        trimmed.startsWith('/') ||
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

  bool _isLiteralTemplate(SourceRule rule) =>
      rule.mode != AnalyzeMode.js &&
      rule.rule.contains('{{') &&
      !_templateLooksLikeDynamicRule(rule.rule);

  static final _jsTagPattern = RegExp(
    r'<js>([\s\S]*?)</js>',
    caseSensitive: false,
  );

  // Selector combinations must not consume operators in tagged JS programs.
  // Restore the exact tag text after RuleAnalyzer handles selector nesting.
  ({List<String> parts, String separator}) _splitOutsideJsTags(
    String rule,
    List<String> separators,
  ) {
    var marker = '__LEGADO_JS_STAGE__';
    while (rule.contains(marker)) {
      marker += '_';
    }
    final stages = <String, String>{};
    final protected = rule.replaceAllMapped(_jsTagPattern, (match) {
      final token = '$marker${stages.length}__';
      stages[token] = match.group(0)!;
      return token;
    });
    final analyzer = RuleAnalyzer(protected, code: true);
    final parts = analyzer.splitRule(separators).map((part) {
      for (final stage in stages.entries) {
        part = part.replaceAll(stage.key, stage.value);
      }
      return part;
    }).toList();
    return (parts: parts, separator: analyzer.elementsType);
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
      isCaptureLiteral: false,
      putMap: extracted.putMap,
    );
  }

  String _replaceRegex(String result, SourceRule rule) {
    if (rule.replaceRegex == null) return result;
    try {
      final pattern = rule.replaceRegex!;
      final replacement = rule.replacement ?? '';
      final firstMatchOnly = rule.replaceFirst || rule.isOnlyOne;
      try {
        final regex = RegExp(pattern, multiLine: true);
        if (firstMatchOnly) {
          // Android's ### mode selects the first match, then replaces within
          // that match. It does not retain the surrounding selected text.
          final match = regex.firstMatch(result);
          if (match == null) return '';
          return match
              .group(0)!
              .replaceFirstMapped(
                regex,
                (match) => _expandRegexReplacement(match, replacement),
              );
        }
        return result.replaceAllMapped(
          regex,
          (match) => _expandRegexReplacement(match, replacement),
        );
      } catch (_) {
        if (firstMatchOnly) return replacement;
        return result.replaceAll(pattern, replacement);
      }
    } catch (e) {
      return result;
    }
  }

  String _expandRegexReplacement(Match match, String replacement) {
    final output = StringBuffer();
    for (var index = 0; index < replacement.length; index++) {
      final character = replacement[index];
      if (character == r'\') {
        if (++index >= replacement.length) {
          throw const FormatException('Trailing regex replacement escape');
        }
        output.write(replacement[index]);
      } else if (character == r'$') {
        if (++index >= replacement.length) {
          throw const FormatException('Missing regex replacement group');
        }
        if (replacement[index] == '{') {
          final end = replacement.indexOf('}', index + 1);
          if (end < 0 || match is! RegExpMatch) {
            throw const FormatException('Invalid named replacement group');
          }
          output.write(
            match.namedGroup(replacement.substring(index + 1, end)) ?? '',
          );
          index = end;
          continue;
        }
        final firstGroup = int.tryParse(replacement[index]);
        if (firstGroup == null || firstGroup > match.groupCount) {
          throw const FormatException('Invalid regex replacement group');
        }
        var group = firstGroup;
        while (index + 1 < replacement.length) {
          final digit = int.tryParse(replacement[index + 1]);
          if (digit == null || group * 10 + digit > match.groupCount) break;
          group = group * 10 + digit;
          index++;
        }
        output.write(match.group(group) ?? '');
      } else {
        output.write(character);
      }
    }
    return output.toString();
  }

  String _getAbsoluteUrl(String url) {
    final linkBase = _redirectUrl ?? _baseUrl;
    if (linkBase == null) return url;
    return UrlUtils.absolute(url, linkBase);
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
    final alternatives = _splitOutsideJsTags(ruleStr, ['||']).parts;
    if (alternatives.length > 1) {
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

    // Android JS_PATTERN creates real sequential stages; JS output is the
    // next stage's content, never text interpolated into a CSS selector.
    final jsTags = _jsTagPattern.allMatches(ruleStr).toList();
    if (jsTags.isNotEmpty) {
      var start = 0;
      for (final match in jsTags) {
        final before = ruleStr.substring(start, match.start).trim();
        if (before.isNotEmpty) rules.addAll(_splitSourceRule(before));
        rules.add(
          _sourceRule(rule: match.group(1) ?? '', mode: AnalyzeMode.js),
        );
        start = match.end;
      }
      final after = ruleStr.substring(start).trim();
      if (after.isNotEmpty) rules.addAll(_splitSourceRule(after));
      _ruleCache[ruleStr] = rules;
      return rules;
    }

    // 处理多行规则：JSONPath + @js: 代码
    // 例如: $.serialID\n@js:...
    // 需要分割成两个规则：JSONPath 提取值，JS 处理值
    if (RegExp(r'\n@?js:', caseSensitive: false).hasMatch(ruleStr)) {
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
    for (final match in RegExp(
      r'@?js:',
      caseSensitive: false,
    ).allMatches(rule)) {
      final index = match.start;
      if (index == 0) continue;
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
    if (rule.startsWith('/') || rule.startsWith('./')) {
      return AnalyzeMode.xpath;
    }
    if (rule.startsWith(r'$.') || rule.startsWith(r'$[')) {
      return AnalyzeMode.json;
    }
    return AnalyzeMode.css;
  }

  bool _isWholeJsRule(String rule) {
    final trimmed = rule.trimLeft();
    final lowerRule = trimmed.toLowerCase();
    return lowerRule.startsWith('@js:') ||
        lowerRule.startsWith('js:') ||
        trimmed.startsWith('+');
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
    final sourceUrl =
        _sourceInfo['bookSourceUrl'] ?? _sourceInfo['sourceUrl'] ?? '';
    final sourceInfoMap = SourceInfoMapStore.infoMapForSourceUrl(sourceUrl);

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
      var __storedSourceVariableMap = null;
      var __sourceVariableDeletes = {};
      var __sourceInfoMap = ${_mapToJsObject(sourceInfoMap)};
      var __sourceInfoWrites = {};
      var __sourceInfoMapReplaced = false;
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

        function replaceMap(target, value, storedMap) {
          var parsed = value;
          if (typeof parsed === 'string') {
            try { parsed = JSON.parse(parsed); } catch (_) { parsed = {}; }
          }
          if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
            parsed = {};
          }
          var replacement = {};
          Object.keys(parsed).forEach(function(key) {
            replacement[asString(key)] = parsed[key];
          });
          Object.keys(target).forEach(function(key) { delete target[key]; });
          Object.keys(replacement).forEach(function(key) {
            target[key] = replacement[key];
          });
          if (storedMap) {
            Object.keys(storedMap).forEach(function(key) { delete storedMap[key]; });
            Object.keys(replacement).forEach(function(key) {
              storedMap[key] = replacement[key];
            });
          }
          return target;
        }

        function attachVariableApi(target, variables, storedMap) {
          if (!target) return;
          target.__variables = variables || {};
          target.getVariable = function(key) {
            if (target === source && arguments.length === 0) {
              return JSON.stringify(target.__variables);
            }
            var value = getFrom(target.__variables, key);
            if (value !== '') return value;
            return getFrom(target, key);
          };
          target.putVariable = function(key, value) {
            if (arguments.length === 0) return target.__variables;
            if (arguments.length === 1) {
              var replaced = replaceMap(
                target.__variables,
                key,
                target === source ? __storedSourceVariables : storedMap
              );
              if (target === source) __storedSourceVariableMap = replaced;
              return replaced;
            }
            key = asString(key);
            if (value === null) {
              delete target.__variables[key];
              if (target === source) __sourceVariableDeletes[key] = true;
              if (storedMap) delete storedMap[key];
              return null;
            }
            return putTo(target.__variables, key, value, storedMap);
          };
          target.setVariable = target.putVariable;
          target.getVariables = function() {
            return target.__variables;
          };
          target.get = target.getVariable;
          target.put = target.putVariable;
        }

        attachVariableApi(book, __bookVariables, __storedBookVariables);
        attachVariableApi(chapter, __chapterVariables, __storedChapterVariables);
        attachVariableApi(source, __sourceVariables, __storedSourceVariables);
        source.get = function(key) {
          if (arguments.length === 0) return __sourceInfoMap;
          return getFrom(__sourceInfoMap, key);
        };
        source.put = function(key, value) {
          if (arguments.length === 1 && key && typeof key === 'object') {
            var replaced = replaceMap(__sourceInfoMap, key, __sourceInfoWrites);
            __sourceInfoMapReplaced = true;
            return replaced;
          }
          if (value === null) {
            key = asString(key);
            delete __sourceInfoMap[key];
            __sourceInfoWrites[key] = null;
            return null;
          }
          var result = putTo(__sourceInfoMap, key, value, __sourceInfoWrites);
          return result;
        };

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
          sourceVariableMap: typeof __storedSourceVariableMap === 'undefined' ? null : __storedSourceVariableMap,
          sourceVariableDeletes: typeof __sourceVariableDeletes === 'undefined' ? {} : __sourceVariableDeletes,
          sourceInfoWrites: typeof __sourceInfoWrites === 'undefined' ? {} : __sourceInfoWrites,
          sourceInfoMapReplaced: typeof __sourceInfoMapReplaced === 'undefined' ? false : __sourceInfoMapReplaced,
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
      final sourceVariableMap = decoded['sourceVariableMap'];
      final sourceVariableDeletes = decoded['sourceVariableDeletes'];
      final sourceUrl =
          _sourceInfo['bookSourceUrl'] ?? _sourceInfo['sourceUrl'] ?? '';
      if (sourceVariableMap is Map) {
        _storedSourceVariables
          ..clear()
          ..addAll({
            for (final entry in sourceVariableMap.entries)
              entry.key.toString(): entry.value?.toString() ?? '',
          });
        _sourceInfo['variable'] = json.encode(_storedSourceVariables);
        if (sourceUrl.trim().isNotEmpty) {
          SourceVariableStore.saveInMemory(
            sourceUrl,
            SourceVariableUtils.encode(_storedSourceVariables),
            persist: true,
          );
        }
      }
      if (sourceVariableDeletes is Map && sourceVariableDeletes.isNotEmpty) {
        final sourceUrl =
            _sourceInfo['bookSourceUrl'] ?? _sourceInfo['sourceUrl'] ?? '';
        final current = SourceVariableUtils.decode(
          SourceVariableStore.variableForSourceUrl(sourceUrl) ??
              _sourceInfo['variable'],
        );
        for (final entry in sourceVariableDeletes.entries) {
          current.remove(entry.key.toString());
          _storedSourceVariables.remove(entry.key.toString());
        }
        _sourceInfo['variable'] = SourceVariableUtils.encode(current) ?? '';
        if (sourceUrl.trim().isNotEmpty) {
          SourceVariableStore.saveInMemory(
            sourceUrl,
            SourceVariableUtils.encode(current),
            persist: true,
          );
        }
      }
      if (_storedSourceVariables.isNotEmpty) {
        if (sourceUrl.trim().isNotEmpty) {
          final merged = SourceVariableStore.mergeInMemory(
            sourceUrl,
            _storedSourceVariables,
            fallback: _sourceInfo['variable'],
          );
          if (merged != null) _sourceInfo['variable'] = merged;
        }
      }

      final sourceInfoWrites = decoded['sourceInfoWrites'];
      final sourceInfoMapReplaced = decoded['sourceInfoMapReplaced'] == true;
      if (sourceUrl.trim().isNotEmpty &&
          (sourceInfoMapReplaced ||
              (sourceInfoWrites is Map && sourceInfoWrites.isNotEmpty))) {
        final updated = sourceInfoMapReplaced
            ? SourceInfoMapStore.parseInfoMap(
                runtime.evaluate('JSON.stringify(__sourceInfoMap)'),
              )
            : SourceInfoMapStore.infoMapForSourceUrl(sourceUrl);
        if (sourceInfoWrites is Map && !sourceInfoMapReplaced) {
          for (final entry in sourceInfoWrites.entries) {
            final key = entry.key.toString();
            if (entry.value == null) {
              updated.remove(key);
            } else {
              updated[key] = entry.value.toString();
            }
          }
        }
        SourceInfoMapStore.saveInMemory(sourceUrl, updated);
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
