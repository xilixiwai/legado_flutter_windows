import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:xpath_selector/xpath_selector.dart';
import 'package:xpath_selector_html_parser/xpath_selector_html_parser.dart';
import 'rule_analyzer.dart';

class AnalyzeByXPath {
  final Document _root;
  late final HtmlXPath _xpath;
  late final HtmlXPath _relativeXPath;

  AnalyzeByXPath(String html) : _root = html_parser.parse(html) {
    // A leading / selects children of the document, including its html node.
    // Starting at documentElement would incorrectly look for html below html.
    _xpath = HtmlXPath.node(_root);
    _relativeXPath = HtmlXPath.node(_root.documentElement!);
  }

  // Absolute paths need the document; other expressions retain the existing
  // html context (including ./ and .), without expanding the backend grammar.
  HtmlXPath _queryContext(String rule) =>
      rule.trimLeft().startsWith('/') ? _xpath : _relativeXPath;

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
    try {
      final result = _queryContext(rule).query(rule);
      // xpath_selector keeps @attributes and scalar functions in attrs; nodes
      // still contains their owning elements, not the extracted values.
      if (result.attrs.isNotEmpty) {
        return result.attrs
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .toList();
      }
      // XPath 字符串结果返回节点文本，避免搜索/目录预览带入 HTML 标签。
      return result.nodes
          .map((n) {
            final node = n.node;
            if (node is Element) return node.text.trim();
            return node.text ?? '';
          })
          .where((s) => s.isNotEmpty)
          .toList();
    } catch (e) {
      return [];
    }
  }

  String getStringFirst(String rule) {
    final list = getStringList(rule);
    return list.isNotEmpty ? list.first : '';
  }

  List<String> getString(String rule) {
    return getStringList(rule);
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
    try {
      final result = _queryContext(rule).query(rule);
      if (result.attrs.isNotEmpty) {
        return result.attrs
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .toList();
      }
      return result.nodes
          .map((n) {
            final node = n.node;
            if (node is Element) return node.outerHtml;
            return node.text ?? '';
          })
          .where((s) => s.isNotEmpty)
          .toList();
    } catch (e) {
      return [];
    }
  }

  List<XPathNode> getElements(String rule) {
    if (rule.isEmpty) return [];

    try {
      final result = _queryContext(rule).query(rule);
      return result.nodes;
    } catch (e) {
      return [];
    }
  }

  XPathNode? getElement(String rule) {
    final elements = getElements(rule);
    return elements.isNotEmpty ? elements.first : null;
  }

  String getAttr(String rule, String attrName) {
    try {
      final result = _queryContext(rule).query(rule);
      if (result.nodes.isNotEmpty) {
        final node = result.nodes.first.node;
        if (node is Element) {
          return node.attributes[attrName] ?? '';
        }
      }
    } catch (e) {
      return '';
    }
    return '';
  }

  List<String> getAttrList(String rule, String attrName) {
    try {
      final result = _queryContext(rule).query(rule);
      return result.nodes
          .map((e) {
            final node = e.node;
            if (node is Element) {
              return node.attributes[attrName] ?? '';
            }
            return '';
          })
          .where((a) => a.isNotEmpty)
          .toList();
    } catch (e) {
      return [];
    }
  }
}
