import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_rule.dart';

// Fixed Android reference: legado-jingshiro ae1c1622, AnalyzeRule.kt
// splitSourceRule:531-581 emits a separate SourceRule for every <js> block;
// getString:330-352/getStringList:237-264 advance result after every stage.
// SourceRule.makeUpRule:714-767 separates replacement after interpolation;
// getString:356-369 performs URL completion after the final value.
// SourceRule mode dispatch:618-630 recognizes $[ and all leading / paths.
// These tests exercise the desktop production entrypoints, not a test parser.
void main() {
  group('Android rule pipeline', () {
    test('whole variable values are not reinterpreted as selectors', () {
      final rule = AnalyzeRule()
        ..setContent('<p id="token">wrong selector value</p>')
        ..put('token', '#token');

      expect(rule.getString('@get:{token}'), '#token');
      expect(rule.getStringList('@get:{token}'), ['#token']);
      expect(rule.getElementHtmlList('@get:{token}'), ['#token']);
    });

    test('whole variable stages still receive their replacement suffix', () {
      final rule = AnalyzeRule()
        ..setContent('<p>original</p>')
        ..put('token', 'abc');

      expect(rule.getString('@get:{token}##abc##replaced'), 'replaced');
      expect(rule.getStringList('@get:{token}##abc##replaced'), ['replaced']);
      expect(rule.getElementHtmlList('@get:{token}##abc##replaced'), [
        'replaced',
      ]);
    });

    test('scalar JS stages receive the preceding JS result', () {
      final rule = AnalyzeRule()..setContent('original');

      expect(
        rule.getString(
          '<js>return "first";</js>'
          '<js>return result + "-second";</js>',
        ),
        'first-second',
      );
    });

    test('scalar entrypoint retains arrays between JS stages', () {
      final rule = AnalyzeRule()..setContent('original');

      expect(
        rule.getString(
          '<js>return ["A", "B"];</js><js>return result.length;</js>',
        ),
        '2',
      );
    });

    test('scalar entrypoint retains objects between JS stages', () {
      final rule = AnalyzeRule()..setContent('original');

      expect(
        rule.getString(
          '<js>return {name:"A"};</js><js>return result.name;</js>',
        ),
        'A',
      );
    });

    test('CSS to JS to CSS evaluates against each preceding value', () {
      final rule = AnalyzeRule()..setContent('<p>Alpha</p>');

      expect(
        rule.getString('p@text<js>return "<b>" + result + "</b>";</js>b@text'),
        'Alpha',
      );
    });

    test('list JS stages preserve the preceding array', () {
      final rule = AnalyzeRule()..setContent('original');

      expect(
        rule.getStringList(
          '<js>return ["A", "B"];</js>'
          '<js>return result.map(function(value) { return value + "!"; });</js>',
        ),
        ['A!', 'B!'],
      );
    });

    test('list JS stages retain a scalar until final list conversion', () {
      final rule = AnalyzeRule()..setContent('original');

      expect(
        rule.getStringList(
          '<js>return "seed";</js><js>return result.toUpperCase();</js>',
        ),
        ['SEED'],
      );
    });

    test('final JS strings split lines while array entries retain lines', () {
      final rule = AnalyzeRule()..setContent('original');

      expect(rule.getStringList(r'<js>return "A\nB";</js>'), ['A', 'B']);
      expect(rule.getStringList(r'<js>return ["A\nB"];</js>'), ['A\nB']);
    });

    test('JS stages retain object fields inside array entries', () {
      final rule = AnalyzeRule()..setContent('original');

      expect(
        rule.getElementHtmlList(
          '<js>return [{name:"A"}, {name:"B"}];</js>'
          '<js>return result.map(function(entry) { return entry.name; });</js>',
        ),
        ['A', 'B'],
      );
    });

    test('element-list JS stages preserve preceding entries', () {
      final rule = AnalyzeRule()..setContent('original');

      expect(
        rule.getElementHtmlList(
          '<js>return ["<p>A</p>", "<p>B</p>"];</js>'
          '<js>return result.slice(1);</js>',
        ),
        ['<p>B</p>'],
      );
    });

    test('list CSS stages can continue after transformed JS markup', () {
      final rule = AnalyzeRule()..setContent('<p>A</p><p>B</p>');

      expect(
        rule.getStringList(
          'p@text<js>return "<b>" + result.join("+") + "</b>";</js>b@text',
        ),
        ['A+B'],
      );
    });

    test('logical operators in tagged JS are not selector combinations', () {
      final rule = AnalyzeRule()..setContent('<p>A</p>');
      const sourceRule =
          'p@text<js>var chosen = result || "fallback"; '
          'var keep = true && true; return keep ? chosen : "bad";</js>';

      expect(rule.getString(sourceRule), 'A');
      expect(rule.getStringList(sourceRule), ['A']);
      expect(
        rule.getElementHtmlList(
          '<js>var chosen = ["A"] || ["fallback"]; '
          'var keep = true && true; return keep ? chosen : [];</js>',
        ),
        ['A'],
      );
    });

    test(
      'failed tagged stages leave fallback branches their original content',
      () {
        final rule = AnalyzeRule()..setContent('<p>A</p>');

        expect(
          rule.getString(
            '.missing@text<js>return result;</js>'
            '||p@text<js>return result + "-backup";</js>',
          ),
          'A-backup',
        );
      },
    );

    test('tag matching is case insensitive without executing a tag twice', () {
      final rule = AnalyzeRule()..setContent('original');

      expect(
        rule.getString(
          '<JS>return "first";</JS><jS>return result + "-second";</Js>',
        ),
        'first-second',
      );
    });

    test('literal templates still receive final URL completion', () {
      final rule = AnalyzeRule(baseUrl: 'https://fixture.invalid/root/')
        ..setContent('<p>original</p>');

      expect(
        rule.getString('{{"/book/1"}}', isUrl: true),
        'https://fixture.invalid/book/1',
      );
    });

    test('a JavaScript regex literal inside a template is not XPath', () {
      final rule = AnalyzeRule()..setContent('<p>original</p>');

      expect(rule.getString('{{/A/.test("A") ? "yes" : "no"}}'), 'yes');
    });

    test('literal template replacements run after interpolation', () {
      final rule = AnalyzeRule()..setContent('<p>original</p>');

      expect(rule.getString(r'{{"A12 B34"}}##(\d+)##[$1]'), 'A[12] B[34]');
      expect(rule.getStringList('{{"A"}}##A##B'), ['B']);
    });

    test('literal templates advance into a tagged JS stage', () {
      final rule = AnalyzeRule()..setContent('<p>original</p>');

      expect(
        rule.getString('{{"seed"}}<js>return result + "-tail";</js>'),
        'seed-tail',
      );
    });

    test('replacement markers inside templates are not outer replacements', () {
      final rule = AnalyzeRule()..setContent('<p>prefixvalue</p>');

      expect(rule.getString('Title {{@@p@text##prefix##}}##Title ##'), 'value');
    });

    test('absolute XPath dispatch reaches the XPath backend', () {
      final rule = AnalyzeRule()
        ..setContent('<html><body><p>A</p><p>B</p></body></html>');

      expect(rule.getString('/html/body/p/text()'), 'A\nB');
      expect(rule.getStringList('/html/body/p/text()'), ['A', 'B']);
      expect(rule.getElementHtmlList('/html/body/p'), ['<p>A</p>', '<p>B</p>']);
    });

    test('relative XPath retains its existing html element context', () {
      final rule = AnalyzeRule()
        ..setContent('<html><body><p>A</p><p>B</p></body></html>');

      expect(rule.getString('./body/p'), 'A\nB');
      expect(rule.getStringList('./body/p'), ['A', 'B']);
      expect(rule.getElementHtmlList('./body/p'), ['<p>A</p>', '<p>B</p>']);
    });

    test('explicit relative XPath retains its html element context', () {
      final rule = AnalyzeRule()
        ..setContent('<html><body><p>A</p><p>B</p></body></html>');

      expect(rule.getString('@XPath:./body/p'), 'A\nB');
      expect(rule.getStringList('@XPath:./body/p'), ['A', 'B']);
      expect(rule.getElementHtmlList('@XPath:./body/p'), [
        '<p>A</p>',
        '<p>B</p>',
      ]);
      expect(rule.getString('@XPath:.'), 'AB');
      expect(rule.getStringList('@XPath:.'), ['AB']);
    });

    test('root-array JSONPath remains correctly dispatched', () {
      final rule = AnalyzeRule()..setContent('[{"name":"A"},{"name":"B"}]');

      expect(rule.getString(r'$[1].name'), 'B');
      expect(rule.getStringList(r'$[*].name'), ['A', 'B']);
      expect(rule.getElementHtmlList(r'$[*]'), [
        '{"name":"A"}',
        '{"name":"B"}',
      ]);
    });
  });
}
