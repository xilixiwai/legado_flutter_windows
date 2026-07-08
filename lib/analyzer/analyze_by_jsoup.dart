import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:xpath_selector_html_parser/xpath_selector_html_parser.dart';
import 'package:xml/xml.dart' as xml;
import 'rule_analyzer.dart';
import '../utils/logger.dart';

class AnalyzeByJSoup {
  final dynamic _document;

  AnalyzeByJSoup(String content, {bool isXml = false})
    : _document = _parse(content, isXml);

  static dynamic _parse(String content, bool isXml) {
    if (isXml) {
      try {
        return xml.XmlDocument.parse(content);
      } catch (e) {
        return html_parser.parse(content);
      }
    }
    return html_parser.parse(content);
  }

  List<String> getStringList(String rule) {
    if (rule.isEmpty) return [];
    final ruleAnalyzes = RuleAnalyzer(rule, code: true);
    final rules = ruleAnalyzes.splitRule(['&&', '||', '%%']);
    if (rules.length == 1) {
      return _getStringListSingle(rule);
    }
    final results = <List<String>>[];
    for (final rl in rules) {
      final temp = getStringList(rl);
      if (temp.isNotEmpty) {
        results.add(temp);
        if (ruleAnalyzes.elementsType == '||') break;
      }
    }
    if (results.isEmpty) return [];
    if (ruleAnalyzes.elementsType == '%%') {
      final result = <String>[];
      final maxLength = results
          .map((r) => r.length)
          .reduce((a, b) => a > b ? a : b);
      for (var i = 0; i < maxLength; i++) {
        for (final temp in results) {
          if (i < temp.length) result.add(temp[i]);
        }
      }
      return result;
    }
    final result = <String>[];
    for (final temp in results) {
      result.addAll(temp);
    }
    return result;
  }

  List<String> _getStringListSingle(String rule) {
    bool shouldReverse = false;
    String actualRule = rule;
    if (rule.startsWith('-')) {
      shouldReverse = true;
      actualRule = rule.substring(1);
    }
    actualRule = _normalizeExtractType(actualRule);
    if (actualRule.startsWith('@')) {
      var elements = _getElementsByRule(actualRule);
      if (shouldReverse) elements = elements.reversed.toList();
      final results = <String>[];
      for (final el in elements) {
        final extracted = _applyRule(el, actualRule);
        results.addAll(extracted.map((e) => e.toString()));
      }
      return results;
    }
    final parts = _splitChainedRule(actualRule);
    if (parts.length == 1) {
      var elements = _getElementsByRule(actualRule);
      if (shouldReverse) elements = elements.reversed.toList();
      return elements.map((e) => _getElementText(e)).toList();
    }
    var elements = _getElementsByRule(parts[0]);
    if (shouldReverse) elements = elements.reversed.toList();
    for (var i = 1; i < parts.length; i++) {
      if (elements.isEmpty) break;
      final newElements = <dynamic>[];
      for (final el in elements) {
        final results = _applyRule(el, parts[i]);
        newElements.addAll(results);
      }
      elements = newElements;
    }
    return elements.map((e) => _getElementText(e)).toList();
  }

  List<String> getString(String rule) {
    return getStringList(rule);
  }

  String getStringFirst(String rule) {
    final list = getStringList(rule);
    return list.isNotEmpty ? list.first : '';
  }

  List<String> getElementHtmlList(String rule) {
    if (rule.isEmpty) return [];
    final ruleAnalyzes = RuleAnalyzer(rule, code: true);
    final rules = ruleAnalyzes.splitRule(['&&', '||', '%%']);
    if (rules.length == 1) {
      return _getElementHtmlListSingle(rule);
    }
    final results = <List<String>>[];
    for (final rl in rules) {
      final temp = getElementHtmlList(rl);
      if (temp.isNotEmpty) {
        results.add(temp);
        if (ruleAnalyzes.elementsType == '||') break;
      }
    }
    if (results.isEmpty) return [];
    if (ruleAnalyzes.elementsType == '%%') {
      final result = <String>[];
      final maxLength = results
          .map((r) => r.length)
          .reduce((a, b) => a > b ? a : b);
      for (var i = 0; i < maxLength; i++) {
        for (final temp in results) {
          if (i < temp.length) result.add(temp[i]);
        }
      }
      return result;
    }
    return results.expand((temp) => temp).toList();
  }

