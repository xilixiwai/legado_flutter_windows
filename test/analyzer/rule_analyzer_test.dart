import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/rule_analyzer.dart';

void main() {
  group('RuleAnalyzer', () {
    group('splitRule', () {
      test('split by single separator', () {
        final analyzer = RuleAnalyzer('a&&b&&c');
        final result = analyzer.splitRule(['&&']);
        expect(result, ['a', 'b', 'c']);
      });

      test('split by multiple separators uses first found', () {
        final analyzer = RuleAnalyzer('a&&b||c%%d');
        final result = analyzer.splitRule(['&&', '||', '%%']);
        expect(result, ['a', 'b||c%%d']);
        expect(analyzer.elementsType, '&&');
      });

      test('split by multiple separators first is ||', () {
        final analyzer = RuleAnalyzer('a||b&&c%%d');
        final result = analyzer.splitRule(['&&', '||', '%%']);
        expect(result, ['a', 'b&&c%%d']);
        expect(analyzer.elementsType, '||');
      });

      test('split with no separator found', () {
        final analyzer = RuleAnalyzer('abc');
        final result = analyzer.splitRule(['&&']);
        expect(result, ['abc']);
      });

      test('split with balanced brackets', () {
        final analyzer = RuleAnalyzer('a[1]&&b[2]');
        final result = analyzer.splitRule(['&&']);
        expect(result, ['a[1]', 'b[2]']);
      });

      test('split with nested brackets', () {
        final analyzer = RuleAnalyzer('a[[1]]&&b');
        final result = analyzer.splitRule(['&&']);
        expect(result, ['a[[1]]', 'b']);
      });

      test('split with parentheses', () {
        final analyzer = RuleAnalyzer('a(1)&&b(2)');
        final result = analyzer.splitRule(['&&']);
        expect(result, ['a(1)', 'b(2)']);
      });

      test('split with separator inside brackets', () {
        final analyzer = RuleAnalyzer('a[&&]&&b');
        final result = analyzer.splitRule(['&&']);
        expect(result, ['a[&&]', 'b']);
      });

      test('split with multiple separators and brackets', () {
        final analyzer = RuleAnalyzer('selector1@attr1||selector2@attr2');
        final result = analyzer.splitRule(['||']);
        expect(result, ['selector1@attr1', 'selector2@attr2']);
      });

      test('split empty string', () {
        final analyzer = RuleAnalyzer('');
        final result = analyzer.splitRule(['&&']);
        expect(result, ['']);
      });

      test('split with only separator', () {
        final analyzer = RuleAnalyzer('&&');
        final result = analyzer.splitRule(['&&']);
        expect(result, ['', '']);
      });

      test('split with single quotes protects content', () {
        final analyzer = RuleAnalyzer("a'&&'&&b");
        final result = analyzer.splitRule(['&&']);
        expect(result, ["a'&&'", 'b']);
      });

      test('split with double quotes protects content', () {
        final analyzer = RuleAnalyzer('a"&&"&&b');
        final result = analyzer.splitRule(['&&']);
        expect(result, ['a"&&"', 'b']);
      });
    });

    group('chompBalanced', () {
      test('balanced brackets', () {
        final analyzer = RuleAnalyzer('[content]');
        expect(analyzer.splitRule(['&&']), ['[content]']);
      });

      test('nested brackets', () {
        final analyzer = RuleAnalyzer('[[nested]]');
        expect(analyzer.splitRule(['&&']), ['[[nested]]']);
      });

      test('unbalanced brackets with separator throws', () {
        final analyzer = RuleAnalyzer('[unbalanced&&rest');
        expect(() => analyzer.splitRule(['&&']), throwsFormatException);
      });

      test('balanced parentheses', () {
        final analyzer = RuleAnalyzer('(content)');
        expect(analyzer.splitRule(['&&']), ['(content)']);
      });

      test('balanced with code mode', () {
        final analyzer = RuleAnalyzer('[content]', code: true);
        expect(analyzer.splitRule(['&&']), ['[content]']);
      });

      test('code mode with quotes', () {
        final analyzer = RuleAnalyzer("['text']", code: true);
        expect(analyzer.splitRule(['&&']), ["['text']"]);
      });
    });

    group('innerRule', () {
      test('replace inner rule', () {
        final analyzer = RuleAnalyzer('prefix{\$.path}suffix');
        final result = analyzer.innerRule(
          inner: '{\$.',
          replacer: (rule) => 'REPLACED',
        );
        expect(result, 'prefixREPLACEDsuffix');
      });

      test('multiple inner rules', () {
        final analyzer = RuleAnalyzer('a{\$.x}b{\$.y}c');
        var callCount = 0;
        final result = analyzer.innerRule(
          inner: '{\$.',
          replacer: (rule) {
            callCount++;
            return 'R$callCount';
          },
        );
        expect(result, 'aR1bR2c');
      });

      test('inner rule with null replacer', () {
        final analyzer = RuleAnalyzer('prefix{\$.path}suffix');
        final result = analyzer.innerRule(
          inner: '{\$.',
          replacer: (rule) => null,
        );
        expect(result, '');
      });

      test('no inner rule found', () {
        final analyzer = RuleAnalyzer('no inner rule');
        final result = analyzer.innerRule(
          inner: '{\$.',
          replacer: (rule) => 'REPLACED',
        );
        expect(result, '');
      });

      test('inner rule with nested braces', () {
        final analyzer = RuleAnalyzer('prefix{\$.{nested}}suffix');
        final result = analyzer.innerRule(
          inner: '{\$.',
          replacer: (rule) => 'REPLACED',
        );
        expect(result, 'prefixREPLACEDsuffix');
      });
    });

    group('innerRuleSimple', () {
      test('replace simple inner rule', () {
        final analyzer = RuleAnalyzer('prefix{{rule}}suffix');
        final result = analyzer.innerRuleSimple(
          startStr: '{{',
          endStr: '}}',
          replacer: (rule) => 'REPLACED',
        );
        expect(result, 'prefixREPLACEDsuffix');
      });

      test('multiple simple inner rules', () {
        final analyzer = RuleAnalyzer('a{{x}}b{{y}}c');
        var callCount = 0;
        final result = analyzer.innerRuleSimple(
          startStr: '{{',
          endStr: '}}',
          replacer: (rule) {
            callCount++;
            return 'R$callCount';
          },
        );
        expect(result, 'aR1bR2c');
      });

      test('no simple inner rule found', () {
        final analyzer = RuleAnalyzer('no inner rule');
        final result = analyzer.innerRuleSimple(
          startStr: '{{',
          endStr: '}}',
          replacer: (rule) => 'REPLACED',
        );
        expect(result, 'no inner rule');
      });
    });

    group('trim', () {
      test('trim leading @', () {
        final analyzer = RuleAnalyzer('@rule');
        analyzer.trim();
        expect(analyzer.splitRule(['&&']), ['rule']);
      });

      test('trim leading whitespace', () {
        final analyzer = RuleAnalyzer('  rule');
        analyzer.trim();
        expect(analyzer.splitRule(['&&']), ['rule']);
      });

      test('trim leading @ and whitespace', () {
        final analyzer = RuleAnalyzer('@  @rule');
        analyzer.trim();
        expect(analyzer.splitRule(['&&']), ['rule']);
      });
    });

    group('reSetPos', () {
      test('reset position to beginning', () {
        final analyzer = RuleAnalyzer('a&&b');
        analyzer.splitRule(['&&']);
        analyzer.reSetPos();
        final result = analyzer.splitRule(['||']);
        expect(result, ['a&&b']);
      });
    });

    group('complex scenarios', () {
      test('CSS selector with attribute', () {
        final analyzer = RuleAnalyzer('div.class@text&&span@href');
        final result = analyzer.splitRule(['&&']);
        expect(result, ['div.class@text', 'span@href']);
      });

      test('XPath with predicates', () {
        final analyzer = RuleAnalyzer('//div[@class="test"]&&//span');
        final result = analyzer.splitRule(['&&']);
        expect(result, ['//div[@class="test"]', '//span']);
      });

      test('JSONPath with filters', () {
        final analyzer = RuleAnalyzer(r'$.store.book[?(@.price<10)]&&$.store.book[0]');
        final result = analyzer.splitRule(['&&']);
        expect(result, [r'$.store.book[?(@.price<10)]', r'$.store.book[0]']);
      });

      test('chained rules with @', () {
        final analyzer = RuleAnalyzer('selector1@attr1@selector2@attr2');
        final result = analyzer.splitRule(['@']);
        expect(result, ['selector1', 'attr1', 'selector2', 'attr2']);
      });

      test('rule with JS expression', () {
        final analyzer = RuleAnalyzer(r'css:div@js:java.getString("$.key")');
        final result = analyzer.splitRule(['@']);
        expect(result, ['css:div', r'js:java.getString("$.key")']);
      });
    });
  });
}
