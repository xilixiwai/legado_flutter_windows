import '../data/entities/replace_rule.dart';
import '../utils/logger.dart';

class ContentProcessor {
  static const int scopeAll = 0;
  static const int scopeContent = 1;
  static const int scopeTitle = 2;
  static const int scopeToc = 3;

  static String process({
    required String content,
    List<ReplaceRule>? replaceRules,
    int targetScopeType = scopeContent,
    String? bookName,
    String? bookOrigin,
    String? bookSourceUrl,
    bool removeHtmlTags = true,
    bool normalizeWhitespace = true,
    bool removeEmptyLines = true,
  }) {
    var processed = content;

    // 移除 HTML 标签
    if (removeHtmlTags) {
      processed = _removeHtmlTags(processed);
    }

    // 应用替换规则
    if (replaceRules != null && replaceRules.isNotEmpty) {
      processed = _applyReplaceRules(
        processed,
        filterReplaceRules(
          rules: replaceRules,
          targetScopeType: targetScopeType,
          bookName: bookName,
          bookOrigin: bookOrigin,
          bookSourceUrl: bookSourceUrl,
        ),
      );
    }

    // 规范化空白字符
    if (normalizeWhitespace) {
      processed = _normalizeWhitespace(processed);
    }

    // 移除多余空行
    if (removeEmptyLines) {
      processed = _removeEmptyLines(processed);
    }

    return processed;
  }

  static String _removeHtmlTags(String content) {
    return content.replaceAll(RegExp(r'<[^>]*>'), '');
  }

  static String _applyReplaceRules(String content, List<ReplaceRule> rules) {
    final original = content;
    var result = content;

    for (final rule in rules) {
      if (!rule.isEnabled) continue;
      if (rule.pattern.isEmpty) continue;

      try {
        if (rule.isRegex) {
          final regex = RegExp(
            rule.pattern,
            caseSensitive: !rule.ignoreCase,
            multiLine: true,
          );

          if (rule.replacement.isEmpty) {
            result = result.replaceAll(regex, '');
          } else {
            result = result.replaceAll(regex, rule.replacement);
          }
        } else {
          if (rule.ignoreCase) {
            result = result.replaceAll(
              RegExp(RegExp.escape(rule.pattern), caseSensitive: false),
              rule.replacement,
            );
          } else {
            result = result.replaceAll(rule.pattern, rule.replacement);
          }
        }
      } catch (e) {
        LogHelper.warning('替换规则应用失败: ${rule.name}', error: e);
      }
    }

    // 保护机制：替换后内容过短则保留原始内容
    if (result.length < original.length * 0.1 && original.length > 100) {
      LogHelper.warning(
        '[替换规则] 替换后内容过短 (${result.length} vs ${original.length})，保留原始内容',
      );
      return original;
    }

    return result;
  }

  static String _normalizeWhitespace(String content) {
    // 将连续的空白字符替换为单个空格
    var result = content.replaceAll(RegExp(r'[ \t]+'), ' ');

    // 保留换行符，但移除行首行尾空格
    final lines = result.split('\n');
    final normalizedLines = lines.map((line) => line.trim()).toList();

    return normalizedLines.join('\n');
  }

  static String _removeEmptyLines(String content) {
    final lines = content.split('\n');
    final result = <String>[];
    var lastWasEmpty = false;

    for (final line in lines) {
      if (line.trim().isEmpty) {
        if (!lastWasEmpty) {
          result.add('');
          lastWasEmpty = true;
        }
      } else {
        result.add(line);
        lastWasEmpty = false;
      }
    }

    // 移除首尾空行
    while (result.isNotEmpty && result.first.trim().isEmpty) {
      result.removeAt(0);
    }
    while (result.isNotEmpty && result.last.trim().isEmpty) {
      result.removeLast();
    }

    return result.join('\n');
  }

  static String applyReplaceRules({
    required String content,
    required List<ReplaceRule> rules,
    int targetScopeType = scopeContent,
    int? scopeType,
    String? bookName,
    String? bookOrigin,
    String? bookSourceUrl,
  }) {
    final filteredRules = filterReplaceRules(
      rules: rules,
      targetScopeType: scopeType ?? targetScopeType,
      bookName: bookName,
      bookOrigin: bookOrigin,
      bookSourceUrl: bookSourceUrl,
    );

    return _applyReplaceRules(content, filteredRules);
  }

  static List<ReplaceRule> filterReplaceRules({
    required List<ReplaceRule> rules,
    int targetScopeType = scopeContent,
    String? bookName,
    String? bookOrigin,
    String? bookSourceUrl,
  }) {
    final candidates = [
      bookName,
      bookOrigin,
      bookSourceUrl,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).toList();

    return rules.where((rule) {
      if (!rule.isEnabled) return false;

      if (!_matchesTarget(rule, targetScopeType)) {
        return false;
      }

      // 检查书源
      final ruleBookSourceUrl = rule.bookSourceUrl.trim();
      if (bookSourceUrl != null && ruleBookSourceUrl.isNotEmpty) {
        if (ruleBookSourceUrl != bookSourceUrl.trim()) return false;
      }

      if (!_matchesScope(rule.scope, candidates, emptyMatches: true)) {
        return false;
      }
      if (_matchesScope(rule.excludeScope, candidates, emptyMatches: false)) {
        return false;
      }

      return true;
    }).toList();
  }

  static bool _matchesTarget(ReplaceRule rule, int targetScopeType) {
    final legacyScope = rule.scopeType;
    if (legacyScope != null && legacyScope != scopeAll) {
      return legacyScope == targetScopeType;
    }
    switch (targetScopeType) {
      case scopeContent:
        return rule.scopeContent;
      case scopeTitle:
        return rule.scopeTitle;
      case scopeToc:
        return legacyScope == scopeToc;
      case scopeAll:
        return true;
      default:
        return true;
    }
  }

  static bool _matchesScope(
    String? scope,
    List<String> candidates, {
    required bool emptyMatches,
  }) {
    final value = scope?.trim();
    if (value == null || value.isEmpty) return emptyMatches;
    if (candidates.isEmpty) return false;

    final normalizedTokens = _scopeTokens(value);
    if (normalizedTokens.any(_isMatchAllScope)) return true;

    final normalizedCandidates = candidates
        .map(_normalizeScopeValue)
        .where((value) => value.isNotEmpty)
        .toList();

    return normalizedTokens.any(
      (token) => normalizedCandidates.any(
        (candidate) => candidate.contains(token) || token.contains(candidate),
      ),
    );
  }

  static List<String> _scopeTokens(String value) {
    return value
        .split(RegExp(r'[\r\n,，;；|]+'))
        .map(_normalizeScopeValue)
        .where((value) => value.isNotEmpty)
        .toList();
  }

  static String _normalizeScopeValue(String value) {
    return value.trim().toLowerCase();
  }

  static bool _isMatchAllScope(String value) {
    return value == '*' || value == 'all' || value == '全部';
  }
}
