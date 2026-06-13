import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_rule.dart';

void main() {
  group('AnalyzeRule', () {
    late AnalyzeRule rule;

    setUp(() {
      rule = AnalyzeRule();
    });

    group('setContent', () {
      test('set HTML content', () {
        rule.setContent('<html><body><div>test</div></body></html>');
        expect(rule.getString('div'), 'test');
      });

      test('set JSON content', () {
        rule.setContent('{"name": "test", "value": 123}');
        expect(rule.getString(r'$.name'), 'test');
      });

      test('set Map content', () {
        rule.setContent({'name': 'test', 'value': 123});
        expect(rule.getString(r'$.name'), 'test');
      });
    });

    group('getString', () {
      test('CSS selector', () {
        rule.setContent('<html><body><p>paragraph</p></body></html>');
        expect(rule.getString('p'), 'paragraph');
      });

      test('XPath selector', () {
        rule.setContent('<html><body><p>paragraph</p></body></html>');
        expect(rule.getString('//p/text()'), 'paragraph');
      });

      test('JSONPath selector', () {
        rule.setContent('{"key": "value"}');
        expect(rule.getString(r'json:$.key'), 'value');
      });

      test('empty rule returns empty', () {
        rule.setContent('<html><body></body></html>');
        expect(rule.getString(''), '');
      });

      test('null rule returns empty', () {
        rule.setContent('<html><body></body></html>');
        expect(rule.getString(null), '');
      });
    });

    group('getStringList', () {
      test('CSS selector list', () {
        rule.setContent('<html><body><li>a</li><li>b</li></body></html>');
        final result = rule.getStringList('li');
        expect(result.length, 2);
      });

      test('empty rule returns empty', () {
        rule.setContent('<html><body></body></html>');
        expect(rule.getStringList(''), isEmpty);
      });
    });

    group('mode detection', () {
      test('detect CSS mode', () {
        rule.setContent('<html><body><div>test</div></body></html>');
        expect(rule.getString('css:div'), 'test');
      });

      test('detect XPath mode', () {
        rule.setContent('<html><body><div>test</div></body></html>');
        expect(rule.getString('xpath://div/text()'), 'test');
      });

      test('detect JSON mode', () {
        rule.setContent('{"key": "value"}');
        expect(rule.getString(r'json:$.key'), 'value');
      });
    });

    group('variables', () {
      test('put and get', () {
        rule.put('testKey', 'testValue');
        expect(rule.get('testKey'), 'testValue');
      });

      test('get non-existent returns empty', () {
        expect(rule.get('nonExistent'), '');
      });
    });
  });
}
