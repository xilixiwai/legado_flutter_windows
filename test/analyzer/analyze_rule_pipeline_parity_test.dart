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

    test('inline @JS prefix is case insensitive after a selector', () {
      final rule = AnalyzeRule()..setContent('<p id="title">Alpha</p>');

      expect(
        rule.getString('#title@text@JS:return result.toUpperCase();'),
        'ALPHA',
      );
    });

    test('multiline @JS prefix is case insensitive after a JSONPath stage', () {
      final rule = AnalyzeRule()..setContent('{"serialID":"alpha"}');

      expect(
        rule.getString(r'''
$.serialID
@JS:return result.toUpperCase();
'''),
        'ALPHA',
      );
    });

    test('inline @JS stage receives an empty selector result', () {
      final rule = AnalyzeRule()..setContent('<p id="title">Alpha</p>');

      expect(
        rule.getString(
          '#missing@text@JS:return result === "" ? "empty" : "unexpected";',
        ),
        'empty',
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

    test('template replacement groups do not consume prior rule captures', () {
      final rule = AnalyzeRule()
        ..setContent('<p>original</p>')
        ..setRegexGroups(['prior whole match', 'prior capture']);

      expect(rule.getString(r'{{"A12"}}##(\d+)##[$1]'), 'A[12]');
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

    test('regex element results retain group zero and captures', () {
      final rule = AnalyzeRule()..setContent('Book A12\nBook B34');

      final results = rule.getElementResults(r':Book ([A-Z])(\d+)');

      expect(results, hasLength(2));
      expect(results[0].value, 'Book A12');
      expect(results[0].captureGroups, ['Book A12', 'A', '12']);
      expect(results[1].value, 'Book B34');
      expect(results[1].captureGroups, ['Book B34', 'B', '34']);
    });

    test('typed regex elements apply replacements without losing captures', () {
      final rule = AnalyzeRule()..setContent('Book A12\nBook B34');

      final results = rule.getElementResults(
        r':Book ([A-Z])(\d+)##([A-Z])(\d+)##<$1>',
      );

      expect(results.map((result) => result.value), ['Book <A>', 'Book <B>']);
      expect(results.map((result) => result.captureGroups), [
        ['Book A12', 'A', '12'],
        ['Book B34', 'B', '34'],
      ]);
    });

    test('typed regex results do not leak captures into later candidates', () {
      final rule = AnalyzeRule()..setContent('Book A12');

      rule.getElementResults(r':Book ([A-Z])(\d+)');

      expect(
        rule.getElementResults(r'{{"literal-$1"}}').single.value,
        r'literal-$1',
      );
    });

    test('regex captures remain available to a later rule template', () {
      final rule = AnalyzeRule()..setContent('Book A12');

      expect(rule.getString(r':Book ([A-Z])(\d+)'), 'Book A12');
      expect(rule.getString(r'$1'), 'A');
      expect(rule.getString(r'$2'), '12');
      expect(rule.getString(r'{{"$1-$2"}}'), 'A-12');
      expect(rule.getString(r'{{"$0"}}'), r'$0');
    });

    test('capture tokens use two digits and omit out of range groups', () {
      final rule = AnalyzeRule()..setContent('Book A12');

      rule.getString(r':Book ([A-Z])(\d+)');

      expect(rule.getString(r'{{"$12"}}'), '');
      expect(rule.getString(r'{{"prefix-$3-suffix"}}'), 'prefix--suffix');
    });

    test(r'capture token $12 selects group twelve as one token', () {
      final rule = AnalyzeRule()..setContent(':abcdefghijkl');

      rule.getString(r':(a)(b)(c)(d)(e)(f)(g)(h)(i)(j)(k)(l)');

      expect(rule.getString(r'{{"$12"}}'), 'l');
    });

    test('null capture groups are omitted from rule templates', () {
      final rule = AnalyzeRule()..setContent(':Ab');

      rule.getString(r':A(a)?(b)');

      expect(rule.getString(r'{{"$1/$2"}}'), '/b');
    });

    test('non-capture context leaves template tokens literal', () {
      final rule = AnalyzeRule()..setContent('original');

      rule.setRegexGroups(null);
      expect(rule.getString(r'{{"$1"}}'), r'$1');
    });

    test('ordinary JSONPath is not interpreted as a capture token', () {
      final rule = AnalyzeRule()
        ..setContent({'name': 'A'})
        ..setRegexGroups(['whole', 'wrong']);

      expect(rule.getString(r'$.name'), 'A');
    });

    test('regex field rules consume the current capture context', () {
      final rule = AnalyzeRule()
        ..setContent('id=123')
        ..setRegexGroups(['id=123', '123']);

      expect(rule.getString(r'@regex:$1'), '123');
    });

    test('regex field rules preserve the element capture context', () {
      final rule = AnalyzeRule()
        ..setContent('Book A12')
        ..setRegexGroups(['Book A12', 'A', '12']);

      expect(rule.getString(r'@regex:$1'), 'A');
      expect(rule.regexGroups, ['Book A12', 'A', '12']);
      expect(rule.getString(r'{{"$2"}}'), '12');
    });

    test('invalid regex element rules return an empty result', () {
      final rule = AnalyzeRule()..setContent('Book A12');

      expect(rule.getElementResults(r':['), isEmpty);
      expect(rule.regexGroups, isNull);
    });

    test('empty element rules clear a previous capture context', () {
      final rule = AnalyzeRule()..setContent('Book A12');

      rule.getElementResults(r':Book ([A-Z])(\d+)');
      expect(rule.regexGroups, ['Book A12', 'A', '12']);

      expect(rule.getElementResults(null), isEmpty);
      expect(rule.regexGroups, isNull);

      rule.setRegexGroups(['old', 'capture']);
      expect(rule.getElementResults(''), isEmpty);
      expect(rule.regexGroups, isNull);
    });

    test('non-regex element results expose no capture groups', () {
      final rule = AnalyzeRule()..setContent('<p>A</p>');

      final results = rule.getElementResults('p');

      expect(results, hasLength(1));
      expect(results.single.value, '<p>A</p>');
      expect(results.single.captureGroups, isNull);
    });

    test('typed regex elements support reverse and alternative prefixes', () {
      final rule = AnalyzeRule()..setContent('A1\nB2');

      expect(rule.getElementResults(r'-:([A-Z])(\d+)').map((e) => e.value), [
        'B2',
        'A1',
      ]);
      expect(
        rule.getElementResults(r':missing||:([A-Z])(\d+)').map((e) => e.value),
        ['A1', 'B2'],
      );
      expect(rule.getElementResults(r':([A-Z])(\d+)').first.captureGroups, [
        'A1',
        'A',
        '1',
      ]);
    });
  });
}