  List<String> _getElementHtmlListSingle(String rule) {
    bool shouldReverse = false;
    String actualRule = rule;
    if (rule.startsWith('-')) {
      shouldReverse = true;
      actualRule = rule.substring(1);
    }
    var elements = getElements(actualRule);
    if (shouldReverse) elements = elements.reversed.toList();
    return elements.map((e) => _getElementOuterHtml(e)).toList();
  }

  List<dynamic> getElements(String rule) {
    if (rule.isEmpty) return [];
    final parts = _splitChainedRule(rule);
    if (parts.length == 1) {
      return _getElementsByRule(rule);
    }
    var elements = _getElementsByRule(parts[0]);
    for (var i = 1; i < parts.length; i++) {
      if (elements.isEmpty) break;
      final newElements = <dynamic>[];
      for (final el in elements) {
        final results = _applyRule(el, parts[i]);
        newElements.addAll(results);
      }
      elements = newElements;
    }
    return elements;
  }

  List<String> _splitChainedRule(String rule) {
    final analyzer = RuleAnalyzer(rule, code: true);
    return analyzer.splitRule(['@']);
  }

  List<dynamic> _getElementsByRule(String rule) {
    if (_document is Document) {
      return _getElementsFromDocument(_document, rule);
    }
    return [];
  }

  List<dynamic> _getElementsFromDocument(Document doc, String rule) {
    LogHelper.debug('[JSoup] 查询规则: $rule');
    rule = _normalizeExtractType(rule);
    final tagExcludeElements = _queryLegadoTagExclude(doc, rule);
    if (tagExcludeElements != null) {
      return tagExcludeElements;
    }
    if (rule.startsWith('@') &&
        !rule.startsWith('@css:') &&
        !rule.startsWith('@xpath:') &&
        !rule.startsWith('@json:') &&
        !rule.startsWith('@js:') &&
        !rule.startsWith('@regex:')) {
      final body = doc.querySelector('body');
      if (body != null && body.children.isNotEmpty) {
        return [body.children.first];
      }
      if (body != null) {
        return [body];
      }
      return [doc.documentElement];
    }
    if (rule.startsWith('text.')) {
      final searchText = rule.substring(5);
      final results = doc
          .querySelectorAll('*')
          .where((e) => e.text.contains(searchText))
          .toList();
      return results;
    }
    if (rule == 'children') {
      return doc.children.toList();
    }
    final legadoClassElements = _queryLegadoClassRule(doc, rule);
    if (legadoClassElements != null) {
      return legadoClassElements;
    }
    final legacyIndexedElements = _queryLegacyIndexedCssRule(doc, rule);
    if (legacyIndexedElements != null) {
      return legacyIndexedElements;
    }
    final ruleInfo = _preprocessLegadoRuleWithXPath(rule);
    final processed = ruleInfo['css'] as String;
    final xpath = ruleInfo['xpath'] as String?;
    final useXPath = ruleInfo['useXPath'] as bool;
    if (useXPath && xpath != null) {
      try {
        final htmlContent = doc.outerHtml;
        final htmlXPath = HtmlXPath.html(htmlContent);
        final xpathResult = htmlXPath.query(xpath);
        final xpathElements = xpathResult.nodes
            .where((node) => node.node is Element)
            .map((node) => node.node as Element)
            .toList();
        return xpathElements;
      } catch (e) {
        return _fallbackCssWithIndex(doc, rule, processed);
      }
    }
    if (processed.contains('[')) {
      return _applyIndexRule(doc, processed);
    }
    try {
      final elements = doc.querySelectorAll(processed);
      LogHelper.debug('[JSoup] CSS查询 "$processed" 结果: ${elements.length} 个元素');
      // 调试：如果查询失败，检查页面中的class
      if (elements.isEmpty && processed.contains('.')) {
        final className = RegExp(r'\.(\w+)').firstMatch(processed)?.group(1);
        if (className != null) {
          LogHelper.debug(
            '[JSoup] 检查class "$className" 是否存在: ${doc.outerHtml.contains(className)}',
          );
          // 查找所有class
          final allElements = doc.querySelectorAll('[class]');
          final classes = allElements
              .map((e) => e.className)
              .toSet()
              .take(20)
              .toList();
          LogHelper.debug('[JSoup] 页面中的class: $classes');
        }
      }
      return elements.toList();
    } catch (e) {
      LogHelper.debug('[JSoup] CSS查询异常: $e');
      return [];
    }
  }

