import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_rule.dart';

String putRule(String value, [String tail = '@get:{value}']) =>
    '@put:${jsonEncode({'value': value})}$tail';

void main() {
  // Fixed jingshiro@ae1c1622 AnalyzeRule.kt:445-475: evaluate each stored
  // value as a rule before its owning stage. Balanced standard JSON is a
  // Windows boundary fix, not a claim of identical permissive GSON parsing.
  final values = <String, String>{
    r'{{"A\nB"}}': 'A\nB',
    r'@js:return "A\nB";': 'A\nB',
    r'<js>return "A\nB";</js>': 'A\nB',
    '@js:var o={nested:{text:"A"}}; return o.nested.text;': 'A',
    r'@js:return "brace } quote \" slash \\";': 'brace } quote " slash \\',
    '@js:return "a##b||c&&d%%e";': 'a##b||c&&d%%e',
    'p@text##original##changed': 'changed',
    '@js:return "@put:" + "{}";': '@put:{}',
  };
  for (final entry in values.entries) {
    for (final api in ['string', 'list', 'elements']) {
      test('$api preserves nested rule ${entry.key}', () {
        final rule = AnalyzeRule()..setContent('<p>original</p>');
        final expression = putRule(entry.key);
        if (api == 'string') {
          expect(rule.getString(expression), entry.value);
        } else if (api == 'list') {
          expect(rule.getStringList(expression), entry.value.split('\n'));
        } else {
          expect(rule.getElementResults(expression).map((e) => e.value), [
            entry.value,
          ]);
        }
        expect(rule.get('value'), entry.value);
      });
    }
  }

  test('outer replacements and tagged continuation keep owning stage', () {
    final rule = AnalyzeRule()..setContent('<p>original</p>');
    expect(
      rule.getString(putRule(r'{{"a12"}}', r'@get:{value}##(\d+)##[$1]')),
      'a[12]',
    );
    expect(
      rule.getStringList(
        putRule(
          '@js:return "seed";',
          '@get:{value}<js>result.toUpperCase()</js>',
        ),
      ),
      ['SEED'],
    );
  });

  test('put before whole JS retains logical operators and incoming content', () {
    for (final api in ['string', 'list', 'elements']) {
      final rule = AnalyzeRule()..setContent('original');
      final expression = putRule(
        '@js:return "A";',
        '@js:result === "original" && value ? ${api == 'string' ? 'value' : '[value]'} : ""',
      );
      if (api == 'string') {
        expect(rule.getString(expression), 'A');
      } else if (api == 'list') {
        expect(rule.getStringList(expression), ['A']);
      } else {
        expect(rule.getElementResults(expression).map((e) => e.value), ['A']);
      }
    }
  });

  test(
    'multiple declarations merge in order, values reevaluate after cache hit',
    () {
      final rule = AnalyzeRule()..setContent('<p>first</p>');
      final expression =
          '${putRule('@js:return "old";', '')}${putRule('p@text')}';
      expect(rule.getString(expression), 'first');
      rule.setContent('<p>second</p>');
      expect(rule.getString(expression), 'second');
    },
  );

  test('fallback does not evaluate unused declarations', () {
    final rule = AnalyzeRule()
      ..setContent('<p>original</p>')
      ..put('count', '0');
    final backup = putRule('@js:java.put("count", "1"); return "backup";');
    expect(rule.getString('p@text||$backup'), 'original');
    expect(rule.get('count'), '0');
    expect(rule.getString('.missing@text||$backup'), 'backup');
    expect(rule.get('count'), '1');
  });

  test('list combinations do not consume nested separators', () {
    final rule = AnalyzeRule()..setContent('<p>original</p>');
    final a = putRule('@js:return "a||b&&c%%d";');
    final b = putRule('@js:return "tail";');
    expect(rule.getStringList('$a&&$b'), ['a||b&&c%%d', 'tail']);
    expect(rule.getStringList('$a%%$b'), ['a||b&&c%%d', 'tail']);
  });

  test('put on later stage evaluates against original content once', () {
    final rule = AnalyzeRule()
      ..setContent('<p>original</p>')
      ..put('count', '0');
    final declaration =
        '@put:${jsonEncode({'value': 'p@text', 'tick': '@js:java.put("count", String(Number(java.get("count"))+1)); return "";'})}';
    expect(
      rule.getString('<js>"changed"</js>$declaration@get:{value}'),
      'original',
    );
    expect(rule.get('count'), '1');
  });

  test('JS string contents are not variable declarations', () {
    final rule = AnalyzeRule()..setContent('input');
    final literal = putRule('@js:return "unexpected";', '');
    expect(rule.getString('@js:return ${jsonEncode(literal)};'), literal);
    expect(rule.getString('<js>return ${jsonEncode(literal)};</js>'), literal);
    expect(rule.get('value'), '');
  });

  test('JS comments and regex bodies are not declarations', () {
    final rule = AnalyzeRule()..setContent('input');
    final declaration = putRule('@js:return "unexpected";', '');
    for (final code in [
      '/* $declaration */ return "ok";',
      'return /@put:{}/.source;',
    ]) {
      for (final expression in ['@js:$code', '<js>$code</js>']) {
        expect(
          rule.getString(expression),
          code.startsWith('/*') ? 'ok' : '@put:{}',
        );
        expect(rule.get('value'), '');
      }
    }
  });

  test('put directly before tagged JS keeps incoming result and runs once', () {
    final rule = AnalyzeRule()
      ..setContent('original')
      ..put('count', '0');
    final expression = putRule(
      '@js:java.put("count", String(Number(java.get("count"))+1)); return "A";',
      '<js>result + value</js>',
    );
    expect(rule.getString(expression), 'originalA');
    expect(rule.get('count'), '1');
  });

  test(
    'typed regex list evaluates declarations and retains capture context',
    () {
      final rule = AnalyzeRule()..setContent('A|one B|two');
      final entries = rule.getElementResults(
        putRule('@js:return "ready";', r':(\w)\|(\w+)'),
      );
      expect(entries.map((e) => e.value), ['A|one', 'B|two']);
      expect(entries.last.captureGroups, ['B|two', 'B', 'two']);
      expect(rule.get('value'), 'ready');
    },
  );

  test(
    'empty and case-insensitive declarations preserve explicit selector mode',
    () {
      final rule = AnalyzeRule()..setContent('<p>original</p>');
      expect(rule.getString('@PUT: {}@CSS:p@text'), 'original');
      expect(
        rule.getString('@Put: ${jsonEncode({'value': 'p@text'})}@get:{value}'),
        'original',
      );
    },
  );

  test(
    'outer replacement text may contain put-like data without execution',
    () {
      final rule = AnalyzeRule()..setContent('<p>original</p>');
      expect(
        rule.getString('p@text##original##@put:{"literal":"value"}'),
        '@put:{"literal":"value"}',
      );
      expect(rule.get('literal'), '');
    },
  );

  for (final malformed in [
    '@put:{"value":"<js>java.put(\'touched\',\'yes\');</js>",}p@text',
    '@put:{"value":"@js:java.put(\'touched\',\'yes\');',
  ]) {
    test(
      'malformed declaration never executes its nested program: $malformed',
      () {
        final rule = AnalyzeRule()..setContent('<p>original</p>');
        rule.getString(malformed);
        expect(rule.get('touched'), '');
        expect(rule.get('value'), '');
      },
    );
  }
}
