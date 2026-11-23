import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_rule.dart';

void main() {
  // Fixed reference: legado-jingshiro@ae1c1622, AnalyzeRule.kt:266-281.
  // URL processing belongs after the entire list pipeline/combination.
  AnalyzeRule makeRule() =>
      AnalyzeRule(
        baseUrl: 'https://origin.example/entry',
        redirectUrl: 'https://final.example/books/index.html',
      )..setContent('''<main>
    <a href="one">One</a><a href="./one">Duplicate</a>
    <a href=" ">Blank</a><a href="../two">Two</a>
  </main>''');

  List<dynamic> bridge(AnalyzeRule rule, String selector, [bool? isUrl]) =>
      jsonDecode(
            rule.evalJS(
              'JSON.stringify(java.getStringList(${jsonEncode(selector)}'
              '${isUrl == null ? '' : ', $isUrl'}))',
            ),
          )
          as List<dynamic>;

  test('JS URL flag resolves each item against redirect and deduplicates', () {
    expect(bridge(makeRule(), 'a@href', true), [
      'https://final.example/books/one',
      'https://final.example/two',
    ]);
  });

  test(
    'Dart URL list API shares the JS finish and leaves raw mode unchanged',
    () {
      for (final selector in ['a@href', '//a/@href']) {
        final rule = makeRule();
        expect(rule.getStringList(selector, isUrl: true), [
          'https://final.example/books/one',
          'https://final.example/two',
        ]);
        expect(rule.getStringList(selector), ['one', './one', ' ', '../two']);
      }
      final rule = makeRule()..setContent('{"urls":["one","./one","", " "]}');
      expect(rule.getStringList(r'$.urls[*]', isUrl: true), [
        'https://final.example/books/one',
      ]);
      expect(rule.getStringList(null, isUrl: true), isEmpty);
      expect(rule.getStringList('', isUrl: true), isEmpty);
      expect(rule.getStringList('@js:[]', isUrl: true), isEmpty);
      expect(rule.getStringList('@js:null', isUrl: true), isEmpty);
    },
  );

  test('URL output resolves only after chained JS and replacement finish', () {
    final rule = makeRule()..setContent('<a href="one">One</a>');
    expect(
      rule.getStringList(
        'a@href<js>return result.map(function(u) { return "../" + u; });</js>',
        isUrl: true,
      ),
      ['https://final.example/one'],
    );
    expect(rule.getStringList('a@href##one##two', isUrl: true), [
      'https://final.example/books/two',
    ]);
  });

  test('omitted and false JS URL flags preserve raw order and duplicates', () {
    final rule = makeRule()..setContent('{"urls":["one","one"," ",""]}');
    expect(bridge(rule, r'$.urls[*]'), ['one', 'one', ' ', '']);
    expect(bridge(rule, r'$.urls[*]', false), ['one', 'one', ' ', '']);
  });

  test(
    'URL normalization runs after interleave so duplicates keep row slots',
    () {
      final rule = makeRule()
        ..setContent('{"a":["one","./one"],"b":["two","three","tail"]}');
      expect(bridge(rule, r'$.a[*]%%$.b[*]', true), [
        'https://final.example/books/one',
        'https://final.example/books/two',
        'https://final.example/books/three',
      ]);
    },
  );

  test('URL normalization runs after concatenation and branch selection', () {
    final rule = makeRule()
      ..setContent('{"a":["one"],"b":["./one","two"],"blank":[" "]}');
    expect(bridge(rule, r'$.a[*]&&$.b[*]', true), [
      'https://final.example/books/one',
      'https://final.example/books/two',
    ]);
    // A populated raw branch remains selected even if URL cleanup empties it.
    expect(bridge(rule, r'$.blank[*]||$.b[*]', true), isEmpty);
    expect(bridge(rule, r'$.missing[*]||$.b[*]', true), [
      'https://final.example/books/one',
      'https://final.example/books/two',
    ]);
  });

  test(
    'JS string output splits lines before URL cleanup and applies replacement',
    () {
      expect(bridge(makeRule(), '@js:"one\\n./one\\n \\n../two"', true), [
        'https://final.example/books/one',
        'https://final.example/two',
      ]);
      final rule = makeRule()..setContent('{"urls":["one?x","one?y",""]}');
      expect(bridge(rule, r'$.urls[*]##\?.*##', true), [
        'https://final.example/books/one',
      ]);
    },
  );

  test('options templates data and protocol-relative URLs survive cleanup', () {
    const option = ',{"method":"POST","body":"{{page}}"}';
    final rule = makeRule()
      ..setContent(
        jsonEncode({
          'urls': [
            'one$option',
            './one$option',
            '//cdn.example/a',
            'data:text/plain;base64,QQ==',
            '../{{page}}/two',
          ],
        }),
      );
    expect(bridge(rule, r'$.urls[*]', true), [
      'https://final.example/books/one$option',
      'https://cdn.example/a',
      'data:text/plain;base64,QQ==',
      'https://final.example/{{page}}/two',
    ]);
  });

  test(
    'no base still trims filters and deduplicates; missing lists stay empty',
    () {
      final rule = AnalyzeRule()..setContent('{"urls":[" one ","one"," ",""]}');
      expect(bridge(rule, r'$.urls[*]', true), ['one']);
      expect(bridge(rule, r'$.missing[*]', true), isEmpty);
    },
  );
}