  List<dynamic> _fallbackCssWithIndex(
    dynamic parent,
    String originalRule,
    String cssRule,
  ) {
    final tagMatch = RegExp(
      r'tag\.(\w+)(?:\.(-?\d+))?',
    ).firstMatch(originalRule);
    if (tagMatch == null) {
      return [];
    }
    final tagName = tagMatch.group(1)!;
    final indexStr = tagMatch.group(2);
    List<Element> allElements;
    if (parent is Document) {
      allElements = parent.querySelectorAll(tagName);
    } else if (parent is Element) {
      allElements = parent.querySelectorAll(tagName);
    } else {
      return [];
    }
    if (indexStr == null) {
      return allElements.toList();
    }
    final index = int.tryParse(indexStr);
    if (index == null) {
      return allElements.toList();
    }
    if (index < 0) {
      final actualIndex = allElements.length + index;
      if (actualIndex >= 0 && actualIndex < allElements.length) {
        return [allElements.elementAt(actualIndex)];
      }
      return [];
    } else {
      if (index < allElements.length) {
        return [allElements.elementAt(index)];
      }
      return [];
    }
  }

  Map<String, dynamic> _preprocessLegadoRuleWithXPath(String rule) {
    final tagMatch = RegExp(r'tag\.(\w+)(?:\.(-?\d+))?').firstMatch(rule);
    if (tagMatch != null) {
      final tagName = tagMatch.group(1)!;
      final indexStr = tagMatch.group(2);
      if (indexStr == null) {
        final css = rule.replaceAll(tagMatch.group(0)!, tagName);
        return {'css': css, 'xpath': null, 'useXPath': false};
      }
      final index = int.tryParse(indexStr);
      if (index == null) {
        final css = rule.replaceAll(tagMatch.group(0)!, tagName);
        return {'css': css, 'xpath': null, 'useXPath': false};
      }
      String xpath;
      if (index < 0) {
        xpath = '(//$tagName)[last()]';
      } else {
        xpath = '(//$tagName)[${index + 1}]';
      }
      String css;
      if (index < 0) {
        css = rule.replaceAll(tagMatch.group(0)!, '$tagName:last-of-type');
      } else {
        css = rule.replaceAll(
          tagMatch.group(0)!,
          '$tagName:nth-of-type(${index + 1})',
        );
      }
      return {'css': css, 'xpath': xpath, 'useXPath': true};
    }
    return {'css': rule, 'xpath': null, 'useXPath': false};
  }

  String _preprocessLegadoRule(String rule) {
    return _preprocessLegadoRuleWithXPath(rule)['css'] as String;
  }

  String _normalizeExtractType(String rule) {
    const shorthandMap = {
      'text': '@text',
      'Text': '@text',
      'href': '@href',
      'src': '@src',
      'html': '@html',
      'all': '@all',
      'ownText': '@ownText',
      'textNodes': '@textNodes',
      'outerHTML': '@outerHTML',
    };
    if (shorthandMap.containsKey(rule)) {
      return shorthandMap[rule]!;
    }
    return rule;
  }

