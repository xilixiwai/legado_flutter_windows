import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:xpath_selector_html_parser/xpath_selector_html_parser.dart';
import 'package:xml/xml.dart' as xml;
import 'css_selector.dart';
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
    // A list item may be a table row/cell, not a complete page. Document-mode
    // HTML parsing drops orphan tr/td tags, losing fields on the second parse.
    // Restore the correct fragment context without adding a queryable wrapper.
    final tableTag = RegExp(
      r'^\s*<(tr|td|th|tbody|thead|tfoot|caption|colgroup|col)(?=[\s>])',
      caseSensitive: false,
    ).firstMatch(content)?.group(1)?.toLowerCase();
    if (tableTag != null) {
      final container = switch (tableTag) {
        'tr' => 'tbody',
        'td' || 'th' => 'tr',
        'col' => 'colgroup',
        _ => 'table',
      };
      final fragment = html_parser.parseFragment(content, container: container);
      final document = html_parser.parse('');
      document.body!.nodes.addAll(fragment.nodes.toList());
      return document;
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

  /// 元素自身的直接文本（不含后代元素的文本），对应 jsoup 的 ownText()。
  static String _ownText(Element element) {
    final buffer = StringBuffer();
    for (final node in element.nodes) {
      if (node.nodeType == Node.TEXT_NODE) {
        buffer.write(node.text ?? '');
      }
    }
    return buffer.toString();
  }

  /// `text.xxx` 规则：匹配自身文本包含 xxx 的元素。
  ///
  /// 对应上游 `getElementsContainingOwnText`。此前用的是递归的 `element.text`，
  /// 那样每个祖先元素都会拼接一遍全部后代文本，在正文页上是文档规模的 O(n²)，
  /// 单次匹配要花近一秒；而且 `<html>`/`<body>` 这些祖先都会命中，
  /// 取 `@href` 时拿到的是没有该属性的祖先，规则等于必然失败。
  static List<Element> _filterByOwnText(
    Iterable<Element> elements,
    String searchText,
  ) {
    return elements.where((e) => _ownText(e).contains(searchText)).toList();
  }

  List<dynamic> _getElementsFromDocument(Document doc, String rule) {
    LogHelper.debug('[JSoup] 查询规则: $rule');
    rule = _normalizeExtractType(rule);
    final indexedElements = _queryLegadoIndexedRule(doc, rule);
    if (indexedElements != null) {
      return indexedElements;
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
      return _filterByOwnText(doc.querySelectorAll('*'), rule.substring(5));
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
      final elements = querySourceSelectorAll(doc, processed);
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
    final idMatch = RegExp(r'(?<![.#\w-])id\.([\w-]+)').firstMatch(rule);
    if (idMatch != null) {
      rule = rule.replaceFirst(idMatch.group(0)!, '#${idMatch.group(1)!}');
    }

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
        return _filterByOwnText(
          element.querySelectorAll('*'),
          rule.substring(5),
        );
      }
      if (attr.startsWith('tag.') || rule.startsWith('tag.')) {
        final tagRule = attr.startsWith('tag.') ? attr : rule;
        final indexedElements = _queryLegadoIndexedRule(element, tagRule);
        if (indexedElements != null) {
          return indexedElements;
        }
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
          final elements = querySourceSelectorAll(element, processed);
          return elements.toList();
        } catch (e) {
          return [];
        }
      }
      final processed = _preprocessLegadoRule(rule);
      final indexedElements = _queryLegadoIndexedRule(element, rule);
      if (indexedElements != null) {
        return indexedElements;
      }
      final legadoClassElements = _queryLegadoClassRule(element, rule);
      if (legadoClassElements != null) {
        return legadoClassElements;
      }
      final legacyIndexedElements = _queryLegacyIndexedCssRule(element, rule);
      if (legacyIndexedElements != null) {
        return legacyIndexedElements;
      }
      try {
        return querySourceSelectorAll(element, processed);
      } catch (_) {
        return [];
      }
    }
    return [];
  }

  List<Element>? _queryLegadoIndexedRule(dynamic parent, String rule) {
    final selection = _parseLegadoIndexSelection(rule);
    if (selection == null) return null;

    final elements = _queryIndexBaseElements(parent, selection.beforeRule);
    return _applyIndexSelection(
      elements,
      selection.specs,
      exclude: selection.exclude,
    );
  }

  _IndexSelection? _parseLegadoIndexSelection(String rule) {
    final trimmed = rule.trim();
    if (trimmed.isEmpty || trimmed.contains('@')) return null;

    final bracketMatch = RegExp(r'^(.*)\[([^\]]*)\]$').firstMatch(trimmed);
    if (bracketMatch != null) {
      var content = bracketMatch.group(2)!.trim();
      var exclude = false;
      if (content.startsWith('!')) {
        exclude = true;
        content = content.substring(1).trim();
      }
      final specs = _parseBracketIndexSpecs(content);
      if (specs == null) return null;
      return _IndexSelection(
        beforeRule: bracketMatch.group(1)!.trim(),
        exclude: exclude,
        specs: specs,
      );
    }

    final legacyMatch = RegExp(
      r'([.!:])(-?\d+(?::-?\d+)*)$',
    ).firstMatch(trimmed);
    if (legacyMatch == null) return null;
    final beforeRule = trimmed.substring(0, legacyMatch.start).trim();
    if (beforeRule.isEmpty || beforeRule == 'tag' || beforeRule == 'class') {
      return null;
    }
    final specs = <_IndexSpec>[];
    for (final part in legacyMatch.group(2)!.split(':')) {
      final index = int.tryParse(part.trim());
      if (index == null) return null;
      specs.add(_IndexSpec.single(index));
    }
    return _IndexSelection(
      beforeRule: beforeRule,
      exclude: legacyMatch.group(1)! == '!',
      specs: specs,
    );
  }

  List<_IndexSpec>? _parseBracketIndexSpecs(String content) {
    if (content.isEmpty) return null;
    final specs = <_IndexSpec>[];
    for (final rawPart in content.split(',')) {
      final part = rawPart.trim();
      if (part.isEmpty) return null;
      if (part.contains(':')) {
        final pieces = part.split(':');
        if (pieces.length < 2 || pieces.length > 3) return null;
        final startText = pieces[0].trim();
        final endText = pieces[1].trim();
        final stepText = pieces.length == 3 ? pieces[2].trim() : '';
        final start = startText.isEmpty ? null : int.tryParse(startText);
        final end = endText.isEmpty ? null : int.tryParse(endText);
        final step = stepText.isEmpty ? 1 : int.tryParse(stepText);
        if ((startText.isNotEmpty && start == null) ||
            (endText.isNotEmpty && end == null) ||
            step == null) {
          return null;
        }
        specs.add(_IndexSpec.range(start: start, end: end, step: step));
      } else {
        final index = int.tryParse(part);
        if (index == null) return null;
        specs.add(_IndexSpec.single(index));
      }
    }
    return specs;
  }

  List<Element> _queryIndexBaseElements(dynamic parent, String beforeRule) {
    final base = beforeRule.trim();
    if (base.isEmpty || base == 'children') return _childrenForIndex(parent);

    final classElements = _queryLegadoClassRule(parent, base);
    if (classElements != null) return classElements;

    final tagMatch = RegExp(r'^tag\.([\w-]+)$').firstMatch(base);
    if (tagMatch != null) {
      return _querySelectorAll(parent, tagMatch.group(1)!);
    }
    final idMatch = RegExp(r'^id\.([^.\[\]!:]+)$').firstMatch(base);
    if (idMatch != null) {
      return _querySelectorAll(parent, '#${idMatch.group(1)!}');
    }
    final textMatch = RegExp(r'^text\.(.+)$').firstMatch(base);
    if (textMatch != null) {
      return _filterByOwnText(
        _querySelectorAll(parent, '*'),
        textMatch.group(1)!,
      );
    }
    return _querySelectorAll(parent, _preprocessLegadoRule(base));
  }

  List<Element> _childrenForIndex(dynamic parent) {
    if (parent is Element) return parent.children.toList();
    if (parent is Document) {
      final body = parent.querySelector('body');
      if (body != null) return body.children.toList();
      return parent.children.toList();
    }
    return <Element>[];
  }

  List<Element> _querySelectorAll(dynamic parent, String selector) {
    try {
      if (parent is Node) return querySourceSelectorAll(parent, selector);
    } catch (_) {}
    return <Element>[];
  }

  List<Element> _applyIndexSelection(
    List<Element> elements,
    List<_IndexSpec> specs, {
    required bool exclude,
  }) {
    if (elements.isEmpty) return <Element>[];
    final indexes = <int>[];
    final seen = <int>{};
    for (final spec in specs) {
      for (final index in _resolveIndexSpec(spec, elements.length)) {
        if (seen.add(index)) indexes.add(index);
      }
    }
    if (exclude) {
      final excluded = indexes.toSet();
      return elements
          .asMap()
          .entries
          .where((entry) => !excluded.contains(entry.key))
          .map((entry) => entry.value)
          .toList();
    }
    return indexes.map((index) => elements[index]).toList();
  }

  List<int> _resolveIndexSpec(_IndexSpec spec, int length) {
    if (!spec.isRange) {
      final index = _normalizeIndex(spec.index!, length);
      return index == null ? <int>[] : <int>[index];
    }

    var start = spec.start ?? 0;
    var end = spec.end ?? length - 1;
    start = start < 0 ? length + start : start;
    end = end < 0 ? length + end : end;
    if ((start < 0 && end < 0) || (start >= length && end >= length)) {
      return <int>[];
    }
    start = start.clamp(0, length - 1);
    end = end.clamp(0, length - 1);

    final step = spec.step == 0 ? 1 : spec.step.abs();
    if (step >= length) return <int>[start];

    final indexes = <int>[];
    if (end >= start) {
      for (var i = start; i <= end; i += step) {
        indexes.add(i);
      }
    } else {
      for (var i = start; i >= end; i -= step) {
        indexes.add(i);
      }
    }
    return indexes;
  }

  int? _normalizeIndex(int index, int length) {
    final actual = index < 0 ? length + index : index;
    if (actual < 0 || actual >= length) return null;
    return actual;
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
      final elements = parent is Node
          ? querySourceSelectorAll(parent, baseRule)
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
        final elements = parent is Node
            ? querySourceSelectorAll(parent, selector)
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
      final matched = querySourceSelectorAll(element, rule).toSet();
      return all.where((e) => !matched.contains(e)).toList();
    }
    return [];
  }

  List<dynamic> _applyIndexRule(dynamic element, String rule) {
    final indexedElements = _queryLegadoIndexedRule(element, rule);
    if (indexedElements != null) return indexedElements;
    return _querySelectorAll(element, _preprocessLegadoRule(rule));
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

class _IndexSelection {
  final String beforeRule;
  final bool exclude;
  final List<_IndexSpec> specs;

  const _IndexSelection({
    required this.beforeRule,
    required this.exclude,
    required this.specs,
  });
}

class _IndexSpec {
  final int? index;
  final int? start;
  final int? end;
  final int step;
  final bool isRange;

  const _IndexSpec.single(this.index)
    : start = null,
      end = null,
      step = 1,
      isRange = false;

  const _IndexSpec.range({this.start, this.end, required this.step})
    : index = null,
      isRange = true;
}
