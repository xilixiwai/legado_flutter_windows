import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_rule.dart';

// Fixed reference: jingshiro@ae1c1622 AnalyzeRule.kt:237-281. Final String
// values split on newline; list items retain their own newlines. Windows
// element APIs deliberately return one serialized value per selected item.
void main() {
  for (final stage in [r'{{"A\nB"}}', '@get:{lines}']) {
    group(stage, () {
      late AnalyzeRule rule;
      setUp(() {
        rule = AnalyzeRule()
          ..setContent('<p>original</p>')
          ..put('lines', 'A\nB');
      });
      test('string-list splits final scalar after replacement', () {
        expect(rule.getStringList(stage), ['A', 'B']);
        expect(rule.getStringList('$stage##A##Z'), ['Z', 'B']);
      });
      test('next JS stage receives scalar and can return a real array', () {
        expect(
          rule.getStringList(
            '$stage<js>typeof result === "string" ? [result] : []</js>',
          ),
          ['A\nB'],
        );
      });
      test('element final value remains one item with newlines', () {
        expect(rule.getElementHtmlList(stage), ['A\nB']);
        expect(rule.getElementHtmlList('$stage##A##Z'), ['Z\nB']);
        expect(rule.getElementHtmlList('$stage<js>typeof result</js>'), [
          'string',
        ]);
      });
    });
  }

  final expressions = <String, List<String>>{
    'result.map(function(u) { return "../" + u; })': ['../one'],
    'result.map(function(u) { return "../" + u; });': ['../one'],
    'result.map(function(u) {\n return "../" + u;\n}); // done': ['../one'],
    r'result.map(u => `${u};${/o;?ne/.test(u)}`);': ['one;true'],
    'var prefix="../"; result.map(u => prefix + u); /* done; */': ['../one'],
    'if (result.length) { result.map(u => "../" + u); }': ['../one'],
  };
  for (final entry in expressions.entries) {
    test('engine completion: ${entry.key}', () {
      final rule = AnalyzeRule()..setContent('<a href="one">One</a>');
      expect(rule.getStringList('a@href<js>${entry.key}</js>'), entry.value);
    });
  }

  for (final code in [
    'java.put("count", String(Number(java.get("count")) + 1)); "ok";',
    'java.put("count", String(Number(java.get("count")) + 1)); return "ok";',
  ]) {
    test('scalar and list scripts execute state write once: $code', () {
      for (final list in [false, true]) {
        final rule = AnalyzeRule()
          ..setContent('input')
          ..put('count', '0');
        expect(
          list ? rule.getStringList('@js:$code') : rule.getString('@js:$code'),
          list ? ['ok'] : 'ok',
        );
        expect(rule.get('count'), '1');
      }
    });
  }

  test('runtime SyntaxError cannot retry a script with side effects', () {
    final rule = AnalyzeRule()
      ..setContent('input')
      ..put('count', '0');
    expect(
      rule.getString('''@js:
      java.put("count", String(Number(java.get("count")) + 1));
      throw new SyntaxError("return not in a function");
    '''),
      '',
    );
    expect(rule.get('count'), '1');
  });

  for (final result in ['null', 'undefined']) {
    test('empty $result completion does not repeat a state write', () {
      final rule = AnalyzeRule()
        ..setContent('input')
        ..put('count', '0');
      expect(
        rule.evalJS('''
        java.put("count", String(Number(java.get("count")) + 1));
        $result;
      '''),
        '',
      );
      expect(rule.get('count'), '1');
    });
  }

  test('strict directive and explicit return keep their semantics', () {
    final rule = AnalyzeRule()..setContent('input');
    expect(
      rule.getString(
        '@js:"use strict"; (function(){return this;})() === undefined',
      ),
      'true',
    );
    expect(rule.getStringList('@js:if (true) return ["ok"];'), ['ok']);
  });

  test(
    'object arrays retain fields through the next stage and item extraction',
    () {
      final rule = AnalyzeRule()..setContent('input');
      final entries = rule.getElementResults(
        '''<js>
      [{name:"A", meta:{path:"one"}}, {name:"B", meta:{path:"two"}}]
    </js><js>result.map(function(item) { item.name += "!"; return item; });</js>''',
      );
      expect(entries, hasLength(2));
      final child = AnalyzeRule()..setContent(entries[1].value);
      expect(child.getString('name'), 'B!');
      expect(child.getString(r'$.meta.path'), 'two');
    },
  );
}