  List<dynamic> _applyRule(dynamic element, String rule) {
    rule = _normalizeExtractType(rule);
    if (rule.startsWith('!')) {
      return _applyNotRule(element, rule.substring(1));
    }
    if (rule.contains('[')) {
      return _applyIndexRule(element, rule);
    }
    if (rule == 'children' && element is Element) {
      return element.children.toList();
    }
    if (element is Element) {
      final tagExcludeElements = _queryLegadoTagExclude(element, rule);
      if (tagExcludeElements != null) {
        return tagExcludeElements;
      }
      final attr = rule.startsWith('@') ? rule.substring(1) : rule;
      if (attr == 'text' || attr == 'Text') {
        final result = element.text.trim();
        return [result];
      }
      if (attr == 'ownText') {
        final ownText = element.nodes
            .whereType<Text>()
            .map((t) => t.data.trim())
            .where((s) => s.isNotEmpty)
            .join(' ');
        return [ownText];
      }
      if (attr == 'textNodes') {
        final nodes = element.nodes
            .whereType<Text>()
            .map((t) => t.data.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        return nodes;
      }
      if (attr == 'html' || attr == 'innerHTML' || attr == 'innerHtml') {
        return [element.innerHtml];
      }
      if (attr == 'outerHTML' || attr == 'outerHtml') {
        return [element.outerHtml];
      }
      if (attr == 'all') {
        return [element.outerHtml];
      }
      final attrMatch = RegExp(r'^attr\((\w+)\)$').firstMatch(attr);
      if (attrMatch != null) {
        final attrName = attrMatch.group(1)!;
        final value = element.attributes[attrName] ?? '';
        return [value];
      }
      if (element.attributes.containsKey(attr)) {
        final value = element.attributes[attr]!;
        return [value];
      }
      if (rule.startsWith('text.')) {
        final searchText = rule.substring(5);
        return element
            .querySelectorAll('*')
            .where((e) => e.text.contains(searchText))
            .toList();
      }
      if (attr.startsWith('tag.') || rule.startsWith('tag.')) {
        final tagRule = attr.startsWith('tag.') ? attr : rule;
        final ruleInfo = _preprocessLegadoRuleWithXPath(tagRule);
        final processed = ruleInfo['css'] as String;
        final xpath = ruleInfo['xpath'] as String?;
        final useXPath = ruleInfo['useXPath'] as bool;
        if (useXPath && xpath != null) {
          try {
            final htmlContent = element.outerHtml;
            final htmlXPath = HtmlXPath.html(htmlContent);
            final xpathResult = htmlXPath.query(xpath);
            final xpathElements = xpathResult.nodes
                .where((node) => node.node is Element)
                .map((node) => node.node as Element)
                .toList();
            return xpathElements;
          } catch (e) {
            return _fallbackCssWithIndex(element, tagRule, processed);
          }
        }
        try {
          final elements = element.querySelectorAll(processed);
          return elements.toList();
        } catch (e) {
          return [];
        }
      }
      final processed = _preprocessLegadoRule(rule);
      final legadoClassElements = _queryLegadoClassRule(element, rule);
      if (legadoClassElements != null) {
        return legadoClassElements;
      }
      final legacyIndexedElements = _queryLegacyIndexedCssRule(element, rule);
      if (legacyIndexedElements != null) {
        return legacyIndexedElements;
      }
      try {
        return element.querySelectorAll(processed).toList();
      } catch (_) {
        return [];
      }
    }
    return [];
  }

  List<Element>? _queryLegacyIndexedCssRule(dynamic parent, String rule) {
    final trimmed = rule.trim();
    final match = RegExp(r'^(.*)\.(-?\d+)$').firstMatch(trimmed);
    if (match == null) return null;

    final baseRule = match.group(1)!.trim();
    if (baseRule.isEmpty ||
        baseRule == 'tag' ||
        baseRule == 'class' ||
        baseRule.contains('@')) {
      return null;
    }

    final index = int.tryParse(match.group(2)!);
    if (index == null) return null;

    try {
      final elements = parent is Document
          ? parent.querySelectorAll(baseRule).toList()
          : parent is Element
          ? parent.querySelectorAll(baseRule).toList()
          : <Element>[];
      final selected = _selectLegacyIndex(elements, index);
      LogHelper.debug(
        '[JSoup] Legado indexed CSS "$rule" -> "$baseRule"[$index] 结果: ${selected.length} 个元素',
      );
      return selected;
    } catch (_) {
      return null;
    }
  }

  List<Element>? _queryLegadoTagExclude(dynamic parent, String rule) {
    final match = RegExp(r'^tag\.(\w+)!(-?\d+)$').firstMatch(rule.trim());
    if (match == null) return null;
    final tagName = match.group(1)!;
    final excludeIndex = int.tryParse(match.group(2)!);
    if (excludeIndex == null) return null;
    final elements = parent is Document
        ? parent.querySelectorAll(tagName).toList()
        : parent is Element
        ? parent.querySelectorAll(tagName).toList()
        : <Element>[];
    final actualExclude = excludeIndex < 0
        ? elements.length + excludeIndex
        : excludeIndex;
    return elements
        .asMap()
        .entries
        .where((entry) => entry.key != actualExclude)
        .map((entry) => entry.value)
        .toList();
  }

  List<Element>? _queryLegadoClassRule(dynamic parent, String rule) {
    final match = RegExp(r'^class\.([^@\[\]!]+)$').firstMatch(rule.trim());
    if (match == null) return null;

    var classRule = match.group(1)!.trim();
    if (classRule.isEmpty) return <Element>[];

    int? index;
    final indexMatch = RegExp(r'^(.*)\.(-?\d+)$').firstMatch(classRule);
    if (indexMatch != null) {
      classRule = indexMatch.group(1)!.trim();
      index = int.tryParse(indexMatch.group(2)!);
    }

    final tokens = classRule
        .split(RegExp(r'\s+'))
        .map((token) => token.trim())
        .where((token) => token.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return <Element>[];

    final candidates = <String>[];
    if (tokens.length == 1) {
      candidates.add('.${tokens.first}');
    } else {
      candidates.add(tokens.map((token) => '.$token').join());
      if (_looksLikeHtmlTag(tokens.first)) {
        candidates.add(
          '${tokens.first}${tokens.skip(1).map((token) => '.$token').join()}',
        );
        candidates.add(
          '${tokens.first} ${tokens.skip(1).map((token) => '.$token').join()}',
        );
      }
      candidates.add('.${tokens.last}');
      candidates.add(
        '.${tokens.first} ${tokens.skip(1).map((token) => '.$token').join()}',
      );
    }

    for (final selector in candidates.toSet()) {
      try {
        final elements = parent is Document
            ? parent.querySelectorAll(selector).toList()
            : parent is Element
            ? parent.querySelectorAll(selector).toList()
            : <Element>[];
        final selected = _selectLegacyIndex(elements, index);
        if (selected.isNotEmpty) {
          LogHelper.debug(
            '[JSoup] Legado class规则 "$rule" 转换为 "$selector" 结果: ${selected.length} 个元素',
          );
          return selected;
        }
      } catch (_) {
        // 尝试下一个候选选择器。
      }
    }

    final containsMatched = _queryByClassNameContains(parent, tokens, index);
    if (containsMatched.isNotEmpty) {
      LogHelper.debug(
        '[JSoup] Legado class规则 "$rule" 使用className包含匹配结果: ${containsMatched.length} 个元素',
      );
      return containsMatched;
    }
    return <Element>[];
  }

  bool _looksLikeHtmlTag(String token) {
    const tags = {
      'a',
      'article',
      'body',
      'button',
      'dd',
      'div',
      'dl',
      'dt',
      'em',
      'footer',
      'form',
      'h1',
      'h2',
      'h3',
      'h4',
      'h5',
      'h6',
      'header',
      'i',
      'img',
      'input',
      'li',
      'main',
      'nav',
      'ol',
      'p',
      'section',
      'span',
      'strong',
      'table',
      'tbody',
      'td',
      'th',
      'thead',
      'tr',
      'ul',
    };
    return tags.contains(token.toLowerCase());
  }

  List<Element> _selectLegacyIndex(List<Element> elements, int? index) {
    if (index == null) return elements;
    if (elements.isEmpty) return <Element>[];
    final actualIndex = index < 0 ? elements.length + index : index;
    if (actualIndex < 0 || actualIndex >= elements.length) {
      return <Element>[];
    }
    return [elements[actualIndex]];
  }

  List<Element> _queryByClassNameContains(
    dynamic parent,
    List<String> tokens,
    int? index,
  ) {
    final elements = parent is Document
        ? parent.querySelectorAll('[class]').toList()
        : parent is Element
        ? parent.querySelectorAll('[class]').toList()
        : <Element>[];
    if (elements.isEmpty) return <Element>[];

    final normalizedNeedle = _normalizeClassText(tokens.join(' '));
    final lastToken = tokens.last.toLowerCase();
    final matched = elements.where((element) {
      final className = element.className;
      if (className.isEmpty) return false;
      final normalizedClass = _normalizeClassText(className);
      if (normalizedClass == normalizedNeedle ||
          normalizedClass.contains(normalizedNeedle)) {
        return true;
      }
      if (tokens.length > 1 && _looksLikeHtmlTag(tokens.first)) {
        return (element.localName ?? '').toLowerCase() ==
                tokens.first.toLowerCase() &&
            element.classes.any(
              (className) => className.toLowerCase() == lastToken,
            );
      }
      return tokens.every(
        (token) => element.classes.any(
          (className) => className.toLowerCase() == token.toLowerCase(),
        ),
      );
    }).toList();
    return _selectLegacyIndex(matched, index);
  }

  String _normalizeClassText(String value) {
    return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  List<dynamic> _applyNotRule(dynamic element, String rule) {
    if (element is Element) {
      final all = element.children;
      final matched = element.querySelectorAll(rule).toSet();
      return all.where((e) => !matched.contains(e)).toList();
    }
    return [];
  }

  List<dynamic> _applyIndexRule(dynamic element, String rule) {
    final match = RegExp(r'\[([^\]]+)\]').firstMatch(rule);
    if (match == null) {
      return _applyRule(element, rule.replaceAll(RegExp(r'\[[^\]]*\]'), ''));
    }
    final indexStr = match.group(1)!;
    final baseRule = rule.replaceAll(match.group(0)!, '');
    List<dynamic> elements;
    if (baseRule.isNotEmpty) {
      if (element is Element) {
        elements = element.querySelectorAll(baseRule).toList();
      } else if (element is Document) {
        elements = element.querySelectorAll(baseRule).toList();
      } else {
        elements = [];
      }
    } else if (element is Element) {
      elements = element.children.toList();
    } else {
      elements = [element];
    }
    if (indexStr == '-1') {
      return elements.isNotEmpty ? [elements.last] : [];
    }
    if (indexStr.startsWith('-')) {
      final negIndex = int.tryParse(indexStr);
      if (negIndex != null) {
        final actualIndex = elements.length + negIndex;
        if (actualIndex >= 0 && actualIndex < elements.length) {
          return [elements[actualIndex]];
        }
        return [];
      }
    }
    if (indexStr.startsWith('!')) {
      final excludeIndex = int.tryParse(indexStr.substring(1));
      if (excludeIndex != null) {
        final actualExclude = excludeIndex < 0
            ? elements.length + excludeIndex
            : excludeIndex;
        return elements
            .asMap()
            .entries
            .where((e) => e.key != actualExclude)
            .map((e) => e.value)
            .toList();
      }
    }
    if (indexStr.contains(':')) {
      final parts = indexStr.split(':');
      final startRaw = int.tryParse(parts[0]) ?? 0;
      final endRaw = parts.length > 1
          ? int.tryParse(parts[1])
          : elements.length;
      final step = parts.length > 2 ? int.tryParse(parts[2]) ?? 1 : 1;
      final start = startRaw < 0 ? elements.length + startRaw : startRaw;
      final end = endRaw != null && endRaw < 0
          ? elements.length + endRaw
          : (endRaw ?? elements.length);
      final result = <dynamic>[];
      if (step > 0) {
        for (var i = start; i < end; i += step) {
          if (i >= 0 && i < elements.length) result.add(elements[i]);
        }
      } else {
        for (var i = start; i > end; i += step) {
          if (i >= 0 && i < elements.length) result.add(elements[i]);
        }
      }
      return result;
    }
    final index = int.tryParse(indexStr);
    if (index != null && index >= 0 && index < elements.length) {
      return [elements[index]];
    }
    return elements;
  }

  String _getElementText(dynamic element) {
    if (element is Element) {
      return element.text.trim();
    }
    if (element is xml.XmlElement) {
      return element.innerText;
    }
    return element.toString();
  }

  String _getElementOuterHtml(dynamic element) {
    if (element is Element) {
      return element.outerHtml;
    }
    if (element is xml.XmlElement) {
      return element.toXmlString();
    }
    return element.toString();
  }
}
