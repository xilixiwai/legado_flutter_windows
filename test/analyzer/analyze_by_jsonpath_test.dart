import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_by_jsonpath.dart';

void main() {
  final testJson = {
    'store': {
      'book': [
        {'category': 'reference', 'author': 'Nigel Rees', 'title': 'Sayings of the Century', 'price': 8.95},
        {'category': 'fiction', 'author': 'Evelyn Waugh', 'title': 'Sword of Honour', 'price': 12.99},
        {'category': 'fiction', 'author': 'Herman Melville', 'title': 'Moby Dick', 'price': 8.99},
        {'category': 'fiction', 'author': 'J. R. R. Tolkien', 'title': 'The Lord of the Rings', 'price': 22.99},
      ],
      'bicycle': {'color': 'red', 'price': 19.95},
    },
    'name': 'Test Store',
  };

  group('AnalyzeByJSonPath', () {
    group('getString', () {
      test('simple path', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        expect(analyzer.getString(r'$.name'), 'Test Store');
      });

      test('nested path', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        expect(analyzer.getString(r'$.store.bicycle.color'), 'red');
      });

      test('array element', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        expect(analyzer.getString(r'$.store.book[0].title'), 'Sayings of the Century');
      });

      test('array wildcard returns multiple', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getString(r'$.store.book[*].title');
        expect(result, isNotEmpty);
        expect(result, contains('Sayings of the Century'));
      });

      test('filter expression', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getString(r'$.store.book[?(@.price<10)].title');
        expect(result, isNotEmpty);
      });

      test('empty rule returns null', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        expect(analyzer.getString(''), isNull);
      });

      test('invalid path returns empty', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        expect(analyzer.getString(r'$.nonexistent'), '');
      });

      test('&& logic returns all non-empty', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getString(r'$.name&&$.store.bicycle.color');
        expect(result, contains('Test Store'));
        expect(result, contains('red'));
      });

      test('|| logic returns first non-empty', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getString(r'$.nonexistent||$.name');
        expect(result, 'Test Store');
      });

      test('|| logic skips empty', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getString(r'$.name||$.nonexistent');
        expect(result, 'Test Store');
      });
    });

    group('getStringList', () {
      test('simple array', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getStringList(r'$.store.book[*].author');
        expect(result.length, 4);
        expect(result, contains('Nigel Rees'));
      });

      test('single value', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getStringList(r'$.name');
        expect(result, ['Test Store']);
      });

      test('empty rule returns empty', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        expect(analyzer.getStringList(''), isEmpty);
      });

      test('&& logic concatenates', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getStringList(r'$.store.book[0].title&&$.store.book[1].title');
        expect(result.length, 2);
      });

      test('|| logic returns first non-empty', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getStringList(r'$.nonexistent||$.name');
        expect(result, ['Test Store']);
      });

      test('%% logic interleaves', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getStringList(r'$.store.book[0].title%%$.store.book[0].author');
        expect(result.length, 2);
        expect(result[0], 'Sayings of the Century');
        expect(result[1], 'Nigel Rees');
      });
    });

    group('getObject', () {
      test('get map', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getObject(r'$.store.bicycle');
        expect(result, isA<Map>());
        expect(result['color'], 'red');
      });

      test('get list', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getObject(r'$.store.book');
        expect(result, isA<List>());
        expect((result as List).length, 4);
      });

      test('get string', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        expect(analyzer.getObject(r'$.name'), 'Test Store');
      });

      test('get number', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        expect(analyzer.getObject(r'$.store.bicycle.price'), 19.95);
      });
    });

    group('getList', () {
      test('simple list', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getList(r'$.store.book[*].author');
        expect(result.length, 4);
      });

      test('single value as list', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getList(r'$.name');
        expect(result, ['Test Store']);
      });

      test('empty rule returns empty', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        expect(analyzer.getList(''), isEmpty);
      });

      test('%% logic interleaves', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getList(r'$.store.book[0].title%%$.store.book[0].author');
        expect(result.length, 2);
      });
    });

    group('inner rule', () {
      test(r'inner rule with {$. } syntax', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getString(r'prefix{$.name}suffix');
        expect(result, 'prefixTest Storesuffix');
      });

      test('multiple inner rules', () {
        final analyzer = AnalyzeByJSonPath(testJson);
        final result = analyzer.getString(r'{$.name}-{$.store.bicycle.color}');
        expect(result, 'Test Store-red');
      });
    });

    group('JSON string input', () {
      test('parse JSON string', () {
        final analyzer = AnalyzeByJSonPath('{"key": "value"}');
        expect(analyzer.getString(r'$.key'), 'value');
      });

      test('parse JSON array string', () {
        final analyzer = AnalyzeByJSonPath('[1, 2, 3]');
        final result = analyzer.getStringList(r'$._root[*]');
        expect(result, ['1', '2', '3']);
      });
    });
  });
}
