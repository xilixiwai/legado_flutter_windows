import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_by_regex.dart';

void main() {
  group('AnalyzeByRegex', () {
    group('getElement', () {
      test('single regex with groups', () {
        final result = AnalyzeByRegex.getElement(
          'Hello World',
          [r'(\w+)\s+(\w+)'],
        );
        expect(result, isNotNull);
        expect(result!.length, 3);
        expect(result[0], 'Hello World');
        expect(result[1], 'Hello');
        expect(result[2], 'World');
      });

      test('single regex no match', () {
        final result = AnalyzeByRegex.getElement(
          'Hello World',
          [r'(\d+)'],
        );
        expect(result, isNull);
      });

      test('chained regex', () {
        final result = AnalyzeByRegex.getElement(
          '<div>Content1</div><div>Content2</div>',
          [r'<div>(.*?)</div>', r'(\d)'],
        );
        expect(result, isNotNull);
        expect(result!.length, 2);
        expect(result[0], '1');
        expect(result[1], '1');
      });

      test('empty regs returns null', () {
        final result = AnalyzeByRegex.getElement('Hello', []);
        expect(result, isNull);
      });
    });

    group('getElements', () {
      test('single regex multiple matches', () {
        final result = AnalyzeByRegex.getElements(
          'item1 item2 item3',
          [r'item\d'],
        );
        expect(result.length, 3);
        expect(result[0][0], 'item1');
        expect(result[1][0], 'item2');
        expect(result[2][0], 'item3');
      });

      test('single regex with groups', () {
        final result = AnalyzeByRegex.getElements(
          'key1=value1 key2=value2',
          [r'(\w+)=(\w+)'],
        );
        expect(result.length, 2);
        expect(result[0][1], 'key1');
        expect(result[0][2], 'value1');
        expect(result[1][1], 'key2');
        expect(result[1][2], 'value2');
      });

      test('chained regex', () {
        final result = AnalyzeByRegex.getElements(
          '<li>Item1</li><li>Item2</li>',
          [r'<li>(.*?)</li>'],
        );
        expect(result.length, 2);
        expect(result[0][1], 'Item1');
        expect(result[1][1], 'Item2');
      });

      test('no match returns empty', () {
        final result = AnalyzeByRegex.getElements(
          'Hello World',
          [r'\d+'],
        );
        expect(result, isEmpty);
      });

      test('empty regs returns empty', () {
        final result = AnalyzeByRegex.getElements('Hello', []);
        expect(result, isEmpty);
      });
    });

    group('replaceGroup', () {
      test('simple replacement', () {
        final result = AnalyzeByRegex.replaceGroup(
          'Hello World',
          r'(\w+)\s+(\w+)',
          r'$2 $1',
        );
        expect(result, 'World Hello');
      });

      test('multiple replacements', () {
        final result = AnalyzeByRegex.replaceGroup(
          'a=1 b=2',
          r'(\w+)=(\w+)',
          r'$2=$1',
        );
        expect(result, '1=a 2=b');
      });

      test('no match returns original', () {
        final result = AnalyzeByRegex.replaceGroup(
          'Hello World',
          r'\d+',
          r'replaced',
        );
        expect(result, 'Hello World');
      });
    });

    group('matchGroup', () {
      test('match specific group', () {
        final result = AnalyzeByRegex.matchGroup(
          'Hello World',
          r'(\w+)\s+(\w+)',
          1,
        );
        expect(result, 'Hello');
      });

      test('match group 2', () {
        final result = AnalyzeByRegex.matchGroup(
          'Hello World',
          r'(\w+)\s+(\w+)',
          2,
        );
        expect(result, 'World');
      });

      test('match group 0 returns full match', () {
        final result = AnalyzeByRegex.matchGroup(
          'Hello World',
          r'(\w+)\s+(\w+)',
          0,
        );
        expect(result, 'Hello World');
      });

      test('no match returns null', () {
        final result = AnalyzeByRegex.matchGroup(
          'Hello World',
          r'\d+',
          0,
        );
        expect(result, isNull);
      });

      test('invalid group index returns null', () {
        final result = AnalyzeByRegex.matchGroup(
          'Hello World',
          r'(\w+)',
          5,
        );
        expect(result, isNull);
      });
    });

    group('matchAllGroup', () {
      test('match all occurrences of group', () {
        final result = AnalyzeByRegex.matchAllGroup(
          'key1=value1 key2=value2',
          r'(\w+)=(\w+)',
          1,
        );
        expect(result, ['key1', 'key2']);
      });

      test('match all group 2', () {
        final result = AnalyzeByRegex.matchAllGroup(
          'key1=value1 key2=value2',
          r'(\w+)=(\w+)',
          2,
        );
        expect(result, ['value1', 'value2']);
      });

      test('no matches returns empty', () {
        final result = AnalyzeByRegex.matchAllGroup(
          'Hello World',
          r'\d+',
          0,
        );
        expect(result, isEmpty);
      });
    });

    group('dotAll mode', () {
      test('matches across lines', () {
        final result = AnalyzeByRegex.getElement(
          'Line1\nLine2',
          [r'Line1.*Line2'],
        );
        expect(result, isNotNull);
        expect(result![0], 'Line1\nLine2');
      });
    });
  });
}
