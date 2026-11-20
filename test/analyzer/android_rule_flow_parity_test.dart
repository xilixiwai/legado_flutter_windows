import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_rule.dart';

// Expected semantics are traced to the supplied Android AnalyzeRule.kt,
// RuleAnalyzer.kt and the getString methods of its three selector backends.
// These are desktop execution regressions, not claims of Android runtime tests.
void main() {
  group('Android rule coordinator parity', () {
    for (final separator in ['||', '&&', '%%']) {
      test('keeps $separator inside a quoted CSS attribute', () {
        final rule = AnalyzeRule()
          ..setContent('<a data-key="x${separator}y">matched</a>');
        final selector = 'a[data-key="x${separator}y"]';

        expect(rule.getString('$selector@text'), 'matched');
        expect(rule.getStringList('$selector@text'), ['matched']);
        expect(rule.getElementHtmlList(selector), hasLength(1));
      });
    }

    test('keeps JSONPath boolean operators inside their filter', () {
      final rule = AnalyzeRule()
        ..setContent({
          'books': [
            {'name': 'A', 'enabled': true, 'rank': 1},
            {'name': 'B', 'enabled': true, 'rank': 2},
            {'name': 'C', 'enabled': false, 'rank': 3},
          ],
        });

      expect(
        rule.getStringList(r'$.books[?(@.enabled==true && @.rank>1)].name'),
        ['B'],
      );
      expect(rule.getStringList(r'$.books[?(@.rank==1 || @.rank==3)].name'), [
        'A',
        'C',
      ]);
    });

    test('expands capture groups in ordinary replacement', () {
      final rule = AnalyzeRule()..setContent('<p>A12 B34</p>');

      expect(rule.getString(r'p@text##(\d+)##[$1]'), 'A[12] B[34]');
      expect(rule.getStringList(r'p@text##(\d+)##[$0]'), ['A[12] B[34]']);
      expect(rule.getString(r'p@text##(\d+)##\$1'), r'A$1 B$1');
    });

    test('### extracts the first match after selecting the content', () {
      final rule = AnalyzeRule()
        ..setContent('<h1>99</h1><p>12 34</p><p>56 78</p>');

      expect(rule.getString(r'p@text##\d+##[$0]###'), '[12]');
      expect(rule.getStringList(r'p@text##\d+##[$0]###'), ['[12]', '[56]']);
      expect(rule.getString(r'p@text##missing##X###'), isEmpty);
    });

    test('replacement-only rules operate on the current content', () {
      final rule = AnalyzeRule()..setContent('A12 B34');

      expect(rule.getString(r'##(\d+)##[$1]'), 'A[12] B[34]');
      expect(rule.getString(r'##(\d+)##[$1]###'), '[12]');
    });

    test('element lists advance into a JS continuation', () {
      final rule = AnalyzeRule()..setContent('<li>A</li><li>B</li>');

      expect(rule.getElementHtmlList('li@js:["transformed"]'), ['transformed']);
      expect(rule.getElementHtmlList('li@js:["x||y", "x&&y", "x%%y"]'), [
        'x||y',
        'x&&y',
        'x%%y',
      ]);
    });

    test('non-URL scalar selectors join all selected text with newlines', () {
      final html = AnalyzeRule()..setContent('<p>first</p><p>second</p>');
      final json = AnalyzeRule()
        ..setContent({
          'names': ['first', 'second'],
        });

      expect(html.getString('p@text'), 'first\nsecond');
      expect(html.getString('//p/text()'), 'first\nsecond');
      expect(json.getString(r'$.names[*]'), 'first\nsecond');
    });

    test('URL CSS extraction still selects the first matching address', () {
      final rule = AnalyzeRule(baseUrl: 'https://fixture.invalid/root/')
        ..setContent('<a href="one">A</a><a href="two">B</a>');

      expect(
        rule.getString('a@href', isUrl: true),
        'https://fixture.invalid/root/one',
      );
    });

    test('literal templates use the already evaluated JS value', () {
      final rule = AnalyzeRule()
        ..setContent('<p>body</p>')
        ..setBook({'name': 'Book A'});

      expect(rule.getString('{{book.name}}'), 'Book A');
      expect(rule.getString('Title: {{book.name}}'), 'Title: Book A');
    });

    test('empty literal templates continue to an alternative selector', () {
      final rule = AnalyzeRule()
        ..setContent('<p>body</p>')
        ..setBook({'name': ''});

      expect(rule.getString('{{book.name}}||p@text'), 'body');
      expect(rule.getString('{{book.name}}'), isEmpty);
    });
  });
}
