import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_by_jsonpath.dart';
import 'package:legado_windows/analyzer/analyze_by_jsoup.dart';
import 'package:legado_windows/analyzer/analyze_by_xpath.dart';
import 'package:legado_windows/analyzer/analyze_rule.dart';

// PARSE-036 fixed reference: legado-jingshiro ae1c1622,
// AnalyzeByJSoup.kt:110 / AnalyzeByXPath.kt:115 / AnalyzeByJSonPath.kt:107.
// Empty branches are omitted; the first remaining branch bounds the rows.
void main() {
  const html = '<i>A</i><b>B</b><b>C</b>';
  const json = {
    'i': ['A'],
    'b': ['B', 'C'],
    'missing': <String>[],
  };
  final cases = [
    (
      name: 'first shorter',
      keys: ['i', 'b'],
      text: ['A', 'B'],
      nodes: ['<i>A</i>', '<b>B</b>'],
    ),
    (
      name: 'later shorter',
      keys: ['b', 'i'],
      text: ['B', 'A', 'C'],
      nodes: ['<b>B</b>', '<i>A</i>', '<b>C</b>'],
    ),
    (
      name: 'first empty',
      keys: ['missing', 'i', 'b'],
      text: ['A', 'B'],
      nodes: ['<i>A</i>', '<b>B</b>'],
    ),
    (
      name: 'all empty',
      keys: ['missing', 'missing'],
      text: <String>[],
      nodes: <String>[],
    ),
  ];
  for (final c in cases) {
    final css = c.keys.join('%%');
    final cssText = c.keys.map((key) => '$key@text').join('%%');
    final xpath = c.keys.map((key) => '//$key').join('%%');
    final xpathText = c.keys.map((key) => '//$key/text()').join('%%');
    final jsonPath = c.keys.map((key) => '\$.$key[*]').join('%%');

    test('coordinator strings interleave ${c.name}', () {
      expect((AnalyzeRule()..setContent(html)).getStringList(cssText), c.text);
    });
    test('coordinator elements interleave ${c.name}', () {
      final rule = AnalyzeRule()..setContent(html);
      expect(rule.getElementHtmlList(css), c.nodes);
      expect(rule.getElementResults(css).map((item) => item.value), c.nodes);
    });
    test('JSoup strings and elements interleave ${c.name}', () {
      final rule = AnalyzeByJSoup(html);
      expect(rule.getStringList(cssText), c.text);
      expect(rule.getElementHtmlList(css), c.nodes);
    });
    test('XPath strings and elements interleave ${c.name}', () {
      final rule = AnalyzeByXPath(html);
      expect(rule.getStringList(xpathText), c.text);
      expect(rule.getElementHtmlList(xpath), c.nodes);
    });
    test('JSONPath strings and values interleave ${c.name}', () {
      final rule = AnalyzeByJSonPath(json);
      expect(rule.getStringList(jsonPath), c.text);
      expect(rule.getList(jsonPath), c.text);
    });
  }

  test('typed interleave preserves each row capture and reverse ordering', () {
    final rule = AnalyzeRule()..setContent('A1 B2 B3');
    const pattern = r':(A)(\d)%%:(B)(\d)';
    final rows = rule.getElementResults(pattern);
    expect(rows.map((item) => item.value), ['A1', 'B2']);
    expect(rows.map((item) => item.captureGroups), [
      ['A1', 'A', '1'],
      ['B2', 'B', '2'],
    ]);
    expect(rule.getElementResults('-$pattern').map((item) => item.value), [
      'B2',
      'A1',
    ]);
    expect(rule.regexGroups, ['B2', 'B', '2']);
    expect(
      rule.getElementResults(r':(A)(\d)&&:(B)(\d)').map((item) => item.value),
      ['A1', 'B2', 'B3'],
    );
  });

  for (final prefix in ['@js:', '@JS:', 'js:', '+@js:', '-@js:']) {
    test('whole JS $prefix keeps logical operators and clears captures', () {
      final rule = AnalyzeRule()
        ..setContent('{"books":[{"name":"A"},{"name":"B"}]}')
        ..setRegexGroups(['stale', 'capture']);
      final expression = '${prefix}true && (JSON.parse(result).books || [])';
      final expected = prefix.startsWith('-')
          ? ['{"name":"B"}', '{"name":"A"}']
          : ['{"name":"A"}', '{"name":"B"}'];
      final items = rule.getElementResults(expression);
      expect(items.map((item) => item.value), expected);
      expect(items.every((item) => item.captureGroups == null), isTrue);
      expect(rule.regexGroups, isNull);
      expect(rule.getElementHtmlList(expression), expected);
    });
  }
}
